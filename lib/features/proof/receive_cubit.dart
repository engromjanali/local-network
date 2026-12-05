import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/app_services.dart';
import '../../core/errors/app_exception.dart';
import '../../protocol/constants.dart';
import '../../protocol/dto/device_info.dart';
import '../../protocol/dto/file_entry.dart';
import '../../protocol/dto/session_dto.dart';
import '../connection/peer_client.dart';
import '../transfer/downloader.dart';

enum DownloadStatus { idle, running, done, failed }

class FileDownloadState {
  const FileDownloadState({
    this.status = DownloadStatus.idle,
    this.progress,
    this.file,
    this.verified = false,
    this.error,
  });

  final DownloadStatus status;
  final DownloadProgress? progress;
  final File? file;
  final bool verified;
  final String? error;
}

class ReceiveState {
  const ReceiveState({
    this.connecting = false,
    this.peer,
    this.needsPin = false,
    this.files = const [],
    this.downloads = const {},
    this.error,
  });

  final bool connecting;
  final DeviceInfo? peer;

  /// Connected to [peer] but its PIN is still needed.
  final bool needsPin;
  final List<FileEntry> files;
  final Map<String, FileDownloadState> downloads;
  final String? error;
}

/// Receive side of the Phase 1 test screen: manual IP connect + download.
class ReceiveCubit extends Cubit<ReceiveState> {
  ReceiveCubit(this.services) : super(const ReceiveState());

  final AppServices services;
  PeerClient? _client;
  final _cancelled = <String>{};

  late final _downloader = Downloader(
    downloadsDir: services.downloadsDir,
    partialsDir: services.partialsDir,
  );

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
      emit(ReceiveState(peer: peer, needsPin: true));
    } on AppException catch (e) {
      emit(ReceiveState(error: e.message));
    }
  }

  /// Unlocks the share with the PIN shown on the sender.
  Future<void> submitPin(String pin) async {
    final client = _client;
    final peer = state.peer;
    if (client == null || peer == null) return;
    final clean = pin.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(clean)) {
      emit(
        ReceiveState(
          peer: peer,
          needsPin: true,
          error: 'The PIN has 6 digits.',
        ),
      );
      return;
    }
    emit(ReceiveState(peer: peer, needsPin: true, connecting: true));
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
      emit(ReceiveState(peer: peer, files: files));
    } on AppException catch (e) {
      emit(ReceiveState(peer: peer, needsPin: true, error: e.message));
    }
  }

  Future<void> refresh() async {
    final client = _client;
    final peer = state.peer;
    if (client == null || peer == null) return;
    try {
      final files = await client.listFiles();
      emit(ReceiveState(peer: peer, files: files, downloads: state.downloads));
    } on AppException catch (e) {
      emit(
        ReceiveState(
          peer: peer,
          files: state.files,
          downloads: state.downloads,
          error: e.message,
        ),
      );
    }
  }

  Future<void> download(FileEntry entry) async {
    final client = _client;
    if (client == null) return;
    _cancelled.remove(entry.id);
    _update(entry.id, const FileDownloadState(status: DownloadStatus.running));
    try {
      final result = await _downloader.download(
        client,
        entry,
        onProgress: (p) => _update(
          entry.id,
          FileDownloadState(status: DownloadStatus.running, progress: p),
        ),
        isCancelled: () => _cancelled.contains(entry.id),
      );
      _update(
        entry.id,
        FileDownloadState(
          status: DownloadStatus.done,
          file: result.file,
          verified: result.verified,
        ),
      );
    } on AppException catch (e) {
      _update(
        entry.id,
        FileDownloadState(status: DownloadStatus.failed, error: e.message),
      );
    }
  }

  void cancel(String fileId) => _cancelled.add(fileId);

  Future<void> disconnect() async {
    final client = _client;
    _client = null;
    emit(const ReceiveState());
    await client?.closeSession();
    client?.close();
  }

  void _update(String id, FileDownloadState download) {
    if (isClosed) return;
    emit(
      ReceiveState(
        peer: state.peer,
        files: state.files,
        downloads: {...state.downloads, id: download},
        error: state.error,
      ),
    );
  }

  @override
  Future<void> close() {
    _client?.close();
    return super.close();
  }
}
