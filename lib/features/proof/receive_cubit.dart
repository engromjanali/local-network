import 'dart:async';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/app_services.dart';
import '../../core/errors/app_exception.dart';
import '../../protocol/constants.dart';
import '../../protocol/dto/device_info.dart';
import '../../protocol/dto/file_entry.dart';
import '../../protocol/dto/session_dto.dart';
import '../connection/peer_client.dart';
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
  });

  final bool connecting;
  final DeviceInfo? peer;
  final PeerRef? peerRef;

  /// Connected to [peer] but its PIN is still needed.
  final bool needsPin;
  final List<FileEntry> files;

  /// Latest transfer per file ID of this peer.
  final Map<String, Transfer> transfers;
  final String? error;

  ReceiveState copyWith({
    bool? connecting,
    bool? needsPin,
    List<FileEntry>? files,
    Map<String, Transfer>? transfers,
    String? Function()? error,
  }) => ReceiveState(
    connecting: connecting ?? this.connecting,
    peer: peer,
    peerRef: peerRef,
    needsPin: needsPin ?? this.needsPin,
    files: files ?? this.files,
    transfers: transfers ?? this.transfers,
    error: error != null ? error() : this.error,
  );
}

/// Receive side of the test screen: manual IP connect, PIN, file list.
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
          error: () => problem.error.message,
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

  Future<void> connect(String input) async {
    final address = parseAddress(input);
    if (address == null) {
      emit(
        const ReceiveState(error: 'Enter an address like 192.168.1.10:47213.'),
      );
      return;
    }
    _client?.close();
    final client = _client = PeerClient(
      host: address.$1,
      port: address.$2,
      localDeviceId: services.identity.deviceId,
    );
    emit(const ReceiveState(connecting: true));
    try {
      final peer = await client.info();
      if (!peer.sharing) {
        emit(ReceiveState(error: "${peer.name} isn't sharing right now."));
        return;
      }
      final ref = PeerRef(
        deviceId: peer.deviceId,
        name: peer.name,
        host: address.$1,
        port: address.$2,
        fingerprint: peer.fingerprint,
      );
      emit(ReceiveState(peer: peer, peerRef: ref, needsPin: true));
      _syncTransfers();
    } on AppException catch (e) {
      emit(ReceiveState(error: e.message));
    }
  }

  /// Unlocks the share with the PIN shown on the sender, then resumes any
  /// downloads from this sender that were interrupted.
  Future<void> submitPin(String pin) async {
    final client = _client;
    final ref = state.peerRef;
    if (client == null || ref == null) return;
    final clean = pin.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(clean)) {
      emit(state.copyWith(error: () => 'The PIN has 6 digits.'));
      return;
    }
    emit(state.copyWith(connecting: true, error: () => null));
    try {
      await client.openSession(
        SessionRequest.pin(
          clean,
          client: ClientInfo(
            deviceId: services.identity.deviceId,
            name: services.deviceName,
            os: services.os,
          ),
        ),
      );
      final files = await client.listFiles();
      services.transfers.attachClient(ref, client);
      emit(state.copyWith(connecting: false, needsPin: false, files: files));
      await services.transfers.resumePeer(ref.deviceId);
    } on AppException catch (e) {
      emit(state.copyWith(connecting: false, error: () => e.message));
    }
  }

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
          error: () => e.message,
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
    if (ref != null) services.transfers.detachClient(ref.deviceId);
    emit(const ReceiveState());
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
