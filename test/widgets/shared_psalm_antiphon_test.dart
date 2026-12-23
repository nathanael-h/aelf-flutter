import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/widgets/liturgy_part_rubric.dart';
import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:aelf_flutter/utils/flutter_data_loader.dart';
import 'package:aelf_flutter/utils/psalm_antiphon_layout.dart';
import 'package:aelf_flutter/utils/theme_provider.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/antiphon_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_compline_view.dart';
import 'package:aelf_flutter/widgets/reading_scroll_area.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final loader = FlutterDataLoader();
  final april = DateTime(2026, 4, 11);
  ComplineDefinition compline(String season) => ComplineDefinition(
        context: CelebrationContext(
          celebrationCode: 'test',
          officeDescription: 'Complies',
          liturgicalTime: season,
          date: april,
          dataLoader: loader,
        ),
        dayOfCompline: 'saturday',
      );

  Widget frame(bool scroll, Widget body) => MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => CurrentZoom()),
          ChangeNotifierProvider(create: (_) => ThemeNotifier()),
          ChangeNotifierProvider<LiturgyState>(
              create: (_) => _OfficeState(scroll)),
        ],
        child: MaterialApp(
          theme: ThemeNotifier().currentTheme,
          home: Scaffold(body: body),
        ),
      );

  Finder antiphonsInPsalmTabs() => find.descendant(
        of: find.byType(PsalmTabWidget),
        matching: find.byType(AntiphonWidget),
      );

  testWidgets('Easter Compline has two antiphon displays and two intact psalms',
      (tester) async {
    final definition = compline('paschaloctave');
    final data = await tester.runAsync(() => complineExport(definition));
    expect(data!.psalmody!.map((p) => p.psalm), ['PSALM_4', 'PSALM_133']);
    final office = ComplineOfficeDisplay(
      compline: data,
      complineDefinitionsList: {'chosen': definition},
      selectedKey: 'chosen',
      onComplineChanged: (_) {},
      calendar: Calendar(),
      date: april,
      selectedHymnIndex: 0,
      onHymnChanged: (_) {},
      selectedMarialHymnIndex: 0,
      onMarialHymnChanged: (_) {},
    );

    await tester.pumpWidget(frame(true, office));
    await tester.pumpAndSettle();
    expect(
        tester
            .widgetList<PsalmTabWidget>(find.byType(PsalmTabWidget))
            .map((tab) => tab.antiphonLayout),
        [
          PsalmAntiphonLayout.opening,
          PsalmAntiphonLayout.closing,
        ]);
    expect(antiphonsInPsalmTabs(), findsExactly(2));
    final rubrics = find.byType(LiturgyPartRubric);
    expect(rubrics, findsOneWidget);
    expect(tester.widget<LiturgyPartRubric>(rubrics).content,
        'On ne reprend pas l’antienne.');
    final rubyText =
        find.descendant(of: rubrics, matching: find.byType(YamlTextWidget));
    final rubricStyle = tester.widget<YamlTextWidget>(rubyText).textStyle;
    expect(rubricStyle?.color, const Color(0xFFF9787E));
    expect(rubricStyle?.fontStyle, FontStyle.italic);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(frame(false, office));
    final controller = tester.widget<TabBarView>(find.byType(TabBarView));
    final tabs = controller.children
        .cast<ReadingScrollArea>()
        .map((area) => area.child)
        .whereType<PsalmTabWidget>();
    expect(tabs.map((tab) => tab.antiphonLayout), [
      PsalmAntiphonLayout.opening,
      PsalmAntiphonLayout.closing,
    ]);
  });

  test('ordinary Compline and separately assigned antiphons stay unchanged',
      () async {
    final definition = compline('ot');
    final data = await complineExport(definition);
    expect(sharesComplineAntiphon(definition, data.psalmody!), isFalse);
    final paschal = compline('paschaltime');
    final reused = (await complineExport(paschal)).psalmody!;
    expect(sharesComplineAntiphon(definition, reused), isFalse);
    expect(sharesDaytimeAntiphon(HourOffice(), reused), isFalse);
    expect(sharesComplineAntiphon(paschal, reused.take(1).toList()), isFalse);
  });

  testWidgets('Saints Peter and Paul at Tierce have one shared antiphon',
      (tester) async {
    final (hour, psalms) = (await tester.runAsync(() async {
      final date = DateTime(2026, 6, 29);
      final calendar =
          getCalendar(Calendar(), date, 'france', await LiturgyData.load());
      final choices = await middleOfDayDetection(calendar, date, loader);
      final office = await middleOfDayExport(choices.values.first);
      return (office.tierce, office.psalmodyTierce!);
    }))!;
    expect(psalms.map((p) => p.psalm), ['PSALM_119', 'PSALM_120', 'PSALM_121']);
    expect(hour?.antiphon, contains('Pierre'));
    expect(sharesDaytimeAntiphon(hour, psalms), isTrue);
    final tabs =
        buildPsalmTabs(psalms, sharedAntiphon: true, shrinkWrap: true).toList();
    expect(tabs.map((tab) => tab.antiphonLayout), [
      PsalmAntiphonLayout.opening,
      PsalmAntiphonLayout.neither,
      PsalmAntiphonLayout.closing,
    ]);
    await tester.pumpWidget(
        frame(true, SingleChildScrollView(child: Column(children: tabs))));
    expect(antiphonsInPsalmTabs(), findsExactly(2));
    expect(find.byType(LiturgyPartRubric), findsExactly(2));
    expect(
      tester
          .widgetList<LiturgyPartRubric>(find.byType(LiturgyPartRubric))
          .map((rubric) => rubric.content),
      everyElement('On ne reprend pas l’antienne.'),
    );
  });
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
