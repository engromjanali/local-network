import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../../core/errors/app_exception.dart';
import '../../core/utils/filename_sanitizer.dart';
import '../../protocol/dto/error_body.dart';
import '../../protocol/dto/file_entry.dart';
import '../connection/peer_client.dart';

class DownloadProgress {
  const DownloadProgress(
    this.received,
    this.total,
    this.bytesPerSecond, {
    this.waiting = false,
  });

  final int received;
  final int total;
  final double bytesPerSecond;

  /// True while the sender is busy and this download waits for a slot.
  final bool waiting;

  double get fraction => total == 0 ? 1 : received / total;
}

/// Same-name handling for finished downloads (docs/PLAN.md §14.3).
enum ConflictPolicy {
  /// `name (1).ext`, `name (2).ext`, ...
  rename,

  /// Replace the existing file.
  overwrite,
}

class DownloadResult {
  const DownloadResult(this.file, {required this.verified});

  final File file;

  /// True when the SHA-256 matched the sender's; false if only the size could
  /// be checked.
  final bool verified;
}

/// Downloads one file into [downloadsDir] (docs/PLAN.md §13.2):
/// streams to `<partialsDir>/<id>.partial`, resumes with Range/If-Range,
/// hashes while writing, verifies, then moves the file into place.
class Downloader {
  Downloader({
    required this.downloadsDir,
    required this.partialsDir,
    this.busyTimeout = const Duration(minutes: 5),
    this.busyDelayScale = 1.0,
    this.conflictPolicy = ConflictPolicy.rename,
  });

  final Directory downloadsDir;
  final Directory partialsDir;

  /// How long to keep waiting for a busy sender.
  final Duration busyTimeout;

  /// Multiplies the sender's Retry-After (tests use a small value).
  final double busyDelayScale;

  /// What to do when a file with the same name already exists.
  ConflictPolicy conflictPolicy;

  Future<DownloadResult> download(
    PeerClient client,
    FileEntry entry, {
    void Function(DownloadProgress)? onProgress,
    void Function()? onVerifying,
    bool Function()? isCancelled,
    bool verify = true,
  }) async {
    try {
      return await _download(
        client,
        entry,
        onProgress,
        onVerifying,
        isCancelled,
        verify,
      );
    } on AppException catch (e) {
      // 416: our partial is longer than the sender's file. Start over once.
      if (e.code != ErrorCodes.rangeInvalid) rethrow;
      await deletePartial(entry.id);
      return _download(
        client,
        entry,
        onProgress,
        onVerifying,
        isCancelled,
        verify,
      );
    }
  }

  /// Removes any partial data kept for [fileId].
  Future<void> deletePartial(String fileId) =>
      _discard(_partialFor(fileId), _metaFor(fileId));

  /// Bytes already downloaded for [fileId] (0 if none).
  Future<int> partialLength(String fileId) async {
    final partial = _partialFor(fileId);
    return await partial.exists() ? partial.length() : 0;
  }

  File _partialFor(String fileId) =>
      File(p.join(partialsDir.path, '${_safeId(fileId)}.partial'));

  File _metaFor(String fileId) => File('${_partialFor(fileId).path}.etag');

  /// File IDs that have partial data on disk.
  Future<List<String>> partialFileIds() async {
    if (!await partialsDir.exists()) return const [];
    return [
      await for (final e in partialsDir.list())
        if (e is File && e.path.endsWith('.partial'))
          p.basenameWithoutExtension(e.path),
    ];
  }

  Future<DownloadResult> _download(
    PeerClient client,
    FileEntry entry,
    void Function(DownloadProgress)? onProgress,
    void Function()? onVerifying,
    bool Function()? isCancelled,
    bool verify,
  ) async {
    await partialsDir.create(recursive: true);
    await downloadsDir.create(recursive: true);
    final partial = File(
      p.join(partialsDir.path, '${_safeId(entry.id)}.partial'),
    );
    final meta = File('${partial.path}.etag');

    // Resume only if the partial belongs to the same file version.
    var from = 0;
    if (await partial.exists() &&
        await meta.exists() &&
        await meta.readAsString() == entry.etag) {
      from = await partial.length();
      if (from > entry.size) from = 0;
    }
    if (from == 0 && await partial.exists()) await partial.delete();
    await meta.writeAsString(entry.etag, flush: true);

    final response = await _open(client, entry, from, onProgress, isCancelled);
    if (response.statusCode == 200) {
      from = 0; // Full body: the sender's version changed or Range was ignored.
    } else if (response.statusCode != 206) {
      await response.drain<void>();
      throw AppException(
        AppException.badResponse,
        'The sender replied with ${response.statusCode}.',
      );
    }
    final etag = response.headers.value(HttpHeaders.etagHeader);
    if (etag != null && etag != entry.etag) {
      await response.drain<void>();
      await _discard(partial, meta);
      throw const AppException(
        AppException.fileChanged,
        'The file changed on the sender. Refresh the list and download again.',
      );
    }

    // Hash what we already have, then keep hashing while writing.
    final digestSink = _DigestSink();
    final hasher = sha256.startChunkedConversion(digestSink);
    if (from > 0) {
      await for (final chunk in partial.openRead(0, from)) {
        hasher.add(chunk);
      }
    }

    final sink = partial.openWrite(
      mode: from > 0 ? FileMode.append : FileMode.write,
    );
    var received = from;
    final meter = _SpeedMeter();
    var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);
    var sinceFlush = 0;
    try {
      await for (final chunk in response) {
        if (isCancelled?.call() ?? false) {
          throw const AppException(
            AppException.cancelled,
            'Download cancelled.',
          );
        }
        hasher.add(chunk);
        sink.add(chunk);
        received += chunk.length;
        sinceFlush += chunk.length;
        meter.add(chunk.length);
        if (sinceFlush >= 4 << 20) {
          sinceFlush = 0;
          await sink.flush(); // Backpressure: don't buffer the network in RAM.
        }
        final now = DateTime.now();
        if (now.difference(lastEmit) >= const Duration(milliseconds: 250)) {
          lastEmit = now;
          onProgress?.call(DownloadProgress(received, entry.size, meter.speed));
        }
      }
      await sink.flush();
    } on AppException catch (e) {
      await sink.close();
      if (e.code == AppException.cancelled) await _discard(partial, meta);
      rethrow;
    } on FileSystemException {
      await sink.close().catchError((_) {});
      throw const AppException(
        AppException.insufficientStorage,
        "Couldn't save the file. Check that there is enough free space.",
      );
    } on Object {
      await sink.close().catchError((_) {});
      throw const AppException(
        AppException.interrupted,
        'The transfer was interrupted. Your progress is saved; try again to resume.',
      );
    }
    await sink.close();
    onProgress?.call(DownloadProgress(received, entry.size, meter.speed));

    if (received != entry.size) {
      throw const AppException(
        AppException.interrupted,
        'The transfer was interrupted. Your progress is saved; try again to resume.',
      );
    }

    hasher.close();
    onVerifying?.call();
    final actual = digestSink.value.toString();
    var verified = false;
    if (verify) {
      final expected = entry.sha256 ?? await client.fileHash(entry.id);
      if (expected != actual) {
        await _discard(partial, meta);
        throw const AppException(
          AppException.verifyFailed,
          'The file was damaged in transfer. Download it again.',
        );
      }
      verified = true;
    }

    final target = await _target(entry.name);
    final done = await partial.rename(target.path);
    if (await meta.exists()) await meta.delete();
    return DownloadResult(done, verified: verified);
  }

  /// Opens the download, waiting while the sender answers `503 SERVER_BUSY`
  /// (it serves a few downloads at a time and queues the rest).
  Future<HttpClientResponse> _open(
    PeerClient client,
    FileEntry entry,
    int from,
    void Function(DownloadProgress)? onProgress,
    bool Function()? isCancelled,
  ) async {
    final deadline = DateTime.now().add(busyTimeout);
    while (true) {
      final response = await client.openDownload(
        entry.id,
        from: from,
        etag: entry.etag,
      );
      if (response.statusCode < 400) return response;
      final body = await utf8.decodeStream(response);
      Object? json;
      try {
        json = jsonDecode(body);
      } on FormatException {
        json = null;
      }
      final error = PeerClient.errorFromResponse(response.statusCode, json);
      final retryAfter =
          int.tryParse(
            response.headers.value(HttpHeaders.retryAfterHeader) ?? '',
          ) ??
          5;
      if (response.statusCode != 503 || DateTime.now().isAfter(deadline)) {
        throw error;
      }
      onProgress?.call(DownloadProgress(from, entry.size, 0, waiting: true));
      await Future<void>.delayed(
        Duration(seconds: retryAfter.clamp(1, 30)) * busyDelayScale,
      );
      if (isCancelled?.call() ?? false) {
        throw const AppException(AppException.cancelled, 'Download cancelled.');
      }
    }
  }

  Future<File> _target(String rawName) async {
    final name = FilenameSanitizer.sanitize(rawName);
    var candidate = File(p.join(downloadsDir.path, name));
    if (conflictPolicy == ConflictPolicy.overwrite) {
      if (await candidate.exists()) await candidate.delete();
      return candidate;
    }
    var n = 1;
    while (await candidate.exists()) {
      candidate = File(
        p.join(downloadsDir.path, FilenameSanitizer.numbered(name, n++)),
      );
    }
    return candidate;
  }

  static Future<void> _discard(File partial, File meta) async {
    for (final f in [partial, meta]) {
      if (await f.exists()) await f.delete();
    }
  }

  static String _safeId(String id) =>
      id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
}

class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}

/// Exponential moving average over ~1 s samples (docs/PLAN.md §13.4).
class _SpeedMeter {
  final _start = DateTime.now();
  DateTime _windowStart = DateTime.now();
  int _windowBytes = 0;
  int _total = 0;
  double? _ema;

  void add(int bytes) {
    _windowBytes += bytes;
    _total += bytes;
    final now = DateTime.now();
    final elapsed = now.difference(_windowStart).inMicroseconds;
    if (elapsed >= 1000000) {
      final sample = _windowBytes * 1e6 / elapsed;
      _ema = _ema == null ? sample : 0.3 * sample + 0.7 * _ema!;
      _windowStart = now;
      _windowBytes = 0;
    }
  }

  double get speed {
    if (_ema != null) return _ema!;
    final elapsed = DateTime.now().difference(_start).inMicroseconds;
    return elapsed == 0 ? 0 : _total * 1e6 / elapsed;
  }
}
