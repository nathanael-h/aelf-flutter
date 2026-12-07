import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:aelf_flutter/pdf/office_pdf_export.dart';

/// officePdfTitle names the exported file and the PDF's own title metadata
/// (what most viewers show in their window/tab title instead of the
/// filename) — see every office view's own _exportPdf. In the running app,
/// French locale data is ready by the time this runs (loaded as a side
/// effect of MaterialApp's own localization setup); a bare unit test has to
/// load it itself.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('fr_FR'));

  test('combines the office name and the French date, no weekday', () {
    expect(officePdfTitle('Vêpres', DateTime(2026, 12, 3)),
        'Vêpres du 3 décembre 2026');
    expect(officePdfTitle('Laudes', DateTime(2026, 1, 1)),
        'Laudes du 1 janvier 2026');
  });

  test('the page number alternates sides, the title opposite', () {
    expect(pdfFooterEnds(1, 'Vêpres'), (left: 'Vêpres', right: '1'));
    expect(pdfFooterEnds(2, 'Vêpres'), (left: '2', right: 'Vêpres'));
    expect(pdfFooterEnds(3, 'Vêpres'), (left: 'Vêpres', right: '3'));
  });

  test('buildOfficePdfBytes accepts a title and still renders real bytes',
      () async {
    final bytes = await buildOfficePdfBytes(
      [pw.Text('Contenu.')],
      title: officePdfTitle('Vêpres', DateTime(2026, 12, 3)),
    );
    expect(bytes, isNotEmpty);
  });
}
