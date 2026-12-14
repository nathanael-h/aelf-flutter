import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Keeps the content under the fingers in place when a pinch changes the text
/// size: the anchor is restored during the next layout, i.e. in the very frame
/// where the content changes size, instead of one frame later with a
/// post-frame `jumpTo`.
///
/// It is shared by all the scroll views of a zoomable area, each with its own
/// [AnchoredScrollController] from [createController] (their scrollbars need
/// one controller each); the scroll view under the fingers is corrected.
///
/// Measuring the anchor box during layout must not read [RenderBox.size] of
/// a box that is not being laid out (it asserts in debug mode), hence the
/// caret offset for paragraphs and the unchanged offset for other boxes.
class ScrollAnchor {
  final Set<AnchoredScrollController> _controllers = {};
  _ContentAnchor? _captured;
  ({_ContentAnchor anchor, double ratio})? _pending;

  /// A controller whose scroll view can be anchored; dispose it as usual.
  AnchoredScrollController createController() =>
      AnchoredScrollController._(this);

  /// Records the content currently under [globalFocal]; call it while the
  /// layout is still the one the anchor must be restored from.
  ///
  /// Several scroll views may be attached (e.g. the tabs a `TabBarView`
  /// keeps alive next to the visible one): the painted one whose viewport
  /// contains the focal point is anchored.
  void captureAnchor(Offset globalFocal) {
    _captured = null;
    ScrollContext? scrollable;
    RenderBox? viewport;
    for (final position
        in _controllers.expand((controller) => controller.positions)) {
      final candidate = _viewportOf(position);
      if (candidate != null &&
          _isPainted(candidate) &&
          _contains(candidate, globalFocal)) {
        scrollable = position.context;
        viewport = candidate;
        break;
      }
    }
    if (scrollable == null || viewport == null) return;
    final focalY = viewport.globalToLocal(globalFocal).dy;
    final box = _deepestBoxAt(viewport, focalY);
    TextPosition? textPosition;
    double dy = 0;
    if (box != null) {
      final local = box.globalToLocal(globalFocal);
      dy = local.dy;
      if (box is RenderParagraph) {
        textPosition = box.getPositionForOffset(local);
        dy -= box.getOffsetForCaret(textPosition, Rect.zero).dy;
      }
    }
    _captured = (
      scrollable: scrollable,
      viewport: viewport,
      focalY: focalY,
      box: box,
      textPosition: textPosition,
      dy: dy,
    );
  }

  /// Puts the captured content back under the focal point once the content
  /// has been laid out again at a zoom [ratio] times the previous one.
  void anchorOnNextLayout(double ratio) {
    final anchor = _captured;
    _captured = null;
    if (anchor == null) return;
    _pending = (anchor: anchor, ratio: ratio);
    // Drop the anchor if no layout consumed it (e.g. nothing was attached),
    // so it cannot fire on an unrelated later layout.
    WidgetsBinding.instance.addPostFrameCallback((_) => _pending = null);
  }

  /// The scroll offset that puts the anchored content back under the focal
  /// point, given the layout [position] just computed; null when [position]
  /// is not the anchored scroll view.
  double? _takeTarget(ScrollPosition position) {
    final pending = _pending;
    if (pending == null) return null;
    final (:anchor, :ratio) = pending;
    // The position itself may have been replaced (e.g. when the scroll
    // lock swaps physics), but its Scrollable stays the same.
    if (!identical(position.context, anchor.scrollable)) return null;
    _pending = null;
    final pixels = position.pixels;
    final box = anchor.box;
    if (box != null &&
        box.hasSize &&
        anchor.viewport.attached &&
        _isDescendant(box, anchor.viewport)) {
      var inBox = anchor.dy;
      final textPosition = anchor.textPosition;
      if (box is RenderParagraph && textPosition != null) {
        inBox += box.getOffsetForCaret(textPosition, Rect.zero).dy;
      }
      // Measured in content coordinates, not from paint offsets: the zoomed
      // content is laid out at the old offset, where the anchor is often
      // off screen, and viewports only paint-position their visible slivers
      // (the ones past the bottom edge are all stacked against it).
      return _contentTopOf(box, anchor.viewport) + inBox - anchor.focalY;
    }
    // Fallback when the box is gone: assume everything above the focal
    // point scaled uniformly.
    return (pixels + anchor.focalY) * ratio - anchor.focalY;
  }
}

/// Hands the [ScrollAnchor] of a zoomable area down to its scroll views, and
/// tells them when a pinch is magnifying the content.
class ScrollAnchorScope extends InheritedWidget {
  const ScrollAnchorScope(
      {super.key,
      required this.anchor,
      required this.magnified,
      required super.child});

  final ScrollAnchor anchor;

  /// True while the content is scaled by the pinch preview.
  final ValueListenable<bool> magnified;

  /// Does not register a dependency: an area keeps its anchor for life.
  static ScrollAnchorScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ScrollAnchorScope>();

  @override
  bool updateShouldNotify(ScrollAnchorScope oldWidget) =>
      anchor != oldWidget.anchor || magnified != oldWidget.magnified;
}

/// A [ScrollController] whose scroll view a [ScrollAnchor] can keep in place.
class AnchoredScrollController extends ScrollController {
  AnchoredScrollController._(this._anchor) {
    _anchor._controllers.add(this);
  }

  final ScrollAnchor _anchor;

  @override
  void dispose() {
    _anchor._controllers.remove(this);
    super.dispose();
  }

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics,
      ScrollContext context, ScrollPosition? oldPosition) {
    return _AnchoredScrollPosition(
      anchor: _anchor,
      physics: physics,
      context: context,
      initialPixels: initialScrollOffset,
      keepScrollOffset: keepScrollOffset,
      oldPosition: oldPosition,
      debugLabel: debugLabel,
    );
  }
}

/// What lay under the fingers when a pinch started, in the viewport's
/// coordinates: the deepest render box at [focalY] (if any) and where the
/// focal point sat inside it. For a paragraph that is the character under
/// the fingers ([textPosition]) plus the gap between its caret and the focal
/// point; for any other box (e.g. a psalm tone score, whose size does not
/// follow the zoom) it is the plain offset from the box top ([dy]).
typedef _ContentAnchor = ({
  ScrollContext scrollable,
  RenderBox viewport,
  double focalY,
  RenderBox? box,
  TextPosition? textPosition,
  double dy,
});

/// First viewport below the Scrollable's own render object.
RenderBox? _viewportOf(ScrollPosition position) {
  final root = position.context.notificationContext?.findRenderObject();
  if (root == null) return null;
  final queue = <RenderObject>[root];
  while (queue.isNotEmpty) {
    final node = queue.removeAt(0);
    if (node is RenderAbstractViewport && node is RenderBox) {
      return node as RenderBox;
    }
    node.visitChildren(queue.add);
  }
  return null;
}

/// False for a box kept alive off screen (a hidden tab): it has a size, but
/// no meaningful position, and would seem to contain any point.
bool _isPainted(RenderObject node) {
  for (var child = node; child.parent != null; child = child.parent!) {
    if (!child.parent!.paintsChild(child)) return false;
  }
  return true;
}

bool _contains(RenderBox box, Offset globalPoint) =>
    box.attached &&
    box.hasSize &&
    (Offset.zero & box.size).contains(box.globalToLocal(globalPoint));

/// Top of [box] in [viewport]'s coordinates, like [RenderObject.getTransformTo]
/// but treating [RenderTransform]s as identity: their transform is computed
/// from sizes, which cannot be read during layout, and the ones found in
/// scroll content (e.g. Android's stretching overscroll indicator) are
/// identity while scrolling is locked for the pinch.
double _topIn(RenderBox box, RenderBox viewport) {
  final chain = <RenderObject>[];
  for (RenderObject node = box;
      !identical(node, viewport);
      node = node.parent!) {
    chain.add(node);
  }
  final transform = Matrix4.identity();
  RenderObject parent = viewport;
  for (final child in chain.reversed) {
    if (parent is! RenderTransform) {
      parent.applyPaintTransform(child, transform);
    }
    parent = child;
  }
  return MatrixUtils.transformPoint(transform, Offset.zero).dy;
}

/// Top of [box] in the scrollable content of [viewport] (0 at the start of
/// the content, whatever the scroll offset), from the slivers' scroll
/// offsets rather than their paint offsets, so it holds for boxes outside
/// the visible area too. Only the vertical main axis counts: nested
/// horizontal scroll views (e.g. a page of psalm tones) add nothing, and
/// [RenderTransform]s are treated as identity (see [_topIn]). Reads no
/// [RenderBox.size], so it can run during layout.
double _contentTopOf(RenderBox box, RenderBox viewport) {
  var top = 0.0;
  RenderObject child = box;
  while (!identical(child, viewport)) {
    final parent = child.parent!;
    if (parent is RenderSliver) {
      if (parent.constraints.axis == Axis.vertical) {
        top += parent.childScrollOffset(child) ?? 0;
      }
    } else if (parent is RenderViewportBase) {
      if (parent.axis == Axis.vertical) {
        // The scroll extents of the slivers before it (the content starts
        // at the first sliver: no center sliver in these scroll views).
        for (var before = parent.childBefore(child as RenderSliver);
            before != null;
            before = parent.childBefore(before)) {
          top += before.geometry!.scrollExtent;
        }
        // A nested vertical list scrolls its own content.
        if (!identical(parent, viewport)) top -= parent.offset.pixels;
      }
    } else if (parent is! RenderTransform &&
        child.parentData is BoxParentData) {
      top += (child.parentData! as BoxParentData).offset.dy;
    }
    child = parent;
  }
  return top;
}

bool _isDescendant(RenderObject node, RenderObject ancestor) {
  for (RenderObject? n = node; n != null; n = n.parent) {
    if (identical(n, ancestor)) return true;
  }
  return false;
}

/// Boxes the anchor search does not look into: paragraphs are anchored on
/// a character instead, and boxes that scale or move their child compute
/// that transform from sizes, which cannot be read during layout
/// ([RenderTransform] is handled by [_topIn]).
bool _isAnchorLeaf(RenderBox box) =>
    box is RenderParagraph ||
    box is RenderFittedBox ||
    box is RenderRotatedBox ||
    box is RenderFractionalTranslation;

/// Deepest render box below [viewport] spanning [y] (viewport coordinates),
/// taking the first matching child at each level. Pinned/floating headers
/// are skipped: they do not move with the content.
RenderBox? _deepestBoxAt(RenderBox viewport, double y) {
  RenderBox? found;
  void descend(RenderObject node) {
    RenderObject? match;
    node.visitChildren((child) {
      if (match != null || child is RenderSliverPersistentHeader) return;
      if (child is RenderBox) {
        if (!child.hasSize || child.size.height <= 0) return;
        final top = _topIn(child, viewport);
        if (y >= top && y < top + child.size.height) match = child;
      } else if (child is RenderSliver) {
        // Slivers are only containers here; look for a box inside.
        final before = found;
        descend(child);
        if (!identical(found, before)) match = child;
      }
    });
    if (match is RenderBox) {
      final box = match as RenderBox;
      found = box;
      if (!_isAnchorLeaf(box)) descend(box);
    }
  }

  descend(viewport);
  return found;
}

class _AnchoredScrollPosition extends ScrollPositionWithSingleContext {
  final ScrollAnchor anchor;

  _AnchoredScrollPosition({
    required this.anchor,
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final target = hasPixels ? anchor._takeTarget(this) : null;
    if (target == null) {
      return super.applyContentDimensions(minScrollExtent, maxScrollExtent);
    }
    // The upper bound is left to the physics: lazy slivers only estimate it
    // here.
    correctPixels(math.max(minScrollExtent, target));
    super.applyContentDimensions(minScrollExtent, maxScrollExtent);
    // Ask the viewport for another layout pass at the corrected offset.
    return false;
  }
}
