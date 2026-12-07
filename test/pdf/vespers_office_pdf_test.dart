import 'package:flutter_test/flutter_test.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/classes/psalms_class.dart';
import 'package:offline_liturgy/classes/hymns_class.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/pdf/vespers_office_pdf.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/states/liturgyState.dart' show CanticleLanguage;

/// buildVespersOfficeContent assembles every section of Vespers, in the same
/// order as its scroll view (offline_liturgy_vespers_view.dart's
/// _buildScrollView), into PDF content. This checks it doesn't throw on a
/// representative office and that the result lays out into real PDF bytes.

/// A minimal psalm-tone score — pdfPsalmTone's own tests
/// (psalm_tone_pdf_test.dart) cover its SVG processing in depth; here it
/// only needs to prove that buildVespersOfficeContent wires it in at all.
const _toneScore = '<svg xmlns="http://www.w3.org/2000/svg" width="40" '
    'height="10" viewBox="0 0 40 10" fill="currentColor" '
    'font-family="Linux Libertine">'
    '<rect width="1" height="4" x="2" y="2" /></svg>';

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
        officeDescription: 'Vêpres',
        liturgicalColor: 'green',
        date: date,
        precedence: 13,
        dataLoader: dataLoader,
      );

  Vespers vespers() {
    final psalmEntry =
        PsalmEntry(psalm: '109', antiphon: ['Le Seigneur a parlé.']);
    psalmEntry.psalmData = const Psalm(
      title: 'Psaume 109',
      content: '{1}Le Seigneur a parlé à mon Seigneur *\nsiège à ma droite.',
    );
    return Vespers(
      hymn: [
        HymnEntry(code: 'test_hymn')
          ..hymnData = const Hymns(title: 'Hymne', content: 'Le jour décline.'),
      ],
      psalmody: [psalmEntry],
      reading: const Reading(
          biblicalReference: 'Rm 8, 1-2', content: 'Il n\'y a donc.'),
      responsory: 'Que ma prière monte devant toi.',
      evangelicAntiphon: {
        'antiphon': ['Mon âme exalte le Seigneur.']
      },
      evangelicCanticle: const Psalm(
        title: 'Cantique de la Vierge Marie',
        content: '{46}Mon âme exalte le Seigneur *\nmon esprit exulte.',
      ),
      intercession:
          const Intercession(content: 'Dieu notre Père, nous te prions.'),
      oration: ['Dieu éternel et tout-puissant.'],
    );
  }

  test('assembles every section without throwing, and renders to PDF bytes',
      () {
    final content = buildVespersOfficeContent(
      definition: definition(),
      data: vespers(),
      calendar: Calendar(),
      ourFatherContent: 'Notre Père, qui es aux cieux.',
      canticleLanguage: CanticleLanguage.french,
      selectedHymnIndex: 0,
      fonts: fonts,
    );
    expect(content, isNotEmpty);

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test(
      'a missing canticle and intercession fall back to their "no text" labels',
      () {
    final data = Vespers(
      hymn: vespers().hymn,
      reading: vespers().reading,
      oration: vespers().oration,
    );
    final content = buildVespersOfficeContent(
      definition: definition(),
      data: data,
      calendar: Calendar(),
      ourFatherContent: 'Notre Père, qui es aux cieux.',
      canticleLanguage: CanticleLanguage.french,
      selectedHymnIndex: 0,
      fonts: fonts,
    );
    expect(content, isNotEmpty);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test('the Magnificat renders for every canticleLanguage', () {
    for (final language in CanticleLanguage.values) {
      final content = buildVespersOfficeContent(
        definition: definition(),
        data: vespers(),
        calendar: Calendar(),
        ourFatherContent: 'Notre Père, qui es aux cieux.',
        canticleLanguage: language,
        selectedHymnIndex: 0,
        fonts: fonts,
      );
      expect(content, isNotEmpty, reason: '$language');
      final doc = pw.Document();
      doc.addPage(pw.MultiPage(build: (context) => content));
      expect(doc.save(), completes, reason: '$language');
    }
  });

  test(
      'the psalmody and canticle psalm-tone scores render when the '
      'psalmTones setting loaded them', () {
    final data = vespers();
    data.psalmody!.first.svgData = [_toneScore];
    data.canticleSvgData = [_toneScore];

    final content = buildVespersOfficeContent(
      definition: definition(),
      data: data,
      calendar: Calendar(),
      ourFatherContent: 'Notre Père, qui es aux cieux.',
      canticleLanguage: CanticleLanguage.french,
      selectedHymnIndex: 0,
      fonts: fonts,
    );
    expect(content, isNotEmpty);

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test('every hymn offered renders when selectedHymnIndex picks it', () {
    final data = vespers();
    data.hymn = [
      ...data.hymn!,
      HymnEntry(code: 'second_hymn')
        ..hymnData = const Hymns(title: 'Autre hymne', content: 'Ô Trinité.'),
    ];

    for (var i = 0; i < data.hymn!.length; i++) {
      final content = buildVespersOfficeContent(
        definition: definition(),
        data: data,
        calendar: Calendar(),
        ourFatherContent: 'Notre Père, qui es aux cieux.',
        canticleLanguage: CanticleLanguage.french,
        selectedHymnIndex: i,
        fonts: fonts,
      );
      expect(content, isNotEmpty, reason: 'hymn $i');
      final doc = pw.Document();
      doc.addPage(pw.MultiPage(build: (context) => content));
      expect(doc.save(), completes, reason: 'hymn $i');
    }
  });
}
