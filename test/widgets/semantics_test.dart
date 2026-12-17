import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/utils/liturgical_colors.dart';
import 'package:aelf_flutter/utils/theme_provider.dart';
import 'package:aelf_flutter/widgets/liturgical_date_picker.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/choice_selectors.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/language_toggle_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:provider/provider.dart';

/// What a screen reader gets from the controls that otherwise only show it:
/// an icon, a colour, a bar or a tint.
void main() {
  group('liturgicalColorLabel', () {
    test('names a colour in French, whether it comes in French or English', () {
      expect(liturgicalColorLabel('vert'), 'vert');
      expect(liturgicalColorLabel('green'), 'vert');
      expect(liturgicalColorLabel('white'), 'blanc');
      expect(liturgicalColorLabel('Rouge'), 'rouge');
      expect(liturgicalColorLabel('purple'), 'violet');
      expect(liturgicalColorLabel('pink'), 'rose');
      expect(liturgicalColorLabel('gold'), 'or');
      expect(liturgicalColorLabel('black'), 'noir');
    });

    test('is empty when the colour is unknown', () {
      expect(liturgicalColorLabel(null), '');
      expect(liturgicalColorLabel('chartreuse'), '');
    });
  });

  testWidgets('a language pill announces the language it shows',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: LanguageTogglePill(
              active: true, onTap: () {}, semanticLabel: 'Te Deum en latin'),
        ),
      ),
    ));

    expect(
      tester.getSemantics(find.byType(LanguageTogglePill)),
      isSemantics(label: 'Te Deum en latin', isButton: true),
    );
    handle.dispose();
  });

  group('SegmentedChoice', () {
    Future<void> pump(WidgetTester tester) => tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => CurrentZoom(),
            child: MaterialApp(
              home: Scaffold(
                body: SegmentedChoice(
                    labels: const ['Psaume 94', 'Psaume 99'],
                    selectedIndex: 0,
                    onSelected: (_) {}),
              ),
            ),
          ),
        );

    testWidgets('says which segment is selected', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester);

      expect(tester.getSemantics(find.text('Psaume 94')),
          isSemantics(isSelected: true, isButton: true));
      expect(tester.getSemantics(find.text('Psaume 99')),
          isNot(isSemantics(isSelected: true)));
      handle.dispose();
    });
  });

  group('ChoiceRow', () {
    Future<void> pump(WidgetTester tester, {required bool selected}) =>
        tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => CurrentZoom(),
            child: MaterialApp(
              home: Scaffold(
                body: ChoiceRow(
                    title: 'Saint Jean',
                    selected: selected,
                    onTap: () {},
                    markColor: Colors.red),
              ),
            ),
          ),
        );

    testWidgets('says it is selected, not only draws a bar', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, selected: true);
      expect(tester.getSemantics(find.text('Saint Jean')),
          isSemantics(isSelected: true));

      await pump(tester, selected: false);
      expect(tester.getSemantics(find.text('Saint Jean')),
          isNot(isSemantics(isSelected: true)));
      handle.dispose();
    });
  });

  group('LiturgicalDatePicker', () {
    Future<void> pump(WidgetTester tester) async {
      final calendar = Calendar();
      calendar.addDayContent(
          DateTime(2026, 3, 4),
          DayContent(
            liturgicalYear: 2026,
            liturgicalTime: 'ot',
            defaultCelebrationTitle: 'test',
            precedence: 13,
            liturgicalColor: 'violet',
            breviaryWeek: null,
          ));
      await tester.pumpWidget(MaterialApp(
        theme: light,
        home: Scaffold(
          body: LiturgicalDatePicker(
            initialDate: DateTime(2026, 3, 1),
            firstDate: DateTime(2016),
            lastDate: DateTime(2101),
            onDateChanged: (_) {},
            buildCalendarForYear: (year) async => calendar,
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('names its month arrows', (tester) async {
      await pump(tester);
      expect(find.byTooltip('Mois précédent'), findsOneWidget);
      expect(find.byTooltip('Mois suivant'), findsOneWidget);
    });

    testWidgets('says the liturgical colour of a day, not only shows it',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester);

      expect(find.bySemanticsLabel(RegExp('Couleur liturgique : violet')),
          findsOneWidget);
      handle.dispose();
    });
  });
}
