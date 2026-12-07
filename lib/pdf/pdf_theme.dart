import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Same liturgical red as the app's light theme (see
/// lib/utils/theme_provider.dart) — a PDF page has no dark mode.
const String pdfLiturgicalRedHex = '#BF2328';
final PdfColor pdfLiturgicalRed = PdfColor.fromHex(pdfLiturgicalRedHex);

// Matches the app's own on-screen defaults at 100% zoom (body text 16,
// LiturgyPartTitle/OfficeTitle 20) rather than a print-sized 11pt — the
// export is meant to be comfortably readable, not densely typeset.
const double pdfBodyFontSize = 16;
const double pdfTitleFontSize = 20;
const double pdfOfficeTitleFontSize = 26;
const double pdfSmallFontSize = 13;
const double pdfFooterFontSize = 9;
const double pdfParagraphSpacing = 12;

final pw.EdgeInsets pdfPageMargin =
    const pw.EdgeInsets.fromLTRB(36, 48, 36, 48);

/// The page's printable width (buildOfficePdfBytes' own PdfPageFormat.a4,
/// minus pdfPageMargin) — the cap a psalm-tone score's width is clamped to
/// (see psalm_tone_pdf.dart), so a wide score never overflows the page.
final double pdfContentWidth =
    PdfPageFormat.a4.width - pdfPageMargin.left - pdfPageMargin.right;

/// The page's printable height (buildOfficePdfBytes' own PdfPageFormat.a4,
/// minus pdfPageMargin) — half of this is the size threshold
/// pdfKeepBlockTogether (pdf_page_break.dart) uses to decide whether a
/// block is worth moving whole to a fresh page.
final double pdfContentHeight =
    PdfPageFormat.a4.height - pdfPageMargin.top - pdfPageMargin.bottom;

/// Liturgical times whose office introduction (and, for Mass, the Alléluia)
/// differ: Lent and Holy Week. Shared by every office's own introduction
/// (see office_pdf_widgets.dart's pdfIntroductionSection) and Mass's own
/// Alléluia suppression (mass_office_pdf.dart).
const Set<String> lentOrHolyWeekTimes = {'lent', 'holyweek'};

bool isLentOrHolyWeek(String? liturgicalTime) =>
    lentOrHolyWeekTimes.contains(liturgicalTime);
