import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;

/// The app's own fonts, embedded in an exported PDF so liturgical glyphs
/// (R/, V/, *, +) and typography match what's on screen — see
/// yaml_text_pdf.dart and psalm_pdf.dart.
class PdfFonts {
  final pw.Font regular;
  final pw.Font italic;
  final pw.Font symbols;

  const PdfFonts({
    required this.regular,
    required this.italic,
    required this.symbols,
  });

  static Future<PdfFonts> load() async {
    // LibertinusSerif ships as OpenType/CFF ("OTTO"), which package:pdf's
    // TrueType parser can't read — it silently falls back to Helvetica for
    // glyphs it fails to resolve, which then throws on anything outside
    // Latin1 (e.g. the curly apostrophe YamlTextParser's typography uses).
    // RobotoLiturgy is a real TrueType (glyf) font, like LiturgicalSymbols.
    final regularData =
        await rootBundle.load('assets/fonts/RobotoLiturgy-Regular.ttf');
    final italicData =
        await rootBundle.load('assets/fonts/RobotoLiturgy-Italic.ttf');
    final symbolsData =
        await rootBundle.load('assets/fonts/LiturgicalSymbols-Regular.ttf');
    return PdfFonts(
      regular: pw.Font.ttf(regularData),
      italic: pw.Font.ttf(italicData),
      symbols: pw.Font.ttf(symbolsData),
    );
  }
}
