import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/app/app.dart';
import 'package:lan_share/features/connection/receive_cubit.dart';
import 'package:lan_share/features/discovery/discovered_peer.dart';
import 'package:lan_share/features/settings/diagnostics_screen.dart';
import 'package:lan_share/features/settings/settings_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_services.dart';

void main() {
  /// Not pumpAndSettle: the "looking for devices" spinner never stops.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<TestServices> launch(
    WidgetTester tester, {
    bool onboarded = true,
  }) async {
    final t = TestServices.create(onboarded: onboarded);
    await tester.pumpWidget(LanShareApp(services: t.services));
    await settle(tester);
    return t;
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await settle(tester);
  }

  testWidgets('first run: onboarding names the device, then Nearby', (
    tester,
  ) async {
    final t = await launch(tester, onboarded: false);
    expect(find.text('Share files nearby'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '  ');
    await tester.tap(find.text('Next'));
    await settle(tester);
    expect(find.text('Enter a name.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Lab phone');
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.tap(find.text('Get started'));
    await settle(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(t.services.deviceName, 'Lab phone');
    expect(t.store.values['onboarded'], '1');
    expect(t.services.discovery.isBrowsing, isTrue);
  });

  testWidgets('nearby devices appear; help shows when nothing is found', (
    tester,
  ) async {
    final t = await launch(tester);
    expect(find.text('Looking for devices that are sharing…'), findsOneWidget);
    expect(find.text("Can't find it?"), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    expect(find.text("Can't find it?"), findsOneWidget);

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
    await settle(tester);
    expect(find.text('Pixel 8'), findsOneWidget);
    expect(find.text('Sharing · 192.168.1.20'), findsOneWidget);
  });

  testWidgets('discovery runs only while the Nearby tab is shown', (
    tester,
  ) async {
    final t = await launch(tester);
    expect(t.services.discovery.isBrowsing, isTrue);
    await openTab(tester, 'Transfers');
    expect(t.services.discovery.isBrowsing, isFalse);
    await openTab(tester, 'Nearby');
    expect(t.services.discovery.isBrowsing, isTrue);
  });

  testWidgets('enter address checks the format', (tester) async {
    await launch(tester);
    await tester.tap(find.text('Enter address'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'not-an-ip');
    await tester.tap(find.text('Connect'));
    await settle(tester);
    expect(
      find.text('Enter an address like 192.168.1.10:47213.'),
      findsOneWidget,
    );
  });

  testWidgets('share tab: nothing to share yet', (tester) async {
    await launch(tester);
    await openTab(tester, 'Share');
    expect(find.text('Pick files'), findsOneWidget);
    final start = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Start sharing'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      ),
    );
    expect(start.onPressed, isNull);
  });

  testWidgets('transfers tab starts empty', (tester) async {
    await launch(tester);
    await openTab(tester, 'Transfers');
    expect(find.text('No transfers yet.'), findsOneWidget);
  });

  testWidgets('settings: rename the device', (tester) async {
    final t = await launch(tester);
    await openTab(tester, 'Settings');
    expect(find.text('Test phone'), findsOneWidget);
    expect(find.textContaining(t.services.identity.shortCode), findsOneWidget);
    await tester.tap(find.text('Device name'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Desk Mac');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(find.text('Desk Mac'), findsOneWidget);
    expect(t.store.values['device_name'], 'Desk Mac');
  });

  testWidgets('settings: network diagnostics opens', (tester) async {
    await launch(tester);
    await openTab(tester, 'Settings');
    await tester.scrollUntilVisible(
      find.text('Network diagnostics'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await settle(tester);
    await tester.tap(find.text('Network diagnostics'));
    await settle(tester);
    expect(find.byType(DiagnosticsScreen), findsOneWidget);
    expect(find.text('Looking for devices'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Test a connection'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(DiagnosticsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
  });

  test('address parsing', () {
    expect(ReceiveCubit.parseAddress('192.168.1.10'), ('192.168.1.10', 47213));
    expect(ReceiveCubit.parseAddress(' 10.0.0.5:8080 '), ('10.0.0.5', 8080));
    expect(ReceiveCubit.parseAddress('10.0.0.5:99999'), isNull);
    expect(ReceiveCubit.parseAddress('host.local'), isNull);
  });
}
