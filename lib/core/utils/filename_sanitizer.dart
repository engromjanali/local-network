import 'dart:convert';

/// Makes a file name received from another device safe to save
/// (docs/PLAN.md §14.3).
abstract final class FilenameSanitizer {
  static final _illegal = RegExp(r'[\x00-\x1F\x7F<>:"|?*\\/]');
  static const _maxBytes = 200;

  static String sanitize(String raw, {String fallback = 'file'}) {
    // Base name only: drop anything before the last slash or backslash.
    var name = raw.split(RegExp(r'[/\\]')).last;
    name = name.replaceAll(_illegal, '_');
    name = name.replaceAll(RegExp(r'^[\s.]+|[\s.]+$'), '');
    if (name.isEmpty || name == '..') return fallback;
    return _truncate(name);
  }

  /// `report.pdf` -> `report (1).pdf`, `report (2).pdf`, ...
  static String numbered(String name, int n) {
    final dot = name.lastIndexOf('.');
    if (dot <= 0) return '$name ($n)';
    return '${name.substring(0, dot)} ($n)${name.substring(dot)}';
  }

  static String _truncate(String name) {
    if (utf8.encode(name).length <= _maxBytes) return name;
    final dot = name.lastIndexOf('.');
    final ext = (dot > 0 && name.length - dot <= 16) ? name.substring(dot) : '';
    final runes = (ext.isEmpty ? name : name.substring(0, dot)).runes.toList();
    final budget = _maxBytes - utf8.encode(ext).length;
    final out = StringBuffer();
    var used = 0;
    for (final r in runes) {
      final len = utf8.encode(String.fromCharCode(r)).length;
      if (used + len > budget) break;
      out.writeCharCode(r);
      used += len;
    }
    return '$out$ext';
  }
}
