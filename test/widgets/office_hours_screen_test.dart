import 'package:aelf_flutter/app_screens/office_hours_screen.dart';
import 'package:aelf_flutter/states/officeScheduleState.dart';
import 'package:aelf_flutter/utils/office_schedule.dart';
import 'package:aelf_flutter/utils/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<OfficeScheduleState> pumpScreen(WidgetTester tester) async {
    final state = OfficeScheduleState(initialSchedule: OfficeSchedule.standard);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: state,
      child: const MaterialApp(
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: [Locale('en', 'US'), Locale('fr', 'FR')],
        home: OfficeHoursScreen(),
      ),
    ));
    return state;
  }

  /// Opens the picker of [label] and types [hour]:00 in it.
  Future<void> enterTime(WidgetTester tester, String label, int hour) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '$hour');
    await tester.enterText(find.byType(TextField).last, '00');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  testWidgets('a time set is shown and stored, and can be reset',
      (tester) async {
    await pumpScreen(tester);

    await enterTime(tester, 'Vêpres', 19);
    expect(find.text('19 h 00'), findsOneWidget);
    expect((await getOfficeSchedule()).startOf(OfficeSlot.vespers), 19 * 60);

    await tester.scrollUntilVisible(
        find.text('Rétablir les heures par défaut'), 100);
    await tester.tap(find.text('Rétablir les heures par défaut'));
    await tester.pumpAndSettle();
    expect((await getOfficeSchedule()).isStandard, isTrue);
  });

  testWidgets('a time breaking the order is refused, and says why',
      (tester) async {
    final state = await pumpScreen(tester);

    await enterTime(tester, 'Laudes', 10);
    expect(state.schedule.isStandard, isTrue);
    expect(
        find.text('Laudes : choisissez une heure après Lectures (3 h 00) et '
            'avant Tierce (9 h 00).'),
        findsOneWidget);
  });
}
