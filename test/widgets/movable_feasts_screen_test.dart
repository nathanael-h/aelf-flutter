import 'package:aelf_flutter/app_screens/movable_feasts_screen.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Records the dates chosen; anything else the screen would call fails.
class _FakeLiturgyState extends ChangeNotifier implements LiturgyState {
  @override
  String? epiphanyDateOverride;
  @override
  String? ascensionDateOverride;
  @override
  String? corpusDominiDateOverride;
  @override
  String locationEpiphanyDate = 'day';
  @override
  String locationAscensionDate = 'thursday';
  @override
  String locationCorpusDominiDate = 'sunday';

  @override
  void updateEpiphanyDate(String value) {
    epiphanyDateOverride = value;
    notifyListeners();
  }

  @override
  void updateAscensionDate(String value) {
    ascensionDateOverride = value;
    notifyListeners();
  }

  @override
  void updateCorpusDominiDate(String value) {
    corpusDominiDateOverride = value;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('each feast changes its own date', (tester) async {
    final state = _FakeLiturgyState();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<LiturgyState>.value(value: state),
        ChangeNotifierProvider(create: (_) => CurrentZoom()),
      ],
      child: const MaterialApp(home: MovableFeastsScreen()),
    ));

    // In the order of the screen: Epiphany, Ascension, Corpus Domini.
    await tester.tap(find.text('Dimanche').at(0));
    await tester.pump();
    expect(state.epiphanyDateOverride, 'sunday');
    expect(state.ascensionDateOverride, isNull);

    await tester.tap(find.text('Dimanche').at(1));
    await tester.pump();
    expect(state.ascensionDateOverride, 'sunday');
    expect(state.corpusDominiDateOverride, isNull);

    await tester.tap(find.text('Jeudi').at(1));
    await tester.pump();
    expect(state.corpusDominiDateOverride, 'thursday');
    expect(state.ascensionDateOverride, 'sunday');
  });
}
