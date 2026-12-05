import 'dart:async';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/app_services.dart';
import '../../core/errors/app_exception.dart';
import '../../protocol/constants.dart';
import '../../protocol/dto/device_info.dart';
import '../../protocol/dto/file_entry.dart';
import '../../protocol/dto/session_dto.dart';
import 'peer_client.dart';
import '../discovery/discovered_peer.dart';
import '../discovery/qr_payload.dart';
import '../discovery/reachability.dart';
import '../transfer/transfer.dart';

class ReceiveState {
  const ReceiveState({
    this.connecting = false,
    this.peer,
    this.peerRef,
    this.needsPin = false,
    this.files = const [],
    this.transfers = const {},
    this.error,
    this.lockedUntil,
  });

  final bool connecting;
  final DeviceInfo? peer;
  final PeerRef? peerRef;

  /// Connected to [peer] but its PIN is still needed.
  final bool needsPin;
  final List<FileEntry> files;

  /// Latest transfer per file ID of this peer.
  final Map<String, Transfer> transfers;
  final AppException? error;

  /// Too many wrong PINs: no new try before this time.
  final DateTime? lockedUntil;

  /// PIN accepted: the file list is available.
  bool get connected => peer != null && !needsPin;

  ReceiveState copyWith({
    bool? connecting,
    bool? needsPin,
    List<FileEntry>? files,
    Map<String, Transfer>? transfers,
    AppException? Function()? error,
    DateTime? Function()? lockedUntil,
  }) => ReceiveState(
    connecting: connecting ?? this.connecting,
    peer: peer,
    peerRef: peerRef,
    needsPin: needsPin ?? this.needsPin,
    files: files ?? this.files,
    transfers: transfers ?? this.transfers,
    error: error != null ? error() : this.error,
    lockedUntil: lockedUntil != null ? lockedUntil() : this.lockedUntil,
  );
}

/// Receive side of the test screen: connect (nearby, QR or manual IP),
/// unlock with PIN or QR token, file list.
/// Downloads go through the shared TransferManager.
class ReceiveCubit extends Cubit<ReceiveState> {
  ReceiveCubit(this.services) : super(const ReceiveState()) {
    _transferSub = services.transfers.changes.listen((_) => _syncTransfers());
    _problemSub = services.transfers.sessionProblems.listen((problem) {
      if (problem.peerId != state.peer?.deviceId || isClosed) return;
      final backToPin = PeerClient.sessionErrors.contains(problem.error.code);
      emit(
        state.copyWith(
          needsPin: backToPin,
          files: backToPin ? const [] : null,
          error: () => problem.error,
        ),
      );
    });
  }

  final AppServices services;
  PeerClient? _client;
  late final StreamSubscription<void> _transferSub;
  late final StreamSubscription<void> _problemSub;

  /// Parses `192.168.1.10` or `192.168.1.10:47213`.
  static (String, int)? parseAddress(String input) {
    final text = input.trim();
    final match = RegExp(r'^([0-9.]+)(?::(\d{1,5}))?$').firstMatch(text);
    if (match == null || InternetAddress.tryParse(match.group(1)!) == null) {
      return null;
    }
    final port = int.tryParse(match.group(2) ?? '') ?? Protocol.preferredPort;
    if (port < 1 || port > 65535) return null;
    return (match.group(1)!, port);
  }

  /// Connects to an address typed by hand. The first certificate seen is
  /// pinned; the user compares its short code with the sender's screen.
  Future<void> connect(String input) async {
    final address = parseAddress(input);
    if (address == null) {
      emit(
        const ReceiveState(
          error: AppException(
            AppException.invalidAddress,
            'Enter an address like 192.168.1.10:47213.',
          ),
        ),
      );
      return;
    }
    await _open(hosts: [address.$1], port: address.$2);
  }

  /// Connects to a device from the Nearby list, pinned to its advertised
  /// fingerprint prefix and device ID.
  Future<void> connectPeer(DiscoveredPeer peer) => _open(
    hosts: peer.addresses,
    port: peer.port,
    fingerprint: peer.fingerprint,
    fingerprintPrefix: peer.fingerprintPrefix,
    expectedDeviceId: peer.deviceId,
    wasDiscovered: true,
  );

  /// Connects from a scanned QR code: full fingerprint, and the QR token
  /// replaces the PIN.
  Future<void> connectQr(String raw) async {
    final qr = QrPayload.tryParse(raw);
    if (qr == null) {
      emit(
        const ReceiveState(
          error: AppException(
            AppException.notQrCode,
            "That isn't a LanShare QR code.",
          ),
        ),
      );
      return;
    }
    final ok = await _open(
      hosts: qr.hosts,
      port: qr.port,
      fingerprint: qr.fingerprint,
      wasDiscovered: true,
    );
    if (ok) await _unlock(SessionRequest.qr(qr.token, client: _clientInfo));
  }

  ClientInfo get _clientInfo => ClientInfo(
    deviceId: services.identity.deviceId,
    name: services.deviceName,
    os: services.os,
  );

  /// Returns true when connected and waiting for the PIN or QR token.
  Future<bool> _open({
    required List<String> hosts,
    required int port,
    String? fingerprint,
    String? fingerprintPrefix,
    String? expectedDeviceId,
    bool wasDiscovered = false,
  }) async {
    await disconnect();
    emit(const ReceiveState(connecting: true));
    try {
      final conn = await services.connector.connect(
        hosts: hosts,
        port: port,
        fingerprint: fingerprint,
        fingerprintPrefix: fingerprintPrefix,
        expectedDeviceId: expectedDeviceId,
      );
      final peer = conn.info;
      if (isClosed) {
        conn.client.close();
        return false;
      }
      if (!peer.sharing) {
        conn.client.close();
        emit(
          ReceiveState(
            error: AppException(
              AppException.peerNotSharing,
              "${peer.name} isn't sharing right now.",
              args: {'name': peer.name},
            ),
          ),
        );
        return false;
      }
      _client = conn.client;
      services.discovery.registry.pin(peer.deviceId);
      final ref = PeerRef(
        deviceId: peer.deviceId,
        name: peer.name,
        host: conn.host,
        port: port,
        fingerprint: peer.fingerprint,
      );
      emit(ReceiveState(peer: peer, peerRef: ref, needsPin: true));
      _syncTransfers();
      return true;
    } on AppException catch (e) {
      if (!isClosed) {
        emit(ReceiveState(error: _explain(e, hosts.first, wasDiscovered)));
      }
      return false;
    }
  }

  /// Turns "can't reach" into advice about the network (docs/PLAN.md §9.3).
  AppException _explain(AppException e, String target, bool wasDiscovered) {
    final outcome = e.outcome;
    if (e.code != AppException.peerUnreachable || outcome == null) return e;
    final verdict = Reachability.verdict(
      ownAddresses: [
        for (final a in services.network.current.addresses) a.address,
      ],
      target: target,
      outcome: outcome,
      wasDiscovered: wasDiscovered,
    );
    return Reachability.explain(verdict) ?? e;
  }

  /// Unlocks the share with the PIN shown on the sender, then resumes any
  /// downloads from this sender that were interrupted.
  Future<void> submitPin(String pin) async {
    final clean = pin.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(clean)) {
      emit(
        state.copyWith(
          error: () => const AppException(
            AppException.pinFormat,
            'The PIN has 6 digits.',
          ),
        ),
      );
      return;
    }
    await _unlock(SessionRequest.pin(clean, client: _clientInfo));
  }

  Future<void> _unlock(SessionRequest request) async {
    final client = _client;
    final ref = state.peerRef;
    if (client == null || ref == null) return;
    emit(
      state.copyWith(
        connecting: true,
        error: () => null,
        lockedUntil: () => null,
      ),
    );
    try {
      await client.openSession(request);
      final files = await client.listFiles();
      services.transfers.attachClient(ref, client);
      if (isClosed) return;
      emit(state.copyWith(connecting: false, needsPin: false, files: files));
      await services.transfers.resumePeer(ref.deviceId);
    } on AppException catch (e) {
      if (isClosed) return;
      final wait = e.retryAfter;
      emit(
        state.copyWith(
          connecting: false,
          error: () => e,
          lockedUntil: () =>
              wait == null ? null : DateTime.now().add(Duration(seconds: wait)),
        ),
      );
    }
  }

  void clearError() => emit(state.copyWith(error: () => null));

  Future<void> refresh() async {
    final client = _client;
    if (client == null || state.needsPin || state.peer == null) return;
    try {
      final files = await client.listFiles();
      emit(state.copyWith(files: files, error: () => null));
    } on AppException catch (e) {
      final backToPin = PeerClient.sessionErrors.contains(e.code);
      emit(
        state.copyWith(
          needsPin: backToPin,
          files: backToPin ? const [] : null,
          error: () => e,
        ),
      );
    }
  }

  Future<void> download(List<FileEntry> files) async {
    final client = _client;
    final ref = state.peerRef;
    if (client == null || ref == null || files.isEmpty) return;
    await services.transfers.enqueue(ref, client, files);
  }

  /// Every file not already downloaded or in progress.
  Future<void> downloadAll() => download([
    for (final f in state.files)
      if (state.transfers[f.id] == null ||
          state.transfers[f.id]!.status.isFinal &&
              state.transfers[f.id]!.status != TransferStatus.completed)
        f,
  ]);

  Future<void> disconnect() async {
    final client = _client;
    final ref = state.peerRef;
    _client = null;
    if (ref != null) {
      services.transfers.detachClient(ref.deviceId);
      services.discovery.registry.unpin(ref.deviceId);
    }
    if (!isClosed) emit(const ReceiveState());
    await client?.closeSession();
    client?.close();
  }

  void _syncTransfers() {
    final peerId = state.peer?.deviceId;
    if (peerId == null || isClosed) return;
    final latest = <String, Transfer>{};
    // transfers are newest first: keep the first seen per file.
    for (final t in services.transfers.transfers) {
      if (t.peer.deviceId == peerId) latest.putIfAbsent(t.fileId, () => t);
    }
    emit(state.copyWith(transfers: latest));
  }

  @override
  Future<void> close() async {
    await _transferSub.cancel();
    await _problemSub.cancel();
    _client?.close();
    return super.close();
  }
}
