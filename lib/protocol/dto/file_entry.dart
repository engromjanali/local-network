/// One shared file as listed by `GET /v1/files`.
///
/// [id] is opaque: the host never exposes file system paths.
class FileEntry {
  const FileEntry({
    required this.id,
    required this.name,
    required this.size,
    required this.mimeType,
    required this.modifiedAt,
    required this.etag,
    this.sha256,
  });

  final String id;
  final String name;
  final int size;
  final String mimeType;
  final DateTime modifiedAt;

  /// Quoted HTTP entity tag; changes whenever the file content may have changed.
  final String etag;

  /// Hex SHA-256 when the host has computed it, otherwise null.
  final String? sha256;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'size': size,
    'mimeType': mimeType,
    'modifiedAt': modifiedAt.toUtc().toIso8601String(),
    'etag': etag,
    'sha256': sha256,
  };

  factory FileEntry.fromJson(Map<String, Object?> json) => FileEntry(
    id: json['id'] as String,
    name: json['name'] as String,
    size: (json['size'] as num).toInt(),
    mimeType: json['mimeType'] as String? ?? 'application/octet-stream',
    modifiedAt:
        DateTime.tryParse(json['modifiedAt'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    etag: json['etag'] as String,
    sha256: json['sha256'] as String?,
  );
}
