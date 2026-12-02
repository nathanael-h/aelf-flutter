import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/pdf_theme.dart';
import 'package:aelf_flutter/pdf/yaml_text_pdf.dart';

/// Shared, small PDF widgets used by every office export — the PDF
/// counterparts of the office_common_widgets used on screen. Visual
/// simplifications from their Flutter originals: no small caps (titles use
/// plain bold instead), and antiphon markers (A., A1., A2.) are dropped as
/// purely decorative.

/// Same mapping as lib/utils/liturgical_colors.dart's getLiturgicalColor,
/// using the same Material color values.
PdfColor pdfLiturgicalColorFor(String? colorName) {
  switch ((colorName ?? '').toLowerCase()) {
    case 'white':
      return PdfColors.white;
    case 'red':
      return PdfColor.fromInt(0xFFD32F2F);
    case 'green':
      return PdfColor.fromInt(0xFF388E3C);
    case 'violet':
      return PdfColor.fromInt(0xFF7B1FA2);
    case 'rose':
    case 'pink':
      return PdfColor.fromInt(0xFFF06292);
    case 'gold':
    case 'yellow':
      return PdfColor.fromInt(0xFFFFA000);
    case 'black':
      return PdfColors.black;
    default:
      return PdfColors.grey;
  }
}

/// A section title, as LiturgyPartTitle renders it (bold, in the liturgical
/// red) — small caps aside, no font for those is embedded.
pw.Widget pdfSectionTitle(String? text, PdfFonts fonts,
    {bool topSpace = true}) {
  if (text == null || text.isEmpty) return pw.SizedBox();
  return pw.Padding(
    padding: pw.EdgeInsets.only(top: topSpace ? 16 : 0, bottom: 4),
    child: pw.Text(
      text,
      style: pw.TextStyle(
          font: fonts.bold,
          fontSize: pdfTitleFontSize,
          color: pdfLiturgicalRed),
    ),
  );
}

/// A smaller sub-title, as LiturgyContentTitle renders it — used for an item
/// picked among several alternatives (e.g. one of several proposed psalms).
pw.Widget pdfContentTitle(String text, PdfFonts fonts) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Container(
          width: 6,
          height: 6,
          margin: const pw.EdgeInsets.only(right: 6),
          color: pdfLiturgicalRed,
        ),
        pw.Expanded(
          child: pw.Text(text,
              style: pw.TextStyle(font: fonts.bold, fontSize: pdfBodyFontSize)),
        ),
      ],
    ),
  );
}

/// The office's header: title, liturgical-colour bar, rank/type label and
/// optional celebration description box — the PDF counterpart of
/// OfficeHeaderDisplay.
pw.Widget pdfOfficeHeader({
  required String? title,
  required String? liturgicalColor,
  required String? typeLabel,
  required String? additionalInfo,
  required String? celebrationDescription,
  required PdfFonts fonts,
}) {
  final children = <pw.Widget>[
    pw.Center(
      child: pw.Text(
        title ?? '',
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
            font: fonts.bold,
            fontSize: pdfOfficeTitleFontSize,
            color: pdfLiturgicalRed),
      ),
    ),
    pw.SizedBox(height: 8),
  ];
  if (liturgicalColor != null && liturgicalColor.isNotEmpty) {
    children.add(pw.Container(
      width: double.infinity,
      height: 4,
      margin: const pw.EdgeInsets.only(bottom: 6),
      decoration: pw.BoxDecoration(
        color: pdfLiturgicalColorFor(liturgicalColor),
        borderRadius: pw.BorderRadius.circular(2),
      ),
    ));
  }
  if (additionalInfo != null && additionalInfo.isNotEmpty) {
    children.add(pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Text(additionalInfo,
          style: pw.TextStyle(
              font: fonts.italic,
              fontSize: pdfSmallFontSize,
              color: PdfColors.grey700)),
    ));
  }
  if (typeLabel != null && typeLabel.isNotEmpty) {
    children.add(pw.Center(
      child: pw.Text(typeLabel,
          style: pw.TextStyle(
              font: fonts.italic,
              fontSize: pdfBodyFontSize,
              color: PdfColors.grey700)),
    ));
  }
  if (celebrationDescription != null && celebrationDescription.isNotEmpty) {
    children.add(pw.SizedBox(height: 6));
    children.add(pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: yamlTextPdfWidgets(
            YamlTextParser.parseText(celebrationDescription), fonts,
            fontSize: pdfBodyFontSize - 2),
      ),
    ));
  }
  children.add(pw.SizedBox(height: 10));
  return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: children);
}

/// A bordered box holding one or several antiphons/chorus lines — the PDF
/// counterpart of AntiphonFrame.
pw.Widget pdfAntiphonFrame(List<pw.Widget> children) {
  return pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.all(8),
    margin: const pw.EdgeInsets.symmetric(vertical: 4),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: PdfColors.grey400),
      borderRadius: pw.BorderRadius.circular(6),
    ),
    child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start, children: children),
  );
}

/// One antiphon's italic text, as AntiphonWidget renders it (its decorative
/// A1/A2/A3 marker is dropped — see file doc).
pw.Widget pdfAntiphonText(String antiphon, PdfFonts fonts,
    {String? reference}) {
  final children = <pw.Widget>[];
  if (reference != null && reference.isNotEmpty) {
    children.add(pdfBiblicalReference(reference, fonts));
  }
  children.addAll(yamlTextPdfWidgets(
    YamlTextParser.parseText(antiphon, inTextSymbol: true),
    fonts,
    fontSize: pdfBodyFontSize - 1,
    paragraphSpacing: 4,
  ));
  return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start, children: children);
}

/// A biblical reference, right-aligned under its text — the PDF counterpart
/// of BiblicalReferenceButton.
pw.Widget pdfBiblicalReference(String reference, PdfFonts fonts) {
  return pw.Align(
    alignment: pw.Alignment.centerRight,
    child: pw.Text(reference,
        style: pw.TextStyle(
            font: fonts.italic,
            fontSize: pdfSmallFontSize,
            color: PdfColors.grey700)),
  );
}

/// A list of oration texts, alternatives separated by "ou" — the PDF
/// counterpart of buildOrationWidgets.
List<pw.Widget> pdfOrations(
  List<String>? orations,
  PdfFonts fonts, {
  pw.TextAlign textAlign = pw.TextAlign.justify,
}) {
  if (orations == null || orations.isEmpty) return [];
  final widgets = <pw.Widget>[];
  for (var i = 0; i < orations.length; i++) {
    if (i > 0) {
      widgets.add(pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 8),
        child: pw.Text('ou',
            style: pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize)),
      ));
    }
    widgets.addAll(yamlTextPdfWidgets(
        YamlTextParser.parseText(orations[i]), fonts,
        textAlign: textAlign));
  }
  return widgets;
}
