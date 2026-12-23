import 'package:aelf_flutter/utils/divine_name.dart';
import 'package:aelf_flutter/utils/small_caps.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/pdf_theme.dart';

/// Mirrors YamlTextParser's own symbol regex (private to that file), built
/// from its public constants so the two stay in sync.
final RegExp _symbolRegex = RegExp(
    '(${YamlTextParser.responsePattern}|${YamlTextParser.versicleGlyph}|\\+|/|\\*)');

/// PDF counterpart of YamlTextWidget: renders the paragraphs
/// YamlTextParser.parseText() already produced — the same parsed structure
/// used on screen — with package:pdf widgets instead of Flutter ones, so the
/// two renderers never re-derive formatting independently.
List<pw.Widget> yamlTextPdfWidgets(
  List<YamlTextParagraph> paragraphs,
  PdfFonts fonts, {
  double fontSize = pdfBodyFontSize,
  double paragraphSpacing = pdfParagraphSpacing,
  pw.TextAlign textAlign = pw.TextAlign.left,
  PdfColor? redColor,
  bool useSymbolColumn = false,
}) {
  final red = redColor ?? pdfLiturgicalRed;
  final hasAnyLeadingSymbol =
      paragraphs.any((p) => p.lines.any((l) => l.leadingSymbol != null));
  final symbolColumn = useSymbolColumn || hasAnyLeadingSymbol;

  final widgets = <pw.Widget>[];
  for (var i = 0; i < paragraphs.length; i++) {
    widgets.add(pw.Padding(
      padding: pw.EdgeInsets.only(
          bottom: i < paragraphs.length - 1 ? paragraphSpacing : 0),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: paragraphs[i]
            .lines
            .map((line) =>
                _buildLine(line, fonts, fontSize, textAlign, red, symbolColumn))
            .toList(),
      ),
    ));
  }
  return widgets;
}

pw.Widget _buildLine(YamlTextLine line, PdfFonts fonts, double fontSize,
    pw.TextAlign textAlign, PdfColor red, bool symbolColumn) {
  final spans = [
    for (final segment in line.segments)
      _segmentSpan(segment, fonts, fontSize, red),
  ];
  final textWidget = pw.Padding(
    padding: pw.EdgeInsets.only(left: fontSize * 1.5 * line.indentLevel),
    child: pw.RichText(
      text: pw.TextSpan(children: spans),
      textAlign: textAlign,
    ),
  );

  if (!symbolColumn) return textWidget;

  final symbol = line.leadingSymbol;
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(
        width: fontSize + 10,
        child: symbol == null
            ? pw.SizedBox()
            : pw.RichText(
                text: pdfSymbolSpan(symbol, fonts, fontSize * 0.85, red),
              ),
      ),
      pw.Expanded(child: textWidget),
    ],
  );
}

pw.InlineSpan _segmentSpan(YamlTextSegment segment, PdfFonts fonts,
    double baseFontSize, PdfColor red) {
  if (segment.isSuperscript) {
    return pw.TextSpan(
      text: segment.text,
      style: pw.TextStyle(font: fonts.regular, fontSize: baseFontSize * 0.65),
    );
  }

  final isRubric = segment.isRubric;
  final fontSize = isRubric
      ? baseFontSize - 2
      : (segment.isInitial ? baseFontSize * 1.6 : baseFontSize);
  final color = isRubric || segment.isInitial ? red : PdfColors.black;
  final italic = isRubric || segment.isItalic;
  final font = italic ? fonts.italic : fonts.regular;
  final style = pw.TextStyle(font: font, fontSize: fontSize, color: color);

  final parts = segment.text.split(_symbolRegex);
  final matches = _symbolRegex.allMatches(segment.text).toList();
  final children = <pw.InlineSpan>[];
  for (var i = 0; i < parts.length; i++) {
    if (parts[i].isNotEmpty) {
      if (segment.isDivineNameTail) {
        children.add(pw.TextSpan(
          text: parts[i],
          style: style.copyWith(fontSize: fontSize * smallCapsRatio),
        ));
      } else {
        children.addAll(pdfDivineNameSpans(parts[i], style));
      }
    }
    if (i < matches.length) {
      children.add(
          pdfSymbolSpan(matches[i].group(0)!, fonts, fontSize * 0.85, red));
    }
  }
  return pw.TextSpan(children: children);
}

/// Keep the full capital and its smaller capitals on the same PDF line,
/// even though the PDF library may wrap between differently sized spans.
List<pw.InlineSpan> pdfDivineNameSpans(String text, pw.TextStyle style) {
  final spans = <pw.InlineSpan>[];
  var offset = 0;
  for (final match in divineNameMatches(text)) {
    if (match.start > offset) {
      spans.add(
        pw.TextSpan(text: text.substring(offset, match.start), style: style),
      );
    }
    // Keep directly attached punctuation with the name as well.
    final punctuation = RegExp(r'^[,.;:!?»]+')
            .firstMatch(text.substring(match.end))
            ?.group(0) ??
        '';
    spans.add(
      pw.WidgetSpan(
        style: style,
        child: pw.RichText(
          softWrap: false,
          tightBounds: true,
          text: pw.TextSpan(
            style: style,
            children: [
              const pw.TextSpan(text: 'S'),
              pw.TextSpan(
                text: 'EIGNEUR',
                style: style.copyWith(
                  fontSize: (style.fontSize ?? 16) * smallCapsRatio,
                ),
              ),
              if (punctuation.isNotEmpty) pw.TextSpan(text: punctuation),
            ],
          ),
        ),
      ),
    );
    offset = match.end + punctuation.length;
  }
  if (offset < text.length) {
    spans.add(pw.TextSpan(text: text.substring(offset), style: style));
  }
  return spans;
}

/// A liturgical-symbol glyph (R/, V/, *, +), drawn with the LiturgicalSymbols
/// font — see YamlTextParser.glyphFor, reused here so both renderers agree
/// on which character represents which symbol. As on screen, a number
/// following R/ (R/1, R/2...) is a subscript, in the text font.
pw.InlineSpan pdfSymbolSpan(
    String symbol, PdfFonts fonts, double fontSize, PdfColor red) {
  if (symbol == '/') {
    return pw.TextSpan(
      text: '/',
      style: pw.TextStyle(font: fonts.regular, fontSize: fontSize, color: red),
    );
  }
  final isNumberedResponse = symbol.startsWith(YamlTextParser.responseGlyph) &&
      symbol.length > YamlTextParser.responseGlyph.length;
  final glyph = YamlTextParser.glyphFor(
      isNumberedResponse ? YamlTextParser.responseGlyph : symbol,
      classic: true);
  return pw.TextSpan(
    text: glyph,
    style: pw.TextStyle(font: fonts.symbols, fontSize: fontSize, color: red),
    children: [
      if (isNumberedResponse)
        pw.TextSpan(
          text: symbol.substring(YamlTextParser.responseGlyph.length),
          baseline: -fontSize * 0.15,
          style: pw.TextStyle(
              font: fonts.regular, fontSize: fontSize * 0.7, color: red),
        ),
    ],
  );
}
