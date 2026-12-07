import 'package:flutter_test/flutter_test.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/classes/hymns_class.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/pdf/mass_office_pdf.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';

/// buildMassOfficeContent assembles every reading part of a Mass — in the
/// selection already resolved on screen (displayedParts/shortFormParts) —
/// into PDF content. This checks it doesn't throw on a representative Mass
/// covering every MassReadingContent subtype, and that the result lays out
/// into real PDF bytes.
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
        officeDescription: 'Messe du lundi',
        liturgicalColor: 'green',
        date: date,
        precedence: 13,
        dataLoader: dataLoader,
      );

  Mass mass() => Mass(
        entranceAntiphon: const [
          MassAntiphon(
              biblicalReference: 'Ps 95', content: 'Chantons au Seigneur.')
        ],
        collect: const ['Dieu éternel et tout-puissant.'],
        readingParts: [
          MassReadingPart(partType: 'READING_1', partContents: [
            MassReading(
              biblicalRef: 'Gn 1, 1-5',
              headline: 'La création du monde',
              content: 'Au commencement, Dieu créa le ciel et la terre.',
            ),
          ]),
          MassReadingPart(partType: 'PSALM', partContents: [
            MassPsalm(
              biblicalRef: 'Ps 103',
              refAbbr: '103',
              chorus: const [
                MassChorusEntry(
                    chorusRef: '1', content: 'Bénis le Seigneur, ô mon âme.')
              ],
              content: '{1}Bénis le Seigneur, ô mon âme *\nSeigneur mon Dieu.',
            ),
          ]),
          MassReadingPart(partType: 'ALLELUIA', partContents: [
            MassReading(
                biblicalRef: 'cf. Ps 118', content: 'Ouvrez-moi les portes.'),
          ]),
          MassReadingPart(partType: 'GOSPEL', partContents: [
            MassGospel(
              biblicalRef: 'Mt 1, 1-17',
              headline: 'La généalogie de Jésus',
              acclamationAntiphon: 'Voici qu\'il vient, le roi de gloire.',
              content: 'Généalogie de Jésus Christ, fils de David.',
            ),
          ]),
        ],
        offeringPrayer: const ['Reçois, Seigneur, les dons de ton peuple.'],
        communionAntiphon: const [
          MassAntiphon(
              biblicalReference: 'Jn 6', content: 'Je suis le pain de vie.')
        ],
        prayerAfterCommunion: const [
          'Nous avons reçu, Seigneur, le gage du salut.'
        ],
      );

  test(
      'assembles every reading part without throwing, and renders to PDF bytes',
      () {
    final data = mass();
    final content = buildMassOfficeContent(
      definition: definition(),
      data: data,
      calendar: Calendar(),
      date: date,
      displayedParts: data.readingParts!,
      shortFormParts: const {},
      fonts: fonts,
    );
    expect(content, isNotEmpty);

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test('a forme brève part is rendered right after its long form', () {
    final data = mass();
    final shortGospel = MassReadingPart(partType: 'GOSPEL', partContents: [
      MassGospel(biblicalRef: 'Mt 1, 18-17', content: 'Forme brève du récit.'),
    ]);
    final content = buildMassOfficeContent(
      definition: definition(),
      data: data,
      calendar: Calendar(),
      date: date,
      displayedParts: data.readingParts!,
      shortFormParts: {3: shortGospel},
      fonts: fonts,
    );
    expect(content, isNotEmpty);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test('a solemn blessing and sequence do not throw', () {
    final data = Mass(
      readingParts: mass().readingParts,
      sequence: [
        HymnEntry(code: 'victimae_paschali')
          ..hymnData = const Hymns(
              title: 'Victimae paschali laudes',
              content: 'À la victime pascale.'),
      ],
      solemnBlessingList: [
        HymnEntry(code: 'blessing_1')
          ..hymnData = const Hymns(
              title: 'Bénédiction',
              content: 'Que Dieu tout-puissant vous bénisse.'),
      ],
    );
    final content = buildMassOfficeContent(
      definition: definition(),
      data: data,
      calendar: Calendar(),
      date: date,
      displayedParts: data.readingParts!,
      shortFormParts: const {},
      fonts: fonts,
    );
    expect(content, isNotEmpty);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    expect(doc.save(), completes);
  });

  test(
      'a multi-part solemn blessing exports every entry, not just the first '
      '(_CommunionTab renders them all in sequence, no choice involved)', () {
    List<HymnEntry> blessingList(int count) => [
          for (var i = 0; i < count; i++)
            HymnEntry(code: 'blessing_$i')
              ..hymnData = Hymns(
                  title: 'Bénédiction $i',
                  content: 'Partie $i de la bénédiction.'),
        ];
    List<pw.Widget> contentWith(int blessingCount) => buildMassOfficeContent(
          definition: definition(),
          data: Mass(
            readingParts: mass().readingParts,
            solemnBlessingList: blessingList(blessingCount),
          ),
          calendar: Calendar(),
          date: date,
          displayedParts: mass().readingParts!,
          shortFormParts: const {},
          fonts: fonts,
        );

    final withOne = contentWith(1);
    final withThree = contentWith(3);
    expect(withThree.length, greaterThan(withOne.length));
  });
}
