import 'package:aelf_flutter/widgets/reading_scrollbar.dart';
import 'package:aelf_flutter/widgets/scroll_anchor.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// One scrollable long text (an office tab, a whole office, a Bible chapter)
/// with its own [ReadingScrollbar].
///
/// Its controller is handed to [child] through a [PrimaryScrollController],
/// which a vertical scroll view without an explicit controller picks up.
/// [child] must hold one such scroll view at most: each tab or page of a
/// `TabBarView` or `PageView` needs its own area.
///
/// Inside a `PinchZoomSelectionArea`, the controller also keeps the text
/// under the fingers when the reader zooms, and the thumb is hidden while the
/// pinch preview magnifies the content.
class ReadingScrollArea extends StatefulWidget {
  const ReadingScrollArea({super.key, required this.child});

  final Widget child;

  /// [tabs], each in its own area: the children of a `TabBarView`.
  static List<Widget> each(List<Widget> tabs) =>
      [for (final tab in tabs) ReadingScrollArea(child: tab)];

  @override
  State<ReadingScrollArea> createState() => _ReadingScrollAreaState();
}

class _ReadingScrollAreaState extends State<ReadingScrollArea> {
  static final Set<TargetPlatform> _allPlatforms =
      TargetPlatform.values.toSet();

  late final ScrollController _controller;
  late final ValueListenable<bool> _magnified;

  @override
  void initState() {
    super.initState();
    final scope = ScrollAnchorScope.maybeOf(context);
    _controller = scope?.anchor.createController() ?? ScrollController();
    _magnified = scope?.magnified ?? const AlwaysStoppedAnimation(false);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PrimaryScrollController(
      controller: _controller,
      // Desktop scroll views do not inherit it by default.
      automaticallyInheritForPlatforms: _allPlatforms,
      child: ValueListenableBuilder<bool>(
        valueListenable: _magnified,
        builder: (context, magnified, child) => ReadingScrollbar(
          controller: _controller,
          hidden: magnified,
          child: child!,
        ),
        child: ScrollConfiguration(
          // Desktop platforms would add their own scrollbar over ours.
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: widget.child,
        ),
      ),
    );
  }
}
