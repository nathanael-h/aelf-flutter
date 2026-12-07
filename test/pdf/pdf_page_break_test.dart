import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/pdf/pdf_page_break.dart';
import 'package:aelf_flutter/pdf/pdf_theme.dart';

/// pdfWithPageBreaks starts a new page before a title falling in the last
/// quarter of its page, and leaves the rest of the text to flow.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  pw.Widget block(double height) => pw.SizedBox(height: height, width: 10);

  Future<int> pageCount(List<pw.Widget> content) async {
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
        margin: pdfPageMargin, build: (context) => pdfWithPageBreaks(content)));
    await doc.save();
    return doc.document.pdfPageList.pages.length;
  }

  test('a title in the last quarter of the page starts a new one', () async {
    expect(
        await pageCount([block(pdfContentHeight * 0.8), PdfTitle(block(20))]),
        2);
  });

  test('a title higher up stays on its page', () async {
    expect(
        await pageCount([block(pdfContentHeight * 0.7), PdfTitle(block(20))]),
        1);
  });

  test('text alone fills the last quarter', () async {
    expect(await pageCount([block(pdfContentHeight * 0.8), block(20)]), 1);
  });

  test('no break between two titles in a row', () {
    final content = pdfWithPageBreaks(
        [block(10), PdfTitle(block(20)), PdfTitle(block(20))]);
    expect(content.whereType<pw.NewPage>(), hasLength(1));
    expect(content[1], isA<pw.NewPage>());
  });
}
