import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/features/transfer/progress_announcer.dart';
import 'package:lan_share/features/transfer/transfer.dart';
import 'package:lan_share/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

Transfer t(int done, TransferStatus status) => Transfer(
  id: 't1',
  peer: const PeerRef(
    deviceId: 'p',
    name: 'Pixel',
    host: '1.2.3.4',
    port: 1,
    fingerprint: 'f',
  ),
  fileId: 'f1',
  fileName: 'movie.mp4',
  mimeType: 'video/mp4',
  totalBytes: 100,
  transferredBytes: done,
  etag: 'e',
  status: status,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  final l = lookupAppLocalizations(const Locale('en'));

  test('announces 25% steps once, then completion', () {
    final a = ProgressAnnouncer();
    expect(a.update(l, [t(5, TransferStatus.transferring)]), isEmpty);
    expect(a.update(l, [t(20, TransferStatus.transferring)]), isEmpty);
    expect(a.update(l, [t(30, TransferStatus.transferring)]), [
      'movie.mp4: 25%',
    ]);
    expect(a.update(l, [t(40, TransferStatus.transferring)]), isEmpty);
    expect(a.update(l, [t(80, TransferStatus.transferring)]), [
      'movie.mp4: 75%',
    ]);
    expect(a.update(l, [t(100, TransferStatus.completed)]), [
      'movie.mp4 downloaded',
    ]);
    expect(a.update(l, [t(100, TransferStatus.completed)]), isEmpty);
  });

  test('history loaded at start is not announced', () {
    final a = ProgressAnnouncer();
    expect(a.update(l, [t(100, TransferStatus.completed)]), isEmpty);
  });
}
