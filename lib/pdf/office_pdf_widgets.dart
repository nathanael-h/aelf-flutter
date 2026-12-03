import 'package:offline_liturgy/classes/office_elements_class.dart'
    show HymnEntry;
import 'package:offline_liturgy/classes/psalms_class.dart' show Psalm;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/pdf_theme.dart';
import 'package:aelf_flutter/pdf/yaml_text_pdf.dart';
import 'package:aelf_flutter/states/liturgyState.dart' show CanticleLanguage;
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/antiphon_marker_icon.dart'
    show AntiphonMarker;

/// Shared, small PDF widgets used by every office export — the PDF
/// counterparts of the office_common_widgets used on screen. The one visual
/// simplification left from their Flutter originals: no small caps (titles
/// use plain bold instead).

/// A/ antiphon glyph of the LiturgicalSymbols font — see
/// AntiphonMarkerIcon. Always the classic (serif) codepoint: the PDF export
/// doesn't follow the app's classic/modern display toggle (see
/// yaml_text_pdf.dart's own glyphFor(classic: true) calls).
const String _antiphonGlyph = '';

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

/// The A/ marker preceding an antiphon, with its index (if any) as a
/// subscript — the PDF counterpart of AntiphonMarkerIcon. The downward
/// baseline shift AntiphonMarkerIcon gives the subscript isn't reproduced
/// (package:pdf's RichText has no per-span baseline offset); it's just
/// drawn smaller, right after the glyph.
pw.Widget pdfAntiphonMarker(AntiphonMarker marker, PdfFonts fonts) {
  final glyphSize = (pdfBodyFontSize - 1) * 0.85;
  final spans = <pw.InlineSpan>[
    pw.TextSpan(
        text: _antiphonGlyph,
        style: pw.TextStyle(
            font: fonts.symbols, fontSize: glyphSize, color: pdfLiturgicalRed)),
  ];
  final index = marker.index;
  if (index != null) {
    spans.add(pw.TextSpan(
        text: index,
        style: pw.TextStyle(
            font: fonts.bold,
            fontSize: glyphSize * 0.7,
            color: pdfLiturgicalRed)));
  }
  return pw.SizedBox(
      width: pdfBodyFontSize,
      child: pw.RichText(text: pw.TextSpan(children: spans)));
}

/// One antiphon's italic text with its A/ marker in a leading column — the
/// PDF counterpart of AntiphonWidget. [marker] is omitted for antiphons that
/// never carry one on screen (Mass's entrance/communion antiphons — see
/// _MassAntiphonContent).
pw.Widget pdfAntiphonText(String antiphon, PdfFonts fonts,
    {String? reference, AntiphonMarker? marker}) {
  final rows = <pw.Widget>[];
  if (reference != null && reference.isNotEmpty) {
    rows.add(pdfBiblicalReference(reference, fonts));
  }
  final textColumn = pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: yamlTextPdfWidgets(
      YamlTextParser.parseText(antiphon, inTextSymbol: true),
      fonts,
      fontSize: pdfBodyFontSize - 1,
      paragraphSpacing: 4,
    ),
  );
  if (marker == null) {
    rows.add(textColumn);
  } else {
    rows.add(pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pdfAntiphonMarker(marker, fonts),
        pw.SizedBox(width: 4),
        pw.Expanded(child: textColumn),
      ],
    ));
  }
  return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start, children: rows);
}

/// One or several antiphons (e.g. a psalm's or the invitatory's) in a
/// bordered frame, each marked single/A1/A2/A3 depending on how many there
/// are — the PDF counterpart of AntiphonWidget wrapped in AntiphonFrame, as
/// used for everything but the evangelic canticles (see
/// pdfEvangelicAntiphonsFrame) and Mass's entrance/communion/chorus
/// antiphons (their own marker rules — see mass_office_pdf.dart).
List<pw.Widget> pdfAntiphonsFrame(List<String> antiphons, PdfFonts fonts) {
  if (antiphons.isEmpty) return [];
  const markers = [
    AntiphonMarker.first,
    AntiphonMarker.second,
    AntiphonMarker.third
  ];
  return [
    pdfAntiphonFrame([
      for (var i = 0; i < antiphons.length; i++)
        pdfAntiphonText(antiphons[i], fonts,
            marker: antiphons.length == 1 ? AntiphonMarker.single : markers[i]),
    ]),
  ];
}

/// An evangelic canticle's antiphon(s) (Benedictus/Magnificat/Nunc
/// dimittis), keyed by liturgical year ('A'/'B'/'C') or 'antiphon' for the
/// common one — the PDF counterpart of evangelic_canticle_display.dart's
/// _buildAntiphonBlock: year keys get the yearA/B/C marker, several common
/// ones are numbered, a single one is unmarked.
List<pw.Widget> pdfEvangelicAntiphonsFrame(
    Map<String, List<String>> antiphons, PdfFonts fonts) {
  if (antiphons.isEmpty) return [];
  final children = <pw.Widget>[];
  for (final entry in antiphons.entries) {
    final values = entry.value;
    for (var j = 0; j < values.length; j++) {
      if (children.isNotEmpty) children.add(pw.SizedBox(height: 8));
      final AntiphonMarker marker = switch (entry.key) {
        'A' => AntiphonMarker.yearA,
        'B' => AntiphonMarker.yearB,
        'C' => AntiphonMarker.yearC,
        _ => values.length > 1
            ? AntiphonMarker.numbered(j + 1)
            : AntiphonMarker.single,
      };
      children.add(pdfAntiphonText(values[j], fonts, marker: marker));
    }
  }
  return [pdfAntiphonFrame(children)];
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

/// The evangelic canticle (Benedictus/Magnificat/Nunc dimittis) variant to
/// actually export for [language] — the PDF counterpart of
/// evangelic_canticle_display.dart's _displayPsalm. Falls back to [canticle]
/// itself when it has no variant for that language, same as on screen.
/// Choosing Latin renders fine (plain Latin-script text); choosing Greek
/// still hits the font-fidelity gap already documented for Hebrew/Greek
/// (no dedicated font embedded, no GPOS mark positioning) — this only fixes
/// which text is exported, not that separate limitation.
Psalm displayCanticleFor(Psalm canticle, CanticleLanguage language) {
  switch (language) {
    case CanticleLanguage.latin:
      return canticle.latin ?? canticle;
    case CanticleLanguage.greek:
      return canticle.greek ?? canticle;
    case CanticleLanguage.french:
      return canticle;
  }
}

/// The hymn chosen among [hymns] by the office's own hymn selector
/// (HymnSelectorWithTitle's controlled selectedIndex, now lifted to the
/// office's own State — see e.g. _MorningOfficeDisplayState) — null when
/// there are none to choose from. [selectedIndex] is clamped the same
/// defensive way HymnSelectorWithTitle and ReadingChoiceSelector already
/// clamp it on screen, in case the hymn list shrank since it was chosen.
HymnEntry? selectedHymnEntry(List<HymnEntry>? hymns, int selectedIndex) {
  if (hymns == null || hymns.isEmpty) return null;
  return hymns[selectedIndex.clamp(0, hymns.length - 1)];
}
