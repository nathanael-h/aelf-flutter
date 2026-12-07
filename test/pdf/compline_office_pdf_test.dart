import 'package:flutter_test/flutter_test.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/classes/psalms_class.dart';
import 'package:offline_liturgy/classes/hymns_class.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/pdf/compline_office_pdf.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/states/liturgyState.dart' show CanticleLanguage;

/// buildComplineOfficeContent assembles every section of Compline, in the
/// same order as its scroll view (offline_liturgy_compline_view.dart's
/// _buildScrollView), into PDF content.

/// A minimal psalm-tone score — pdfPsalmTone's own tests
/// (psalm_tone_pdf_test.dart) cover its SVG processing in depth; here it
/// only needs to prove that buildComplineOfficeContent wires it in at all.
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

  ComplineDefinition definition() => ComplineDefinition(
        context: CelebrationContext(
          celebrationCode: 'ot_1_1',
          celebrationTitle: 'Lundi de la 1re semaine',
          officeDescription: 'Complies du lundi',
          liturgicalColor: 'green',
          date: date,
          precedence: 13,
          dataLoader: dataLoader,
        ),
        dayOfCompline: 'monday',
      );

  Compline compline() {
    final psalmEntry =
        PsalmEntry(psalm: '4', antiphon: ['Dans la paix du Seigneur.']);
    psalmEntry.psalmData = const Psalm(
      title: 'Psaume 4',
      content: "{1}Quand je crie, réponds-moi *\nDieu de ma justice.",
    );
    return Compline(
      commentary: 'Pas de complies ce soir, sauf exception.',
      hymns: [
        HymnEntry(code: 'test_hymn')
          ..hymnData =
              const Hymns(title: 'Hymne', content: 'Avant la fin du jour.'),
      ],
      psalmody: [psalmEntry],
      reading: const Reading(
          biblicalReference: 'Dt 6, 4-7', content: 'Écoute, Israël.'),
      responsory: 'En tes mains, Seigneur, je remets mon esprit.',
      evangelicAntiphon: {
        'antiphon': ['Sauve-nous, Seigneur, veillant sur nous.']
      },
      evangelicCanticle: const Psalm(
        title: 'Cantique de Siméon',
        content: "{29}Maintenant, Seigneur *\ntu peux laisser ton serviteur.",
      ),
      oration: ['Visite cette maison, Seigneur.'],
      marialHymnRef: [
        HymnEntry(code: 'salve_regina')
          ..hymnData =
              const Hymns(title: 'Salve Regina', content: 'Salut, Reine.'),
      ],
      confiteor:
          const Hymns(title: 'Confiteor', content: 'Je confesse à Dieu.'),
    );
  }

  test('assembles every section without throwing, and renders to PDF bytes',
      () {
    final content = buildComplineOfficeContent(
      definition: definition(),
      data: compline(),
      calendar: Calendar(),
      canticleLanguage: CanticleLanguage.french,
      selectedHymnIndex: 0,
      selectedMarialHymnIndex: 0,
      fonts: fonts,
    );
    expect(content, isNotEmpty);

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test(
      'a missing canticle, confiteor and marial hymn fall back to their labels',
      () {
    final data = Compline(
      hymns: compline().hymns,
      reading: compline().reading,
      oration: compline().oration,
    );
    final content = buildComplineOfficeContent(
      definition: definition(),
      data: data,
      calendar: Calendar(),
      canticleLanguage: CanticleLanguage.french,
      selectedHymnIndex: 0,
      selectedMarialHymnIndex: 0,
      fonts: fonts,
    );
    expect(content, isNotEmpty);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test('the Nunc dimittis renders for every canticleLanguage', () {
    for (final language in CanticleLanguage.values) {
      final content = buildComplineOfficeContent(
        definition: definition(),
        data: compline(),
        calendar: Calendar(),
        canticleLanguage: language,
        selectedHymnIndex: 0,
        selectedMarialHymnIndex: 0,
        fonts: fonts,
      );
      expect(content, isNotEmpty, reason: '$language');
      final doc = pw.Document();
      doc.addPage(pw.MultiPage(build: (context) => content));
      expect(doc.save(), completes, reason: '$language');
    }
  });

  test(
      'the psalmody psalm-tone score renders when the psalmTones setting '
      'loaded it', () {
    final data = compline();
    data.psalmody!.first.svgData = [_toneScore];

    final content = buildComplineOfficeContent(
      definition: definition(),
      data: data,
      calendar: Calendar(),
      canticleLanguage: CanticleLanguage.french,
      selectedHymnIndex: 0,
      selectedMarialHymnIndex: 0,
      fonts: fonts,
    );
    expect(content, isNotEmpty);

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test('every hymn and Marial hymn offered renders when its index picks it',
      () {
    final data = compline();
    data.hymns = [
      ...data.hymns!,
      HymnEntry(code: 'second_hymn')
        ..hymnData = const Hymns(title: 'Autre hymne', content: 'Ô Trinité.'),
    ];
    data.marialHymnRef = [
      ...data.marialHymnRef!,
      HymnEntry(code: 'second_marial_hymn')
        ..hymnData =
            const Hymns(title: 'Autre hymne mariale', content: 'Ave Maris.'),
    ];

    for (var i = 0; i < data.hymns!.length; i++) {
      final content = buildComplineOfficeContent(
        definition: definition(),
        data: data,
        calendar: Calendar(),
        canticleLanguage: CanticleLanguage.french,
        selectedHymnIndex: i,
        selectedMarialHymnIndex: i,
        fonts: fonts,
      );
      expect(content, isNotEmpty, reason: 'hymn $i');
      final doc = pw.Document();
      doc.addPage(pw.MultiPage(build: (context) => content));
      expect(doc.save(), completes, reason: 'hymn $i');
    }
  });
}
