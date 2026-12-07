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

/// Assembles Vespers (Évening Prayer) exactly as currently displayed — every
/// section in the same order as its scroll view (see
/// offline_liturgy_vespers_view.dart's _buildScrollView) — into one PDF
/// content list. Structurally the same as Lauds minus the invitatory (see
/// morning_office_pdf.dart) since both share the HourPrayer data shape,
/// including the psalm-tone chant notation (SVG), reproduced via
/// pdfPsalmTones when the psalmTones setting loaded it. [selectedHymnIndex]
/// is the hymn currently chosen on screen (see _VespersViewState).
/// [ourFatherContent] and [canticleLanguage] (the Magnificat's language) are
/// both currently selected in the app's settings (LiturgyState), since the
/// office data itself doesn't carry them.
List<pw.Widget> buildVespersOfficeContent({
  required CelebrationContext definition,
  required Vespers data,
  required Calendar calendar,
  required String ourFatherContent,
  required CanticleLanguage canticleLanguage,
  required int selectedHymnIndex,
  required PdfFonts fonts,
}) {
  // First Vespers' own definition date is already tomorrow's (see
  // vespers_detection.dart) — read from there, not the screen's date, so the
  // year/week shown agree with the celebration actually headlined.
  final additionalInfo = officeAdditionalInfo(
      definition.liturgicalTime, calendar, definition.date);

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
  // by _VespersViewState's own _selectedHymnIndex).
  widgets.addAll(pdfHymnSection(data.hymn, selectedHymnIndex, fonts));

  // Psalmody
  widgets.addAll(pdfPsalmodySection(data.psalmody, fonts,
      showSubtitle: true, showBiblicalReference: true));

  // Short reading + responsory
  widgets.addAll(pdfReadingAndResponsorySection(
      data.reading, data.responsory, fonts,
      responsoryFallback: liturgyLabels['no-responsory']));

  // Evangelic canticle (Magnificat)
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
  } else {
    widgets.add(pdfItalicNote(
        liturgyLabels['no-intercession'] ?? "Pas d'intercession", fonts));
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
