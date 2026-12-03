import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/pdf/office_pdf_widgets.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/pdf/yaml_text_pdf.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart'
    show officeAdditionalInfo;

/// Assembles one middle-of-day hour (Tierce, Sexte or None) exactly as
/// currently displayed — every section in the same order as its scroll view
/// (see offline_liturgy_middle_of_day_view.dart's _buildScrollView) — into
/// one PDF content list. [hymns], [hourOffice] and [psalmody] are that
/// specific hour's own (see SexteView/TierceView/NoneView's selectors),
/// already picked by the caller. [selectedHymnIndex] is the hymn currently
/// chosen on screen (see _MiddleOfDayOfficeViewState).
List<pw.Widget> buildMiddleOfDayOfficeContent({
  required CelebrationContext definition,
  required List<HymnEntry>? hymns,
  required HourOffice? hourOffice,
  required List<PsalmEntry>? psalmody,
  required List<String>? sharedOration,
  required int selectedHymnIndex,
  required Calendar calendar,
  required DateTime date,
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
  // by _MiddleOfDayOfficeViewState's own _selectedHymnIndex).
  widgets.addAll(pdfHymnSection(hymns, selectedHymnIndex, fonts));

  // Psalmody
  widgets.addAll(pdfPsalmodySection(psalmody, fonts));

  // Capitule: short reading, responsory, oration (the hour's own takes
  // precedence over the shared one — see offline_liturgy_middle_of_day_view's
  // _CapituleTab), blessing.
  widgets.addAll(pdfReadingAndResponsorySection(
      hourOffice?.reading, hourOffice?.responsory, fonts,
      responsoryFallback: liturgyLabels['no-responsory']));
  widgets.add(pdfSectionTitle(liturgyLabels['oration'] ?? 'Oraison', fonts));
  widgets.addAll(pdfOrations(
      hourOffice?.oration != null ? [hourOffice!.oration!] : sharedOration,
      fonts));
  widgets
      .add(pdfSectionTitle(liturgyLabels['blessing'] ?? 'Bénédiction', fonts));
  widgets.addAll(yamlTextPdfWidgets(
      YamlTextParser.parseText(
          liturgyLabels['shortBlessing'] ?? 'shortBlessing'),
      fonts,
      useSymbolColumn: true));

  return widgets;
}
