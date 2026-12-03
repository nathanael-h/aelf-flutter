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

/// Assembles the Morning Prayer (Laudes) office exactly as currently
/// displayed — every section in the same order as its scroll view (see
/// MorningOfficeDisplay._buildScrollView) — into one PDF content list.
///
/// [selectedInvitatoryPsalmIndex] is the invitatory psalm variant currently
/// chosen on screen; [ourFatherContent] is the Our Father text and
/// [canticleLanguage] the Benedictus' language, both currently selected in
/// the app's settings (LiturgyState), since the office data itself doesn't
/// carry them. The psalm-tone chant notation (SVG), when the psalmTones
/// setting loaded it, is reproduced via pdfPsalmTones — same place as
/// PsalmToneWidget on screen.
List<pw.Widget> buildMorningOfficeContent({
  required CelebrationContext definition,
  required Morning data,
  required Calendar calendar,
  required DateTime date,
  required int selectedInvitatoryPsalmIndex,
  required String ourFatherContent,
  required CanticleLanguage canticleLanguage,
  required PdfFonts fonts,
}) {
  final additionalInfo =
      officeAdditionalInfo(definition.liturgicalTime, calendar, date);

  final widgets = <pw.Widget>[
    pdfOfficeHeader(
      title: definition.officeDescription,
      liturgicalColor: definition.liturgicalColor,
      typeLabel: definition.celebrationDisplayLabel,
      additionalInfo: additionalInfo,
      celebrationDescription: definition.celebrationDescription,
      fonts: fonts,
    ),
  ];

  final invitatory = data.invitatory;
  if (invitatory == null) {
    widgets.add(_italicNote(
        liturgyLabels['no-invitatory'] ?? "Pas d'invitatoire", fonts));
  } else {
    widgets.add(pdfSectionTitle(liturgyLabels['introduction'], fonts));
    widgets.addAll(yamlTextPdfWidgets(
        YamlTextParser.parseText(
            liturgyLabels['invitatoryIntroduction'] ?? 'officeIntroduction'),
        fonts,
        useSymbolColumn: true));

    widgets.add(
        pdfSectionTitle(liturgyLabels['invitatory'] ?? 'Invitatoire', fonts));
    final antiphons = invitatory.antiphon ?? const <String>[];
    widgets.addAll(pdfAntiphonsFrame(antiphons, fonts));

    final psalmsData = invitatory.psalmsData;
    final psalmsSvgData = invitatory.psalmsSvgData;
    final selectedPsalm = (psalmsData != null &&
            selectedInvitatoryPsalmIndex >= 0 &&
            selectedInvitatoryPsalmIndex < psalmsData.length)
        ? psalmsData[selectedInvitatoryPsalmIndex]
        : null;
    final selectedSvgData = (psalmsSvgData != null &&
            selectedInvitatoryPsalmIndex >= 0 &&
            selectedInvitatoryPsalmIndex < psalmsSvgData.length)
        ? psalmsSvgData[selectedInvitatoryPsalmIndex]
        : null;
    if (selectedPsalm != null) {
      widgets.addAll(pdfPsalmTones(selectedSvgData, fonts));
      widgets.addAll(psalmPdfWidgets(
          PsalmParser.parseContent(selectedPsalm.content), fonts));
      if (antiphons.isNotEmpty) {
        widgets.add(pw.SizedBox(height: 10));
        widgets.addAll(pdfAntiphonsFrame(antiphons, fonts));
      }
    } else {
      widgets.add(
          _italicNote(liturgyLabels['no-psalm'] ?? 'Pas de psaume', fonts));
    }
  }

  // Hymn — the first proposed one, as selected by default on screen. The
  // live choice among several (HymnSelectorWithTitle's own
  // _HymnSelectorWithTitleState.selectedIndex) isn't reachable from here
  // without lifting that State up — same category of gap as the Office of
  // Readings' reading choice (see readings_office_pdf.dart's own doc).
  // Deferred, not fixed here.
  widgets.add(pdfSectionTitle(liturgyLabels['hymns'] ?? 'Hymnes', fonts));
  final hymn = (data.hymn ?? const <HymnEntry>[]).firstOrNull;
  final hymnContent = hymn?.hymnData?.content;
  if (hymnContent != null) {
    widgets.addAll(yamlTextPdfWidgets(
        YamlTextParser.parseText(hymnContent), fonts,
        useSymbolColumn: true));
  } else {
    widgets.add(_italicNote(liturgyLabels['no-hymn'] ?? "Pas d'hymne", fonts));
  }

  // Psalmody
  widgets.add(pdfSectionTitle(liturgyLabels['psalmody'] ?? 'Psalmodie', fonts));
  for (final entry in (data.psalmody ?? const <PsalmEntry>[])
      .where((p) => p.psalm != null)) {
    final psalm = entry.psalmData;
    final antiphons = entry.antiphon ?? const <String>[];
    widgets
        .add(pdfSectionTitle(getPsalmDisplayTitle(psalm, entry.psalm!), fonts));
    if ((psalm?.subtitle ?? '').isNotEmpty) {
      widgets.add(pw.Text(psalm!.subtitle!,
          style:
              pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize - 1)));
    }
    if ((psalm?.biblicalReference ?? '').isNotEmpty) {
      widgets.add(pdfBiblicalReference(psalm!.biblicalReference!, fonts));
    }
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
      YamlTextParser.parseText(
          data.responsory ?? liturgyLabels['no-responsory'] ?? ''),
      fonts,
      useSymbolColumn: true));

  // Evangelic canticle (Benedictus)
  final rawCanticle = data.evangelicCanticle;
  final canticle = rawCanticle == null
      ? null
      : displayCanticleFor(rawCanticle, canticleLanguage);
  widgets.add(pdfSectionTitle(canticle?.title ?? 'Cantique', fonts));
  if (canticle == null) {
    widgets.add(
        _italicNote(liturgyLabels['no-canticle'] ?? 'Pas de cantique', fonts));
  } else {
    if ((canticle.biblicalReference ?? '').isNotEmpty) {
      widgets.add(pdfBiblicalReference(canticle.biblicalReference!, fonts));
    }
    final antiphons = data.evangelicAntiphon ?? const {};
    widgets.addAll(pdfEvangelicAntiphonsFrame(antiphons, fonts));
    widgets.addAll(pdfPsalmTones(data.canticleSvgData, fonts));
    if (canticle.content.isNotEmpty) {
      widgets.addAll(
          psalmPdfWidgets(PsalmParser.parseContent(canticle.content), fonts));
    }
    if (antiphons.isNotEmpty) {
      widgets.add(pw.SizedBox(height: 10));
      widgets.addAll(pdfEvangelicAntiphonsFrame(antiphons, fonts));
    }
  }

  // Intercession + Our Father
  widgets.add(
      pdfSectionTitle(liturgyLabels['intercession'] ?? 'Intercession', fonts));
  if ((data.intercession?.content ?? '').isNotEmpty) {
    widgets.addAll(yamlTextPdfWidgets(
        YamlTextParser.parseText(data.intercession!.content!), fonts,
        textAlign: pw.TextAlign.justify, useSymbolColumn: true));
  }
  widgets
      .add(pdfSectionTitle(liturgyLabels['our_father'] ?? 'Notre Père', fonts));
  widgets.addAll(yamlTextPdfWidgets(
      YamlTextParser.parseText(ourFatherContent), fonts,
      useSymbolColumn: true));

  // Concluding prayer + blessing
  widgets.add(pdfSectionTitle(liturgyLabels['oration'] ?? 'Oraison', fonts));
  widgets.addAll(pdfOrations(data.oration, fonts));
  widgets
      .add(pdfSectionTitle(liturgyLabels['blessing'] ?? 'Bénédiction', fonts));
  widgets.addAll(yamlTextPdfWidgets(
      YamlTextParser.parseText(
          liturgyLabels['officeBenediction'] ?? 'officeBenediction'),
      fonts,
      useSymbolColumn: true));

  return widgets;
}
