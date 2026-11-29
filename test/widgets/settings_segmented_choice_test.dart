import 'package:aelf_flutter/app_screens/settings_screen.dart';
import 'package:aelf_flutter/utils/theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The settings' one-out-of-a-few choices (theme, movable feasts' dates):
/// the chosen segment is marked by colour alone, so the choice keeps its
/// width when the selection moves.
void main() {
  Future<void> pump(WidgetTester tester, ThemeData theme, String selected,
      {ValueChanged<String>? onSelected}) {
    return tester.pumpWidget(MaterialApp(
      theme: theme,
      home: Scaffold(
        body: Center(
          child: SettingsSegmentedChoice<String>(
            segments: const [
              ButtonSegment(value: 'day', label: Text('6 janvier')),
              ButtonSegment(value: 'sunday', label: Text('Dimanche')),
            ],
            selected: selected,
            onSelected: onSelected ?? (_) {},
          ),
        ),
      ),
    ));
  }

  Color? background(WidgetTester tester, String label) => tester
      .widget<Material>(find
          .ancestor(of: find.text(label), matching: find.byType(Material))
          .first)
      .color;

  testWidgets('no check mark: the choice keeps its width', (tester) async {
    await pump(tester, light, 'day');
    final width = tester.getSize(find.byType(SegmentedButton<String>)).width;
    expect(find.byIcon(Icons.check), findsNothing);

    await pump(tester, light, 'sunday');
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsNothing);
    expect(tester.getSize(find.byType(SegmentedButton<String>)).width, width);
  });

  for (final (name, theme) in [('light', light), ('dark', dark)]) {
    testWidgets('the chosen segment is in the AELF red, $name theme',
        (tester) async {
      await pump(tester, theme, 'sunday');
      await tester.pumpAndSettle();

      expect(background(tester, 'Dimanche'), theme.colorScheme.secondary);
      expect(
          tester
              .renderObject<RenderParagraph>(find.text('Dimanche'))
              .text
              .style
              ?.color,
          Colors.white);
      expect(
          background(tester, '6 janvier'), isNot(theme.colorScheme.secondary));
    });
  }

  testWidgets('tapping a segment reports its value', (tester) async {
    String? chosen;
    await pump(tester, light, 'day', onSelected: (v) => chosen = v);

    await tester.tap(find.text('Dimanche'));
    expect(chosen, 'sunday');
  });
}
