import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/pdf/pdf_theme.dart';

/// A title, marked so that [pdfWithPageBreaks] may start a page before it.
class PdfTitle extends pw.StatelessWidget {
  PdfTitle(this.child);

  final pw.Widget child;

  @override
  pw.Widget build(pw.Context context) => child;
}

/// [content], with a page break before any title falling in the last quarter
/// of its page — before the first one only when titles follow each other, so
/// that they stay together. The rest of the text flows freely.
List<pw.Widget> pdfWithPageBreaks(List<pw.Widget> content) => [
      for (var i = 0; i < content.length; i++) ...[
        if (i > 0 && content[i] is PdfTitle && content[i - 1] is! PdfTitle)
          pw.NewPage(freeSpace: pdfContentHeight / 4),
        content[i],
      ],
    ];

/// The width [widget] takes when nothing makes it wrap.
double pdfNaturalWidth(pw.Widget widget) => pw.Widget.measure(
      widget,
      context: _measurementContext(),
      constraints: const pw.BoxConstraints(maxWidth: 100000),
    ).x;

/// A throwaway page/canvas, never added to any real output document, used
/// only to give measure() a document context to resolve fonts against.
/// Built once and reused: the measurement itself doesn't depend on which
/// office is exporting, and layout() (unlike paint()) never actually draws
/// to the canvas.
pw.Context? _context;

pw.Context _measurementContext() {
  var context = _context;
  if (context == null) {
    final document = PdfDocument();
    final page = PdfPage(document, pageFormat: PdfPageFormat.a4);
    context =
        pw.Context(document: document, page: page, canvas: page.getGraphics())
            .inheritFromAll(<pw.Inherited>[pw.ThemeData.base()]);
    _context = context;
  }
  return context;
}
