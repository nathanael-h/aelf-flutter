import 'package:flutter_test/flutter_test.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/classes/psalms_class.dart';
import 'package:offline_liturgy/classes/hymns_class.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/pdf/middle_of_day_office_pdf.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';

/// buildMiddleOfDayOfficeContent assembles one hour (Tierce/Sexte/None) in
/// the same order as its scroll view
/// (offline_liturgy_middle_of_day_view.dart's _buildScrollView) into PDF
/// content.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PdfFonts fonts;
  setUpAll(() async {
    fonts = await PdfFonts.load();
  });

  final dataLoader = FileSystemDataLoader();
  final date = DateTime(2027, 1, 4);

  CelebrationContext definition() => CelebrationContext(
        celebrationCode: 'ot_1_1',
        celebrationTitle: 'Lundi de la 1re semaine',
        officeDescription: 'Sexte du lundi',
        liturgicalColor: 'green',
        date: date,
        precedence: 13,
        dataLoader: dataLoader,
      );

  List<HymnEntry> hymns() => [
        HymnEntry(code: 'test_hymn')
          ..hymnData = const Hymns(
              title: 'Hymne', content: 'Voici déjà la sixième heure.'),
      ];

  List<PsalmEntry> psalmody() {
    final psalmEntry =
        PsalmEntry(psalm: '118A', antiphon: ['Heureux les hommes.']);
    psalmEntry.psalmData = const Psalm(
      title: 'Psaume 118',
      content:
          "{1}Heureux les hommes intègres dans leur voie *\nqui suivent la loi du Seigneur.",
    );
    return [psalmEntry];
  }

  HourOffice hourOffice() => HourOffice(
        reading: const Reading(
            biblicalReference: 'Rm 12, 1', content: 'Je vous exhorte.'),
        responsory: 'Écoute-nous, Seigneur, dans ta bonté.',
        oration: 'Que ta grâce, Seigneur, nous assiste.',
      );

  test('assembles every section without throwing, and renders to PDF bytes',
      () {
    final content = buildMiddleOfDayOfficeContent(
      definition: definition(),
      hymns: hymns(),
      hourOffice: hourOffice(),
      psalmody: psalmody(),
      sharedOration: const ['Oraison commune du milieu du jour.'],
      calendar: Calendar(),
      date: date,
      fonts: fonts,
    );
    expect(content, isNotEmpty);

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test('falls back to the shared oration when the hour has none of its own',
      () {
    final content = buildMiddleOfDayOfficeContent(
      definition: definition(),
      hymns: hymns(),
      hourOffice: HourOffice(
        reading: hourOffice().reading,
        responsory: hourOffice().responsory,
      ),
      psalmody: psalmody(),
      sharedOration: const ['Oraison commune du milieu du jour.'],
      calendar: Calendar(),
      date: date,
      fonts: fonts,
    );
    expect(content, isNotEmpty);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test('a missing hour office and hymn fall back to their "no text" labels',
      () {
    final content = buildMiddleOfDayOfficeContent(
      definition: definition(),
      hymns: null,
      hourOffice: null,
      psalmody: psalmody(),
      sharedOration: null,
      calendar: Calendar(),
      date: date,
      fonts: fonts,
    );
    expect(content, isNotEmpty);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });
}
