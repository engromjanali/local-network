import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/app/app_services.dart';
import 'package:drift/native.dart';
import 'package:lan_share/core/security/device_identity.dart';
import 'package:lan_share/core/storage/app_database.dart';
import 'package:lan_share/features/transfer/downloader.dart';
import 'package:lan_share/features/transfer/transfer_manager.dart';
import 'package:lan_share/features/proof/proof_screen.dart';
import 'package:lan_share/features/proof/receive_cubit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

void main() {
  late AppServices services;

  setUpAll(() {
    final tmp = Directory.systemTemp.createTempSync('lanshare_ui');
    services = AppServices(
      identity: DeviceIdentity.generate(),
      deviceName: 'Test phone',
      os: 'test',
      downloadsDir: Directory(p.join(tmp.path, 'downloads')),
      partialsDir: Directory(p.join(tmp.path, 'partials')),
      pickedFilesDir: Directory(p.join(tmp.path, 'picked')),
      transfers: TransferManager(
        db: AppDatabase(NativeDatabase.memory()),
        downloader: Downloader(
          downloadsDir: Directory(p.join(tmp.path, 'downloads')),
          partialsDir: Directory(p.join(tmp.path, 'partials')),
        ),
      ),
    );
  });

  testWidgets('shows device name, security code and both tabs', (tester) async {
    await tester.pumpWidget(MaterialApp(home: ProofScreen(services: services)));
    await tester.pump();
    expect(find.text('Test phone'), findsOneWidget);
    expect(find.textContaining(services.identity.shortCode), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('Receive'), findsOneWidget);
    expect(find.text('Transfers'), findsOneWidget);
  });

  testWidgets('transfers tab starts empty', (tester) async {
    await tester.pumpWidget(MaterialApp(home: ProofScreen(services: services)));
    await tester.tap(find.text('Transfers'));
    await tester.pumpAndSettle();
    expect(find.text('No transfers yet.'), findsOneWidget);
  });

  testWidgets('rejects a malformed address with a readable message', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: ProofScreen(services: services)));
    await tester.tap(find.text('Receive'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'not-an-ip');
    await tester.tap(find.text('Connect'));
    await tester.pump();
    expect(
      find.text('Enter an address like 192.168.1.10:47213.'),
      findsOneWidget,
    );
  });

  test('address parsing', () {
    expect(ReceiveCubit.parseAddress('192.168.1.10'), ('192.168.1.10', 47213));
    expect(ReceiveCubit.parseAddress(' 10.0.0.5:8080 '), ('10.0.0.5', 8080));
    expect(ReceiveCubit.parseAddress('10.0.0.5:99999'), isNull);
    expect(ReceiveCubit.parseAddress('host.local'), isNull);
  });
}
