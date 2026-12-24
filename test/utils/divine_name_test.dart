import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/parsers/psalm_parser.dart';
import 'package:aelf_flutter/utils/divine_name.dart';
import 'package:aelf_flutter/utils/small_caps.dart';
import 'package:aelf_flutter/utils/theme_provider.dart';
import 'package:aelf_flutter/widgets/book_screen_build_page.dart';
import 'package:aelf_flutter/widgets/liturgy_part_content.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Iterable<TextSpan> textSpans(InlineSpan span) sync* {
  if (span is TextSpan) {
    yield span;
    for (final child in span.children ?? const <InlineSpan>[]) {
      yield* textSpans(child);
    }
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const style = TextStyle(
    fontSize: 20,
    color: Colors.red,
    fontStyle: FontStyle.italic,
  );
  test('only standalone, explicitly marked divine names are transformed', () {
    const source = 'Le SEIGNEUR, Seigneur, seigneur, SEIGNEURS, '
        'PRÉFACE DU SEIGNEUR. LE SEIGNEUR: Dieu.';
    final span = divineNameSpan(source, style);
    expect(span.toPlainText(), source);
    final small = textSpans(span).where((s) => s.text == 'EIGNEUR').toList();
    expect(small, hasLength(2));
    expect(small.first.style!.fontSize, closeTo(20 * smallCapsRatio, 0.001));
    expect(small.first.style!.color, Colors.red);
    expect(small.first.style!.fontStyle, FontStyle.italic);
    expect(divineNameMatches('LE SEIGNEUR APPELA Moïse'), isEmpty);
    expect(divineNameMatches('PAROLE DU SEIGNEUR adressée à Joël'), isEmpty);
    expect(divineNameMatches('LE SEIGNEUR, LE SEIGNEUR, Dieu'), hasLength(2));
    expect(divineNameMatches('UNSEIGNEUR éSEIGNEUR SEIGNEURé'), isEmpty);
  });

  test(
    'HTML only styles text; keeps tags, highlighting and the original text',
    () {
      const source = '<p title="SEIGNEUR">LE <b>SEIGNEUR</b>, le Seigneur</p>'
          '<p>PAROLE DU <b>SEIGNEUR</b> adressée.</p>';
      final formatted = divineNameHtml(source);
      final fragment = html.parseFragment(formatted);
      expect(fragment.text, html.parseFragment(source).text);
      expect(fragment.querySelector('p')!.attributes['title'], 'SEIGNEUR');
      expect(fragment.querySelectorAll('span'), hasLength(1));
      expect(fragment.querySelector('b span')!.text, 'EIGNEUR');
      expect(fragment.querySelectorAll('b').last.text, 'SEIGNEUR');
      expect(divineNameHtml('<p>Seigneur</p>'), '<p>Seigneur</p>');
    },
  );

  testWidgets('Bible verse keeps selection text, style and search highlight', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              BibleVerseText(
                text: 'LE SEIGNEUR, mon Dieu. Seigneur.',
                fontSize: 22,
                highlight: true,
              ),
            ],
          ),
        ),
      ),
    );
    final rich = tester.widget<RichText>(
      find.descendant(
        of: find.byType(BibleVerseText),
        matching: find.byType(RichText),
      ),
    );
    expect(rich.text.toPlainText(), 'LE SEIGNEUR, mon Dieu. Seigneur. ');
    final small = textSpans(rich.text).singleWhere((s) => s.text == 'EIGNEUR');
    expect(small.style!.fontSize, closeTo(22 * smallCapsRatio, 0.001));
    expect(small.style!.backgroundColor, BibleVerseText.highlightColor);
  });

  testWidgets('reading initial, rubric and ordinary name stay correct', (
    tester,
  ) async {
    final paragraphs = YamlTextParser.withInitialLetter(
      YamlTextParser.parseText('SEIGNEUR, notre Dieu, Seigneur.'),
    );
    final segments = paragraphs.single.lines.single.segments;
    expect(segments.first.text, 'S');
    expect(segments.first.isInitial, isTrue);
    expect(segments[1].text, 'EIGNEUR');
    expect(segments[1].isDivineNameTail, isTrue);
    expect(
      segments.map((s) => s.text).join(),
      'SEIGNEUR, notre Dieu, Seigneur.',
    );
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeNotifier(),
        child: MaterialApp(
          home: Scaffold(
            body: YamlTextWidget(paragraphs: paragraphs, textStyle: style),
          ),
        ),
      ),
    );
    final rich = tester.widget<RichText>(
      find.descendant(
        of: find.byType(YamlTextWidget),
        matching: find.byType(RichText),
      ),
    );
    final spans = textSpans(rich.text);
    expect(rich.text.toPlainText(), 'SEIGNEUR, notre Dieu, Seigneur.');
    expect(
      spans.singleWhere((s) => s.text == 'S').style!.fontSize,
      closeTo(19 * initialLetterScale, 0.001),
    );
    expect(
      spans.singleWhere((s) => s.text == 'EIGNEUR').style!.fontSize,
      closeTo(19 * smallCapsRatio, 0.001),
    );
    expect(
      spans
          .singleWhere((s) => s.text == ', notre Dieu, Seigneur.')
          .style!
          .fontSize,
      19,
    );
  });

  testWidgets('online reading applies the typography through its HTML widget', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => CurrentZoom(),
        child: const MaterialApp(
          home: Scaffold(
            body: LiturgyPartContent('<p>Le SEIGNEUR, Seigneur.</p>'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final richTexts = tester.widgetList<RichText>(
      find.descendant(of: find.byType(Html), matching: find.byType(RichText)),
    );
    final all = richTexts.expand((w) => textSpans(w.text)).toList();
    expect(
      all.any((s) => s.text == 'EIGNEUR' && (s.style?.fontSize ?? 100) < 16),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('psalm markup and ordinary Seigneur remain unchanged',
      (tester) async {
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => ThemeNotifier(),
      child: MaterialApp(
          home: Scaffold(
        body: PsalmWidget(
          paragraphs: PsalmParser.parseContent('{1}[Le SEIGNEUR] et Seigneur.'),
          symbolColor: Colors.red,
          verseStyle: const TextStyle(fontSize: 20, color: Colors.black),
        ),
      )),
    ));
    final rich = tester
        .widgetList<RichText>(find.descendant(
            of: find.byType(PsalmWidget), matching: find.byType(RichText)))
        .firstWhere((w) => w.text.toPlainText().contains('SEIGNEUR'));
    final spans = textSpans(rich.text).toList();
    expect(rich.text.toPlainText(), '[Le SEIGNEUR] et Seigneur.');
    expect(spans.singleWhere((s) => s.text == '[').style!.color, Colors.red);
    expect(spans.singleWhere((s) => s.text == 'EIGNEUR').style!.fontSize,
        closeTo(20 * smallCapsRatio, 0.001));
    expect(spans.singleWhere((s) => s.text == ' et Seigneur.').style!.fontSize,
        20);
  });

  testWidgets('ordinary Bible verse remains the original plain Text widget',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: Row(children: [
      BibleVerseText(
          text: 'Le Seigneur parla.', fontSize: 22, highlight: false),
    ]))));
    final text = tester.widget<Text>(find.descendant(
        of: find.byType(BibleVerseText), matching: find.byType(Text)));
    expect(text.data, 'Le Seigneur parla. ');
    expect(text.style!.fontSize, 22);
  });
}
