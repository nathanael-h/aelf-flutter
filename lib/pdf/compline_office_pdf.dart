import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/pdf/office_pdf_widgets.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/yaml_text_pdf.dart';
import 'package:aelf_flutter/states/liturgyState.dart' show CanticleLanguage;
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart'
    show officeAdditionalInfo;

/// Assembles Compline (Night Prayer) exactly as currently displayed — every
/// section in the same order as its scroll view (see
/// offline_liturgy_compline_view.dart's _buildScrollView) — into one PDF
/// content list. [canticleLanguage] (the Nunc dimittis' language) is
/// currently selected in the app's settings (LiturgyState), since the
/// office data itself doesn't carry it. [selectedHymnIndex] and
/// [selectedMarialHymnIndex] are the hymn and closing Marial hymn currently
/// chosen on screen (see _ComplineViewState).
List<pw.Widget> buildComplineOfficeContent({
  required ComplineDefinition definition,
  required Compline data,
  required Calendar calendar,
  required CanticleLanguage canticleLanguage,
  required int selectedHymnIndex,
  required int selectedMarialHymnIndex,
  required PdfFonts fonts,
}) {
  // An eve Compline's own date is already tomorrow's (see
  // compline_detection.dart) — read from there, not the screen's date, so the
  // year/week shown agree with the celebration actually headlined.
  final additionalInfo = officeAdditionalInfo(
      definition.liturgicalTime, calendar, definition.context.date);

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
    widgets.add(pdfItalicNote(data.commentary!, fonts));
    widgets.add(pw.SizedBox(height: 8));
  }

  widgets.addAll(pdfIntroductionSection(definition.liturgicalTime, fonts));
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

  // Hymn — the one chosen on screen (HymnSelectorWithTitle, now controlled
  // by _ComplineViewState's own _selectedHymnIndex). The closing Marian
  // hymn below shares the same selector widget with its own index.
  widgets.addAll(pdfHymnSection(data.hymns, selectedHymnIndex, fonts));

  // Psalmody — every entry, unfiltered (unlike Lauds/Vespers, Compline never
  // offers more than its own hour's psalms, see offline_liturgy_compline_view).
  widgets
      .addAll(pdfPsalmodySection(data.psalmody, fonts, filterNullPsalm: false));

  // Short reading + responsory — Compline shows nothing (not a "no
  // responsory" label) when there's none, unlike every other hour.
  widgets.addAll(
      pdfReadingAndResponsorySection(data.reading, data.responsory, fonts));

  // Evangelic canticle (Nunc dimittis) — no chant-tone score, unlike
  // Lauds/Vespers: Compline has no canticleSvgData to pass.
  widgets.addAll(pdfEvangelicCanticleSection(data.evangelicCanticle,
      canticleLanguage, data.evangelicAntiphon ?? const {}, fonts,
      fallbackTitle: liturgyLabels['simeon_canticle']));

  // Concluding prayer + blessing
  widgets.addAll(pdfOrationAndBlessingSection(
      data.oration, 'complineConclusion', fonts,
      blessingFallback: ''));

  // Closing Marian hymn/antiphon — the one chosen on screen (see the hymn
  // section above: same selector widget, its own index).
  widgets.addAll(pdfHymnSection(
      data.marialHymnRef, selectedMarialHymnIndex, fonts,
      sectionTitle: liturgyLabels['marial_hymns'] ?? 'Hymne à Marie',
      noHymnLabel: liturgyLabels['no-marial-hymn'] ?? "Pas d'hymne à Marie"));

  return widgets;
}
