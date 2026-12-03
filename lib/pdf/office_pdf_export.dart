import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:aelf_flutter/pdf/pdf_theme.dart';

/// The office's title for this day, e.g. "Vêpres du 3 décembre 2026" — used
/// both as the exported PDF's own title metadata (most viewers show this in
/// their window/tab title instead of the filename) and, as-is, for the
/// shared file's own name. [officeName] is the office's plain, fixed name
/// ("Vêpres", "Laudes", "Complies", "Office des lectures", "Messe", or the
/// current hour for the middle-of-day offices) — never a celebration's own
/// title, which the PDF's own header already carries.
String officePdfTitle(String officeName, DateTime date) =>
    '$officeName du ${DateFormat.yMMMMd('fr_FR').format(date)}';

/// Builds a PDF document's bytes from an office's assembled content (see
/// buildMorningOfficeContent / buildMassOfficeContent). A high [maxPages]
/// avoids silently truncating a long office — pw.MultiPage defaults to 20.
/// [title] becomes the document's own title metadata (see [officePdfTitle]).
Future<Uint8List> buildOfficePdfBytes(List<pw.Widget> content,
    {String? title}) {
  final doc = pw.Document(title: title);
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

/// Shares an office's PDF through the OS share sheet. [title] (see
/// [officePdfTitle]) becomes both the PDF's own title metadata and, with
/// ".pdf" appended, the shared file's name.
Future<void> shareOfficePdf(List<pw.Widget> content, String title) async {
  final bytes = await buildOfficePdfBytes(content, title: title);
  await Printing.sharePdf(bytes: bytes, filename: '$title.pdf');
}
