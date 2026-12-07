import 'package:flutter_test/flutter_test.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/classes/psalms_class.dart';
import 'package:offline_liturgy/classes/hymns_class.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/pdf/readings_office_pdf.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';

/// buildReadingsOfficeContent assembles every section of the Office of
/// Readings, in the same order as its scroll view
/// (offline_liturgy_readings_view.dart's _buildScrollView), into PDF
/// content.

/// A minimal psalm-tone score — pdfPsalmTone's own tests
/// (psalm_tone_pdf_test.dart) cover its SVG processing in depth; here it
/// only needs to prove that buildReadingsOfficeContent wires it in at all.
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
        officeDescription: 'Office des lectures du lundi',
        liturgicalColor: 'green',
        date: date,
        precedence: 13,
        dataLoader: dataLoader,
      );

  Readings readings({bool withTeDeum = false}) {
    final psalmEntries = List.generate(3, (i) {
      final entry = PsalmEntry(psalm: '${i + 1}', antiphon: ['Antienne $i.']);
      entry.psalmData = Psalm(
        title: 'Psaume ${i + 1}',
        content: '{1}Verset du psaume $i *\nsuite du verset.',
      );
      return entry;
    });
    return Readings(
      hymn: [
        HymnEntry(code: 'test_hymn')
          ..hymnData = const Hymns(
              title: 'Hymne', content: 'Toi qui as fait la lumière.'),
      ],
      psalmody: psalmEntries,
      biblicalReading: const [
        BiblicalReading(
          title: 'Lecture biblique',
          ref: 'Gn 1, 1-5',
          subtitle: 'La création du monde',
          content: 'Au commencement, Dieu créa le ciel et la terre.',
          responsory: "C'est toi, Seigneur, qui as créé toutes choses.",
        ),
      ],
      patristicReading: const [
        PatristicReading(
          title: 'Saint Augustin',
          subtitle: "Commentaire sur les psaumes",
          content: 'Chantons au Seigneur un chant nouveau.',
          responsory: 'Chantons au Seigneur, car il est grand.',
        ),
      ],
      teDeum: withTeDeum
          ? const Hymns(title: 'Te Deum', content: 'Nous te louons, ô Dieu.')
          : null,
      verse: 'Que mes lèvres, Seigneur, disent ta louange.',
      oration: ['Dieu éternel et tout-puissant, qui éclaires cette nuit.'],
    );
  }

  test('assembles every section without throwing, and renders to PDF bytes',
      () {
    final content = buildReadingsOfficeContent(
      definition: definition(),
      data: readings(withTeDeum: true),
      calendar: Calendar(),
      date: date,
      teDeumLatin: false,
      selectedHymnIndex: 0,
      fonts: fonts,
    );
    expect(content, isNotEmpty);

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test('a missing biblical/patristic reading and Te Deum fall back correctly',
      () {
    final data = Readings(
      hymn: readings().hymn,
      psalmody: readings().psalmody,
      oration: readings().oration,
    );
    final content = buildReadingsOfficeContent(
      definition: definition(),
      data: data,
      calendar: Calendar(),
      date: date,
      teDeumLatin: false,
      selectedHymnIndex: 0,
      fonts: fonts,
    );
    expect(content, isNotEmpty);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test('a Latin Te Deum variant renders without throwing', () {
    final data = readings(withTeDeum: true);
    data.teDeum = Hymns(
      title: 'Te Deum',
      content: 'Nous te louons, ô Dieu.',
      latin: const Hymns(title: 'Te Deum', content: 'Te Deum laudamus.'),
    );
    final content = buildReadingsOfficeContent(
      definition: definition(),
      data: data,
      calendar: Calendar(),
      date: date,
      teDeumLatin: true,
      selectedHymnIndex: 0,
      fonts: fonts,
    );
    expect(content, isNotEmpty);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test(
      'the psalmody psalm-tone score renders when the psalmTones setting '
      'loaded it', () {
    final data = readings();
    data.psalmody!.first.svgData = [_toneScore];

    final content = buildReadingsOfficeContent(
      definition: definition(),
      data: data,
      calendar: Calendar(),
      date: date,
      teDeumLatin: false,
      selectedHymnIndex: 0,
      fonts: fonts,
    );
    expect(content, isNotEmpty);

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test('every hymn offered renders when selectedHymnIndex picks it', () {
    final data = readings();
    data.hymn = [
      ...data.hymn!,
      HymnEntry(code: 'second_hymn')
        ..hymnData = const Hymns(title: 'Autre hymne', content: 'Ô Trinité.'),
    ];

    for (var i = 0; i < data.hymn!.length; i++) {
      final content = buildReadingsOfficeContent(
        definition: definition(),
        data: data,
        calendar: Calendar(),
        date: date,
        teDeumLatin: false,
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
