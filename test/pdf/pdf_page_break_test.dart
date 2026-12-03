import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/pdf/pdf_page_break.dart';
import 'package:aelf_flutter/pdf/pdf_theme.dart';

/// pdfKeepBlockTogether moves a block whole to a fresh page instead of
/// letting a page break fall in the middle of it — but only up to half a
/// page long; a longer block is left to span like any other pw.Column
/// (see its own doc). These test the canSpan decision directly (on a
/// pw.Column child, whose own canSpan is always true, so the wrapper's
/// canSpan purely reflects pdfKeepBlockTogether's decision) and a real
/// pw.Document round-trip forcing an actual page break.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  pw.Widget tallColumn(int lines) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [for (var i = 0; i < lines; i++) pw.Text('Ligne $i.')]);

  test('a short block does not span — it moves whole to a fresh page', () {
    final wrapped = pdfKeepBlockTogether(tallColumn(2)) as pw.Inseparable;
    expect(wrapped.canSpan, isFalse);
  });

  test('a block longer than half a page spans like an ordinary column', () {
    // ~16pt body text per line comfortably clears half of pdfContentHeight
    // (a4 minus margins, ~695pt) well before 80 lines.
    final wrapped = pdfKeepBlockTogether(tallColumn(80)) as pw.Inseparable;
    expect(wrapped.canSpan, isTrue);
  });

  test(
      'a short block right at a page boundary moves whole to the next '
      'page instead of crashing or being cut (real pw.Document round-trip)',
      () async {
    // Filler just under a full page, then a short block: without
    // pdfKeepBlockTogether this would start near the bottom and get cut by
    // the page break. An earlier, unstable version of this (deriving
    // canSpan from the child's own mutable layout box, re-read by
    // pw.MultiPage more than once over the block's lifetime) crashed in
    // pw.MultiPage's post-processing pass on a null-checked context it
    // expected to still be there.
    final filler = tallColumn(38);
    final block = pdfKeepBlockTogether(tallColumn(2));
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
        margin: pdfPageMargin, build: (context) => [filler, block]));
    expect(doc.save(), completes);
  });
}
