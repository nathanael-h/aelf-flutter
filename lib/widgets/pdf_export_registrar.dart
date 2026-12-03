import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'package:aelf_flutter/states/pdfExportState.dart';

/// Registers [export] with [PdfExportState] while [child] is mounted, so the
/// app bar's "Partager" button can trigger it. Every office display wraps
/// its own build() output in one of these, whether or not it has other
/// state of its own to live in (Mass's and Lauds' own State also use it,
/// rather than duplicating this lifecycle by hand).
class PdfExportRegistrar extends StatefulWidget {
  const PdfExportRegistrar(
      {super.key, required this.export, required this.child});

  final Future<void> Function() export;
  final Widget child;

  @override
  State<PdfExportRegistrar> createState() => _PdfExportRegistrarState();
}

class _PdfExportRegistrarState extends State<PdfExportRegistrar> {
  PdfExportState? _pdfExportState;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _register();
  }

  @override
  void didUpdateWidget(PdfExportRegistrar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.export != widget.export) _register();
  }

  void _register() {
    // Optional: absent from widget tests that don't provide it and have no
    // need for PDF export.
    try {
      _pdfExportState ??= context.read<PdfExportState>();
      _pdfExportState?.register(widget.export);
    } on ProviderNotFoundException {
      _pdfExportState = null;
    }
  }

  @override
  void dispose() {
    _pdfExportState?.register(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
