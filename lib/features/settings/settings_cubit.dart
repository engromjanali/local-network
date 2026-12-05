import 'package:flutter_bloc/flutter_bloc.dart';

import '../transfer/downloader.dart';
import 'settings_store.dart';

/// When sharing stops by itself (docs/PLAN.md §20).
enum AutoStop {
  never(null, 'Never'),
  min15(Duration(minutes: 15), 'After 15 minutes'),
  hour1(Duration(hours: 1), 'After 1 hour');

  const AutoStop(this.duration, this.label);

  final Duration? duration;
  final String label;
}

class Settings {
  const Settings({
    required this.deviceName,
    this.onboarded = false,
    this.visible = true,
    this.conflictPolicy = ConflictPolicy.rename,
    this.autoStop = AutoStop.hour1,
  });

  /// Name other devices see.
  final String deviceName;
  final bool onboarded;

  /// Advertise on the network while sharing (off: QR / address only).
  final bool visible;
  final ConflictPolicy conflictPolicy;
  final AutoStop autoStop;

  Settings copyWith({
    String? deviceName,
    bool? onboarded,
    bool? visible,
    ConflictPolicy? conflictPolicy,
    AutoStop? autoStop,
  }) => Settings(
    deviceName: deviceName ?? this.deviceName,
    onboarded: onboarded ?? this.onboarded,
    visible: visible ?? this.visible,
    conflictPolicy: conflictPolicy ?? this.conflictPolicy,
    autoStop: autoStop ?? this.autoStop,
  );
}

/// User settings, saved on every change.
class SettingsCubit extends Cubit<Settings> {
  SettingsCubit(this._store, {required String defaultName})
    : super(_load(_store, defaultName));

  final SettingsStore _store;

  static const maxNameLength = 40;

  static const _kName = 'device_name';
  static const _kOnboarded = 'onboarded';
  static const _kVisible = 'visible';
  static const _kConflict = 'conflict_policy';
  static const _kAutoStop = 'auto_stop';

  static Settings _load(SettingsStore s, String defaultName) {
    T byName<T extends Enum>(List<T> values, String key, T fallback) =>
        values.asNameMap()[s.getString(key)] ?? fallback;
    final name = s.getString(_kName)?.trim();
    return Settings(
      deviceName: name == null || name.isEmpty ? defaultName : name,
      onboarded: s.getString(_kOnboarded) == '1',
      visible: s.getString(_kVisible) != '0',
      conflictPolicy: byName(
        ConflictPolicy.values,
        _kConflict,
        ConflictPolicy.rename,
      ),
      autoStop: byName(AutoStop.values, _kAutoStop, AutoStop.hour1),
    );
  }

  /// Trims and limits the name; empty names are refused.
  Future<String?> setDeviceName(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return 'Enter a name.';
    if (clean.length > maxNameLength) {
      return 'Use at most $maxNameLength characters.';
    }
    emit(state.copyWith(deviceName: clean));
    await _store.setString(_kName, clean);
    return null;
  }

  Future<void> completeOnboarding() async {
    emit(state.copyWith(onboarded: true));
    await _store.setString(_kOnboarded, '1');
  }

  Future<void> setVisible(bool visible) async {
    emit(state.copyWith(visible: visible));
    await _store.setString(_kVisible, visible ? '1' : '0');
  }

  Future<void> setConflictPolicy(ConflictPolicy policy) async {
    emit(state.copyWith(conflictPolicy: policy));
    await _store.setString(_kConflict, policy.name);
  }

  Future<void> setAutoStop(AutoStop autoStop) async {
    emit(state.copyWith(autoStop: autoStop));
    await _store.setString(_kAutoStop, autoStop.name);
  }
}
