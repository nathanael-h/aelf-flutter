import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/pdf/pdf_theme.dart';

/// Keeps [block] on one page rather than letting a page break fall in the
/// middle of it — but only while that's worth doing: a block taller than
/// half a page is left free to split like any other pw.Column, since it's
/// going to span pages regardless of where it starts, and moving it whole
/// would only waste whatever's left of the previous page for nothing.
///
/// Every pw.Column already spans page breaks by default (Flex.canSpan is
/// true for a vertical direction) — that's what lets a long psalm or
/// reading flow across pages at all. This measures [block]'s own natural
/// height once (against the real content width, so wrapping matches) and
/// wraps it in a pw.Inseparable with a fixed canSpan decided from that —
/// fixed, and not derived from the widget's own mutable layout box like a
/// first attempt at this did: pw.MultiPage reads canSpan more than once
/// over a block's lifetime (while laying it out, and again in a later
/// post-processing pass), and a widget's box is overwritten by every
/// layout() call in between (including, for a block that does span, the
/// much shorter "remaining tail" on its last page) — a canSpan that
/// followed the box's current value could flip mid-way and crash
/// pw.MultiPage's post-processing on a null-checked context it expected
/// to be there.
pw.Widget pdfKeepBlockTogether(pw.Widget block) {
  final height = pw.Widget.measure(
    block,
    context: _measurementContext(),
    constraints: pw.BoxConstraints(maxWidth: pdfContentWidth),
  ).y;
  return pw.Inseparable(canSpan: height > pdfContentHeight / 2, child: block);
}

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
