import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:aelf_flutter/pdf/pdf_theme.dart';

/// Builds a PDF document's bytes from an office's assembled content (see
/// buildMorningOfficeContent / buildMassOfficeContent). A high [maxPages]
/// avoids silently truncating a long office — pw.MultiPage defaults to 20.
Future<Uint8List> buildOfficePdfBytes(List<pw.Widget> content) {
  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: pdfPageMargin,
      maxPages: 500,
      build: (context) => content,
    ),
  );
  return doc.save();
}

/// Shares an office's PDF through the OS share sheet.
Future<void> shareOfficePdf(List<pw.Widget> content, String filename) async {
  final bytes = await buildOfficePdfBytes(content);
  await Printing.sharePdf(bytes: bytes, filename: filename);
}
