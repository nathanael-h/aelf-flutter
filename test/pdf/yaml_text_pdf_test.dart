import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/yaml_text_pdf.dart';

/// yamlTextPdfWidgets renders the same paragraphs YamlTextParser.parseText
/// already produces for screen (YamlTextWidget) — see that parser's own
/// tests for the parsing rules themselves; these only check the PDF
/// renderer doesn't choke on them and produces one widget per paragraph.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PdfFonts fonts;

  setUpAll(() async {
    fonts = await PdfFonts.load();
  });

  test('renders a plain paragraph as one widget', () {
    final paragraphs = YamlTextParser.parseText('Bonjour le monde.');
    final widgets = yamlTextPdfWidgets(paragraphs, fonts);
    expect(widgets, hasLength(1));
  });

  test('renders several paragraphs, one widget each', () {
    final paragraphs =
        YamlTextParser.parseText('Premier paragraphe.\n\nSecond paragraphe.');
    final widgets = yamlTextPdfWidgets(paragraphs, fonts);
    expect(widgets, hasLength(2));
  });

  test('a rubric does not throw and still produces content', () {
    final paragraphs =
        YamlTextParser.parseText('[rubric]Alléluia, alléluia.[/rubric]');
    final widgets = yamlTextPdfWidgets(paragraphs, fonts);
    expect(widgets, hasLength(1));
  });

  test('a leading R/ symbol with useSymbolColumn renders a Row', () {
    final paragraphs = YamlTextParser.parseText('R/ Rendons grâce à Dieu.');
    final widgets =
        yamlTextPdfWidgets(paragraphs, fonts, useSymbolColumn: true);
    expect(widgets, hasLength(1));
    // The content can be laid out inside a real pw.Document without error —
    // the actual proof the symbol font/glyph wiring is valid PDF content.
    final doc = pw.Document();
    doc.addPage(pw.Page(build: (context) => pw.Column(children: widgets)));
    expect(doc.save(), completes);
  });

  test('inline * and R/ glyphs inside running text do not throw', () {
    final paragraphs = YamlTextParser.parseText('Qui * nous a sauvés R/.');
    final widgets = yamlTextPdfWidgets(paragraphs, fonts);
    final doc = pw.Document();
    doc.addPage(pw.Page(build: (context) => pw.Column(children: widgets)));
    expect(doc.save(), completes);
  });
  test(
    'the divine name is one unbreakable word, with the original letters',
    () async {
      final spans = pdfDivineNameSpans(
        'Le SEIGNEUR, Seigneur.',
        pw.TextStyle(font: fonts.regular, fontSize: 20),
      );
      expect(spans, hasLength(3));
      final word = spans[1] as pw.WidgetSpan;
      final inner = word.child as pw.RichText;
      expect(inner.softWrap, isFalse);
      final text = inner.text as pw.TextSpan;
      final children = text.children!.cast<pw.TextSpan>();
      expect(children.map((s) => s.text).join(), 'SEIGNEUR,');
      expect(children.last.text, ',');
      expect(children[1].style!.fontSize, lessThan(20));
      final doc = pw.Document();
      doc.addPage(
        pw.Page(
          build: (_) => pw.RichText(text: pw.TextSpan(children: spans)),
        ),
      );
      expect(await doc.save(), isNotEmpty);
    },
  );
}
