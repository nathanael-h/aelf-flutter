import 'dart:developer' as dev;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/widgets/reading_scroll_area.dart';
import 'package:aelf_flutter/widgets/scroll_anchor.dart';

/// Maps two-finger pinches on its content to [CurrentZoom] updates.
///
/// Pinches are detected with a raw [Listener] rather than a
/// [GestureDetector]: a scale recognizer has to win the gesture arena
/// against the scroll views, the [TabBarView] and the [SelectionArea] below
/// it, and it loses as soon as the first finger moves a few pixels before
/// the second one lands (which is the norm on Android, where the touch slop
/// is small). Instead, as soon as two fingers are down, scrolling is locked
/// for the whole subtree through [ScrollConfiguration], which also cancels
/// any drag the first finger may already have started.
///
/// While the fingers move, the content is only magnified visually with a
/// [Transform] around the initial focal point, which costs no layout. The
/// actual font size is applied once, when the pinch ends, rounded to
/// [_zoomStep].
///
/// When the new font size is applied, the scroll offset is corrected during
/// that same layout so the content under the fingers stays under the
/// fingers, instead of drifting as the text above it changes size. The
/// correction is anchored on the render box that was under the fingers, so
/// content that does not follow the zoom (psalm tone scores, fixed paddings)
/// is accounted for. Two modes are available:
/// - The default constructor is for content that builds its own vertical
///   scroll views (e.g. a `TabBarView` of independent tabs, or a `PageView`
///   of Bible chapters). Those wrapped in a [ReadingScrollArea] get their own
///   anchored controller and a scrollbar. The others are handed a shared
///   anchored controller through a [PrimaryScrollController], which vertical
///   scroll views without an explicit controller pick up on mobile platforms.
///   Either way, the one under the fingers is corrected.
/// - [PinchZoomSelectionArea.scrollAnchored] is for a single scroll view: it
///   wraps it in a [ReadingScrollArea] and hands its controller to [builder].
///
/// [selectable] wraps the content in a [SelectionArea]; turn it off when the
/// content already provides its own.
class PinchZoomSelectionArea extends StatefulWidget {
  final Widget? child;
  final Widget Function(
      BuildContext context, ScrollController scrollController)? builder;

  final bool selectable;

  const PinchZoomSelectionArea(
      {super.key, required Widget this.child, this.selectable = true})
      : builder = null;

  const PinchZoomSelectionArea.scrollAnchored(
      {super.key, required this.builder, this.selectable = true})
      : child = null;

  @override
  State<PinchZoomSelectionArea> createState() => _PinchZoomSelectionAreaState();
}

/// Zoom levels reached by pinching are rounded to this step (in %), so the
/// text settles on stable values.
const double _zoomStep = 5;

/// Pinches whose scale stays this close to 1 (e.g. a two-finger tap) leave
/// the zoom untouched.
const double _minScaleChange = 0.02;

class _PinchZoomSelectionAreaState extends State<PinchZoomSelectionArea> {
  /// Local positions of the pointers currently down on the content.
  final Map<int, Offset> _pointers = {};

  /// Distance between the two pinching fingers when the pinch started.
  double? _initialSpan;
  double? _zoomBeforePinch;

  /// Point the visual preview is scaled around, fixed at the pinch start.
  Offset _focalPoint = Offset.zero;

  /// Visual scale applied to the content while pinching (1 otherwise).
  final ValueNotifier<double> _previewScale = ValueNotifier(1.0);

  /// True while [_previewScale] magnifies the content, for the scrollbars.
  final ValueNotifier<bool> _magnified = ValueNotifier(false);

  /// True from the moment a second finger lands until every finger is
  /// lifted, so that a finger left on screen after a pinch does not start
  /// scrolling.
  bool _scrollLocked = false;
  final ScrollAnchor _anchor = ScrollAnchor();

  /// For the scroll views without a [ReadingScrollArea] of their own, in the
  /// default mode only.
  ScrollController? _sharedController;

  @override
  void dispose() {
    _sharedController?.dispose();
    _previewScale.dispose();
    _magnified.dispose();
    super.dispose();
  }

  bool get _isPinching => _initialSpan != null;

  List<Offset> get _pinchPositions => _pointers.values.take(2).toList();

  double get _span {
    final positions = _pinchPositions;
    return (positions[0] - positions[1]).distance;
  }

  void _onPointerDown(PointerDownEvent event) {
    _pointers[event.pointer] = event.localPosition;
    if (_pointers.length == 2 && !_isPinching) _startPinch();
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.localPosition;
    if (_isPinching) _updatePinch();
  }

  void _onPointerUp(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_isPinching && _pointers.length < 2) _endPinch();
    if (_pointers.isEmpty && _scrollLocked) {
      setState(() => _scrollLocked = false);
    }
  }

  void _startPinch() {
    final span = _span;
    // Two fingers landing on the same spot give no usable reference.
    if (span < 1) return;
    final positions = _pinchPositions;
    _initialSpan = span;
    _focalPoint = (positions[0] + positions[1]) / 2;
    _zoomBeforePinch = context.read<CurrentZoom>().value;
    // The layout is still the pre-pinch one: remember what lies under the
    // fingers before the preview transform kicks in.
    final listenerBox = context.findRenderObject() as RenderBox?;
    if (listenerBox != null) {
      _anchor.captureAnchor(listenerBox.localToGlobal(_focalPoint));
    }
    setState(() => _scrollLocked = true);
    dev.log('PinchZoom: start, zoom: $_zoomBeforePinch');
  }

  void _updatePinch() {
    final zoomBefore = _zoomBeforePinch!;
    _previewScale.value = (_span / _initialSpan!).clamp(
        CurrentZoom.minZoom / zoomBefore, CurrentZoom.maxZoom / zoomBefore);
    _magnified.value = true;
  }

  void _endPinch() {
    final zoomBefore = _zoomBeforePinch!;
    final scale = _previewScale.value;
    _initialSpan = null;
    _zoomBeforePinch = null;
    _previewScale.value = 1.0;
    _magnified.value = false;
    if ((scale - 1).abs() < _minScaleChange) return;

    final newZoom = ((zoomBefore * scale / _zoomStep).round() * _zoomStep)
        .clamp(CurrentZoom.minZoom, CurrentZoom.maxZoom);
    dev.log('PinchZoom: end, zoom: $zoomBefore -> $newZoom');
    if (newZoom == zoomBefore) return;
    _anchor.anchorOnNextLayout(newZoom / zoomBefore);
    context.read<CurrentZoom>().updateZoom(newZoom);
  }

  /// Scales [child] by [_previewScale] around [_focalPoint], without
  /// rebuilding it on every pinch frame.
  Widget _preview(Widget child) {
    return ClipRect(
      child: ValueListenableBuilder<double>(
        valueListenable: _previewScale,
        child: RepaintBoundary(child: child),
        builder: (context, scale, child) => Transform.scale(
          scale: scale,
          alignment: Alignment.topLeft,
          origin: _focalPoint,
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget content = widget.child != null
        ? PrimaryScrollController(
            controller: _sharedController ??= _anchor.createController(),
            child: _preview(widget.child!),
          )
        : _preview(ReadingScrollArea(child: _anchoredScrollView()));
    final behavior = ScrollConfiguration.of(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerUp,
      child: ScrollConfiguration(
        // Swapping in NeverScrollableScrollPhysics makes every Scrollable
        // below (explicit physics are applied on top of these) drop its drag
        // recognizers and cancel the drag in progress.
        behavior: _scrollLocked
            ? behavior.copyWith(physics: const NeverScrollableScrollPhysics())
            : behavior,
        child: ScrollAnchorScope(
          anchor: _anchor,
          magnified: _magnified,
          child: widget.selectable ? SelectionArea(child: content) : content,
        ),
      ),
    );
  }

  /// The scroll view of [PinchZoomSelectionArea.scrollAnchored].
  Widget _anchoredScrollView() {
    return Builder(builder: (context) {
      final controller = PrimaryScrollController.of(context);
      // It takes the controller explicitly: the vertical lists nested in it
      // must not attach to it as well.
      return PrimaryScrollController.none(
        child:
            Builder(builder: (context) => widget.builder!(context, controller)),
      );
    });
  }
}
