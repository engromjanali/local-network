import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/app/app_services.dart';
import 'package:lan_share/features/discovery/discovered_peer.dart';
import 'package:lan_share/features/proof/proof_screen.dart';
import 'package:lan_share/features/proof/receive_cubit.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_services.dart';

void main() {
  late TestServices t;
  late AppServices services;

  setUp(() {
    t = TestServices.create();
    services = t.services;
  });

  Future<void> openReceive(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: ProofScreen(services: services)));
    await tester.tap(find.text('Receive'));
    // Not pumpAndSettle: the "looking" spinner never stops.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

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
    await openReceive(tester);
    await tester.enterText(find.byType(TextField), 'not-an-ip');
    await tester.tap(find.text('Connect'));
    await tester.pump();
    expect(
      find.text('Enter an address like 192.168.1.10:47213.'),
      findsOneWidget,
    );
  });

  testWidgets('nearby devices appear in the Receive tab', (tester) async {
    await openReceive(tester);
    expect(find.text('Looking for devices that are sharing…'), findsOneWidget);
    t.browser.sightingsCtl.add(
      DiscoveredPeer(
        deviceId: 'peer-1',
        name: 'Pixel 8',
        os: 'android',
        addresses: const ['192.168.1.20'],
        port: 47213,
        lastSeen: {DiscoverySource.mdns: DateTime.now()},
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Pixel 8'), findsOneWidget);
    expect(find.text('Sharing · 192.168.1.20'), findsOneWidget);
  });

  testWidgets('help card shows when nothing is found', (tester) async {
    await openReceive(tester);
    expect(find.text("Can't find it?"), findsNothing);
    await tester.pump(const Duration(seconds: 11));
    expect(find.text("Can't find it?"), findsOneWidget);
  });

  test('address parsing', () {
    expect(ReceiveCubit.parseAddress('192.168.1.10'), ('192.168.1.10', 47213));
    expect(ReceiveCubit.parseAddress(' 10.0.0.5:8080 '), ('10.0.0.5', 8080));
    expect(ReceiveCubit.parseAddress('10.0.0.5:99999'), isNull);
    expect(ReceiveCubit.parseAddress('host.local'), isNull);
  });
}
