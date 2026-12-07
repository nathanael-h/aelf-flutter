import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/pdf_theme.dart';
import 'package:aelf_flutter/utils/svg_preprocessor.dart';

/// Scores are drawn at this fraction of their natural size — 25% smaller
/// than PsalmToneWidget's own _svgScale (1.1), since a page is read at
/// arm's length rather than zoomed like the screen.
const double _svgScale = 0.825;

final RegExp _widthAttr = RegExp(r'<svg[^>]*\swidth="([0-9.]+)"');
final RegExp _heightAttr = RegExp(r'<svg[^>]*\sheight="([0-9.]+)"');
final RegExp _viewBoxWidth = RegExp(r'viewBox="[0-9.]+ [0-9.]+ ([0-9.]+)');
final RegExp _viewBoxHeight =
    RegExp(r'viewBox="[0-9.]+ [0-9.]+ [0-9.]+ ([0-9.]+)');

double? _naturalWidth(String svg) {
  final widthMatch = _widthAttr.firstMatch(svg);
  if (widthMatch != null) return double.tryParse(widthMatch.group(1)!);
  final vbMatch = _viewBoxWidth.firstMatch(svg);
  return vbMatch != null ? double.tryParse(vbMatch.group(1)!) : null;
}

double? _naturalHeight(String svg) {
  final heightMatch = _heightAttr.firstMatch(svg);
  if (heightMatch != null) return double.tryParse(heightMatch.group(1)!);
  final vbMatch = _viewBoxHeight.firstMatch(svg);
  return vbMatch != null ? double.tryParse(vbMatch.group(1)!) : null;
}

/// Resolves a score's "Linux Libertine" / substituted "LibertinusSerif" font
/// (see preprocessPsalmSvg) to the already-embedded PDF font — a PDF has no
/// classic/modern display choice, so this always wins over SvgImage's own
/// built-in fallback (Helvetica), which can't render the score's accents.
pw.Font? _toneFont(PdfFonts fonts, String fontFamily, _, String fontWeight) {
  if (fontFamily != 'LibertinusSerif') return null;
  return fontWeight == 'bold' ? fonts.bold : fonts.regular;
}

/// Renders one psalm-tone chant score, preprocessed the same way as
/// PsalmToneWidget does on screen (see svg_preprocessor.dart) — a PDF page
/// has no dark mode, so it always uses the light theme's colours. Scaled by
/// [_svgScale] and capped to [pdfContentWidth] so a wide score never
/// overflows the page.
pw.Widget pdfPsalmTone(String svg, PdfFonts fonts) {
  final processed = preprocessPsalmSvg(
    svg,
    textColor: '#000000',
    serifFont: true,
    redColor: pdfLiturgicalRedHex,
  );

  final naturalWidth = _naturalWidth(processed);
  final naturalHeight = _naturalHeight(processed);
  final width = naturalWidth == null
      ? null
      : (naturalWidth * _svgScale).clamp(0.0, pdfContentWidth);
  final height =
      (width == null || naturalWidth == null || naturalHeight == null)
          ? null
          : naturalHeight * (width / naturalWidth);

  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 6),
    child: pw.Align(
      alignment: pw.Alignment.centerLeft,
      child: pw.SvgImage(
        svg: processed,
        width: width,
        height: height,
        fit: pw.BoxFit.contain,
        customFontLookup: (family, style, weight) =>
            _toneFont(fonts, family, style, weight),
      ),
    ),
  );
}

/// One score per entry of [svgData], stacked — PsalmToneWidget's own
/// multi-score PageView has no PDF equivalent, since paper has no paging.
List<pw.Widget> pdfPsalmTones(List<String>? svgData, PdfFonts fonts) {
  if (svgData == null || svgData.isEmpty) return const [];
  return [for (final svg in svgData) pdfPsalmTone(svg, fonts)];
}
