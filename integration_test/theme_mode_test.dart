import 'package:aelf_flutter/utils/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/app_harness.dart';

/// The theme is light, dark or the system's, chosen in the settings or from
/// the 3-dot menu's "Thème" entry. A user who picked a theme with the former
/// dark mode switch keeps it.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the theme follows the chosen mode', (tester) async {
    final platform = binding.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.dark;
    addTearDown(platform.clearPlatformBrightnessTestValue);

    Brightness shown() =>
        Theme.of(tester.element(find.byType(Scaffold).last)).brightness;
    Set<ThemeMode> selected() => tester
        .widget<SegmentedButton<ThemeMode>>(
            find.byType(SegmentedButton<ThemeMode>))
        .selected;
    Future<void> choose(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await settle(tester, duration: const Duration(milliseconds: 500));
    }

    // --- a light theme chosen with the former switch carries over ---------
    await launchApp(tester, prefs: {keyLegacyDarkTheme: false});
    expect(shown(), Brightness.light,
        reason: 'the former choice wins over the dark system');

    await openSettings(tester);
    expect(selected(), {ThemeMode.light});
    // Like its neighbours: an icon in the gutter, the title in their column.
    expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);
    expect(tester.getTopLeft(find.text('Thème')).dx,
        tester.getTopLeft(find.text('Affichage classique')).dx);
    final choiceWidth =
        tester.getSize(find.byType(SegmentedButton<ThemeMode>)).width;

    // --- the system mode follows the system, live --------------------------
    await choose('Système');
    expect(shown(), Brightness.dark);
    expect(tester.getSize(find.byType(SegmentedButton<ThemeMode>)).width,
        choiceWidth,
        reason: 'no check mark widening the chosen segment');

    platform.platformBrightnessTestValue = Brightness.light;
    await settle(tester, duration: const Duration(milliseconds: 500));
    expect(shown(), Brightness.light);

    // --- a forced dark theme ignores it ------------------------------------
    await choose('Sombre');
    expect(shown(), Brightness.dark);

    // --- the 3-dot menu offers the same choice ------------------------------
    await goBack(tester);
    await tester.tap(find.byIcon(Icons.more_vert).first);
    await settle(tester);
    expect(tester.widget<ToggleButtons>(find.byType(ToggleButtons)).isSelected,
        [false, true, false],
        reason: 'light, dark, system: dark is on');

    await tester.tap(find.byTooltip('Système'));
    await settle(tester);
    expect(find.byType(ToggleButtons), findsNothing,
        reason: 'the menu closes once a theme is chosen');
    expect(shown(), Brightness.light, reason: 'the system is light now');

    await openSettings(tester);
    expect(selected(), {ThemeMode.system});

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(keyThemeMode), 'system');
  });
}
