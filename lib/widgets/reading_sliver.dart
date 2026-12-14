import 'package:flutter/widgets.dart';

/// One part of an office laid out as slivers (in a [CustomScrollView]).
///
/// Unlike a plain [SliverToBoxAdapter], scrolling only moves it, without
/// painting its text again.
class ReadingSliver extends StatelessWidget {
  const ReadingSliver({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SliverToBoxAdapter(child: RepaintBoundary(child: child));
}
