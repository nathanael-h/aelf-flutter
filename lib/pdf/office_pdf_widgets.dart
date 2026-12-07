import 'dart:math' as math;

import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:offline_liturgy/classes/office_elements_class.dart'
    show HymnEntry, PsalmEntry, Reading;
import 'package:offline_liturgy/classes/psalms_class.dart' show Psalm;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/utils/small_caps.dart';
import 'package:aelf_flutter/parsers/psalm_parser.dart';
import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/pdf_page_break.dart';
import 'package:aelf_flutter/pdf/pdf_theme.dart';
import 'package:aelf_flutter/pdf/psalm_pdf.dart';
import 'package:aelf_flutter/pdf/psalm_tone_pdf.dart';
import 'package:aelf_flutter/pdf/yaml_text_pdf.dart';
import 'package:aelf_flutter/states/liturgyState.dart' show CanticleLanguage;
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/antiphon_marker_icon.dart'
    show AntiphonMarker;
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart'
    show getPsalmDisplayTitle;

/// Shared, small PDF widgets used by every office export — the PDF
/// counterparts of the office_common_widgets used on screen.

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

/// [text] in synthesized small capitals (see smallCapsRuns): package:pdf
/// doesn't apply a font's own `smcp` feature. The lines are cut here,
/// between words: package:pdf would also wrap between two spans, so between
/// a word's capital and the rest of it.
pw.Widget _pdfSmallCapsText(String text, pw.TextStyle style,
    {bool centered = false}) {
  final smallStyle = style.copyWith(fontSize: style.fontSize! * smallCapsRatio);
  pw.Widget line(String content) => pw.RichText(
        text: pw.TextSpan(style: style, children: [
          for (final run in smallCapsRuns(content))
            pw.TextSpan(text: run.text, style: run.small ? smallStyle : null),
        ]),
      );

  final lines = <String>[];
  for (final word in text.split(' ')) {
    final longer = lines.isEmpty ? word : '${lines.last} $word';
    if (lines.isEmpty) {
      lines.add(word);
    } else if (pdfNaturalWidth(line(longer)) <= pdfContentWidth) {
      lines.last = longer;
    } else {
      lines.add(word);
    }
  }

  return pw.Column(
    mainAxisSize: pw.MainAxisSize.min,
    crossAxisAlignment:
        centered ? pw.CrossAxisAlignment.center : pw.CrossAxisAlignment.start,
    children: [for (final content in lines) line(content)],
  );
}

/// A section title, as LiturgyPartTitle renders it (bold small capitals, in
/// the liturgical red).
pw.Widget pdfSectionTitle(String? text, PdfFonts fonts,
    {bool topSpace = true}) {
  if (text == null || text.isEmpty) return pw.SizedBox();
  return pw.Padding(
    padding: pw.EdgeInsets.only(top: topSpace ? 16 : 0, bottom: 4),
    child: _pdfSmallCapsText(
      text,
      pw.TextStyle(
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
      child: _pdfSmallCapsText(
        title ?? '',
        pw.TextStyle(
            font: fonts.bold,
            fontSize: pdfOfficeTitleFontSize,
            color: pdfLiturgicalRed),
        centered: true,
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

/// Light ornament of two short hairlines flanking a small diamond, the PDF
/// counterpart of AntiphonSeparator (antiphon_frame.dart):
/// ───── ◆ ─────
pw.Widget _pdfAntiphonSeparator() {
  const lineWidth = 25.0;
  const lineThickness = 0.7;
  const diamondSize = 4.0;
  const diamondGap = 6.0;
  final color = PdfColor(pdfLiturgicalRed.red, pdfLiturgicalRed.green,
      pdfLiturgicalRed.blue, 0.65);
  // Two separate Containers: every pw.Widget carries its own layout box as
  // a mutable field, so reusing one instance twice would make both copies
  // paint at whichever position was laid out last (here, the one after the
  // diamond) — the before one silently never shows.
  pw.Widget line() =>
      pw.Container(width: lineWidth, height: lineThickness, color: color);
  return pw.Center(
    child: pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        line(),
        pw.SizedBox(width: diamondGap),
        pw.Transform.rotate(
          angle: math.pi / 4,
          child: pw.Container(
              width: diamondSize, height: diamondSize, color: color),
        ),
        pw.SizedBox(width: diamondGap),
        line(),
      ],
    ),
  );
}

/// One or several antiphons/chorus lines framed by an [_pdfAntiphonSeparator]
/// above and below — the PDF counterpart of AntiphonFrame. A bit more room
/// is left below the closing separator than above the opening one, so the
/// block doesn't crowd whatever follows. Kept on one page unless it's
/// itself more than half a page long (see pdfKeepBlockTogether).
pw.Widget pdfAntiphonFrame(List<pw.Widget> children) {
  const gap = 4.0;
  const bottomGap = 10.0;
  return pdfKeepBlockTogether(pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      _pdfAntiphonSeparator(),
      pw.SizedBox(height: gap),
      pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start, children: children),
      pw.SizedBox(height: gap),
      _pdfAntiphonSeparator(),
      pw.SizedBox(height: bottomGap),
    ],
  ));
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
    if (i > 0) widgets.add(pdfOrSeparator(fonts));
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

/// A note shown in italic body text — e.g. "Pas d'hymne" when an office has
/// none to display, the PDF counterpart of the small italic fallback texts
/// shown on screen in the same situations.
pw.Widget pdfItalicNote(String text, PdfFonts fonts) => pw.Text(text,
    style: pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize));

/// A short italic subtitle under a title (a reading's headline) — padded
/// the same way wherever one is shown.
pw.Widget pdfSubtitle(String text, PdfFonts fonts) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 2, bottom: 4),
      child: pw.Text(text,
          style:
              pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize - 1)),
    );

/// The "ou" separator between alternative texts (orations, readings,
/// antiphons) — the same look wherever alternatives are offered.
pw.Widget pdfOrSeparator(PdfFonts fonts) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 8),
      child: pw.Text('ou',
          style: pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize)),
    );

/// The office's introduction: a section title, then the Lent/Holy-Week or
/// ordinary intro text — shared by every office except Lauds, whose
/// introduction leads into the invitatory instead (see
/// morning_office_pdf.dart).
List<pw.Widget> pdfIntroductionSection(String? liturgicalTime, PdfFonts fonts) {
  return [
    pdfSectionTitle(liturgyLabels['introduction'], fonts),
    ...yamlTextPdfWidgets(
        YamlTextParser.parseText(isLentOrHolyWeek(liturgicalTime)
            ? (liturgyLabels['officeIntroductionLent'] ?? '')
            : (liturgyLabels['officeIntroduction'] ?? '')),
        fonts,
        useSymbolColumn: true),
  ];
}

/// A hymn chosen among several on screen (HymnSelectorWithTitle, now
/// controlled — see [selectedHymnEntry]): a section title, then its content
/// or the "no hymn" fallback. [sectionTitle]/[noHymnLabel] default to the
/// generic hymn wording; Compline's closing Marial hymn passes its own.
/// Kept on one page unless it's itself more than half a page long (see
/// pdfKeepBlockTogether) — the title alone shouldn't be stranded at a
/// page's bottom with the hymn's own text starting on the next one.
pw.Widget pdfHymnSection(
  List<HymnEntry>? hymns,
  int selectedIndex,
  PdfFonts fonts, {
  String? sectionTitle,
  String? noHymnLabel,
}) {
  final content = selectedHymnEntry(hymns, selectedIndex)?.hymnData?.content;
  return pdfKeepBlockTogether(pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pdfSectionTitle(
          sectionTitle ?? liturgyLabels['hymns'] ?? 'Hymnes', fonts),
      if (content != null)
        ...yamlTextPdfWidgets(YamlTextParser.parseText(content), fonts,
            useSymbolColumn: true)
      else
        pdfItalicNote(
            noHymnLabel ?? liturgyLabels['no-hymn'] ?? "Pas d'hymne", fonts),
    ],
  ));
}

/// The short reading and its responsory — the "Parole de Dieu"/Répons pair
/// shared by every hour and Compline. [responsoryFallback] is shown when
/// there's no responsory text; Compline, unlike the others, shows nothing
/// rather than a "no responsory" label (see compline_office_pdf.dart). Kept
/// on one page unless it's itself more than half a page long (see
/// pdfKeepBlockTogether).
pw.Widget pdfReadingAndResponsorySection(
  Reading? reading,
  String? responsory,
  PdfFonts fonts, {
  String? responsoryFallback,
}) {
  final widgets = <pw.Widget>[
    pdfSectionTitle(liturgyLabels['word_of_god'] ?? 'Parole de Dieu', fonts),
  ];
  if ((reading?.biblicalReference ?? '').isNotEmpty) {
    widgets.add(pdfBiblicalReference(reading!.biblicalReference!, fonts));
  }
  if ((reading?.content ?? '').isNotEmpty) {
    widgets.addAll(
        yamlTextPdfWidgets(YamlTextParser.parseText(reading!.content!), fonts));
  }
  widgets.add(pdfSectionTitle(liturgyLabels['responsory'] ?? 'Répons', fonts));
  widgets.addAll(yamlTextPdfWidgets(
      YamlTextParser.parseText(responsory ?? responsoryFallback ?? ''), fonts,
      useSymbolColumn: true));
  return pdfKeepBlockTogether(pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start, children: widgets));
}

/// The office's final oration, then its blessing text (looked up by
/// [blessingContentKey], e.g. 'officeBenediction'/'shortBlessing'/
/// 'complineConclusion') — shared by every hour. [blessingFallback]
/// defaults to [blessingContentKey] itself, like every caller but Compline,
/// which falls back to nothing (see compline_office_pdf.dart). Kept on one
/// page unless it's itself more than half a page long (see
/// pdfKeepBlockTogether).
pw.Widget pdfOrationAndBlessingSection(
  List<String>? orations,
  String blessingContentKey,
  PdfFonts fonts, {
  String? blessingFallback,
}) {
  return pdfKeepBlockTogether(pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pdfSectionTitle(liturgyLabels['oration'] ?? 'Oraison', fonts),
      ...pdfOrations(orations, fonts),
      pdfSectionTitle(liturgyLabels['blessing'] ?? 'Bénédiction', fonts),
      ...yamlTextPdfWidgets(
          YamlTextParser.parseText(liturgyLabels[blessingContentKey] ??
              (blessingFallback ?? blessingContentKey)),
          fonts,
          useSymbolColumn: true),
    ],
  ));
}

/// The evangelic canticle (Benedictus/Magnificat/Nunc dimittis): title,
/// reference, antiphons before and after, its chant-tone score (when
/// [svgData] is given — Compline has none, unlike Lauds/Vespers, see
/// compline_office_pdf.dart) and its text in [canticleLanguage].
/// [fallbackTitle] is used only while there's no canticle to pick a title
/// from; Compline passes its own ('Cantique de Siméon'), the others the
/// generic 'Cantique'. Kept on one page unless it's itself more than half
/// a page long (see pdfKeepBlockTogether).
pw.Widget pdfEvangelicCanticleSection(
  Psalm? rawCanticle,
  CanticleLanguage canticleLanguage,
  Map<String, List<String>> antiphons,
  PdfFonts fonts, {
  List<String>? svgData,
  String? fallbackTitle,
}) {
  final canticle = rawCanticle == null
      ? null
      : displayCanticleFor(rawCanticle, canticleLanguage);
  final widgets = <pw.Widget>[
    pdfSectionTitle(canticle?.title ?? fallbackTitle ?? 'Cantique', fonts),
  ];
  if (canticle == null) {
    widgets.add(pdfItalicNote(
        liturgyLabels['no-canticle'] ?? 'Pas de cantique', fonts));
  } else {
    if ((canticle.biblicalReference ?? '').isNotEmpty) {
      widgets.add(pdfBiblicalReference(canticle.biblicalReference!, fonts));
    }
    widgets.addAll(pdfEvangelicAntiphonsFrame(antiphons, fonts));
    if (svgData != null) widgets.addAll(pdfPsalmTones(svgData, fonts));
    if (canticle.content.isNotEmpty) {
      widgets.addAll(
          psalmPdfWidgets(PsalmParser.parseContent(canticle.content), fonts));
    }
    if (antiphons.isNotEmpty) {
      widgets.add(pw.SizedBox(height: 10));
      widgets.addAll(pdfEvangelicAntiphonsFrame(antiphons, fonts));
    }
  }
  return pdfKeepBlockTogether(pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start, children: widgets));
}

/// The psalmody: a title, then each psalm with its own title, optional
/// subtitle and biblical reference, antiphons before and after, its
/// chant-tone score (when loaded) and its text — the shared shape behind
/// every office's own psalmody loop. [closingVerseAfterIndex]/[closingVerse]
/// is the Office of Readings' own closing verse, attached after the 3rd
/// psalm among the ones actually rendered (see readings_office_pdf.dart).
/// Each psalm is kept on one page unless it's itself more than half a page
/// long (see pdfKeepBlockTogether) — the "Psalmodie" title above them all
/// is not part of any one psalm's own block.
List<pw.Widget> pdfPsalmodySection(
  List<PsalmEntry>? psalmody,
  PdfFonts fonts, {
  bool filterNullPsalm = true,
  bool showSubtitle = false,
  bool showBiblicalReference = false,
  int? closingVerseAfterIndex,
  String? closingVerse,
}) {
  final widgets = <pw.Widget>[
    pdfSectionTitle(liturgyLabels['psalmody'] ?? 'Psalmodie', fonts),
  ];
  final entries = (psalmody ?? const <PsalmEntry>[])
      .where((p) => !filterNullPsalm || p.psalm != null)
      .toList();
  for (var i = 0; i < entries.length; i++) {
    final entry = entries[i];
    final psalm = entry.psalmData;
    final antiphons = entry.antiphon ?? const <String>[];
    final entryWidgets = <pw.Widget>[
      pdfSectionTitle(getPsalmDisplayTitle(psalm, entry.psalm ?? ''), fonts),
    ];
    if (showSubtitle && (psalm?.subtitle ?? '').isNotEmpty) {
      entryWidgets.add(pw.Text(psalm!.subtitle!,
          style:
              pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize - 1)));
    }
    if (showBiblicalReference && (psalm?.biblicalReference ?? '').isNotEmpty) {
      entryWidgets.add(pdfBiblicalReference(psalm!.biblicalReference!, fonts));
    }
    entryWidgets.addAll(pdfAntiphonsFrame(antiphons, fonts));
    entryWidgets.addAll(pdfPsalmTones(entry.svgData, fonts));
    if ((psalm?.content ?? '').isNotEmpty) {
      entryWidgets.addAll(
          psalmPdfWidgets(PsalmParser.parseContent(psalm!.content), fonts));
    }
    if (antiphons.isNotEmpty) {
      entryWidgets.add(pw.SizedBox(height: 10));
      entryWidgets.addAll(pdfAntiphonsFrame(antiphons, fonts));
    }
    if (closingVerseAfterIndex != null &&
        i == closingVerseAfterIndex &&
        (closingVerse ?? '').isNotEmpty) {
      entryWidgets.add(pw.SizedBox(height: 8));
      entryWidgets.addAll(yamlTextPdfWidgets(
          YamlTextParser.parseText(closingVerse!), fonts,
          useSymbolColumn: true));
    }
    widgets.add(pdfKeepBlockTogether(pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: entryWidgets)));
  }
  return widgets;
}
