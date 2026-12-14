import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:aelf_flutter/utils/flutter_data_loader.dart';
import 'package:aelf_flutter/utils/theme_provider.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_compline_view.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:aelf_flutter/widgets/pinch_zoom_area.dart';
import 'package:aelf_flutter/widgets/reading_list_view.dart';
import 'package:aelf_flutter/widgets/reading_scroll_area.dart';
import 'package:aelf_flutter/widgets/reading_scrollbar.dart';
import 'package:aelf_flutter/widgets/reading_sliver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The scrollbar of the long texts can be dragged, in every layout: one
/// scroll view (scroll mode), one per tab or per page, and on desktop.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<CurrentZoom> pump(WidgetTester tester, Widget body) async {
    final zoom = CurrentZoom();
    await tester.runAsync(() => pumpEventQueue());
    await tester.pumpWidget(
      ChangeNotifierProvider<CurrentZoom>.value(
        value: zoom,
        child: MaterialApp(home: Scaffold(body: body)),
      ),
    );
    return zoom;
  }

  List<Widget> blocks(String name, [double height = 100]) => [
        for (var i = 0; i < 100; i++)
          SizedBox(
              width: double.infinity, height: height, child: Text('$name $i')),
      ];

  /// The controller of the scroll view showing [text].
  ScrollController controllerOf(WidgetTester tester, String text) => tester
      .widget<ReadingScrollbar>(find.ancestor(
          of: find.text(text), matching: find.byType(ReadingScrollbar)))
      .controller;

  /// Scrolls a little so the thumb shows, near the top of the screen.
  Future<void> showThumb(
      WidgetTester tester, ScrollController controller) async {
    controller.jumpTo(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  /// Drags the thumb down from the right edge: dragging the text there
  /// instead would scroll back up.
  Future<void> dragThumb(WidgetTester tester) async {
    final width = tester.getSize(find.byType(Scaffold)).width;
    await tester.dragFrom(Offset(width - 5, 25), const Offset(0, 200));
    await tester.pump();
  }

  /// Shows a real Compline on a short screen, so that there is something to
  /// scroll.
  Future<void> pumpCompline(WidgetTester tester, {required bool scroll}) async {
    final date = DateTime(2026, 4, 11);
    final definition = ComplineDefinition(
      context: CelebrationContext(
        celebrationCode: 'test',
        officeDescription: 'Complies',
        liturgicalTime: 'paschaloctave',
        date: date,
        dataLoader: FlutterDataLoader(),
      ),
      dayOfCompline: 'saturday',
    );
    final data = await tester.runAsync(() => complineExport(definition));

    tester.view.physicalSize = const Size(400, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CurrentZoom()),
        ChangeNotifierProvider(create: (_) => ThemeNotifier()),
        ChangeNotifierProvider<LiturgyState>(
            create: (_) => _OfficeState(scroll)),
      ],
      child: MaterialApp(
        theme: ThemeNotifier().currentTheme,
        home: Scaffold(
          body: ComplineOfficeDisplay(
            compline: data!,
            complineDefinitionsList: {'chosen': definition},
            selectedKey: 'chosen',
            onComplineChanged: (_) {},
            calendar: Calendar(),
            date: date,
            selectedHymnIndex: 0,
            onHymnChanged: (_) {},
            selectedMarialHymnIndex: 0,
            onMarialHymnChanged: (_) {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('scroll mode: the thumb moves through the text', (tester) async {
    late ScrollController controller;
    await pump(
      tester,
      PinchZoomSelectionArea.scrollAnchored(
        builder: (context, scrollController) {
          controller = scrollController;
          return CustomScrollView(
            controller: scrollController,
            slivers: [
              // Like the office parts: shrink-wrapped lists, which must not
              // attach to the controller of the page.
              for (final part in ['A', 'B'])
                SliverToBoxAdapter(
                  child: ListView(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: blocks(part),
                  ),
                ),
            ],
          );
        },
      ),
    );
    expect(controller.positions, hasLength(1));

    await showThumb(tester, controller);
    await dragThumb(tester);

    // Far more than the 200 pixels the finger moved.
    expect(controller.offset, greaterThan(1000));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the thumb is still there to grab after a second',
      (tester) async {
    late ScrollController controller;
    await pump(
      tester,
      PinchZoomSelectionArea.scrollAnchored(
        builder: (context, scrollController) {
          controller = scrollController;
          return ListView(
              controller: scrollController, children: blocks('Block'));
        },
      ),
    );
    await showThumb(tester, controller);
    await tester.pump(const Duration(seconds: 1));
    await dragThumb(tester);
    expect(controller.offset, greaterThan(1000));
  });

  Widget tabs({bool keepAlive = false}) => DefaultTabController(
        length: 2,
        child: PinchZoomSelectionArea(
          child: Consumer<CurrentZoom>(
            builder: (context, zoom, _) => TabBarView(
              children: [
                for (final tab in ['First', 'Second'])
                  ReadingScrollArea(
                    child: keepAlive
                        ? _KeptAlive(
                            child: ListView(children: blocks(tab, zoom.value)))
                        : ListView(children: blocks(tab, zoom.value)),
                  ),
              ],
            ),
          ),
        ),
      );

  testWidgets('tabs: each one has its own thumb', (tester) async {
    await pump(tester, tabs(keepAlive: true));
    final first = controllerOf(tester, 'First 0');
    await showThumb(tester, first);
    await dragThumb(tester);
    final firstOffset = first.offset;
    expect(firstOffset, greaterThan(1000));

    // Both tabs are on screen during the swipe.
    final swipe = await tester.startGesture(const Offset(700, 300));
    await swipe.moveBy(const Offset(-50, 0));
    await swipe.moveBy(const Offset(-550, 0));
    await tester.pump();
    await swipe.up();
    await tester.pumpAndSettle();

    final second = controllerOf(tester, 'Second 0');
    await showThumb(tester, second);
    await dragThumb(tester);
    expect(second.offset, greaterThan(1000));
    expect(first.offset, firstOffset);
    expect(tester.takeException(), isNull);
  });

  testWidgets('zooming anchors the visible tab, not one kept alive',
      (tester) async {
    final zoom = await pump(tester, tabs(keepAlive: true));
    DefaultTabController.of(tester.element(find.byType(TabBarView))).index = 1;
    await tester.pumpAndSettle();
    final second = controllerOf(tester, 'Second 0');
    second.jumpTo(3000);
    await tester.pumpAndSettle();
    final text = find.text('Second 32');
    final before = tester.getTopLeft(text).dy;

    // Spreads two fingers around a point just inside that block.
    final focal = Offset(20, before + 5);
    final one = await tester.startGesture(focal - const Offset(0, 50));
    final two = await tester.startGesture(focal + const Offset(0, 50));
    await tester.pump();
    await one.moveBy(const Offset(0, -25));
    await two.moveBy(const Offset(0, 25));
    await tester.pump();
    await one.up();
    await two.up();
    await tester.pumpAndSettle();

    expect(zoom.value, 150);
    expect(tester.getTopLeft(text).dy, moreOrLessEquals(before));
  });

  testWidgets('a real office: every tab has one draggable scroll view',
      (tester) async {
    await pumpCompline(tester, scroll: false);

    final tabs =
        DefaultTabController.of(tester.element(find.byType(TabBarView)));
    var dragged = 0;
    for (var tab = 0; tab < tabs.length; tab++) {
      tabs.index = tab;
      await tester.pumpAndSettle();
      final area = find.byType(ReadingScrollbar).hitTestable();
      final controller = tester.widget<ReadingScrollbar>(area).controller;
      expect(controller.positions, hasLength(1), reason: 'tab $tab');
      // The whole height is known from the start: were it estimated from the
      // blocks on screen, the thumb would change size along the way.
      final extent = controller.position.maxScrollExtent;
      controller.jumpTo(extent);
      await tester.pump();
      expect(controller.position.maxScrollExtent, extent, reason: 'tab $tab');
      controller.jumpTo(0);
      await tester.pump();

      if (extent < 50) continue;

      controller.jumpTo(1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final corner = tester.getTopRight(area);
      await tester.dragFrom(corner + const Offset(-5, 25), const Offset(0, 80));
      await tester.pumpAndSettle();
      expect(controller.offset, greaterThan(1), reason: 'tab $tab');
      dragged++;
    }
    expect(dragged, greaterThan(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolling a tab does not repaint its text', (tester) async {
    var paints = 0;
    await pump(
      tester,
      ReadingScrollArea(
        child: ReadingListView(
          children: [
            CustomPaint(
                painter: _Counter(() => paints++), size: const Size(100, 50)),
            ...blocks('Block'),
          ],
        ),
      ),
    );
    final painted = paints;

    await tester.drag(find.text('Block 1'), const Offset(0, -20));
    await tester.pumpAndSettle();

    expect(controllerOf(tester, 'Block 1').offset, greaterThan(0));
    expect(paints, painted);
  });

  testWidgets('a real office in scroll mode: scrolling paints no text again',
      (tester) async {
    await pumpCompline(tester, scroll: true);
    final controller = tester
        .widget<ReadingScrollbar>(find.byType(ReadingScrollbar))
        .controller;

    var paragraphs = 0;
    debugOnProfilePaint = (object) {
      if (object is RenderParagraph) paragraphs++;
    };
    controller.jumpTo(40);
    await tester.pump();
    debugOnProfilePaint = null;

    expect(paragraphs, 0);
  });

  testWidgets('a part of an office made of slivers is not painted again',
      (tester) async {
    var paints = 0;
    late ScrollController controller;
    await pump(
      tester,
      PinchZoomSelectionArea.scrollAnchored(
        builder: (context, scrollController) {
          controller = scrollController;
          return CustomScrollView(
            controller: scrollController,
            slivers: [
              ReadingSliver(
                child: CustomPaint(
                    painter: _Counter(() => paints++),
                    size: const Size(100, 50)),
              ),
              ReadingSliver(child: Column(children: blocks('Block'))),
            ],
          );
        },
      ),
    );
    final painted = paints;
    controller.jumpTo(20);
    await tester.pump();
    expect(paints, painted);
  });

  for (final scroll in [true, false]) {
    testWidgets(
        'the thumb is hidden while pinching, ${scroll ? 'scroll mode' : 'tabs'}',
        (tester) async {
      await pump(
        tester,
        scroll
            ? PinchZoomSelectionArea.scrollAnchored(
                builder: (context, scrollController) => ListView(
                    controller: scrollController, children: blocks('Block')),
              )
            : tabs(),
      );
      Color? thumb() =>
          tester.widget<RawScrollbar>(find.byType(RawScrollbar)).thumbColor;
      final color = thumb();

      final one = await tester.startGesture(const Offset(300, 250));
      final two = await tester.startGesture(const Offset(300, 350));
      await one.moveBy(const Offset(0, -25));
      await two.moveBy(const Offset(0, 25));
      await tester.pump();
      expect(thumb(), Colors.transparent);

      await one.up();
      await two.up();
      await tester.pumpAndSettle();
      expect(thumb(), color);
    });
  }

  testWidgets('desktop: no second scrollbar over ours', (tester) async {
    await pump(
      tester,
      ReadingScrollArea(child: ListView(children: blocks('Block'))),
    );
    expect(find.bySubtype<RawScrollbar>(), findsOneWidget);

    await showThumb(tester, controllerOf(tester, 'Block 0'));
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.desktop());
}

class _Counter extends CustomPainter {
  _Counter(this.onPaint);

  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(_Counter oldDelegate) => false;
}

class _KeptAlive extends StatefulWidget {
  const _KeptAlive({required this.child});

  final Widget child;

  @override
  State<_KeptAlive> createState() => _KeptAliveState();
}

class _KeptAliveState extends State<_KeptAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _OfficeState extends ChangeNotifier implements LiturgyState {
  _OfficeState(this.useScrollMode);

  @override
  final bool useScrollMode;

  @override
  bool get useOriginalPsalmLanguage => false;
  @override
  bool get isFullScreen => false;

  @override
  CanticleLanguage get canticleLanguage => CanticleLanguage.french;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
