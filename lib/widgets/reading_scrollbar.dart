import 'package:flutter/material.dart';

/// Thin scrollbar in the secondary colour shown along long texts (offices,
/// Bible chapters): it tells the reader where they are, and its thumb can be
/// dragged to move through the text.
///
/// Being interactive, it needs a [controller] attached to its direct child
/// scroll view only: see [ReadingScrollArea], which provides one.
class ReadingScrollbar extends StatelessWidget {
  const ReadingScrollbar(
      {super.key,
      required this.controller,
      this.hidden = false,
      required this.child});

  final ScrollController controller;

  /// Hides the thumb, e.g. while a pinch preview would magnify it.
  final bool hidden;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RawScrollbar(
      controller: controller,
      thumbColor:
          hidden ? Colors.transparent : Theme.of(context).colorScheme.secondary,
      thickness: 6,
      radius: const Radius.circular(6),
      crossAxisMargin: 2,
      // Long texts would otherwise shrink the thumb to a sliver.
      minThumbLength: 48,
      // A faded out thumb cannot be grabbed: leave time to reach for it.
      timeToFade: const Duration(milliseconds: 1500),
      interactive: true,
      child: child,
    );
  }
}
