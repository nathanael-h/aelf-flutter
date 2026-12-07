import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/utils/theme_provider.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/hymn_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_liturgy/classes/hymns_class.dart';
import 'package:offline_liturgy/classes/office_elements_class.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// HymnSelectorWithTitle is controlled, like ReadingChoiceSelector
/// (office_common_widgets.dart): [selectedIndex] and [onSelected] are owned
/// by the caller, so the choice can be lifted to the office's own State and
/// reach the PDF export (see office_pdf_widgets.dart's selectedHymnEntry and
/// every buildXxxOfficeContent's own selectedHymnIndex parameter).
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final hymn1 = HymnEntry(code: 'hymn1')
    ..hymnData = const Hymns(title: 'Première hymne', content: 'Texte un.');
  final hymn2 = HymnEntry(code: 'hymn2')
    ..hymnData = const Hymns(title: 'Seconde hymne', content: 'Texte deux.');

  Widget harness({
    required List<HymnEntry> hymns,
    required int selectedIndex,
    required ValueChanged<int> onSelected,
  }) =>
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => CurrentZoom()),
          ChangeNotifierProvider(create: (_) => ThemeNotifier()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: HymnSelectorWithTitle(
              title: 'Hymnes',
              hymns: hymns,
              selectedIndex: selectedIndex,
              onSelected: onSelected,
            ),
          ),
        ),
      );

  testWidgets('a single hymn shows its title directly, no dropdown',
      (tester) async {
    await tester.pumpWidget(harness(
      hymns: [hymn1],
      selectedIndex: 0,
      onSelected: (_) {},
    ));

    expect(find.text('Première hymne'), findsOneWidget);
    expect(find.byType(DropdownButton<int>), findsNothing);
  });

  testWidgets('several hymns: the dropdown shows the one at selectedIndex',
      (tester) async {
    await tester.pumpWidget(harness(
      hymns: [hymn1, hymn2],
      selectedIndex: 1,
      onSelected: (_) {},
    ));

    expect(find.text('Seconde hymne'), findsOneWidget);
    expect(find.text('Première hymne'), findsNothing);
  });

  testWidgets(
      'picking another hymn from the dropdown calls onSelected, not an '
      'internal setState', (tester) async {
    int? selected;
    await tester.pumpWidget(harness(
      hymns: [hymn1, hymn2],
      selectedIndex: 0,
      onSelected: (i) => selected = i,
    ));

    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seconde hymne').last);
    await tester.pumpAndSettle();

    expect(selected, 1);
    // Still showing the first hymn: nothing but onSelected being called
    // changed anything, since the widget owns no state of its own.
    expect(find.text('Première hymne'), findsOneWidget);
  });

  testWidgets(
      'rebuilding with a new selectedIndex (the caller applying the choice) '
      'switches the hymn shown', (tester) async {
    await tester.pumpWidget(harness(
      hymns: [hymn1, hymn2],
      selectedIndex: 0,
      onSelected: (_) {},
    ));
    expect(find.text('Première hymne'), findsOneWidget);

    await tester.pumpWidget(harness(
      hymns: [hymn1, hymn2],
      selectedIndex: 1,
      onSelected: (_) {},
    ));
    expect(find.text('Seconde hymne'), findsOneWidget);
    expect(find.text('Première hymne'), findsNothing);
  });

  testWidgets(
      'an out-of-range selectedIndex clamps instead of throwing, like '
      'ReadingChoiceSelector already does on screen', (tester) async {
    await tester.pumpWidget(harness(
      hymns: [hymn1, hymn2],
      selectedIndex: 5,
      onSelected: (_) {},
    ));

    expect(tester.takeException(), isNull);
    expect(find.text('Seconde hymne'), findsOneWidget);
  });
}
