import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;

import '../../app/app_services.dart';
import '../../core/errors/app_exception.dart';
import '../../core/network/interface_selector.dart';
import '../discovery/advert.dart';
import '../discovery/qr_payload.dart';
import '../settings/settings_cubit.dart';
import 'local_server.dart';
import 'session/session_manager.dart';
import 'shared_file_registry.dart';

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
    this.qr,
    this.stopsAt,
  });

  final List<SharedFile> files;
  final List<LanAddress> addresses;
  final int? port;
  final bool busy;

  /// A notice or error for the user (translated in the UI).
  final AppException? message;

  /// PIN receivers enter; null while not sharing.
  final String? pin;

  /// Too many wrong PINs: the host must make a new one.
  final bool pinLocked;
  final List<ClientSession> receivers;

  /// `lanshare://` link shown as a QR code while sharing.
  final String? qr;

  /// When sharing stops by itself (Settings › Auto-stop); null: never.
  final DateTime? stopsAt;

  bool get sharing => port != null;

  /// Sharing, but this device has no local network right now.
  bool get networkLost => sharing && addresses.isEmpty;

  int get totalBytes => files.fold(0, (sum, f) => sum + f.size);

  HostState copyWith({
    List<SharedFile>? files,
    List<LanAddress>? addresses,
    int? Function()? port,
    bool? busy,
    AppException? Function()? message,
    String? Function()? pin,
    bool? pinLocked,
    List<ClientSession>? receivers,
    String? Function()? qr,
    DateTime? Function()? stopsAt,
  }) => HostState(
    files: files ?? this.files,
    addresses: addresses ?? this.addresses,
    port: port != null ? port() : this.port,
    busy: busy ?? this.busy,
    message: message != null ? message() : this.message,
    pin: pin != null ? pin() : this.pin,
    pinLocked: pinLocked ?? this.pinLocked,
    receivers: receivers ?? this.receivers,
    qr: qr != null ? qr() : this.qr,
    stopsAt: stopsAt != null ? stopsAt() : this.stopsAt,
  );
}

/// Host side: picked files, the server, PIN/QR, receivers, advertising.
class HostCubit extends Cubit<HostState> {
  HostCubit(this.services, {SharedFileRegistry? registry})
    : registry = registry ?? SharedFileRegistry(),
      super(const HostState()) {
    server = LocalServer(
      identity: services.identity,
      registry: this.registry,
      deviceName: services.deviceName,
      os: services.os,
    );
    _subs
      ..add(server.sessions.changes.listen((_) => _syncSessions()))
      ..add(services.network.changes.listen((_) => _setAddresses()))
      ..add(services.settings.stream.listen(_onSettings));
    _settings = services.settings.state;
    _setAddresses();
  }

  final AppServices services;
  final SharedFileRegistry registry;
  late final LocalServer server;
  final _subs = <StreamSubscription<Object?>>[];
  late Settings _settings;
  Timer? _autoStop;

  void _syncSessions() {
    if (isClosed) return;
    final sessions = server.sessions;
    emit(
      state.copyWith(
        pin: () => sessions.pin,
        pinLocked: sessions.pinLocked,
        receivers: sessions.sessions,
        qr: _qr,
      ),
    );
  }

  String? _qr() {
    final port = state.port;
    final token = server.sessions.qrToken;
    if (port == null || token == null || state.addresses.isEmpty) return null;
    return QrPayload(
      hosts: [for (final a in state.addresses) a.address],
      port: port,
      fingerprint: services.identity.fingerprint,
      token: token,
      name: services.deviceName,
    ).encode();
  }

  AdvertInfo _advert(int port) => AdvertInfo(
    deviceId: services.identity.deviceId,
    name: services.deviceName,
    os: services.os,
    port: port,
    fingerprintPrefix: AdvertInfo.prefixOf(services.identity.fingerprint),
  );

  /// New addresses: update the QR code. The server listens on all
  /// interfaces, so it keeps working; discovery re-advertises by itself.
  void _setAddresses() {
    if (isClosed) return;
    emit(state.copyWith(addresses: services.network.current.addresses));
    emit(state.copyWith(qr: _qr));
  }

  Future<void> _onSettings(Settings s) async {
    final old = _settings;
    _settings = s;
    server.deviceName = s.deviceName;
    final port = state.port;
    if (port == null) return;
    if (old.deviceName != s.deviceName || old.visible != s.visible) {
      emit(state.copyWith(qr: _qr));
      await _advertise(port);
    }
  }

  Future<void> _advertise(int port) => _settings.visible
      ? services.discovery.advertise(_advert(port))
      : services.discovery.withdraw();

  /// New PIN, e.g. after too many wrong tries. Connected receivers stay.
  void newPin() => server.sessions.newPin();

  /// Disconnects a receiver and stops their downloads.
  void kick(String sessionId) => server.sessions.revoke(sessionId);

  Future<void> refreshAddresses() async {
    await services.network.check();
    _setAddresses();
  }

  void clearMessage() => emit(state.copyWith(message: () => null));

  /// Files handed over by another app ("Share → LanShare"). Paths are
  /// copies the system made for us.
  Future<void> addPaths(List<String> paths) async {
    if (paths.isEmpty) return;
    emit(state.copyWith(busy: true, message: () => null));
    try {
      for (final path in paths) {
        await registry.add(File(path));
      }
      if (isClosed) return;
      emit(state.copyWith(files: registry.files, busy: false));
    } on Object {
      if (isClosed) return;
      emit(
        state.copyWith(
          busy: false,
          files: registry.files,
          message: () => const AppException(
            AppException.addFilesFailed,
            "Couldn't add those files. Try again.",
          ),
        ),
      );
    }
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
          // directly is the Phase 6 work (docs/PLAN.md §14.1).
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
      if (isClosed) return;
      emit(state.copyWith(files: registry.files, busy: false));
    } on Object {
      if (isClosed) return;
      emit(
        state.copyWith(
          busy: false,
          message: () => const AppException(
            AppException.addFilesFailed,
            "Couldn't add those files. Try again.",
          ),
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
      emit(
        state.copyWith(
          message: () => const AppException(
            AppException.noFilesToShare,
            'Add at least one file first.',
          ),
        ),
      );
      return;
    }
    emit(state.copyWith(busy: true, message: () => null));
    await refreshAddresses();
    if (state.addresses.isEmpty) {
      emit(
        state.copyWith(
          busy: false,
          message: () => const AppException(
            AppException.noLocalNetwork,
            'Connect to Wi-Fi or turn on hotspot to share.',
          ),
        ),
      );
      return;
    }
    try {
      final port = await server.start();
      final limit = _settings.autoStop.duration;
      emit(
        state.copyWith(
          port: () => port,
          busy: false,
          stopsAt: () => limit == null ? null : DateTime.now().add(limit),
        ),
      );
      if (limit != null) {
        _autoStop = Timer(
          limit,
          () => stop(
            message: AppException(
              AppException.sharingAutoStopped,
              'Sharing stopped after ${limit.inMinutes} minutes.',
              args: {'minutes': limit.inMinutes},
            ),
          ),
        );
      }
      _syncSessions();
      await _advertise(port);
    } on Object {
      emit(
        state.copyWith(
          busy: false,
          message: () => const AppException(
            AppException.startSharingFailed,
            "Couldn't start sharing. Try again.",
          ),
        ),
      );
    }
  }

  Future<void> stop({AppException? message}) async {
    _autoStop?.cancel();
    _autoStop = null;
    await services.discovery.withdraw();
    await server.stop();
    if (isClosed) return;
    emit(
      state.copyWith(
        port: () => null,
        pin: () => null,
        receivers: const [],
        pinLocked: false,
        qr: () => null,
        stopsAt: () => null,
        message: () => message,
      ),
    );
  }

  @override
  Future<void> close() async {
    _autoStop?.cancel();
    for (final s in _subs) {
      await s.cancel();
    }
    if (state.sharing) await services.discovery.withdraw();
    await server.stop();
    await server.sessions.dispose();
    if (await services.pickedFilesDir.exists()) {
      await services.pickedFilesDir.delete(recursive: true);
    }
    return super.close();
  }
}
