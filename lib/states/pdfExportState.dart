import 'package:flutter/foundation.dart';

import 'package:aelf_flutter/utils/share_helper.dart';

/// The liturgyType values whose view registers a PDF export with
/// [PdfExportState] — see offline_liturgy_morning_view.dart,
/// _mass_view.dart, _vespers_view.dart, _compline_view.dart,
/// _middle_of_day_view.dart and _readings_view.dart. aelf_home_page.dart's
/// "Partager" button checks this to decide whether to export a PDF instead
/// of sharing a link. Every offline office is exportable, so this is just
/// ShareHelper's own list of them — a second, hand-kept copy of the same
/// set would risk drifting from it as offline offices are added or removed.
final Set<String> pdfExportableLiturgyTypes = ShareHelper.offlineLiturgyTypes;

/// Lets the app bar's "Partager" button (aelf_home_page.dart) trigger the
/// PDF export defined deep inside whichever office is currently displayed
/// — only that widget holds the state (chosen psalm, reading choices) the
/// export must match exactly. The office view registers its export function
/// while mounted and clears it on dispose; the app bar only ever calls
/// whatever is currently registered, if anything — see
/// offline_liturgy_morning_view.dart / _mass_view.dart / _vespers_view.dart /
/// _compline_view.dart / _middle_of_day_view.dart / _readings_view.dart.
class PdfExportState extends ChangeNotifier {
  Future<void> Function()? _handler;
  bool _exporting = false;

  bool get isExporting => _exporting;

  void register(Future<void> Function()? handler) {
    _handler = handler;
  }

  Future<void> export() async {
    final handler = _handler;
    if (handler == null || _exporting) return;
    _exporting = true;
    notifyListeners();
    try {
      await handler();
    } finally {
      _exporting = false;
      notifyListeners();
    }
  }
}
