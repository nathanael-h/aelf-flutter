import 'package:aelf_flutter/parsers/psalm_parser.dart';
import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/utils/theme_provider.dart';
import 'package:aelf_flutter/widgets/liturgy_part_rubric.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_liturgy/classes/psalms_class.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaml/yaml.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final brightness in Brightness.values) {
    testWidgets(
        'only imprecatory brackets use rubric red in ${brightness.name}',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // As in Psalm 58, the optional passage starts mid-verse and runs
      // over line and paragraph boundaries, with underlining and indentation.
      const content = '''{6}Seigneur, regarde (et écoute), [pun_i_s
>l’ennemi,

{7}et viens %me guider%].
{8}Le soir, ils reviennent.''';
      const unrelated = '[Note ordinaire] (à conserver)';
      final psalm = Psalm(content: content);
      final theme = brightness == Brightness.dark ? dark : light;
      Widget frame(Psalm p) => MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => CurrentZoom()),
              ChangeNotifierProvider(create: (_) => ThemeNotifier()),
            ],
            child: MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Column(
                  children: [
                    const LiturgyPartRubric('Une rubrique'),
                    PsalmFromMarkdown(
                      content: p.content,
                    ),
                    const YamlTextFromString(unrelated),
                  ],
                ),
              ),
            ),
          );

      List<TextSpan> spansFor(Finder inWidget) {
        final spans = <TextSpan>[];
        for (final rich in tester.widgetList<RichText>(
          find.descendant(of: inWidget, matching: find.byType(RichText)),
        )) {
          rich.text.visitChildren((child) {
            if (child is TextSpan && child.text != null) spans.add(child);
            return true;
          });
        }
        return spans;
      }

      Color? colorOf(List<TextSpan> spans, String text) =>
          spans.singleWhere((span) => span.text!.contains(text)).style?.color;

      await tester.pumpWidget(frame(psalm));
      final choices = find.byType(PsalmFromMarkdown);
      final psalmSpans = spansFor(choices.at(0));
      final rubricColor =
          colorOf(spansFor(find.byType(LiturgyPartRubric)), 'Une rubrique');
      expect(rubricColor, theme.colorScheme.secondary);
      expect(colorOf(psalmSpans, '['), rubricColor);
      expect(colorOf(psalmSpans, ']'), rubricColor);
      final proseStyle = psalmSpans
          .singleWhere((span) => span.text!.contains('(et écoute)'))
          .style!;
      for (final bracket in ['[', ']']) {
        final style = psalmSpans.singleWhere((s) => s.text == bracket).style;
        expect(style, proseStyle.copyWith(color: rubricColor));
      }
      expect(colorOf(psalmSpans, '(et écoute)'), isNot(rubricColor));
      expect(colorOf(psalmSpans, 'me guider'), isNot(rubricColor));
      expect(colorOf(spansFor(find.byType(YamlTextFromString)), unrelated),
          isNot(rubricColor));

      await tester.pumpWidget(frame(psalm.withoutImprecatoryVerses()));
      final hidden = spansFor(choices.at(0)).map((s) => s.text).join();
      expect(hidden, contains('Le soir, ils reviennent.'));
      expect(hidden, isNot(contains('guider')));
      expect(hidden, contains('[6–7]'));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a real Psalm 58 names its omitted verses when filtered',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const asset = 'packages/offline_liturgy/assets/psalms/PSALM_58.yaml';
    final yaml =
        loadYaml((await tester.runAsync(() => rootBundle.loadString(asset)))!)
            as YamlMap;
    final original = Psalm(content: yaml['content'] as String);
    for (final theme in [light, dark]) {
      Widget frame(Psalm p) => MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => CurrentZoom()),
              ChangeNotifierProvider(create: (_) => ThemeNotifier()),
            ],
            child: MaterialApp(
              theme: theme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: PsalmFromMarkdown(content: p.content),
                ),
              ),
            ),
          );

      await tester.pumpWidget(frame(original.withoutImprecatoryVerses()));
      expect(find.text('[6–9]'), findsOneWidget);
      expect(find.text('[12–16]'), findsOneWidget);
      expect(find.textContaining('traîtres de malheur', findRichText: true),
          findsNothing);
      final before = find.textContaining('Dieu d’Israël', findRichText: true);
      final after = find.textContaining('Auprès de toi, ma forteresse',
          findRichText: true);
      expect(before, findsOneWidget);
      expect(after, findsOneWidget);
      expect(
          tester.getTopLeft(before).dy, lessThan(tester.getTopLeft(after).dy));

      await tester.pumpWidget(frame(original));
      await tester.pumpAndSettle();
      expect(find.text('[6–9]'), findsNothing);
      expect(find.text('[12–16]'), findsNothing);
      expect(find.textContaining('païens', findRichText: true), findsWidgets);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('an omission marker is red and sized like verse numbers',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CurrentZoom()),
        ChangeNotifierProvider(create: (_) => ThemeNotifier()),
      ],
      child: MaterialApp(
        theme: light,
        home: const Scaffold(
          body: PsalmFromMarkdown(content: '{6}Texte.\n[6–9]\n{10}Suite.'),
        ),
      ),
    ));
    final styles = <String, TextStyle?>{};
    for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
      rich.text.visitChildren((span) {
        if (span is TextSpan && span.text != null) {
          styles[span.text!] = span.style;
        }
        return true;
      });
    }
    expect(styles['[6–9]']?.color, light.colorScheme.secondary);
    expect(styles['[6–9]']?.fontSize, 10);
  });
}
