import 'package:flutter_bloc/flutter_bloc.dart';

import '../transfer/downloader.dart';
import 'settings_store.dart';

/// When sharing stops by itself (docs/PLAN.md §20).
enum AutoStop {
  never(null),
  min15(Duration(minutes: 15)),
  hour1(Duration(hours: 1));

  const AutoStop(this.duration);

  final Duration? duration;
}

/// Why a device name was refused.
enum NameProblem { empty, tooLong }

class Settings {
  const Settings({
    required this.deviceName,
    this.onboarded = false,
    this.visible = true,
    this.conflictPolicy = ConflictPolicy.rename,
    this.autoStop = AutoStop.hour1,
    this.language,
  });

  /// Name other devices see.
  final String deviceName;
  final bool onboarded;

  /// Advertise on the network while sharing (off: QR / address only).
  final bool visible;
  final ConflictPolicy conflictPolicy;
  final AutoStop autoStop;

  /// App language code ('en', 'bn'); null follows the system.
  final String? language;

  Settings copyWith({
    String? deviceName,
    bool? onboarded,
    bool? visible,
    ConflictPolicy? conflictPolicy,
    AutoStop? autoStop,
    String? Function()? language,
  }) => Settings(
    deviceName: deviceName ?? this.deviceName,
    onboarded: onboarded ?? this.onboarded,
    visible: visible ?? this.visible,
    conflictPolicy: conflictPolicy ?? this.conflictPolicy,
    autoStop: autoStop ?? this.autoStop,
    language: language != null ? language() : this.language,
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
  static const _kLanguage = 'language';

  /// Languages the app has strings for.
  static const languages = ['en', 'bn'];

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
      language: languages.contains(s.getString(_kLanguage))
          ? s.getString(_kLanguage)
          : null,
    );
  }

  /// Trims and limits the name; returns why it was refused, or null.
  Future<NameProblem?> setDeviceName(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return NameProblem.empty;
    if (clean.length > maxNameLength) return NameProblem.tooLong;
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

  /// null: follow the system language.
  Future<void> setLanguage(String? code) async {
    final value = languages.contains(code) ? code : null;
    emit(state.copyWith(language: () => value));
    await _store.setString(_kLanguage, value ?? '');
  }

  Future<void> setAutoStop(AutoStop autoStop) async {
    emit(state.copyWith(autoStop: autoStop));
    await _store.setString(_kAutoStop, autoStop.name);
  }
}
