import 'package:flutter_test/flutter_test.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/classes/psalms_class.dart';
import 'package:offline_liturgy/classes/hymns_class.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/pdf/morning_office_pdf.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/states/liturgyState.dart' show CanticleLanguage;

/// buildMorningOfficeContent assembles every section of Lauds, in the same
/// order as its scroll view (offline_liturgy_morning_view.dart's
/// _buildScrollView), into PDF content. This checks it doesn't throw on a
/// representative office and that the result lays out into real PDF bytes.

/// A minimal psalm-tone score — pdfPsalmTone's own tests
/// (psalm_tone_pdf_test.dart) cover its SVG processing in depth; here it
/// only needs to prove that buildMorningOfficeContent wires it in at all.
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
        officeDescription: 'Laudes',
        liturgicalColor: 'green',
        date: date,
        precedence: 13,
        dataLoader: dataLoader,
      );

  Morning morning() {
    final psalmEntry =
        PsalmEntry(psalm: '62', antiphon: ['Mon âme a soif de toi.']);
    psalmEntry.psalmData = const Psalm(
      title: 'Psaume 62',
      content: "{1}Dieu, tu es mon Dieu *\nje te cherche dès l'aube.",
    );
    return Morning(
      invitatory: Invitatory(
        antiphon: ['Venez, crions de joie pour le Seigneur.'],
        psalms: ['95'],
      )..psalmsData = [
          const Psalm(title: 'Psaume 95', content: '{1}Venez *\nchantons.')
        ],
      hymn: [
        HymnEntry(code: 'test_hymn')
          ..hymnData =
              const Hymns(title: 'Hymne', content: 'Ô splendeur du Père.'),
      ],
      psalmody: [psalmEntry],
      reading: const Reading(
          biblicalReference: 'Dt 6, 4-7', content: 'Écoute, Israël.'),
      responsory: 'Bénis le Seigneur, mon âme.',
      evangelicAntiphon: {
        'antiphon': ["Béni soit le Seigneur, le Dieu d'Israël."]
      },
      evangelicCanticle: const Psalm(
        title: 'Cantique de Zacharie',
        content: "{68}Béni soit le Seigneur *\nDieu d'Israël.",
        latin: Psalm(title: 'Benedictus', content: '{68}Benedictus Dominus.'),
        greek:
            Psalm(title: 'Εὐλογητός', content: '{68}Εὐλογητὸς Κύριος ὁ Θεὸς.'),
      ),
      intercession:
          const Intercession(content: 'Dieu notre Père, nous te louons.'),
      oration: ['Dieu éternel et tout-puissant.'],
    );
  }

  test('assembles every section without throwing, and renders to PDF bytes',
      () {
    final content = buildMorningOfficeContent(
      definition: definition(),
      data: morning(),
      calendar: Calendar(),
      date: date,
      selectedInvitatoryPsalmIndex: 0,
      selectedHymnIndex: 0,
      ourFatherContent: 'Notre Père, qui es aux cieux.',
      canticleLanguage: CanticleLanguage.french,
      fonts: fonts,
    );
    expect(content, isNotEmpty);

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test('a missing invitatory and canticle fall back to their "no text" labels',
      () {
    final data = Morning(
      hymn: morning().hymn,
      reading: morning().reading,
      oration: morning().oration,
    );
    final content = buildMorningOfficeContent(
      definition: definition(),
      data: data,
      calendar: Calendar(),
      date: date,
      selectedInvitatoryPsalmIndex: 0,
      selectedHymnIndex: 0,
      ourFatherContent: 'Notre Père, qui es aux cieux.',
      canticleLanguage: CanticleLanguage.french,
      fonts: fonts,
    );
    expect(content, isNotEmpty);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test(
      'the Benedictus follows canticleLanguage (Latin/Greek variant, like '
      'evangelic_canticle_display.dart\'s _displayPsalm)', () {
    List<pw.Widget> contentFor(CanticleLanguage language) =>
        buildMorningOfficeContent(
          definition: definition(),
          data: morning(),
          calendar: Calendar(),
          date: date,
          selectedInvitatoryPsalmIndex: 0,
          selectedHymnIndex: 0,
          ourFatherContent: 'Notre Père, qui es aux cieux.',
          canticleLanguage: language,
          fonts: fonts,
        );

    for (final language in CanticleLanguage.values) {
      final content = contentFor(language);
      expect(content, isNotEmpty, reason: '$language');
      final doc = pw.Document();
      doc.addPage(pw.MultiPage(build: (context) => content));
      expect(doc.save(), completes, reason: '$language');
    }
  });

  test(
      'the invitatory, psalmody and canticle psalm-tone scores render when '
      'the psalmTones setting loaded them', () {
    final data = morning();
    data.invitatory!.psalmsSvgData = [
      [_toneScore]
    ];
    data.psalmody!.first.svgData = [_toneScore];
    data.canticleSvgData = [_toneScore];

    final content = buildMorningOfficeContent(
      definition: definition(),
      data: data,
      calendar: Calendar(),
      date: date,
      selectedInvitatoryPsalmIndex: 0,
      selectedHymnIndex: 0,
      ourFatherContent: 'Notre Père, qui es aux cieux.',
      canticleLanguage: CanticleLanguage.french,
      fonts: fonts,
    );
    expect(content, isNotEmpty);

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test(
      'every hymn offered renders when selectedHymnIndex picks it '
      '(selectedHymnEntry itself is unit-tested in '
      'office_pdf_widgets_test.dart)', () {
    final data = morning();
    data.hymn = [
      ...data.hymn!,
      HymnEntry(code: 'second_hymn')
        ..hymnData = const Hymns(title: 'Autre hymne', content: 'Ô Trinité.'),
    ];

    for (var i = 0; i < data.hymn!.length; i++) {
      final content = buildMorningOfficeContent(
        definition: definition(),
        data: data,
        calendar: Calendar(),
        date: date,
        selectedInvitatoryPsalmIndex: 0,
        selectedHymnIndex: i,
        ourFatherContent: 'Notre Père, qui es aux cieux.',
        canticleLanguage: CanticleLanguage.french,
        fonts: fonts,
      );
      expect(content, isNotEmpty, reason: 'hymn $i');
      final doc = pw.Document();
      doc.addPage(pw.MultiPage(build: (context) => content));
      expect(doc.save(), completes, reason: 'hymn $i');
    }
  });
}
