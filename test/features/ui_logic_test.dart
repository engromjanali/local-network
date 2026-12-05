import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/features/connection/device_files_screen.dart';
import 'package:lan_share/features/settings/settings_cubit.dart';
import 'package:lan_share/features/settings/settings_store.dart';
import 'package:lan_share/features/transfer/downloader.dart';
import 'package:lan_share/protocol/dto/file_entry.dart';
import 'package:lan_share/shared/widgets/file_kind.dart';

FileEntry file(String name, int size, String mime) => FileEntry(
  id: name,
  name: name,
  size: size,
  mimeType: mime,
  modifiedAt: DateTime(2026),
  etag: '"$name"',
);

void main() {
  test('FileKind.of', () {
    expect(FileKind.of('image/jpeg'), FileKind.images);
    expect(FileKind.of('video/mp4'), FileKind.videos);
    expect(FileKind.of('audio/mpeg'), FileKind.audio);
    expect(FileKind.of('application/pdf'), FileKind.documents);
    expect(FileKind.of('text/plain'), FileKind.documents);
    expect(
      FileKind.of('application/vnd.android.package-archive'),
      FileKind.apps,
    );
    expect(FileKind.of('application/zip'), FileKind.other);
    expect(FileKind.all.matches('application/zip'), isTrue);
  });

  test('device files: filter and sort', () {
    final files = [
      file('b.jpg', 10, 'image/jpeg'),
      file('A.pdf', 30, 'application/pdf'),
      file('c.mp4', 20, 'video/mp4'),
    ];
    List<String> names(FileKind k, FileSort s) =>
        DeviceFilesScreen.visible(files, k, s).map((f) => f.name).toList();
    expect(names(FileKind.all, FileSort.name), ['A.pdf', 'b.jpg', 'c.mp4']);
    expect(names(FileKind.all, FileSort.size), ['A.pdf', 'c.mp4', 'b.jpg']);
    expect(names(FileKind.all, FileSort.type), ['b.jpg', 'c.mp4', 'A.pdf']);
    expect(names(FileKind.images, FileSort.name), ['b.jpg']);
  });

  group('SettingsCubit', () {
    test('defaults and persistence', () async {
      final store = MemorySettingsStore();
      final a = SettingsCubit(store, defaultName: 'Pixel 8');
      expect(a.state.deviceName, 'Pixel 8');
      expect(a.state.onboarded, isFalse);
      expect(a.state.visible, isTrue);
      expect(a.state.autoStop, AutoStop.hour1);

      expect(await a.setDeviceName(' Lab tablet '), isNull);
      await a.completeOnboarding();
      await a.setVisible(false);
      await a.setConflictPolicy(ConflictPolicy.overwrite);
      await a.setAutoStop(AutoStop.never);

      await a.setLanguage('bn');

      final b = SettingsCubit(store, defaultName: 'Pixel 8');
      expect(b.state.deviceName, 'Lab tablet');
      expect(b.state.onboarded, isTrue);
      expect(b.state.visible, isFalse);
      expect(b.state.conflictPolicy, ConflictPolicy.overwrite);
      expect(b.state.autoStop, AutoStop.never);
      expect(b.state.language, 'bn');
      await b.setLanguage(null);
      expect(SettingsCubit(store, defaultName: 'X').state.language, isNull);
    });

    test('rejects empty and long names', () async {
      final c = SettingsCubit(MemorySettingsStore(), defaultName: 'X');
      expect(await c.setDeviceName('   '), NameProblem.empty);
      expect(await c.setDeviceName('a' * 41), NameProblem.tooLong);
      expect(c.state.deviceName, 'X');
    });

    test('ignores unknown stored values', () {
      final store = MemorySettingsStore()
        ..values['conflict_policy'] = 'bogus'
        ..values['auto_stop'] = 'bogus'
        ..values['language'] = 'xx';
      final c = SettingsCubit(store, defaultName: 'X');
      expect(c.state.conflictPolicy, ConflictPolicy.rename);
      expect(c.state.autoStop, AutoStop.hour1);
      expect(c.state.language, isNull);
    });
  });
}
