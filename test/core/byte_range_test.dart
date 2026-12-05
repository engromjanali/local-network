import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/core/utils/byte_range.dart';

void main() {
  test('open-ended, bounded and suffix ranges', () {
    final open = ByteRange.parse('bytes=100-', 1000)!;
    expect((open.start, open.end, open.length), (100, 999, 900));
    final bounded = ByteRange.parse('bytes=0-9', 1000)!;
    expect((bounded.start, bounded.end), (0, 9));
    final suffix = ByteRange.parse('bytes=-10', 1000)!;
    expect((suffix.start, suffix.end), (990, 999));
    final clamped = ByteRange.parse('bytes=990-5000', 1000)!;
    expect(clamped.end, 999);
  });

  test('absent, malformed or multi-range headers mean the whole file', () {
    expect(ByteRange.parse(null, 10), isNull);
    expect(ByteRange.parse('items=0-1', 10), isNull);
    expect(ByteRange.parse('bytes=0-1,4-5', 10), isNull);
  });

  test('unsatisfiable ranges throw', () {
    expect(
      () => ByteRange.parse('bytes=10-', 10),
      throwsA(isA<RangeNotSatisfiable>()),
    );
    expect(
      () => ByteRange.parse('bytes=5-2', 10),
      throwsA(isA<RangeNotSatisfiable>()),
    );
    expect(
      () => ByteRange.parse('bytes=-0', 10),
      throwsA(isA<RangeNotSatisfiable>()),
    );
  });
}
