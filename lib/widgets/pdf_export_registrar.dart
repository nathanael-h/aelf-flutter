import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'package:aelf_flutter/states/pdfExportState.dart';

/// Registers [export] with [PdfExportState] while [child] is mounted, so the
/// app bar's "Partager" button can trigger it — for office displays that are
/// themselves stateless (Vespers, Compline, the middle-of-day hours, the
/// Office of Readings) and so have no lifecycle of their own to hook the
/// registration into. Mass and Lauds register directly from their own
/// State instead (they already have one).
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
