import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/parsers/psalm_parser.dart';
import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/pdf_theme.dart';
import 'package:aelf_flutter/pdf/yaml_text_pdf.dart';

/// Same symbol set as BibleVerseId/PsalmWidget render inline (R/, V/, *, +).
final RegExp _psalmSymbolRegex = RegExp(
    '(${YamlTextParser.responsePattern}|${YamlTextParser.versicleGlyph}|\\*|\\+)');

/// PDF counterpart of PsalmWidget: renders the paragraphs
/// PsalmParser.parseContent() already produced — verse numbers included —
/// with package:pdf widgets instead of Flutter ones.
List<pw.Widget> psalmPdfWidgets(
  List<PsalmParagraph> paragraphs,
  PdfFonts fonts, {
  double fontSize = pdfBodyFontSize,
  double paragraphSpacing = pdfParagraphSpacing,
  PdfColor? symbolColor,
}) {
  final symColor = symbolColor ?? pdfLiturgicalRed;
  final widgets = <pw.Widget>[];
  for (var i = 0; i < paragraphs.length; i++) {
    final lineWidgets = <pw.Widget>[];
    for (final verse in paragraphs[i].verses) {
      for (var l = 0; l < verse.lines.length; l++) {
        final isFirstLine = l == 0;
        final leading = isFirstLine && verse.number != null
            ? _verseNumber(verse.number!, fontSize, symColor, fonts.regular)
            : pw.SizedBox(width: fontSize + 10);
        lineWidgets.add(pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            leading,
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.only(right: 10),
                child: _lineText(verse.lines[l], fonts, fontSize, symColor),
              ),
            ),
          ],
        ));
      }
    }
    widgets.add(pw.Padding(
      padding: pw.EdgeInsets.only(
          bottom: i < paragraphs.length - 1 ? paragraphSpacing : 0),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: lineWidgets,
      ),
    ));
  }
  return widgets;
}

pw.Widget _verseNumber(
    String id, double fontSize, PdfColor color, pw.Font font) {
  return pw.Container(
    width: fontSize + 10,
    alignment: pw.Alignment.topRight,
    padding: const pw.EdgeInsets.only(right: 5),
    child: pw.Text(
      id,
      style: pw.TextStyle(font: font, fontSize: fontSize * 0.625, color: color),
    ),
  );
}

pw.Widget _lineText(
    TextLine line, PdfFonts fonts, double fontSize, PdfColor symbolColor) {
  final spans = <pw.InlineSpan>[];
  for (final segment in line.segments) {
    final font = segment.isItalic ? fonts.italic : fonts.regular;
    final decoration =
        segment.isUnderlined ? pw.TextDecoration.underline : null;
    final style =
        pw.TextStyle(font: font, fontSize: fontSize, decoration: decoration);

    // PsalmParser leaves R/ and V/ as typed, PsalmWidget turns them into
    // their glyphs at display time
    final text = segment.text
        .replaceAll('R/', YamlTextParser.responseGlyph)
        .replaceAll('V/', YamlTextParser.versicleGlyph);
    final parts = text.split(_psalmSymbolRegex);
    final matches = _psalmSymbolRegex.allMatches(text).toList();
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) {
        spans.add(pw.TextSpan(text: parts[i], style: style));
      }
      if (i < matches.length) {
        spans.add(pdfSymbolSpan(
            matches[i].group(0)!, fonts, fontSize * 0.85, symbolColor));
      }
    }
  }
  final textWidget = pw.RichText(text: pw.TextSpan(children: spans));
  if (line.indentLevel == 0) return textWidget;
  return pw.Padding(
    padding: pw.EdgeInsets.only(left: fontSize * 1.5 * line.indentLevel),
    child: textWidget,
  );
}
