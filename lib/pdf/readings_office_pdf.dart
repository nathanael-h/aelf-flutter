import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:offline_liturgy/assets/libraries/biblical_book_labels.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/parsers/psalm_parser.dart';
import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/pdf/office_pdf_widgets.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/pdf_theme.dart';
import 'package:aelf_flutter/pdf/psalm_pdf.dart';
import 'package:aelf_flutter/pdf/psalm_tone_pdf.dart';
import 'package:aelf_flutter/pdf/yaml_text_pdf.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart'
    show getPsalmDisplayTitle, officeAdditionalInfo;

pw.Widget _italicNote(String text, PdfFonts fonts) => pw.Text(text,
    style: pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize));

/// Assembles the Office of Readings exactly as currently displayed — every
/// section in the same order as its scroll view (see
/// offline_liturgy_readings_view.dart's _buildScrollView) — into one PDF
/// content list.
///
/// When several biblical or patristic readings are proposed (an optional
/// memorial's own alongside the ferial one), the first proposed one is
/// exported — the choice _BiblicalReadingTab/_PatristicReadingTab make on
/// screen lives in their own State, with no non-invasive way to read it from
/// here. The hymn below has the same gap, for the same reason
/// (HymnSelectorWithTitle's own State) — see every office's own "Hymn"
/// comment. Both are deferred, not fixed here. [teDeumLatin]
/// (LiturgyState.teDeumLatin) is easy to honour instead, since it's already
/// a shared, easily reachable setting.
List<pw.Widget> buildReadingsOfficeContent({
  required CelebrationContext definition,
  required Readings data,
  required Calendar calendar,
  required DateTime date,
  required bool teDeumLatin,
  required PdfFonts fonts,
}) {
  final additionalInfo =
      officeAdditionalInfo(definition.liturgicalTime, calendar, date);
  final isLent = definition.liturgicalTime == 'lent' ||
      definition.liturgicalTime == 'holyweek';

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

  widgets.add(pdfSectionTitle(liturgyLabels['introduction'], fonts));
  widgets.addAll(yamlTextPdfWidgets(
      YamlTextParser.parseText(isLent
          ? (liturgyLabels['officeIntroductionLent'] ?? '')
          : (liturgyLabels['officeIntroduction'] ?? '')),
      fonts,
      useSymbolColumn: true));

  // Hymn — the first proposed one, as selected by default on screen. The
  // live choice among several (HymnSelectorWithTitle's own
  // _HymnSelectorWithTitleState.selectedIndex) isn't reachable from here
  // without lifting that State up — same gap as the reading choice below.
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

  // Psalmody — the closing verse (if any) is attached after the 3rd psalm,
  // among the ones actually rendered (see offline_liturgy_readings_view).
  widgets.add(pdfSectionTitle(liturgyLabels['psalmody'] ?? 'Psalmodie', fonts));
  final psalmEntries = (data.psalmody ?? const <PsalmEntry>[])
      .where((p) => p.psalm != null)
      .toList();
  for (var i = 0; i < psalmEntries.length; i++) {
    final entry = psalmEntries[i];
    final psalm = entry.psalmData;
    final antiphons = entry.antiphon ?? const <String>[];
    widgets
        .add(pdfSectionTitle(getPsalmDisplayTitle(psalm, entry.psalm!), fonts));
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
    if (i == 2 && (data.verse ?? '').isNotEmpty) {
      widgets.add(pw.SizedBox(height: 8));
      widgets.addAll(yamlTextPdfWidgets(
          YamlTextParser.parseText(data.verse!), fonts,
          useSymbolColumn: true));
    }
  }

  // Biblical reading
  final biblicalReading =
      (data.biblicalReading ?? const <BiblicalReading>[]).firstOrNull;
  widgets.add(pdfSectionTitle(liturgyLabels['biblical_reading'], fonts));
  if (biblicalReading == null) {
    widgets.add(_italicNote(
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
    widgets.add(_italicNote(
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
  widgets.add(pdfSectionTitle(liturgyLabels['oration'] ?? 'Oraison', fonts));
  widgets.addAll(pdfOrations(data.oration, fonts));
  widgets.add(pdfSectionTitle(liturgyLabels['blessing'], fonts));
  widgets.addAll(yamlTextPdfWidgets(
      YamlTextParser.parseText(
          liturgyLabels['shortBlessing'] ?? 'shortBlessing'),
      fonts,
      useSymbolColumn: true));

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
    widgets.add(pw.Padding(
      padding: const pw.EdgeInsets.only(top: 2, bottom: 4),
      child: pw.Text(subtitle!,
          style:
              pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize - 1)),
    ));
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
