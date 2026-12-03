import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/parsers/psalm_parser.dart';
import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/pdf/office_pdf_widgets.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/pdf_theme.dart';
import 'package:aelf_flutter/pdf/psalm_pdf.dart';
import 'package:aelf_flutter/pdf/psalm_tone_pdf.dart';
import 'package:aelf_flutter/pdf/yaml_text_pdf.dart';
import 'package:aelf_flutter/states/liturgyState.dart' show CanticleLanguage;
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart'
    show getPsalmDisplayTitle, officeAdditionalInfo;

pw.Widget _italicNote(String text, PdfFonts fonts) => pw.Text(text,
    style: pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize));

/// Assembles Compline (Night Prayer) exactly as currently displayed — every
/// section in the same order as its scroll view (see
/// offline_liturgy_compline_view.dart's _buildScrollView) — into one PDF
/// content list. [canticleLanguage] (the Nunc dimittis' language) is
/// currently selected in the app's settings (LiturgyState), since the
/// office data itself doesn't carry it.
List<pw.Widget> buildComplineOfficeContent({
  required ComplineDefinition definition,
  required Compline data,
  required Calendar calendar,
  required CanticleLanguage canticleLanguage,
  required PdfFonts fonts,
}) {
  // An eve Compline's own date is already tomorrow's (see
  // compline_detection.dart) — read from there, not the screen's date, so the
  // year/week shown agree with the celebration actually headlined.
  final additionalInfo = officeAdditionalInfo(
      definition.liturgicalTime, calendar, definition.context.date);
  final isLent = definition.liturgicalTime == 'lent' ||
      definition.liturgicalTime == 'holyweek';

  final widgets = <pw.Widget>[
    pdfOfficeHeader(
      title: definition.complineDescription,
      liturgicalColor: definition.liturgicalColor,
      typeLabel: null,
      additionalInfo: additionalInfo,
      celebrationDescription: null,
      fonts: fonts,
    ),
  ];

  if ((data.commentary ?? '').isNotEmpty) {
    widgets.add(_italicNote(data.commentary!, fonts));
    widgets.add(pw.SizedBox(height: 8));
  }

  widgets.add(pdfSectionTitle(liturgyLabels['introduction'], fonts));
  widgets.addAll(yamlTextPdfWidgets(
      YamlTextParser.parseText(isLent
          ? (liturgyLabels['officeIntroductionLent'] ?? '')
          : (liturgyLabels['officeIntroduction'] ?? '')),
      fonts,
      useSymbolColumn: true));
  widgets.add(pw.SizedBox(height: 8));
  widgets.addAll(yamlTextPdfWidgets(
      YamlTextParser.parseText(liturgyLabels['complineIntroduction'] ?? ''),
      fonts,
      useSymbolColumn: true));

  final confiteor = data.confiteor;
  if (confiteor != null) {
    widgets.add(pdfSectionTitle(confiteor.title, fonts));
    widgets.addAll(yamlTextPdfWidgets(
        YamlTextParser.parseText(confiteor.content), fonts,
        useSymbolColumn: true));
  }

  // Hymn — the first proposed one, as selected by default on screen. The
  // live choice among several (HymnSelectorWithTitle's own
  // _HymnSelectorWithTitleState.selectedIndex) isn't reachable from here
  // without lifting that State up — same category of gap as the Office of
  // Readings' reading choice (see readings_office_pdf.dart's own doc).
  // Deferred, not fixed here. The closing Marian hymn below shares the
  // same selector and the same gap.
  widgets.add(pdfSectionTitle(liturgyLabels['hymns'] ?? 'Hymnes', fonts));
  final hymn = (data.hymns ?? const <HymnEntry>[]).firstOrNull;
  final hymnContent = hymn?.hymnData?.content;
  if (hymnContent != null) {
    widgets.addAll(yamlTextPdfWidgets(
        YamlTextParser.parseText(hymnContent), fonts,
        useSymbolColumn: true));
  } else {
    widgets.add(_italicNote(liturgyLabels['no-hymn'] ?? "Pas d'hymne", fonts));
  }

  // Psalmody — every entry, unfiltered (unlike Lauds/Vespers, Compline never
  // offers more than its own hour's psalms, see offline_liturgy_compline_view).
  widgets.add(pdfSectionTitle(liturgyLabels['psalmody'] ?? 'Psalmodie', fonts));
  for (final entry in data.psalmody ?? const <PsalmEntry>[]) {
    final psalm = entry.psalmData;
    final antiphons = entry.antiphon ?? const <String>[];
    widgets.add(
        pdfSectionTitle(getPsalmDisplayTitle(psalm, entry.psalm ?? ''), fonts));
    widgets.addAll(pdfAntiphonsFrame(antiphons, fonts));
    widgets.addAll(pdfPsalmTones(entry.svgData, fonts));
    if ((psalm?.content ?? '').isNotEmpty) {
      widgets.addAll(
          psalmPdfWidgets(PsalmParser.parseContent(psalm!.content), fonts));
    }
    if (antiphons.isNotEmpty) {
      widgets.add(pw.SizedBox(height: 10));
      widgets.addAll(pdfAntiphonsFrame(antiphons, fonts));
    }
  }

  // Short reading + responsory
  widgets.add(
      pdfSectionTitle(liturgyLabels['word_of_god'] ?? 'Parole de Dieu', fonts));
  final reading = data.reading;
  if ((reading?.biblicalReference ?? '').isNotEmpty) {
    widgets.add(pdfBiblicalReference(reading!.biblicalReference!, fonts));
  }
  if ((reading?.content ?? '').isNotEmpty) {
    widgets.addAll(
        yamlTextPdfWidgets(YamlTextParser.parseText(reading!.content!), fonts));
  }
  widgets.add(pdfSectionTitle(liturgyLabels['responsory'] ?? 'Répons', fonts));
  widgets.addAll(yamlTextPdfWidgets(
      YamlTextParser.parseText(data.responsory ?? ''), fonts,
      useSymbolColumn: true));

  // Evangelic canticle (Nunc dimittis)
  final rawCanticle = data.evangelicCanticle;
  final canticle = rawCanticle == null
      ? null
      : displayCanticleFor(rawCanticle, canticleLanguage);
  widgets.add(pdfSectionTitle(
      canticle?.title ?? liturgyLabels['simeon_canticle'], fonts));
  if (canticle == null) {
    widgets.add(
        _italicNote(liturgyLabels['no-canticle'] ?? 'Pas de cantique', fonts));
  } else {
    if ((canticle.biblicalReference ?? '').isNotEmpty) {
      widgets.add(pdfBiblicalReference(canticle.biblicalReference!, fonts));
    }
    final antiphons = data.evangelicAntiphon ?? const {};
    widgets.addAll(pdfEvangelicAntiphonsFrame(antiphons, fonts));
    if (canticle.content.isNotEmpty) {
      widgets.addAll(
          psalmPdfWidgets(PsalmParser.parseContent(canticle.content), fonts));
    }
    if (antiphons.isNotEmpty) {
      widgets.add(pw.SizedBox(height: 10));
      widgets.addAll(pdfEvangelicAntiphonsFrame(antiphons, fonts));
    }
  }

  // Concluding prayer + blessing
  widgets.add(pdfSectionTitle(liturgyLabels['oration'] ?? 'Oraison', fonts));
  widgets.addAll(pdfOrations(data.oration, fonts));
  widgets
      .add(pdfSectionTitle(liturgyLabels['blessing'] ?? 'Bénédiction', fonts));
  widgets.addAll(yamlTextPdfWidgets(
      YamlTextParser.parseText(liturgyLabels['complineConclusion'] ?? ''),
      fonts,
      useSymbolColumn: true));

  // Closing Marian hymn/antiphon — the first proposed one (see the hymn
  // section above: same selector, same deferred gap).
  widgets.add(
      pdfSectionTitle(liturgyLabels['marial_hymns'] ?? 'Hymne à Marie', fonts));
  final marialHymn = (data.marialHymnRef ?? const <HymnEntry>[]).firstOrNull;
  final marialHymnContent = marialHymn?.hymnData?.content;
  if (marialHymnContent != null) {
    widgets.addAll(yamlTextPdfWidgets(
        YamlTextParser.parseText(marialHymnContent), fonts,
        useSymbolColumn: true));
  } else {
    widgets.add(_italicNote(
        liturgyLabels['no-marial-hymn'] ?? "Pas d'hymne à Marie", fonts));
  }

  return widgets;
}
