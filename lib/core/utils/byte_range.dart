/// A single satisfiable byte range, inclusive [start]..[end].
class ByteRange {
  const ByteRange(this.start, this.end);

  final int start;
  final int end;

  int get length => end - start + 1;

  /// Parses `bytes=N-`, `bytes=N-M` or `bytes=-S` against a file of [size].
  ///
  /// Returns null when the header is absent or not a single range (the
  /// caller then serves the whole file). Throws [RangeNotSatisfiable] when
  /// it is well formed but outside the file.
  static ByteRange? parse(String? header, int size) {
    if (header == null) return null;
    final m = RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(header.trim());
    if (m == null) return null;
    final first = m.group(1)!, last = m.group(2)!;
    if (first.isEmpty && last.isEmpty) return null;
    int start, end;
    if (first.isEmpty) {
      final suffix = int.parse(last);
      if (suffix == 0) throw const RangeNotSatisfiable();
      start = size - suffix < 0 ? 0 : size - suffix;
      end = size - 1;
    } else {
      start = int.parse(first);
      end = last.isEmpty ? size - 1 : int.parse(last);
      if (end >= size) end = size - 1;
    }
    if (start >= size || start > end) throw const RangeNotSatisfiable();
    return ByteRange(start, end);
  }
}

class RangeNotSatisfiable implements Exception {
  const RangeNotSatisfiable();
}
