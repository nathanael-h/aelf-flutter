import 'package:flutter_test/flutter_test.dart';
import 'package:offline_liturgy/classes/hymns_class.dart';
import 'package:offline_liturgy/classes/office_elements_class.dart';
import 'package:offline_liturgy/classes/psalms_class.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/antiphon_marker_icon.dart';
import 'package:aelf_flutter/pdf/office_pdf_widgets.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/states/liturgyState.dart' show CanticleLanguage;

/// pdfAntiphonsFrame/pdfEvangelicAntiphonsFrame pick the A/ marker the same
/// way AntiphonWidget/evangelic_canticle_display.dart's _buildAntiphonBlock
/// do on screen. These check the marker assignment and that the result lays
/// out into real PDF bytes (a wrong font for the A/ glyph would throw, as
/// the curly-apostrophe bug did — see yaml_text_pdf_test.dart).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PdfFonts fonts;
  setUpAll(() async {
    fonts = await PdfFonts.load();
  });

  Future<void> expectRendersFine(List<pw.Widget> content) async {
    expect(content, isNotEmpty);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (context) => content));
    await doc.save();
  }

  group('pdfAntiphonsFrame', () {
    test('a single antiphon renders (single marker, no subscript)', () async {
      await expectRendersFine(pdfAntiphonsFrame(['Antienne unique.'], fonts));
    });

    test('two antiphons render (first/second markers)', () async {
      await expectRendersFine(pdfAntiphonsFrame(
          ['Première antienne.', 'Seconde antienne.'], fonts));
    });

    test('three antiphons render (first/second/third markers)', () async {
      await expectRendersFine(
          pdfAntiphonsFrame(['Première.', 'Seconde.', 'Troisième.'], fonts));
    });

    test('no antiphon produces no widget', () {
      expect(pdfAntiphonsFrame(const [], fonts), isEmpty);
    });
  });

  group('pdfAntiphonFrame', () {
    // pdfAntiphonFrame wraps its Column in pdfKeepBlockTogether (see its own
    // tests in pdf_page_break_test.dart) — unwrap that first.
    pw.Column columnOf(List<pw.Widget> children) =>
        (pdfAntiphonFrame(children) as pw.Inseparable).child as pw.Column;

    test(
        'frames with a separator above and below, not a bordered box '
        '(AntiphonFrame has no box on screen — see antiphon_frame.dart), '
        'with extra room left below the closing one', () async {
      final framed = columnOf([pw.Text('Texte.')]);
      expect(framed.children, hasLength(6));
      // A separator (Center > Row of hairlines + diamond), not a Container
      // with a BoxDecoration border.
      expect(framed.children[0], isA<pw.Center>());
      expect(framed.children[4], isA<pw.Center>());
      // More space below the closing separator than the SizedBox above the
      // opening one (both at index 1 and 3).
      final topGap = framed.children[1] as pw.SizedBox;
      final bottomGap = framed.children[5] as pw.SizedBox;
      expect(bottomGap.height, greaterThan(topGap.height!));
      await expectRendersFine([framed]);
    });

    test(
        'each separator draws two distinct line widgets, not the same '
        'instance twice (package:pdf widgets carry their own mutable '
        'layout box — reusing one twice makes both paint at whichever '
        'position was laid out last, so only one line would ever show)', () {
      final separator = columnOf(const []).children[0] as pw.Center;
      final row = separator.child as pw.Row;
      expect(row.children, hasLength(5));
      expect(row.children[0], isNot(same(row.children[4])));
    });
  });

  group('pdfEvangelicAntiphonsFrame', () {
    test('a single common antiphon renders (single marker)', () async {
      await expectRendersFine(pdfEvangelicAntiphonsFrame({
        'antiphon': ['Antienne commune.']
      }, fonts));
    });

    test('several common antiphons render (numbered markers)', () async {
      await expectRendersFine(pdfEvangelicAntiphonsFrame({
        'antiphon': ['Première.', 'Seconde.']
      }, fonts));
    });

    test('year A/B/C antiphons render (yearA/B/C markers)', () async {
      await expectRendersFine(pdfEvangelicAntiphonsFrame({
        'A': ['Antienne année A.'],
        'B': ['Antienne année B.'],
        'C': ['Antienne année C.'],
      }, fonts));
    });

    test('no antiphon produces no widget', () {
      expect(pdfEvangelicAntiphonsFrame(const {}, fonts), isEmpty);
    });
  });

  group('pdfAntiphonMarker', () {
    test('every marker kind renders without throwing', () async {
      final markers = [
        AntiphonMarker.single,
        AntiphonMarker.first,
        AntiphonMarker.second,
        AntiphonMarker.third,
        AntiphonMarker.yearA,
        AntiphonMarker.yearB,
        AntiphonMarker.yearC,
        AntiphonMarker.numbered(4),
      ];
      await expectRendersFine(
          [for (final m in markers) pdfAntiphonMarker(m, fonts)]);
    });
  });

  group('displayCanticleFor', () {
    const canticle = Psalm(
      title: 'Cantique de Zacharie',
      content: 'Béni soit le Seigneur.',
      latin: Psalm(title: 'Benedictus', content: 'Benedictus Dominus.'),
      greek: Psalm(title: 'Εὐλογητός', content: 'Εὐλογητὸς Κύριος.'),
    );

    test('french returns the canticle itself', () {
      expect(displayCanticleFor(canticle, CanticleLanguage.french),
          same(canticle));
    });

    test('latin returns its Latin variant', () {
      final result = displayCanticleFor(canticle, CanticleLanguage.latin);
      expect(result.title, 'Benedictus');
      expect(result.content, 'Benedictus Dominus.');
    });

    test('greek returns its Greek variant', () {
      final result = displayCanticleFor(canticle, CanticleLanguage.greek);
      expect(result.title, 'Εὐλογητός');
      expect(result.content, 'Εὐλογητὸς Κύριος.');
    });

    test('falls back to the canticle itself when a variant is missing', () {
      const noVariants = Psalm(title: 'Cantique', content: 'Texte.');
      expect(displayCanticleFor(noVariants, CanticleLanguage.latin),
          same(noVariants));
      expect(displayCanticleFor(noVariants, CanticleLanguage.greek),
          same(noVariants));
    });
  });

  group('selectedHymnEntry', () {
    final first = HymnEntry(code: 'first')
      ..hymnData = const Hymns(title: 'Première hymne', content: 'Texte 1.');
    final second = HymnEntry(code: 'second')
      ..hymnData = const Hymns(title: 'Seconde hymne', content: 'Texte 2.');

    test('no hymns returns null', () {
      expect(selectedHymnEntry(null, 0), isNull);
      expect(selectedHymnEntry(const [], 0), isNull);
    });

    test('picks the hymn at selectedIndex, the same as HymnSelectorWithTitle',
        () {
      expect(selectedHymnEntry([first, second], 0), same(first));
      expect(selectedHymnEntry([first, second], 1), same(second));
    });

    test(
        'an out-of-range index clamps, like HymnSelectorWithTitle and '
        'ReadingChoiceSelector already do on screen', () {
      expect(selectedHymnEntry([first, second], 5), same(second));
      expect(selectedHymnEntry([first, second], -1), same(first));
    });
  });
}
