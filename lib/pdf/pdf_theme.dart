import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Same liturgical red as the app's light theme (see
/// lib/utils/theme_provider.dart) — a PDF page has no dark mode.
final PdfColor pdfLiturgicalRed = PdfColor.fromHex('#BF2328');

const double pdfBodyFontSize = 11;
const double pdfTitleFontSize = 14;
const double pdfOfficeTitleFontSize = 18;
const double pdfParagraphSpacing = 8;

final pw.EdgeInsets pdfPageMargin =
    const pw.EdgeInsets.fromLTRB(36, 48, 36, 48);
