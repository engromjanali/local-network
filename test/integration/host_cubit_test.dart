import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/core/errors/app_exception.dart';
import 'package:lan_share/features/discovery/qr_payload.dart';
import 'package:lan_share/features/hosting/host_cubit.dart';
import 'package:lan_share/features/settings/settings_cubit.dart';
import 'package:path/path.dart' as p;

import '../support/test_services.dart';

/// HostCubit with a real server: advertising, QR, settings, auto-stop.
void main() {
  late TestServices t;
  late HostCubit host;

  setUp(() async {
    t = TestServices.create();
    await t.services.network.check();
    host = HostCubit(t.services);
    final file = File(p.join(t.tmp.path, 'a.txt'));
    await file.writeAsString('hi');
    await host.registry.add(file);
  });

  tearDown(() => host.close());

  test('start advertises and builds the QR code; stop withdraws', () async {
    await host.start();
    expect(host.state.sharing, isTrue);
    expect(host.state.pin, hasLength(6));
    final qr = QrPayload.tryParse(host.state.qr!)!;
    expect(qr.port, host.state.port);
    expect(qr.fingerprint, t.services.identity.fingerprint);
    expect(qr.hosts, ['127.0.0.1']);
    expect(t.advertiser.adverts.single.name, 'Test phone');
    expect(host.state.stopsAt, isNotNull);

    await host.stop();
    expect(host.state.sharing, isFalse);
    expect(host.state.qr, isNull);
    expect(t.services.discovery.isAdvertising, isFalse);
  });

  test('renaming and hiding while sharing update the advert', () async {
    await host.start();
    await t.services.settings.setDeviceName('Renamed');
    await Future<void>.delayed(Duration.zero);
    expect(t.advertiser.adverts.last.name, 'Renamed');
    expect(QrPayload.tryParse(host.state.qr!)!.name, 'Renamed');
    expect(host.server.deviceName, 'Renamed');

    await t.services.settings.setVisible(false);
    await Future<void>.delayed(Duration.zero);
    expect(t.services.discovery.isAdvertising, isFalse);
    expect(host.state.sharing, isTrue, reason: 'QR / address still work');
  });

  test('hidden device does not advertise at all', () async {
    await t.services.settings.setVisible(false);
    await host.start();
    expect(t.advertiser.adverts, isEmpty);
    expect(host.state.qr, isNotNull);
  });

  test('auto-stop off: no stop time', () async {
    await t.services.settings.setAutoStop(AutoStop.never);
    await host.start();
    expect(host.state.stopsAt, isNull);
  });

  test('no files: a readable message', () async {
    host.removeFile(host.registry.files.single.id);
    await host.start();
    expect(host.state.sharing, isFalse);
    expect(host.state.message?.code, AppException.noFilesToShare);
  });
}
