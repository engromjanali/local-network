import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/app/app.dart';
import 'package:lan_share/features/connection/pin_sheet.dart';
import 'package:lan_share/features/connection/receive_cubit.dart';
import 'package:lan_share/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../support/test_services.dart';

/// Language, large text, dark theme, screen readers, share-sheet entry.
void main() {
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<TestServices> launch(
    WidgetTester tester, {
    double textScale = 1,
    Brightness brightness = Brightness.light,
    Size size = const Size(400, 800),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final t = TestServices.create();
    await tester.pumpWidget(LanShareApp(services: t.services));
    await settle(tester);
    return t;
  }

  Future<void> openTab(WidgetTester tester, int index) async {
    final bar = find.byType(NavigationBar);
    await tester.tap(
      find
          .descendant(of: bar, matching: find.byType(NavigationDestination))
          .at(index),
    );
    await settle(tester);
  }

  testWidgets('Bangla: switching language updates the whole app', (
    tester,
  ) async {
    final t = await launch(tester);
    expect(find.text('Nearby'), findsWidgets);
    await t.services.settings.setLanguage('bn');
    await settle(tester);
    expect(find.text('কাছাকাছি'), findsWidgets);
    expect(find.text('ট্রান্সফার'), findsOneWidget);
    await openTab(tester, 3);
    expect(find.text('ভাষা'), findsOneWidget);
    expect(find.text('বাংলা'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'every tab holds at 2x text on a small phone (${brightness.name})',
      (tester) async {
        await launch(
          tester,
          textScale: 2,
          brightness: brightness,
          size: const Size(360, 640),
        );
        for (var tab = 0; tab < 4; tab++) {
          await openTab(tester, tab);
          expect(tester.takeException(), isNull, reason: 'tab $tab overflowed');
        }
      },
    );
  }

  testWidgets('icon-only buttons have labels', (tester) async {
    await launch(tester);
    final handle = tester.ensureSemantics();
    for (var tab = 0; tab < 4; tab++) {
      await openTab(tester, tab);
      for (final button in tester.widgetList<IconButton>(
        find.byType(IconButton),
      )) {
        expect(button.tooltip, isNotNull, reason: '${button.icon} on tab $tab');
      }
    }
    handle.dispose();
  });

  testWidgets('the PIN field is announced as one labelled field', (
    tester,
  ) async {
    final t = TestServices.create();
    final cubit = ReceiveCubit(t.services);
    addTearDown(cubit.close);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: BlocProvider.value(value: cubit, child: const PinSheet()),
        ),
      ),
    );
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp('PIN, 6 digits')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('files shared from another app land in Share', (tester) async {
    final t = await launch(tester);
    final file = File(p.join(t.tmp.path, 'from-gallery.jpg'))
      ..writeAsBytesSync([1, 2, 3]);
    // Adding reads the file, which needs real async.
    await tester.runAsync(() async {
      t.shareIntake.controller.add([file.path]);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(find.text('from-gallery.jpg'), findsOneWidget);
    expect(find.text('1 file added from another app'), findsOneWidget);
    expect(t.shareIntake.doneCalls, 1);
  });
}
