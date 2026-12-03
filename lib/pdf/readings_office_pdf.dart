import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:offline_liturgy/assets/libraries/biblical_book_labels.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/pdf/office_pdf_widgets.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/yaml_text_pdf.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart'
    show officeAdditionalInfo;

/// Assembles the Office of Readings exactly as currently displayed — every
/// section in the same order as its scroll view (see
/// offline_liturgy_readings_view.dart's _buildScrollView) — into one PDF
/// content list.
///
/// When several biblical or patristic readings are proposed (an optional
/// memorial's own alongside the ferial one), the first proposed one is
/// exported — the choice _BiblicalReadingTab/_PatristicReadingTab make on
/// screen lives in their own State, with no non-invasive way to read it from
/// here. Deferred, not fixed here. [selectedHymnIndex] (the hymn currently
/// chosen on screen — see _ReadingsViewState) and [teDeumLatin]
/// (LiturgyState.teDeumLatin) don't have that problem and are both honoured.
List<pw.Widget> buildReadingsOfficeContent({
  required CelebrationContext definition,
  required Readings data,
  required Calendar calendar,
  required DateTime date,
  required bool teDeumLatin,
  required int selectedHymnIndex,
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

  widgets.addAll(pdfIntroductionSection(definition.liturgicalTime, fonts));

  // Hymn — the one chosen on screen (HymnSelectorWithTitle, now controlled
  // by _ReadingsViewState's own _selectedHymnIndex).
  widgets.addAll(pdfHymnSection(data.hymn, selectedHymnIndex, fonts));

  // Psalmody — the closing verse (if any) is attached after the 3rd psalm,
  // among the ones actually rendered (see offline_liturgy_readings_view).
  widgets.addAll(pdfPsalmodySection(data.psalmody, fonts,
      showBiblicalReference: true,
      closingVerseAfterIndex: 2,
      closingVerse: data.verse));

  // Biblical reading
  final biblicalReading =
      (data.biblicalReading ?? const <BiblicalReading>[]).firstOrNull;
  widgets.add(pdfSectionTitle(liturgyLabels['biblical_reading'], fonts));
  if (biblicalReading == null) {
    widgets.add(pdfItalicNote(
        liturgyLabels['no-biblical-reading'] ?? 'Pas de lecture biblique',
        fonts));
  } else {
    widgets.addAll(_readingWidgets(
      ref: biblicalReading.ref,
      subtitle: biblicalReading.subtitle,
      content: biblicalReading.content,
      responsory: biblicalReading.responsory,
      fonts: fonts,
      announcement: readingAnnouncement(biblicalReading.ref),
    ));
  }

  // Patristic reading
  final patristicReading =
      (data.patristicReading ?? const <PatristicReading>[]).firstOrNull;
  widgets.add(pdfSectionTitle(liturgyLabels['patristic_reading'], fonts));
  if (patristicReading == null) {
    widgets.add(pdfItalicNote(
        liturgyLabels['no-patristic-reading'] ?? 'Pas de lecture patristique',
        fonts));
  } else {
    widgets.addAll(_readingWidgets(
      title: patristicReading.title,
      subtitle: patristicReading.subtitle,
      content: patristicReading.content,
      responsory: patristicReading.responsory,
      fonts: fonts,
    ));
  }

  // Te Deum (only sung certain days — absent otherwise, as on screen)
  final teDeum = data.teDeum;
  if (teDeum != null) {
    final displayTeDeum = teDeumLatin ? (teDeum.latin ?? teDeum) : teDeum;
    widgets.add(pdfSectionTitle(liturgyLabels['te-deum'], fonts));
    widgets.addAll(yamlTextPdfWidgets(
        YamlTextParser.parseText(displayTeDeum.content), fonts,
        useSymbolColumn: true));
  }

  // Concluding prayer + blessing
  widgets.addAll(
      pdfOrationAndBlessingSection(data.oration, 'shortBlessing', fonts));

  return widgets;
}

List<pw.Widget> _readingWidgets({
  String? title,
  String? subtitle,
  String? ref,
  String? content,
  String? responsory,
  String? announcement,
  required PdfFonts fonts,
}) {
  final widgets = <pw.Widget>[];
  if (announcement != null) widgets.add(pdfContentTitle(announcement, fonts));
  if (title != null && announcement == null) {
    widgets.add(pdfContentTitle(title, fonts));
  }
  if ((subtitle ?? '').isNotEmpty) {
    widgets.add(pdfSubtitle(subtitle!, fonts));
  }
  if ((ref ?? '').isNotEmpty) {
    widgets.add(pdfBiblicalReference(ref!, fonts));
  }
  if ((content ?? '').isNotEmpty) {
    widgets.add(pw.SizedBox(height: 6));
    widgets.addAll(yamlTextPdfWidgets(YamlTextParser.parseText(content!), fonts,
        textAlign: pw.TextAlign.justify));
  }
  if ((responsory ?? '').isNotEmpty) {
    widgets.add(pdfSectionTitle(liturgyLabels['responsory'], fonts));
    widgets.addAll(yamlTextPdfWidgets(
        YamlTextParser.parseText(responsory!), fonts,
        useSymbolColumn: true));
  }
  return widgets;
}
