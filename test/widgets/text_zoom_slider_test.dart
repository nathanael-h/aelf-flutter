import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/widgets/text_zoom_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('adjusts, saves and clamps zoom on a compact screen',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final zoom = CurrentZoom();
    addTearDown(zoom.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            child: ListenableBuilder(
              listenable: zoom,
              builder: (_, __) => TextZoomSlider(zoom: zoom),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final minus = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == 'Réduire la taille du texte');
    final plus = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == 'Augmenter la taille du texte');
    final slider = find.byType(Slider);

    expect(tester.getCenter(minus).dx, lessThan(tester.getCenter(slider).dx));
    expect(tester.getCenter(plus).dx, greaterThan(tester.getCenter(slider).dx));

    await tester.tap(plus);
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(slider).value, 105);
    expect(
        (await SharedPreferences.getInstance()).getDouble(
          CurrentZoom.keyCurrentZoom,
        ),
        105);

    await tester.tap(minus);
    await tester.pumpAndSettle();
    expect(zoom.value, 100);

    zoom.updateZoom(298);
    await tester.pumpAndSettle();
    await tester.tap(plus);
    await tester.pumpAndSettle();
    expect(zoom.value, 300);
    expect(tester.widget<IconButton>(plus).onPressed, isNull);

    zoom.updateZoom(62);
    await tester.pumpAndSettle();
    await tester.tap(minus);
    await tester.pumpAndSettle();
    expect(zoom.value, 60);
    expect(tester.widget<IconButton>(minus).onPressed, isNull);
  });
}
