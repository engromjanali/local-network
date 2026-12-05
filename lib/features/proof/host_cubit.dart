import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;

import '../../app/app_services.dart';
import '../../core/network/interface_selector.dart';
import '../hosting/local_server.dart';
import '../hosting/session/session_manager.dart';
import '../hosting/shared_file_registry.dart';

class HostState {
  const HostState({
    this.files = const [],
    this.addresses = const [],
    this.port,
    this.busy = false,
    this.message,
    this.pin,
    this.pinLocked = false,
    this.receivers = const [],
  });

  final List<SharedFile> files;
  final List<LanAddress> addresses;
  final int? port;
  final bool busy;
  final String? message;

  /// PIN receivers enter; null while not sharing.
  final String? pin;

  /// Too many wrong PINs: the host must make a new one.
  final bool pinLocked;
  final List<ClientSession> receivers;

  bool get sharing => port != null;

  HostState copyWith({
    List<SharedFile>? files,
    List<LanAddress>? addresses,
    int? Function()? port,
    bool? busy,
    String? Function()? message,
    String? Function()? pin,
    bool? pinLocked,
    List<ClientSession>? receivers,
  }) => HostState(
    files: files ?? this.files,
    addresses: addresses ?? this.addresses,
    port: port != null ? port() : this.port,
    busy: busy ?? this.busy,
    message: message != null ? message() : this.message,
    pin: pin != null ? pin() : this.pin,
    pinLocked: pinLocked ?? this.pinLocked,
    receivers: receivers ?? this.receivers,
  );
}

/// Share side of the Phase 1 test screen.
class HostCubit extends Cubit<HostState> {
  HostCubit(this.services)
    : registry = SharedFileRegistry(),
      super(const HostState()) {
    server = LocalServer(
      identity: services.identity,
      registry: registry,
      deviceName: services.deviceName,
      os: services.os,
    );
    _sessionChanges = server.sessions.changes.listen((_) => _syncSessions());
    refreshAddresses();
  }

  final AppServices services;
  final SharedFileRegistry registry;
  late final LocalServer server;
  late final StreamSubscription<void> _sessionChanges;

  void _syncSessions() {
    if (isClosed) return;
    final sessions = server.sessions;
    emit(
      state.copyWith(
        pin: () => sessions.pin,
        pinLocked: sessions.pinLocked,
        receivers: sessions.sessions,
      ),
    );
  }

  /// New PIN, e.g. after too many wrong tries. Connected receivers stay.
  void newPin() => server.sessions.newPin();

  /// Disconnects a receiver and stops their downloads.
  void kick(String sessionId) => server.sessions.revoke(sessionId);

  Future<void> refreshAddresses() async {
    final addresses = await InterfaceSelector.current();
    if (!isClosed) emit(state.copyWith(addresses: addresses));
  }

  Future<void> pickFiles() async {
    emit(state.copyWith(busy: true, message: () => null));
    try {
      final picked = await FilePicker.pickFiles();
      for (final f in picked) {
        final path = f.path;
        if (path != null) {
          await registry.add(File(path), displayName: f.name);
        } else {
          // Content URI (Android): copy into our cache for now. Streaming it
          // directly is the Phase 2 spike (docs/PLAN.md §14.1).
          await services.pickedFilesDir.create(recursive: true);
          final copy = File(
            p.join(
              services.pickedFilesDir.path,
              '${DateTime.now().microsecondsSinceEpoch}_${p.basename(f.name)}',
            ),
          );
          await f.readAsByteStream().cast<List<int>>().pipe(copy.openWrite());
          await registry.add(copy, displayName: f.name);
        }
      }
      emit(state.copyWith(files: registry.files, busy: false));
    } on Object {
      emit(
        state.copyWith(
          busy: false,
          message: () => "Couldn't add those files. Try again.",
        ),
      );
    }
  }

  void removeFile(String id) {
    registry.remove(id);
    emit(state.copyWith(files: registry.files));
  }

  Future<void> start() async {
    if (registry.isEmpty) {
      emit(state.copyWith(message: () => 'Add at least one file first.'));
      return;
    }
    emit(state.copyWith(busy: true, message: () => null));
    await refreshAddresses();
    if (state.addresses.isEmpty) {
      emit(
        state.copyWith(
          busy: false,
          message: () => 'Connect to Wi-Fi or turn on hotspot to share.',
        ),
      );
      return;
    }
    try {
      final port = await server.start();
      emit(state.copyWith(port: () => port, busy: false));
      _syncSessions();
    } on Object {
      emit(
        state.copyWith(
          busy: false,
          message: () => "Couldn't start sharing. Try again.",
        ),
      );
    }
  }

  Future<void> stop() async {
    await server.stop();
    emit(
      state.copyWith(
        port: () => null,
        pin: () => null,
        receivers: const [],
        pinLocked: false,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _sessionChanges.cancel();
    await server.stop();
    await server.sessions.dispose();
    if (await services.pickedFilesDir.exists()) {
      await services.pickedFilesDir.delete(recursive: true);
    }
    return super.close();
  }
}
