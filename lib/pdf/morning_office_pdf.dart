import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/parsers/psalm_parser.dart';
import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/pdf/office_pdf_widgets.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/psalm_pdf.dart';
import 'package:aelf_flutter/pdf/psalm_tone_pdf.dart';
import 'package:aelf_flutter/pdf/yaml_text_pdf.dart';
import 'package:aelf_flutter/states/liturgyState.dart' show CanticleLanguage;
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart'
    show officeAdditionalInfo;

/// Assembles the Morning Prayer (Laudes) office exactly as currently
/// displayed — every section in the same order as its scroll view (see
/// MorningOfficeDisplay._buildScrollView) — into one PDF content list.
///
/// [selectedInvitatoryPsalmIndex] is the invitatory psalm variant and
/// [selectedHymnIndex] the hymn, both currently chosen on screen (see
/// _MorningOfficeDisplayState); [ourFatherContent] is the Our Father text
/// and [canticleLanguage] the Benedictus' language, both currently selected
/// in the app's settings (LiturgyState), since the office data itself
/// doesn't carry them. The psalm-tone chant notation (SVG), when the
/// psalmTones setting loaded it, is reproduced via pdfPsalmTones — same
/// place as PsalmToneWidget on screen.
List<pw.Widget> buildMorningOfficeContent({
  required CelebrationContext definition,
  required Morning data,
  required Calendar calendar,
  required DateTime date,
  required int selectedInvitatoryPsalmIndex,
  required int selectedHymnIndex,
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
    widgets.add(pdfItalicNote(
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
          pdfItalicNote(liturgyLabels['no-psalm'] ?? 'Pas de psaume', fonts));
    }
  }

  // Hymn — the one chosen on screen (HymnSelectorWithTitle, now controlled
  // by _MorningOfficeDisplayState's own _selectedHymnIndex).
  widgets.addAll(pdfHymnSection(data.hymn, selectedHymnIndex, fonts));

  // Psalmody
  widgets.addAll(pdfPsalmodySection(data.psalmody, fonts,
      showSubtitle: true, showBiblicalReference: true));

  // Short reading + responsory
  widgets.addAll(pdfReadingAndResponsorySection(
      data.reading, data.responsory, fonts,
      responsoryFallback: liturgyLabels['no-responsory']));

  // Evangelic canticle (Benedictus)
  widgets.addAll(pdfEvangelicCanticleSection(data.evangelicCanticle,
      canticleLanguage, data.evangelicAntiphon ?? const {}, fonts,
      svgData: data.canticleSvgData));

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
  widgets.addAll(
      pdfOrationAndBlessingSection(data.oration, 'officeBenediction', fonts));

  return widgets;
}
