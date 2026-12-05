import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/core/utils/filename_sanitizer.dart';

void main() {
  test('strips paths and traversal', () {
    expect(FilenameSanitizer.sanitize('../../etc/passwd'), 'passwd');
    expect(FilenameSanitizer.sanitize(r'..\..\win.ini'), 'win.ini');
    expect(FilenameSanitizer.sanitize('..'), 'file');
    expect(FilenameSanitizer.sanitize(''), 'file');
  });

  test('removes control and reserved characters, trims dots and spaces', () {
    expect(FilenameSanitizer.sanitize('a\u0000b<c>:d?.txt'), 'a_b_c__d_.txt');
    expect(FilenameSanitizer.sanitize('  .hidden. '), 'hidden');
  });

  test('keeps Unicode', () {
    expect(
      FilenameSanitizer.sanitize('বাংলা ফাইল 📄.pdf'),
      'বাংলা ফাইল 📄.pdf',
    );
  });

  test('caps length in bytes and keeps the extension', () {
    final long = '${'ক' * 300}.mp4';
    final out = FilenameSanitizer.sanitize(long);
    expect(utf8.encode(out).length, lessThanOrEqualTo(200));
    expect(out.endsWith('.mp4'), isTrue);
  });

  test('numbers duplicates before the extension', () {
    expect(FilenameSanitizer.numbered('report.pdf', 2), 'report (2).pdf');
    expect(FilenameSanitizer.numbered('README', 1), 'README (1)');
  });
}
