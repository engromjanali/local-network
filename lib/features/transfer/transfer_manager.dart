import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../../core/errors/app_exception.dart';
import '../../core/storage/app_database.dart';
import '../../protocol/dto/error_body.dart';
import '../../protocol/dto/file_entry.dart';
import '../connection/peer_client.dart';
import 'downloader.dart';
import 'transfer.dart';

/// A peer refused our session (PIN needed again, kicked, stopped sharing).
class SessionProblem {
  const SessionProblem(this.peerId, this.error);

  final String peerId;
  final AppException error;
}

/// Queue, retries, persistence and recovery for downloads
/// (docs/PLAN.md §13).
///
/// - At most [maxConcurrent] downloads run; the rest wait in FIFO order.
/// - A broken connection is retried after each of [retryDelays], resuming
///   from the bytes already saved; then the transfer stays `interrupted`
///   until the user resumes it.
/// - A checksum mismatch is retried once from zero.
/// - On [init] (app start), unfinished transfers become `interrupted`,
///   old ones expire after [partialTtl], orphaned partial files are removed
///   and history is capped at [historyLimit].
class TransferManager {
  /// Stored as the error message while an automatic retry is pending; the
  /// UI shows its own translated text for it.
  static const retryingMessage = 'Connection lost. Retrying…';

  TransferManager({
    required this.db,
    required this.downloader,
    this.maxConcurrent = 3,
    this.retryDelays = const [
      Duration(seconds: 2),
      Duration(seconds: 5),
      Duration(seconds: 15),
    ],
    this.partialTtl = const Duration(hours: 24),
    this.historyLimit = 500,
    DateTime Function()? clock,
    Random? random,
  }) : _now = clock ?? DateTime.now,
       _random = random ?? Random.secure();

  final AppDatabase db;
  final Downloader downloader;
  final int maxConcurrent;
  final List<Duration> retryDelays;
  final Duration partialTtl;
  final int historyLimit;
  final DateTime Function() _now;
  final Random _random;

  final _transfers = <String, Transfer>{};
  final _clients = <String, PeerClient>{};
  final _running = <String>{};
  final _cancelRequested = <String>{};
  final _verifyRetried = <String>{};
  final _retryTimers = <String, Timer>{};
  final _lastSaved = <String, DateTime>{};
  final _changes = StreamController<List<Transfer>>.broadcast();
  final _sessionProblems = StreamController<SessionProblem>.broadcast();
  bool _disposed = false;

  static const _sessionCodes = {
    ErrorCodes.unauthorized,
    ErrorCodes.tokenExpired,
    ErrorCodes.kicked,
    ErrorCodes.notSharing,
  };

  /// All transfers, newest first; emits on every change.
  Stream<List<Transfer>> get changes => _changes.stream;

  Stream<SessionProblem> get sessionProblems => _sessionProblems.stream;

  List<Transfer> get transfers =>
      _transfers.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<Transfer> get active =>
      transfers.where((t) => !t.status.isFinal).toList();

  List<Transfer> get history =>
      transfers.where((t) => t.status.isFinal).toList();

  Transfer? operator [](String id) => _transfers[id];

  /// Loads saved transfers and repairs state after a restart or crash.
  Future<void> init() async {
    final rows = await db.select(db.transfers).get();
    final now = _now();
    for (final row in rows) {
      var t = Transfer.fromRow(row);
      if (!t.status.isFinal && t.status != TransferStatus.interrupted) {
        // The app stopped while this was queued or running.
        t = t.copyWith(
          status: TransferStatus.interrupted,
          errorCode: () => AppException.interrupted,
          errorMessage: () =>
              'The app was closed. Connect to ${t.peer.name} again to resume.',
          updatedAt: now,
        );
        await _save(t);
      }
      if (t.status == TransferStatus.interrupted &&
          now.difference(t.updatedAt) > partialTtl) {
        await downloader.deletePartial(t.fileId);
        t = t.copyWith(
          status: TransferStatus.expired,
          transferredBytes: 0,
          errorCode: () => null,
          errorMessage: () =>
              'Not resumed within 24 hours; the partial data was deleted.',
          updatedAt: now,
          completedAt: () => now,
        );
        await _save(t);
      }
      _transfers[t.id] = t;
    }

    // Partial files no interrupted transfer can use.
    final keep = {
      for (final t in _transfers.values)
        if (!t.status.isFinal) t.fileId,
    };
    for (final fileId in await downloader.partialFileIds()) {
      if (!keep.contains(fileId)) await downloader.deletePartial(fileId);
    }
    await _pruneHistory();
    _emit();
  }

  /// Registers the live, authenticated client for a peer so its transfers
  /// can run, and resumes nothing by itself.
  void attachClient(PeerRef peer, PeerClient client) =>
      _clients[peer.deviceId] = client;

  void detachClient(String peerId) => _clients.remove(peerId);

  /// Queues downloads. A file that already has an unfinished transfer from
  /// the same peer is resumed instead of duplicated.
  Future<List<Transfer>> enqueue(
    PeerRef peer,
    PeerClient client,
    List<FileEntry> files,
  ) async {
    attachClient(peer, client);
    final now = _now();
    final queued = <Transfer>[];
    for (final f in files) {
      final existing = _transfers.values
          .where(
            (t) =>
                t.peer.deviceId == peer.deviceId &&
                t.fileId == f.id &&
                !t.status.isFinal,
          )
          .firstOrNull;
      if (existing != null) {
        if (existing.status == TransferStatus.interrupted) {
          queued.add(await _requeue(existing));
        } else {
          queued.add(existing);
        }
        continue;
      }
      final t = Transfer(
        id: _newId(),
        peer: peer,
        fileId: f.id,
        fileName: f.name,
        mimeType: f.mimeType,
        totalBytes: f.size,
        etag: f.etag,
        expectedSha256: f.sha256,
        status: TransferStatus.queued,
        createdAt: now,
        updatedAt: now,
      );
      _transfers[t.id] = t;
      await _save(t);
      queued.add(t);
    }
    _emit();
    _pump();
    return queued;
  }

  /// Resumes an interrupted (or retries a failed) transfer. Needs a live
  /// client for its peer.
  Future<void> resume(String id) async {
    final t = _transfers[id];
    if (t == null || t.status.isRunning || t.status == TransferStatus.queued) {
      return;
    }
    if (!_clients.containsKey(t.peer.deviceId)) {
      throw AppException(
        AppException.peerUnreachable,
        'Connect to ${t.peer.name} again to resume.',
      );
    }
    if (t.status == TransferStatus.completed) return;
    await _requeue(t);
    _emit();
    _pump();
  }

  /// Resumes every interrupted transfer from [peerId], e.g. after the PIN
  /// was entered again.
  Future<void> resumePeer(String peerId) async {
    for (final t in active.where(
      (t) =>
          t.peer.deviceId == peerId && t.status == TransferStatus.interrupted,
    )) {
      await _requeue(t);
    }
    _emit();
    _pump();
  }

  Future<void> cancel(String id) async {
    final t = _transfers[id];
    if (t == null || t.status.isFinal) return;
    _retryTimers.remove(id)?.cancel();
    if (_running.contains(id)) {
      _cancelRequested.add(id); // the running task finishes the cancel
      return;
    }
    await downloader.deletePartial(t.fileId);
    await _update(
      t.copyWith(
        status: TransferStatus.cancelled,
        transferredBytes: 0,
        errorCode: () => null,
        errorMessage: () => null,
        completedAt: () => _now(),
      ),
    );
  }

  /// Removes a finished transfer from history (the downloaded file stays).
  Future<void> remove(String id) async {
    final t = _transfers[id];
    if (t == null || !t.status.isFinal) return;
    _transfers.remove(id);
    await (db.delete(db.transfers)..where((r) => r.id.equals(id))).go();
    _emit();
  }

  Future<void> clearHistory() async {
    final ids = history.map((t) => t.id).toList();
    for (final id in ids) {
      _transfers.remove(id);
    }
    await (db.delete(db.transfers)..where((r) => r.id.isIn(ids))).go();
    _emit();
  }

  Future<void> dispose() async {
    _disposed = true;
    for (final timer in _retryTimers.values) {
      timer.cancel();
    }
    _cancelRequested.addAll(_running);
    await _changes.close();
    await _sessionProblems.close();
  }

  Future<Transfer> _requeue(Transfer t) async {
    _retryTimers.remove(t.id)?.cancel();
    _verifyRetried.remove(t.id);
    final updated = t.copyWith(
      status: TransferStatus.queued,
      attempts: 0,
      errorCode: () => null,
      errorMessage: () => null,
      completedAt: () => null,
      transferredBytes: await downloader.partialLength(t.fileId),
    );
    await _update(updated, emit: false);
    return updated;
  }

  void _pump() {
    if (_disposed) return;
    final queued =
        _transfers.values
            .where((t) => t.status == TransferStatus.queued)
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    for (final t in queued) {
      if (_running.length >= maxConcurrent) break;
      _running.add(t.id);
      unawaited(_run(t.id));
    }
  }

  Future<void> _run(String id) async {
    try {
      await _runOnce(id);
    } finally {
      _running.remove(id);
      _cancelRequested.remove(id);
      _pump();
    }
  }

  Future<void> _runOnce(String id) async {
    var t = _transfers[id]!;
    final client = _clients[t.peer.deviceId];
    if (client == null) {
      await _update(
        t.copyWith(
          status: TransferStatus.interrupted,
          errorCode: () => AppException.peerUnreachable,
          errorMessage: () => 'Connect to ${t.peer.name} again to resume.',
        ),
      );
      return;
    }
    await _update(
      t.copyWith(
        status: TransferStatus.transferring,
        errorCode: () => null,
        errorMessage: () => null,
      ),
    );

    final entry = FileEntry(
      id: t.fileId,
      name: t.fileName,
      size: t.totalBytes,
      mimeType: t.mimeType,
      modifiedAt: t.createdAt,
      etag: t.etag,
      sha256: t.expectedSha256,
    );
    try {
      final result = await downloader.download(
        client,
        entry,
        isCancelled: () => _cancelRequested.contains(id) || _disposed,
        onProgress: (p) {
          final current = _transfers[id];
          if (current == null || current.status.isFinal) return;
          unawaited(
            _update(
              current.copyWith(
                transferredBytes: p.received,
                bytesPerSecond: p.bytesPerSecond,
                status: p.waiting
                    ? TransferStatus.waiting
                    : TransferStatus.transferring,
              ),
              throttleSave: true,
            ),
          );
        },
        onVerifying: () {
          final current = _transfers[id];
          if (current != null) {
            unawaited(
              _update(current.copyWith(status: TransferStatus.verifying)),
            );
          }
        },
      );
      t = _transfers[id]!;
      final now = _now();
      await _update(
        t.copyWith(
          status: TransferStatus.completed,
          transferredBytes: t.totalBytes,
          bytesPerSecond: 0,
          finalPath: () => result.file.path,
          verified: result.verified,
          completedAt: () => now,
        ),
      );
      await _pruneHistory();
    } on AppException catch (e) {
      await _handleError(id, e);
    } on Object {
      await _handleError(
        id,
        const AppException(
          ErrorCodes.internal,
          'Something went wrong. Please try again.',
        ),
      );
    }
  }

  Future<void> _handleError(String id, AppException e) async {
    final t = _transfers[id];
    if (t == null) return;
    final now = _now();
    final saved = await downloader.partialLength(t.fileId);
    Transfer next;

    if (e.code == AppException.cancelled) {
      next = t.copyWith(
        status: TransferStatus.cancelled,
        transferredBytes: 0,
        bytesPerSecond: 0,
        completedAt: () => now,
      );
    } else if (e.code == AppException.verifyFailed &&
        !_verifyRetried.contains(id)) {
      _verifyRetried.add(id); // partial was discarded; try once more from zero
      next = t.copyWith(
        status: TransferStatus.queued,
        transferredBytes: 0,
        bytesPerSecond: 0,
      );
    } else if (e.code == AppException.verifyFailed) {
      next = t.copyWith(
        status: TransferStatus.verifyFailed,
        transferredBytes: 0,
        bytesPerSecond: 0,
        errorCode: () => e.code,
        errorMessage: () => e.message,
        completedAt: () => now,
      );
    } else if (_sessionCodes.contains(e.code)) {
      // Keep the data; resumes after the PIN is entered again.
      next = _interrupted(t, saved, e);
      _detachIfSessionDead(t.peer.deviceId, e);
    } else if (e.code == AppException.interrupted ||
        e.code == AppException.peerUnreachable) {
      if (t.attempts < retryDelays.length) {
        final delay = retryDelays[t.attempts];
        next = _interrupted(t, saved, e).copyWith(
          attempts: t.attempts + 1,
          errorMessage: () => retryingMessage,
        );
        _retryTimers[id]?.cancel();
        _retryTimers[id] = Timer(delay, () {
          _retryTimers.remove(id);
          final current = _transfers[id];
          if (_disposed ||
              current == null ||
              current.status != TransferStatus.interrupted) {
            return;
          }
          unawaited(
            _update(current.copyWith(status: TransferStatus.queued))
                .then((_) => _pump()),
          );
        });
      } else {
        next = _interrupted(t, saved, e);
      }
    } else if (e.code == AppException.insufficientStorage) {
      next = _interrupted(t, saved, e); // resume after freeing space
    } else {
      next = t.copyWith(
        status: TransferStatus.failed,
        bytesPerSecond: 0,
        transferredBytes: saved,
        errorCode: () => e.code,
        errorMessage: () => e.message,
        completedAt: () => now,
      );
      await downloader.deletePartial(t.fileId);
    }
    await _update(next);
  }

  Transfer _interrupted(Transfer t, int saved, AppException e) => t.copyWith(
    status: TransferStatus.interrupted,
    transferredBytes: saved,
    bytesPerSecond: 0,
    errorCode: () => e.code,
    errorMessage: () => e.message,
  );

  void _detachIfSessionDead(String peerId, AppException e) {
    if (_clients.remove(peerId) != null && !_sessionProblems.isClosed) {
      _sessionProblems.add(SessionProblem(peerId, e));
    }
  }

  Future<void> _update(
    Transfer t, {
    bool throttleSave = false,
    bool emit = true,
  }) async {
    if (_disposed) return;
    final now = _now();
    final updated = t.copyWith(updatedAt: now);
    _transfers[t.id] = updated;
    if (emit) _emit();
    if (throttleSave) {
      final last = _lastSaved[t.id];
      if (last != null && now.difference(last) < const Duration(seconds: 2)) {
        return;
      }
    }
    await _save(updated);
  }

  Future<void> _save(Transfer t) async {
    _lastSaved[t.id] = _now();
    await db.into(db.transfers).insertOnConflictUpdate(t.toCompanion());
  }

  Future<void> _pruneHistory() async {
    final old = history.skip(historyLimit).map((t) => t.id).toList();
    if (old.isEmpty) return;
    for (final id in old) {
      _transfers.remove(id);
    }
    await (db.delete(db.transfers)..where((r) => r.id.isIn(old))).go();
  }

  void _emit() {
    if (!_changes.isClosed) _changes.add(transfers);
  }

  String _newId() =>
      't_${base64Url.encode(List<int>.generate(9, (_) => _random.nextInt(256))).replaceAll('=', '')}';
}
