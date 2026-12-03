import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/parsers/psalm_parser.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/psalm_pdf.dart';

/// psalmPdfWidgets renders the same paragraphs PsalmParser.parseContent
/// already produces for screen (PsalmWidget) — see that parser's own tests
/// for the parsing rules themselves; these only check the PDF renderer
/// doesn't choke on verse numbers, indents and inline symbols.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PdfFonts fonts;

  setUpAll(() async {
    fonts = await PdfFonts.load();
  });

  const content = '{1}Le Seigneur est mon berger *\n'
      'je ne manque de rien.\n\n'
      '{2}Il me fait reposer %dans de verts pâturages%,\n'
      '> il me mène vers les eaux tranquilles.';

  test('renders one widget per paragraph', () {
    final paragraphs = PsalmParser.parseContent(content);
    final widgets = psalmPdfWidgets(paragraphs, fonts);
    expect(widgets, hasLength(2));
  });

  test('verse numbers, indents and the * glyph lay out in a real document', () {
    final paragraphs = PsalmParser.parseContent(content);
    final widgets = psalmPdfWidgets(paragraphs, fonts);
    final doc = pw.Document();
    doc.addPage(pw.Page(build: (context) => pw.Column(children: widgets)));
    expect(doc.save(), completes);
  });

  test('empty content renders no paragraph', () {
    final widgets = psalmPdfWidgets(PsalmParser.parseContent(''), fonts);
    expect(widgets, isEmpty);
  });

  test('a verse number uses the app\'s own font, not package:pdf\'s default',
      () {
    final paragraphs = PsalmParser.parseContent(content);
    final widgets = psalmPdfWidgets(paragraphs, fonts);

    final column = (widgets.first as pw.Padding).child as pw.Column;
    final firstRow = column.children.first as pw.Row;
    final leading = firstRow.children.first as pw.Container;
    final verseNumberText = leading.child as pw.Text;
    final style = (verseNumberText.text as pw.TextSpan).style;

    expect(style?.font, same(fonts.regular));
  });
}
