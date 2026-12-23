import 'dart:io';

import 'package:aelf_flutter/app_screens/bible_lists_screen.dart';
import 'package:aelf_flutter/app_screens/bible_search_screen.dart';
import 'package:aelf_flutter/app_screens/settings_screen.dart';
import 'package:aelf_flutter/states/biblePositionState.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/states/featureFlagsState.dart';
import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:aelf_flutter/utils/theme_provider.dart';
import 'package:aelf_flutter/utils/bibleDbHelper.dart';
import 'package:aelf_flutter/utils/bibleDbProvider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<_SettingsLiturgyState> settings(WidgetTester tester,
      {required bool offline}) async {
    final flags = FeatureFlagsState();
    await flags.setOfflineLiturgyEnabled(offline);
    await flags.setAdvancedModeEnabled(true);
    final state = _SettingsLiturgyState();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<FeatureFlagsState>.value(value: flags),
        ChangeNotifierProvider<LiturgyState>.value(value: state),
        ChangeNotifierProvider(create: (_) => CurrentZoom()),
        ChangeNotifierProvider(create: (_) => ThemeNotifier()),
      ],
      child: const MaterialApp(home: SettingsMenu()),
    ));
    await tester.pumpAndSettle();
    return state;
  }

  testWidgets('settings region label uses lowercase within the parentheses',
      (tester) async {
    await settings(tester, offline: false);
    await tester.ensureVisible(find.text('Régions'));
    await tester.tap(find.text('Régions'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Autre (calendrier romain)'));
    expect(find.text('Autre (calendrier romain)'), findsOneWidget);
    expect(find.text('France'), findsOneWidget);
  });

  testWidgets('imprecatory verse setting confirms the change in sentence case',
      (tester) async {
    final state = await settings(tester, offline: true);
    final setting = find.text('Afficher les versets imprécatoires');
    await tester.ensureVisible(setting);
    await tester.tap(setting);
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.useImprecatoryVerses, isTrue);
    expect(find.text('Versets imprécatoires : ON'), findsOneWidget);
  });

  testWidgets('Bible catalogue shows sentence-case headings and book titles',
      (tester) async {
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => BiblePositionState(),
      child: MaterialApp(home: BibleListsScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Livres historiques'), findsOneWidget);
    expect(find.text('Livres Historiques'), findsNothing);

    final list = find.byType(ListView).first;
    await tester.scrollUntilVisible(find.text('Cantique des cantiques'), 400,
        scrollable:
            find.descendant(of: list, matching: find.byType(Scrollable)));
    expect(find.text('Cantique des cantiques'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Livres prophétiques'), 150,
        scrollable:
            find.descendant(of: list, matching: find.byType(Scrollable)));
    expect(find.text('Livres prophétiques'), findsOneWidget);

    // Book titles and proper names are preserved.
    expect(find.text('Livre de Jérémie'), findsOneWidget);
    expect(find.text('Livres Prophétiques'), findsNothing);
  });

  testWidgets('Bible search uses sentence case, sorting options stay intact',
      (tester) async {
    sqfliteFfiInit();
    await tester.runAsync(() async {
      final database = await databaseFactoryFfi.openDatabase(
          File('assets/bible.db').absolute.path,
          options: OpenDatabaseOptions(readOnly: true));
      BibleDbSqfProvider.instance.db = database;
      expect(await BibleDbHelper.instance.getBookNameLong('Mt'),
          'Évangile selon saint Matthieu');
      expect(await BibleDbHelper.instance.getBookNameLong('1S'),
          'Premier livre de Samuel');
    });
    try {
      await tester.pumpWidget(MaterialApp(home: BibleSearchScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Ordre biblique'), findsOneWidget);
      expect(find.text('Pertinence'), findsOneWidget);
      expect(find.text('Ordre Biblique'), findsNothing);
      final sort = tester.widget<ToggleButtons>(find.byType(ToggleButtons));
      expect(sort.isSelected, [true, false]);
      await tester.tap(find.text('Pertinence'));
      await tester.pumpAndSettle();
      expect(
          tester.widget<ToggleButtons>(find.byType(ToggleButtons)).isSelected,
          [false, true]);
    } finally {
      await tester.runAsync(() async {
        await BibleDbSqfProvider.instance.db?.close();
        BibleDbSqfProvider.instance.db = null;
      });
    }
  });
}

class _SettingsLiturgyState extends ChangeNotifier implements LiturgyState {
  @override
  String region = 'romain';
  @override
  bool useImprecatoryVerses = false;
  @override
  bool useTwoYearReadings = false;
  @override
  bool psalmSvgEnabled = false;

  @override
  Future<List<LocationNode>> get locationTree async => [];

  @override
  void updateImprecatoryVerses(bool value) {
    useImprecatoryVerses = value;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
