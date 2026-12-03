import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/pdf/psalm_tone_pdf.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';

/// A trimmed but representative psalm-tone score, shaped like a real
/// assets/svg/psalm-tones/*.svg file (offline_liturgy): a `<style>` element
/// (ignored by package:pdf's SvgParser — see psalm_tone_pdf.dart), a plain
/// `<rect>`/`<path>`, a `<text>`/`<tspan>` note name in the "Linux Libertine"
/// font pdfPsalmTone must remap, a bold "+" mediant mark using the same
/// `color="rgba(...)"` antiphon-red notation preprocessPsalmSvg substitutes,
/// and an embedded MIDI `<metadata>` block that must be stripped, not fed to
/// the XML/SVG parser.
const _sampleTone = '''
<svg xmlns="http://www.w3.org/2000/svg" width="120.5" height="20.3" viewBox="0 -3.52 55.16 9.65" fill="currentColor" font-family="Linux Libertine"><style type="text/css">tspan{white-space:pre}</style><rect width=".2" height="4" x="0" y="-2" ry="0" transform="translate(24.095 1.292)" /><path stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width=".1" d="M.05 3.292h55.06" /><text font-size="1.85" text-anchor="start" transform="translate(7.785 -2.226)">
<tspan>Sol</tspan>
</text><text color="rgba(100.0000%, 0.0000%, 0.0000%, 100.0000%)" font-size="3.3" font-weight="bold" text-anchor="start" transform="translate(40.804 5.573)">
<tspan>+</tspan>
</text><metadata id="midi">TVRoZAAAAAYAAQACAYBNVHJrAAAAQwD/AQljcmVhdG9yOiAA/w==</metadata></svg>
''';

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

  group('pdfPsalmTone', () {
    test('renders a real-shaped score to PDF bytes', () async {
      await expectRendersFine([pdfPsalmTone(_sampleTone, fonts)]);
    });
  });

  group('pdfPsalmTones', () {
    test('null renders nothing', () {
      expect(pdfPsalmTones(null, fonts), isEmpty);
    });

    test('an empty list renders nothing', () {
      expect(pdfPsalmTones(const [], fonts), isEmpty);
    });

    test('one score renders one widget', () async {
      final widgets = pdfPsalmTones([_sampleTone], fonts);
      expect(widgets, hasLength(1));
      await expectRendersFine(widgets);
    });

    test(
        'several scores (a multi-system tone) render stacked, one widget '
        'each', () async {
      final widgets = pdfPsalmTones([_sampleTone, _sampleTone], fonts);
      expect(widgets, hasLength(2));
      await expectRendersFine(widgets);
    });
  });
}
