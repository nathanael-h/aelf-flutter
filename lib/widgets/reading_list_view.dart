import 'package:flutter/widgets.dart';

/// The [ListView] of an office tab, with all its [children] laid out at once.
///
/// A [ListView] only lays out what is near the screen and estimates the rest
/// from it. With blocks as uneven as a psalm and a one-line rubric, the
/// estimate is far off and the scrollbar thumb changes size while scrolling.
///
/// With [shrinkWrap] (the list is embedded in the scroll mode page) it is a
/// plain [ListView], which then knows its height already.
class ReadingListView extends StatelessWidget {
  const ReadingListView({
    super.key,
    this.padding,
    this.shrinkWrap = false,
    this.physics,
    required this.children,
  });

  final EdgeInsetsGeometry? padding;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (shrinkWrap) {
      return ListView(
        shrinkWrap: true,
        physics: physics,
        padding: padding,
        children: children,
      );
    }
    return SingleChildScrollView(
      // Like a ListView, short content can still be pulled.
      physics: physics ?? const AlwaysScrollableScrollPhysics(),
      padding: padding,
      // Scrolling then only moves the text, without painting it again.
      child: RepaintBoundary(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}
