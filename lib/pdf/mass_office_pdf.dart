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
import 'package:aelf_flutter/pdf/yaml_text_pdf.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart'
    show officeAdditionalInfo;
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/antiphon_marker_icon.dart'
    show AntiphonMarker;

/// Liturgical times during which "Alléluia" is never said — mirrors
/// offline_liturgy_mass_view.dart's own _noAlleluiaTimes.
const _noAlleluiaTimes = {'lent', 'holyweek'};

pw.Widget _italicNote(String text, PdfFonts fonts) => pw.Text(text,
    style: pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize));

/// Assembles a Mass exactly as currently displayed — every reading part in
/// the order and selection already resolved on screen — into one PDF
/// content list.
///
/// [displayedParts] and [shortFormParts] are the Mass view's own
/// _MassOfficeDisplayState.​_displayedParts/_shortFormParts: the reading
/// parts reduced to whichever alternative is currently selected on screen,
/// and their forme-brève projections where offered. The responsorial psalm
/// has no psalm-tone chant notation on screen either (unlike Lauds/Vespers'
/// psalmody — see morning_office_pdf.dart), so there is none to reproduce
/// here.
List<pw.Widget> buildMassOfficeContent({
  required CelebrationContext definition,
  required Mass data,
  required Calendar calendar,
  required DateTime date,
  required List<MassReadingPart> displayedParts,
  required Map<int, MassReadingPart> shortFormParts,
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

  // Entrance antiphon + collect
  final entrance = data.entranceAntiphon ?? const <MassAntiphon>[];
  if (entrance.isNotEmpty) {
    widgets.add(pdfSectionTitle("Antienne d'ouverture", fonts));
    widgets.addAll(_massAntiphonsWidgets(entrance, fonts));
  }
  if ((data.collect ?? const <String>[]).isNotEmpty) {
    widgets.add(pdfSectionTitle('Collecte', fonts));
    widgets
        .addAll(pdfOrations(data.collect, fonts, textAlign: pw.TextAlign.left));
  }

  final sequence = data.sequence;
  final hasSequence = sequence != null && sequence.isNotEmpty;

  if (hasSequence && displayedParts.isEmpty) {
    widgets.addAll(_sequenceWidgets(sequence, fonts));
  }

  for (var i = 0; i < displayedParts.length; i++) {
    if (hasSequence && i == displayedParts.length - 1) {
      widgets.addAll(_sequenceWidgets(sequence, fonts));
    }
    widgets.addAll(_readingPartWidgets(
        displayedParts[i], definition.liturgicalTime, fonts));
    final shortForm = shortFormParts[i];
    if (shortForm != null) {
      widgets.addAll(_readingPartWidgets(
          shortForm, definition.liturgicalTime, fonts,
          labelSuffix: ' (forme brève)'));
    }
  }

  // Offering
  if ((data.offeringPrayer ?? const <String>[]).isNotEmpty) {
    widgets.add(pdfSectionTitle('Prière sur les offrandes', fonts));
    widgets.addAll(
        pdfOrations(data.offeringPrayer, fonts, textAlign: pw.TextAlign.left));
  }

  // Communion
  final communion = data.communionAntiphon ?? const <MassAntiphon>[];
  if (communion.isNotEmpty) {
    widgets.add(pdfSectionTitle('Antienne de communion', fonts));
    widgets.addAll(_massAntiphonsWidgets(communion, fonts));
  }
  if ((data.prayerAfterCommunion ?? const <String>[]).isNotEmpty) {
    widgets.add(pdfSectionTitle('Prière après la communion', fonts));
    widgets.addAll(pdfOrations(data.prayerAfterCommunion, fonts,
        textAlign: pw.TextAlign.left));
  }
  if ((data.prayerOnThePeople ?? const <String>[]).isNotEmpty) {
    widgets.add(pdfSectionTitle('Prière sur le peuple', fonts));
    widgets.addAll(pdfOrations(data.prayerOnThePeople, fonts,
        textAlign: pw.TextAlign.left));
  }
  // Every entry in sequence, as _CommunionTab renders them on screen — a
  // multi-part blessing (versicle/response lines), not alternatives, so no
  // "ou" separator between them.
  final blessings = data.solemnBlessingList ?? const <HymnEntry>[];
  final blessingContents =
      blessings.map((e) => e.hymnData?.content).whereType<String>().toList();
  if (blessingContents.isNotEmpty) {
    widgets.add(pdfSectionTitle('Bénédiction solennelle', fonts));
    for (final content in blessingContents) {
      widgets.addAll(yamlTextPdfWidgets(
          YamlTextParser.parseText(content), fonts,
          useSymbolColumn: true));
    }
  }

  return widgets;
}

List<pw.Widget> _sequenceWidgets(List<HymnEntry> sequence, PdfFonts fonts) {
  final hymn = sequence.first.hymnData;
  if (hymn == null) return [];
  final baseTitle = liturgyLabels['sequence'] ?? 'Séquence';
  final title =
      hymn.title.isNotEmpty ? '$baseTitle — ${hymn.title}' : baseTitle;
  return [
    pdfSectionTitle(title, fonts),
    if ((hymn.author ?? '').isNotEmpty) _italicNote(hymn.author!, fonts),
    ...yamlTextPdfWidgets(YamlTextParser.parseText(hymn.content), fonts,
        useSymbolColumn: true),
  ];
}

/// Entrance/communion antiphons: plain body text with its reference
/// right-aligned below, alternatives separated by "ou" — the PDF
/// counterpart of _MassAntiphonContent.
List<pw.Widget> _massAntiphonsWidgets(
    List<MassAntiphon> antiphons, PdfFonts fonts) {
  final widgets = <pw.Widget>[];
  for (var i = 0; i < antiphons.length; i++) {
    if (i > 0) {
      widgets.add(pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 8),
        child: pw.Text('ou',
            style: pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize)),
      ));
    }
    final content = antiphons[i].content;
    if ((content ?? '').isNotEmpty) {
      widgets.addAll(
          yamlTextPdfWidgets(YamlTextParser.parseText(content!), fonts));
    }
    final reference = antiphons[i].biblicalReference;
    if ((reference ?? '').isNotEmpty) {
      widgets.add(pdfBiblicalReference(reference!, fonts));
    }
  }
  return widgets;
}

/// One MassReadingPart: each of its contents rendered in turn, separated by
/// "ou" when there is more than one — the PDF counterpart of
/// _ReadingPartTab._buildPartContent.
List<pw.Widget> _readingPartWidgets(
    MassReadingPart part, String? liturgicalTime, PdfFonts fonts,
    {String labelSuffix = ''}) {
  final label =
      (readingsTypeLabels[part.partType] ?? part.partType) + labelSuffix;
  final widgets = <pw.Widget>[];
  final contents = part.partContents;
  for (var i = 0; i < contents.length; i++) {
    if (i > 0) {
      widgets.add(pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 8),
        child: pw.Text('ou',
            style: pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize)),
      ));
    }
    final content = contents[i];
    switch (content) {
      case MassReading r when part.partType == 'ALLELUIA':
        widgets.addAll(_acclamationWidgets(
            r, i == 0 ? label : null, liturgicalTime, fonts));
      case MassReading r:
        widgets.addAll(_readingWidgets(r, label, fonts));
      case MassPsalm p:
        widgets.addAll(_psalmWidgets(p, label, fonts));
      case MassGospel g:
        widgets.addAll(_gospelWidgets(g, label, liturgicalTime, fonts));
    }
  }
  return widgets;
}

List<pw.Widget> _readingConclusion(String labelKey, PdfFonts fonts) {
  return [
    pw.SizedBox(height: 8),
    ...yamlTextPdfWidgets(
        YamlTextParser.parseText(liturgyLabels[labelKey] ?? labelKey), fonts,
        useSymbolColumn: true),
  ];
}

List<pw.Widget> _readingWidgets(MassReading r, String label, PdfFonts fonts) {
  final widgets = <pw.Widget>[pdfSectionTitle(label, fonts)];
  final announcement = readingAnnouncement(r.biblicalRef);
  if (announcement != null) widgets.add(pdfContentTitle(announcement, fonts));
  if ((r.headline ?? '').isNotEmpty) {
    widgets.add(pw.Padding(
      padding: const pw.EdgeInsets.only(top: 2, bottom: 4),
      child: pw.Text(r.headline!,
          style:
              pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize - 1)),
    ));
  }
  if ((r.biblicalRef ?? '').isNotEmpty) {
    widgets.add(pdfBiblicalReference(r.biblicalRef!, fonts));
  }
  if ((r.content ?? '').isNotEmpty) {
    widgets.addAll(
        yamlTextPdfWidgets(YamlTextParser.parseText(r.content!), fonts));
    widgets.addAll(_readingConclusion('readingAcclamation', fonts));
  }
  return widgets;
}

List<pw.Widget> _psalmWidgets(MassPsalm p, String label, PdfFonts fonts) {
  final reference = p.biblicalRef ?? p.refAbbr;
  final chorus = p.chorus ?? const <MassChorusEntry>[];
  final widgets = <pw.Widget>[pdfSectionTitle(label, fonts)];
  if ((reference ?? '').isNotEmpty) {
    widgets.add(pdfBiblicalReference(reference!, fonts));
  }
  if (chorus.isNotEmpty) {
    widgets.add(pdfAntiphonFrame([
      for (final c in chorus) ...[
        if ((c.content ?? '').isNotEmpty)
          pdfAntiphonText(c.content!, fonts, marker: AntiphonMarker.single),
      ],
    ]));
  }
  if ((p.content ?? '').isNotEmpty) {
    widgets
        .addAll(psalmPdfWidgets(PsalmParser.parseContent(p.content!), fonts));
  }
  return widgets;
}

List<pw.Widget> _acclamationWidgets(MassReading acclamation, String? title,
    String? liturgicalTime, PdfFonts fonts) {
  final suppressAlleluia = _noAlleluiaTimes.contains(liturgicalTime);
  final content = acclamation.content;
  final lines = [
    if (!suppressAlleluia) '[rubric]Alléluia, alléluia.[/rubric]',
    if ((content ?? '').isNotEmpty) content!,
    if (!suppressAlleluia) '[rubric]Alléluia.[/rubric]',
  ];
  final widgets = <pw.Widget>[
    if (title != null) pdfSectionTitle(title, fonts),
    ...yamlTextPdfWidgets(YamlTextParser.parseText(lines.join('\n')), fonts),
  ];
  if ((acclamation.biblicalRef ?? '').isNotEmpty) {
    widgets.add(pdfBiblicalReference(acclamation.biblicalRef!, fonts));
  }
  return widgets;
}

List<pw.Widget> _gospelWidgets(
    MassGospel g, String label, String? liturgicalTime, PdfFonts fonts) {
  final suppressAlleluia = _noAlleluiaTimes.contains(liturgicalTime);
  final acclamation = g.acclamationAntiphon;
  final lines = [
    if (!suppressAlleluia) '[rubric]Alléluia, alléluia.[/rubric]',
    if ((acclamation ?? '').isNotEmpty) acclamation!,
    if (!suppressAlleluia) '[rubric]Alléluia.[/rubric]',
  ];

  final widgets = <pw.Widget>[];
  if (lines.isNotEmpty) {
    widgets.add(pdfSectionTitle(
        suppressAlleluia ? "Acclamation de l'Évangile" : 'Alléluia', fonts));
    widgets.addAll(
        yamlTextPdfWidgets(YamlTextParser.parseText(lines.join('\n')), fonts));
    if ((g.acclamationAntiphonReference ?? '').isNotEmpty) {
      widgets.add(pdfBiblicalReference(g.acclamationAntiphonReference!, fonts));
    }
  }

  widgets.add(pdfSectionTitle(label, fonts));
  if ((g.headline ?? '').isNotEmpty) {
    widgets.add(pw.Padding(
      padding: const pw.EdgeInsets.only(top: 2, bottom: 4),
      child: pw.Text(g.headline!,
          style:
              pw.TextStyle(font: fonts.italic, fontSize: pdfBodyFontSize - 1)),
    ));
  }
  if ((g.biblicalRef ?? '').isNotEmpty) {
    widgets.add(pdfBiblicalReference(g.biblicalRef!, fonts));
  }
  final evangelist = evangelistName(g.biblicalRef);
  if (evangelist != null) {
    widgets.add(pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.RichText(
        text: pw.TextSpan(children: [
          pw.TextSpan(
              text: YamlTextParser.outlinedCrossGlyph,
              style: pw.TextStyle(
                  font: fonts.symbols,
                  fontSize: pdfBodyFontSize,
                  color: pdfLiturgicalRed)),
          pw.TextSpan(
              text: ' Évangile de Jésus-Christ selon saint $evangelist',
              style: pw.TextStyle(font: fonts.bold, fontSize: pdfBodyFontSize)),
        ]),
      ),
    ));
  }
  if ((g.content ?? '').isNotEmpty) {
    widgets.addAll(
        yamlTextPdfWidgets(YamlTextParser.parseText(g.content!), fonts));
    widgets.addAll(_readingConclusion('gospelAcclamation', fonts));
  }
  return widgets;
}
