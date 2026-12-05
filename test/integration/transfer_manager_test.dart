import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/core/security/device_identity.dart';
import 'package:lan_share/core/storage/app_database.dart';
import 'package:lan_share/features/connection/peer_client.dart';
import 'package:lan_share/features/hosting/local_server.dart';
import 'package:lan_share/features/hosting/shared_file_registry.dart';
import 'package:lan_share/features/transfer/downloader.dart';
import 'package:lan_share/features/transfer/transfer.dart';
import 'package:lan_share/features/transfer/transfer_manager.dart';
import 'package:lan_share/protocol/dto/file_entry.dart';
import 'package:lan_share/protocol/dto/session_dto.dart';
import 'package:path/path.dart' as p;

import '../support/fault_proxy.dart';

/// Queue, retry, resume, cancel, verification and restart recovery over real
/// TLS, with a proxy that breaks connections.
void main() {
  late Directory tmp;
  late DeviceIdentity identity;
  late SharedFileRegistry registry;
  late LocalServer server;
  late FaultProxy proxy;
  late AppDatabase db;
  late Downloader downloader;
  late List<File> sources;
  const size = 3 * 1024 * 1024 + 123;

  setUpAll(() => identity = DeviceIdentity.generate());

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('lanshare_tm');
    registry = SharedFileRegistry();
    final rnd = Random(7);
    sources = [];
    for (var i = 0; i < 5; i++) {
      final f = File(p.join(tmp.path, 'src', 'file$i.bin'));
      await f.create(recursive: true);
      await f.writeAsBytes(List<int>.generate(size, (_) => rnd.nextInt(256)));
      sources.add(f);
      await registry.add(f);
    }
    server = LocalServer(
      identity: identity,
      registry: registry,
      deviceName: 'Host',
      os: 'test',
    );
    final port = await server.start(
      port: 0,
      address: InternetAddress.loopbackIPv4,
    );
    proxy = await FaultProxy.start(port);
    db = AppDatabase(NativeDatabase.memory());
    downloader = Downloader(
      downloadsDir: Directory(p.join(tmp.path, 'downloads')),
      partialsDir: Directory(p.join(tmp.path, 'partials')),
    );
  });

  tearDown(() async {
    await proxy.close();
    await server.stop();
    await db.close();
    await tmp.delete(recursive: true);
  });

  TransferManager manager({
    int maxConcurrent = 3,
    int retries = 3,
    DateTime Function()? clock,
  }) => TransferManager(
    db: db,
    downloader: downloader,
    maxConcurrent: maxConcurrent,
    retryDelays: List.filled(retries, const Duration(milliseconds: 20)),
    clock: clock,
  );

  Future<(PeerRef, PeerClient, List<FileEntry>)> connect() async {
    final c = PeerClient(
      host: '127.0.0.1',
      port: proxy.port,
      localDeviceId: 'client-1',
      expectedFingerprint: identity.fingerprint,
    );
    final info = await c.info();
    await c.openSession(
      SessionRequest.pin(
        server.sessions.pin!,
        client: const ClientInfo(
          deviceId: 'client-1',
          name: 'Client',
          os: 'test',
        ),
      ),
    );
    final files = await c.listFiles();
    files.sort((a, b) => a.name.compareTo(b.name));
    final peer = PeerRef(
      deviceId: info.deviceId,
      name: info.name,
      host: '127.0.0.1',
      port: proxy.port,
      fingerprint: info.fingerprint,
    );
    return (peer, c, files);
  }

  Future<void> waitUntil(
    TransferManager m,
    bool Function(List<Transfer>) done, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    if (done(m.transfers)) return;
    await m.changes.firstWhere(done).timeout(timeout);
  }

  String sha(File f) => sha256.convert(f.readAsBytesSync()).toString();

  test('runs at most maxConcurrent at once and saves every transfer', () async {
    final m = manager(maxConcurrent: 2);
    await m.init();
    var maxSeen = 0;
    final sub = m.changes.listen((all) {
      maxSeen = max(maxSeen, all.where((t) => t.status.isRunning).length);
    });
    final (peer, c, files) = await connect();
    await m.enqueue(peer, c, files);
    await waitUntil(
      m,
      (all) =>
          all.length == 5 &&
          all.every((t) => t.status == TransferStatus.completed),
    );
    await sub.cancel();
    expect(maxSeen, lessThanOrEqualTo(2));
    expect(maxSeen, greaterThan(0));
    for (final t in m.transfers) {
      expect(t.verified, isTrue);
      final src = sources.firstWhere((s) => p.basename(s.path) == t.fileName);
      expect(sha(File(t.finalPath!)), sha(src));
    }
    final rows = await db.select(db.transfers).get();
    expect(rows.map((r) => r.status).toSet(), {'completed'});
    await m.dispose();
  });

  test(
    'a dropped connection is retried and resumes instead of restarting',
    () async {
      proxy
        ..cutAfterBytes = 1024 * 1024
        ..cutCount = 1;
      final m = manager();
      await m.init();
      final (peer, c, files) = await connect();
      final before = proxy.bytesToClient;
      await m.enqueue(peer, c, [files.first]);
      await waitUntil(
        m,
        (all) => all.single.status == TransferStatus.completed,
      );
      expect(proxy.cuts, 1);
      // Resumed: far less than two full copies went over the wire.
      expect(proxy.bytesToClient - before, lessThan(size * 1.5));
      expect(sha(File(m.transfers.single.finalPath!)), sha(sources.first));
      await m.dispose();
    },
  );

  test(
    'after the retries run out it stays interrupted, then resumes on demand',
    () async {
      final m = manager(retries: 2);
      await m.init();
      final (peer, c, files) = await connect();
      proxy.cutAfterBytes = 1024 * 1024; // cut every connection
      await m.enqueue(peer, c, [files.first]);
      await waitUntil(
        m,
        // Final state: retries used up, so the message no longer says
        // "Retrying…" (with attempts == 2 a last retry is still pending).
        (all) =>
            all.single.status == TransferStatus.interrupted &&
            all.single.attempts == 2 &&
            all.single.errorMessage != TransferManager.retryingMessage,
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final stuck = m.transfers.single;
      expect(stuck.status, TransferStatus.interrupted);
      expect(stuck.transferredBytes, greaterThan(0));

      proxy.cutAfterBytes = null;
      await m.resume(stuck.id);
      await waitUntil(
        m,
        (all) => all.single.status == TransferStatus.completed,
      );
      expect(sha(File(m.transfers.single.finalPath!)), sha(sources.first));
      await m.dispose();
    },
  );

  test(
    'cancel stops a running download and deletes its partial data',
    () async {
      final m = manager();
      await m.init();
      final (peer, c, files) = await connect();
      await m.enqueue(peer, c, [files.first]);
      await waitUntil(m, (all) => all.single.transferredBytes > 0);
      await m.cancel(m.transfers.single.id);
      await waitUntil(
        m,
        (all) => all.single.status == TransferStatus.cancelled,
      );
      expect(await downloader.partialFileIds(), isEmpty);
      expect(
        Directory(p.join(tmp.path, 'downloads')).existsSync() &&
            Directory(p.join(tmp.path, 'downloads')).listSync().isNotEmpty,
        isFalse,
      );
      final row = await (db.select(db.transfers)).getSingle();
      expect(row.status, 'cancelled');
      await m.dispose();
    },
  );

  test(
    'a corrupted file is retried once from zero, then marked verify-failed',
    () async {
      final m = manager();
      await m.init();
      final (peer, c, files) = await connect();
      final entry = files.first;
      // Host hashes the original, then the bytes change but size and time stay.
      await c.fileHash(entry.id);
      final src = sources.first;
      final modified = src.lastModifiedSync();
      final bytes = src.readAsBytesSync()..[100] ^= 0xFF;
      src.writeAsBytesSync(bytes);
      src.setLastModifiedSync(modified);

      final attempts = <TransferStatus>[];
      final sub = m.changes.listen((all) => attempts.add(all.single.status));
      await m.enqueue(peer, c, [entry]);
      await waitUntil(
        m,
        (all) => all.single.status == TransferStatus.verifyFailed,
      );
      await sub.cancel();
      expect(
        attempts.where((s) => s == TransferStatus.verifying).length,
        greaterThanOrEqualTo(2),
      );
      expect(m.transfers.single.errorMessage, contains('damaged'));
      final downloads = Directory(p.join(tmp.path, 'downloads'));
      expect(downloads.existsSync() ? downloads.listSync() : [], isEmpty);
      await m.dispose();
    },
  );

  test(
    'being kicked keeps the data; after a new PIN the transfer resumes',
    () async {
      final m = manager();
      await m.init();
      final problems = <SessionProblem>[];
      final sub = m.sessionProblems.listen(problems.add);
      final (peer, c, files) = await connect();
      await m.enqueue(peer, c, [files.first]);
      await waitUntil(m, (all) => all.single.transferredBytes > 0);
      server.sessions.revoke(server.sessions.sessions.single.id);
      await waitUntil(
        m,
        (all) =>
            all.single.status == TransferStatus.interrupted &&
                all.single.attempts == 0 ||
            all.single.errorCode == 'KICKED',
      );
      // Retries for the cut stream may run first; eventually the session error lands.
      await waitUntil(m, (all) => all.single.errorCode == 'KICKED');
      expect(problems.single.error.code, 'KICKED');

      await c.openSession(
        SessionRequest.pin(
          server.sessions.pin!,
          client: const ClientInfo(
            deviceId: 'client-1',
            name: 'Client',
            os: 'test',
          ),
        ),
      );
      m.attachClient(peer, c);
      await m.resumePeer(peer.deviceId);
      await waitUntil(
        m,
        (all) => all.single.status == TransferStatus.completed,
      );
      expect(sha(File(m.transfers.single.finalPath!)), sha(sources.first));
      await sub.cancel();
      await m.dispose();
    },
  );

  test('a file removed by the sender fails with its message', () async {
    final m = manager();
    await m.init();
    final (peer, c, files) = await connect();
    await sources.first.delete();
    await m.enqueue(peer, c, [files.first]);
    await waitUntil(m, (all) => all.single.status == TransferStatus.failed);
    expect(m.transfers.single.errorCode, 'FILE_GONE');
    expect(m.transfers.single.errorMessage, 'The sender removed this file.');
    await m.dispose();
  });

  test('after a restart: unfinished become interrupted, old ones expire, orphans go', () async {
    var now = DateTime(2026, 12, 5, 12);
    final m1 = manager(retries: 0, clock: () => now);
    await m1.init();
    final (peer, c, files) = await connect();
    proxy.cutAfterBytes = 1024 * 1024;
    await m1.enqueue(peer, c, [files.first]);
    await waitUntil(
      m1,
      (all) => all.single.status == TransferStatus.interrupted,
    );
    final id = m1.transfers.single.id;
    await m1.dispose();

    // A partial no transfer refers to.
    File(p.join(tmp.path, 'partials', 'f_orphan.partial'))
        .writeAsBytesSync([1, 2, 3]);

    final m2 = manager(clock: () => now);
    await m2.init();
    expect(m2[id]!.status, TransferStatus.interrupted);
    expect(m2[id]!.transferredBytes, greaterThan(0));
    expect(await downloader.partialFileIds(), [files.first.id]);
    await m2.dispose();

    now = now.add(const Duration(hours: 25));
    final m3 = manager(clock: () => now);
    await m3.init();
    expect(m3[id]!.status, TransferStatus.expired);
    expect(await downloader.partialFileIds(), isEmpty);
    await m3.dispose();
  });

  test('resume needs a live connection to the peer', () async {
    final m = manager(retries: 0);
    await m.init();
    final (peer, c, files) = await connect();
    proxy.cutAfterBytes = 1024 * 1024;
    await m.enqueue(peer, c, [files.first]);
    await waitUntil(
      m,
      (all) => all.single.status == TransferStatus.interrupted,
    );
    m.detachClient(peer.deviceId);
    await expectLater(
      m.resume(m.transfers.single.id),
      throwsA(isA<Exception>()),
    );
    await m.dispose();
  });

  test(
    'enqueueing the same file again resumes the unfinished transfer',
    () async {
      final m = manager(retries: 0);
      await m.init();
      final (peer, c, files) = await connect();
      proxy.cutAfterBytes = 1024 * 1024;
      await m.enqueue(peer, c, [files.first]);
      await waitUntil(
        m,
        (all) => all.single.status == TransferStatus.interrupted,
      );
      proxy.cutAfterBytes = null;
      await m.enqueue(peer, c, [files.first]);
      await waitUntil(
        m,
        (all) => all.single.status == TransferStatus.completed,
      );
      expect(m.transfers, hasLength(1));
      await m.dispose();
    },
  );

  test('history can be removed and cleared; downloaded files stay', () async {
    final m = manager();
    await m.init();
    final (peer, c, files) = await connect();
    await m.enqueue(peer, c, files.take(2).toList());
    await waitUntil(
      m,
      (all) =>
          all.length == 2 &&
          all.every((t) => t.status == TransferStatus.completed),
    );
    final paths = m.transfers.map((t) => t.finalPath!).toList();
    await m.remove(m.transfers.first.id);
    expect(m.history, hasLength(1));
    await m.clearHistory();
    expect(m.transfers, isEmpty);
    expect(await db.select(db.transfers).get(), isEmpty);
    expect(paths.every((path) => File(path).existsSync()), isTrue);
    await m.dispose();
  });
}
