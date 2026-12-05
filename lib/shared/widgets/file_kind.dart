import 'package:material_ui/material_ui.dart';

/// Browse-screen categories (docs/PLAN.md §5.2).
enum FileKind {
  all(Icons.apps),
  images(Icons.image_outlined),
  videos(Icons.movie_outlined),
  audio(Icons.audiotrack_outlined),
  documents(Icons.description_outlined),
  apps(Icons.android),
  other(Icons.insert_drive_file_outlined);

  const FileKind(this.icon);

  final IconData icon;

  static const _docs = {
    'application/pdf',
    'application/msword',
    'application/rtf',
    'application/vnd.ms-excel',
    'application/vnd.ms-powerpoint',
    'application/vnd.oasis.opendocument.text',
    'application/vnd.oasis.opendocument.spreadsheet',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'application/epub+zip',
  };

  /// Category of a MIME type (never [all]).
  static FileKind of(String mimeType) {
    if (mimeType.startsWith('image/')) return images;
    if (mimeType.startsWith('video/')) return videos;
    if (mimeType.startsWith('audio/')) return audio;
    if (mimeType == 'application/vnd.android.package-archive') return apps;
    if (mimeType.startsWith('text/') || _docs.contains(mimeType)) {
      return documents;
    }
    return other;
  }

  bool matches(String mimeType) => this == all || of(mimeType) == this;
}

/// Icon for a MIME type.
IconData iconFor(String mimeType) {
  if (mimeType.contains('zip') && FileKind.of(mimeType) == FileKind.other) {
    return Icons.folder_zip_outlined;
  }
  return FileKind.of(mimeType).icon;
}
