import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import '../../core/utils/file_hasher.dart';
import '../../protocol/dto/file_entry.dart';

/// A file the user chose to share. [path] never leaves this device.
class SharedFile {
  SharedFile({
    required this.id,
    required this.path,
    required this.name,
    required this.size,
    required this.modifiedAt,
    required this.mimeType,
  });

  final String id;
  final String path;
  final String name;
  int size;
  DateTime modifiedAt;
  final String mimeType;
  String? sha256;
  Future<String>? _hashing;

  String get etag => '"$id-$size-${modifiedAt.millisecondsSinceEpoch}"';

  FileEntry toEntry() => FileEntry(
    id: id,
    name: name,
    size: size,
    mimeType: mimeType,
    modifiedAt: modifiedAt,
    etag: etag,
    sha256: sha256,
  );
}

/// The only way the server resolves files: opaque ID -> shared file
/// (docs/PLAN.md §5, §11.5). There is no path parameter anywhere.
class SharedFileRegistry {
  final _files = <String, SharedFile>{};
  final _random = Random.secure();

  List<SharedFile> get files => List.unmodifiable(_files.values);

  bool get isEmpty => _files.isEmpty;

  Future<SharedFile> add(File file, {String? displayName}) async {
    final stat = await file.stat();
    if (stat.type != FileSystemEntityType.file) {
      throw FileSystemException('Not a regular file', file.path);
    }
    final shared = SharedFile(
      id: _newId(),
      path: file.path,
      name: displayName ?? p.basename(file.path),
      size: stat.size,
      modifiedAt: stat.modified,
      mimeType: mimeTypeFor(file.path),
    );
    _files[shared.id] = shared;
    return shared;
  }

  void remove(String id) => _files.remove(id);

  void clear() => _files.clear();

  /// Looks up a file and refreshes its size / modified time from disk.
  ///
  /// Returns null if the ID is unknown. Throws [FileSystemException] if the
  /// file was registered but is gone from disk.
  Future<SharedFile?> resolve(String id) async {
    final shared = _files[id];
    if (shared == null) return null;
    final stat = await File(shared.path).stat();
    if (stat.type != FileSystemEntityType.file) {
      throw FileSystemException('Shared file is gone', shared.name);
    }
    if (stat.size != shared.size || stat.modified != shared.modifiedAt) {
      shared
        ..size = stat.size
        ..modifiedAt = stat.modified
        ..sha256 = null
        .._hashing = null;
    }
    return shared;
  }

  /// Re-reads every file's size and modified time, so the list always shows
  /// the current version. Files deleted from disk are left out.
  Future<List<SharedFile>> refreshAll() async {
    final current = <SharedFile>[];
    for (final id in _files.keys.toList()) {
      try {
        final file = await resolve(id);
        if (file != null) current.add(file);
      } on FileSystemException {
        // Gone from disk: a download of it gets 410 FILE_GONE.
      }
    }
    return current;
  }

  /// SHA-256 hex, computed once per file version in a background isolate.
  Future<String> hashOf(SharedFile file) {
    final existing = file.sha256;
    if (existing != null) return Future.value(existing);
    final etag = file.etag;
    return file._hashing ??= FileHasher.sha256OfFile(file.path).then((hash) {
      if (file.etag == etag) file.sha256 = hash;
      return hash;
    });
  }

  String _newId() {
    final bytes = List<int>.generate(12, (_) => _random.nextInt(256));
    return 'f_${base64Url.encode(bytes).replaceAll('=', '')}';
  }

  static String mimeTypeFor(String path) {
    const types = {
      '.pdf': 'application/pdf',
      '.zip': 'application/zip',
      '.apk': 'application/vnd.android.package-archive',
      '.txt': 'text/plain',
      '.jpg': 'image/jpeg',
      '.jpeg': 'image/jpeg',
      '.png': 'image/png',
      '.gif': 'image/gif',
      '.webp': 'image/webp',
      '.heic': 'image/heic',
      '.mp4': 'video/mp4',
      '.mov': 'video/quicktime',
      '.mkv': 'video/x-matroska',
      '.mp3': 'audio/mpeg',
      '.m4a': 'audio/mp4',
      '.doc': 'application/msword',
      '.docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      '.xlsx':
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      '.pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    };
    return types[p.extension(path).toLowerCase()] ?? 'application/octet-stream';
  }
}
