import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;

/// The app's own fonts, embedded in an exported PDF so liturgical glyphs
/// (R/, V/, *, +) and typography match what's on screen — see
/// yaml_text_pdf.dart and psalm_pdf.dart.
class PdfFonts {
  final pw.Font regular;
  final pw.Font italic;
  final pw.Font bold;
  final pw.Font symbols;

  const PdfFonts({
    required this.regular,
    required this.italic,
    required this.bold,
    required this.symbols,
  });

  static Future<PdfFonts>? _cache;

  /// Loaded once per app run and reused for every export after that — the 4
  /// files never change, so there's nothing to gain from reloading and
  /// reparsing them on every tap of "Partager".
  static Future<PdfFonts> load() => _cache ??= _load();

  static Future<PdfFonts> _load() async {
    // The app's LibertinusSerif-*.otf ship as OpenType/CFF ("OTTO"), which
    // package:pdf's TrueType parser can't read — it silently falls back to
    // Helvetica for glyphs it fails to resolve, which then throws on anything
    // outside Latin1 (e.g. the curly apostrophe YamlTextParser's typography
    // uses). LibertinusSerif-*.ttf are the same typeface (Libertinus 7.051,
    // OFL), but built as real TrueType (glyf) outlines — see
    // LibertinusSerif-OFL.txt — bundled here only for PDF export; the app's
    // on-screen rendering keeps using the .otf ones under the "LibertinusSerif"
    // font family, which Flutter's own (Skia) renderer reads just fine.
    final (regularData, italicData, boldData, symbolsData) = await (
      rootBundle.load('assets/fonts/LibertinusSerif-Regular.ttf'),
      rootBundle.load('assets/fonts/LibertinusSerif-Italic.ttf'),
      rootBundle.load('assets/fonts/LibertinusSerif-Bold.ttf'),
      rootBundle.load('assets/fonts/LiturgicalSymbols-Regular.ttf'),
    ).wait;
    return PdfFonts(
      regular: pw.Font.ttf(regularData),
      italic: pw.Font.ttf(italicData),
      bold: pw.Font.ttf(boldData),
      symbols: pw.Font.ttf(symbolsData),
    );
  }
}
