import 'package:flutter/material.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:offline_liturgy/assets/libraries/biblical_book_labels.dart';
import 'package:provider/provider.dart';
import 'package:aelf_flutter/widgets/reading_list_view.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/base_office_view_state.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_header_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_footer_widget.dart';
import 'package:aelf_flutter/widgets/liturgy_part_title.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/offline_liturgy_part_subtitle.dart';
import 'package:aelf_flutter/widgets/liturgy_row.dart';
import 'package:aelf_flutter/widgets/reading_margin.dart';
import 'package:aelf_flutter/widgets/pinch_zoom_area.dart';
import 'package:aelf_flutter/widgets/reading_scroll_area.dart';
import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/states/featureFlagsState.dart';
import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/biblical_reference_button.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/te_deum_language_button.dart';
import 'package:aelf_flutter/pdf/readings_office_pdf.dart';
import 'package:aelf_flutter/pdf/office_pdf_export.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/widgets/pdf_export_registrar.dart';

/// Readings View
///
/// Architecture:
/// 1. ReadingsView (StatefulWidget) - Manages UI state and data resolution
/// 2. ReadingsOfficeDisplay (StatelessWidget) - Pure display widget
class ReadingsView extends StatefulWidget {
  const ReadingsView({
    super.key,
    required this.readingsDefinitions,
    required this.date,
    required this.calendar,
  });

  final Map<String, CelebrationContext> readingsDefinitions;
  final DateTime date;
  final Calendar calendar;

  @override
  State<ReadingsView> createState() => _ReadingsViewState();
}

class _ReadingsViewState extends BaseOfficeViewState<ReadingsView, Readings> {
  // The hymn chosen on screen (HymnSelectorWithTitle, now controlled from
  // here rather than its own State) — read by ReadingsOfficeDisplay's
  // _exportPdf the same way the celebration/common choice already is.
  int _selectedHymnIndex = 0;

  void _onHymnChanged(int index) => setState(() => _selectedHymnIndex = index);

  @override
  Map<String, CelebrationContext> get celebrationList =>
      widget.readingsDefinitions;

  @override
  DateTime get date => widget.date;

  @override
  Calendar get calendar => widget.calendar;

  @override
  String get debugOfficeName => 'Readings';

  @override
  bool get usesTwoYearReadings => true;

  @override
  bool hasInputChanged(ReadingsView oldWidget) =>
      oldWidget.date != widget.date ||
      oldWidget.readingsDefinitions != widget.readingsDefinitions;

  @override
  Future<Readings> exportOffice(CelebrationContext ctx) => readingsExport(ctx);

  @override
  Widget buildOfficeDisplay(
    BuildContext context, {
    required String celebrationKey,
    required CelebrationContext definition,
    required Readings officeData,
    required String? selectedCommon,
    required ValueChanged<String> onCelebrationChanged,
    required ValueChanged<String?> onCommonChanged,
    required void Function(String, int?) onPrecedenceOverridden,
  }) {
    return ReadingsOfficeDisplay(
      celebrationKey: celebrationKey,
      readingsDefinition: definition,
      readingsData: officeData,
      selectedCommon: selectedCommon,
      readingsDefinitions: widget.readingsDefinitions,
      onCelebrationChanged: onCelebrationChanged,
      onCommonChanged: onCommonChanged,
      onPrecedenceOverridden: onPrecedenceOverridden,
      calendar: widget.calendar,
      date: widget.date,
      selectedHymnIndex: _selectedHymnIndex,
      onHymnChanged: _onHymnChanged,
    );
  }
}

/// Pure display widget for Readings Office
class ReadingsOfficeDisplay extends StatelessWidget {
  const ReadingsOfficeDisplay({
    super.key,
    required this.celebrationKey,
    required this.readingsDefinition,
    required this.readingsData,
    required this.selectedCommon,
    required this.readingsDefinitions,
    required this.onCelebrationChanged,
    required this.onCommonChanged,
    required this.onPrecedenceOverridden,
    required this.calendar,
    required this.date,
    required this.selectedHymnIndex,
    required this.onHymnChanged,
  });

  final String celebrationKey;
  final CelebrationContext readingsDefinition;
  final Readings readingsData;
  final String? selectedCommon;
  final Map<String, CelebrationContext> readingsDefinitions;
  final ValueChanged<String> onCelebrationChanged;
  final ValueChanged<String?> onCommonChanged;
  final void Function(String key, int? precedence) onPrecedenceOverridden;
  final Calendar calendar;
  final DateTime date;
  // The hymn chosen on screen — see _ReadingsViewState's own field.
  final int selectedHymnIndex;
  final ValueChanged<int> onHymnChanged;

  bool _hasMultipleCelebrations(BuildContext context) => hasCelebrationChoice(
      context.watch<FeatureFlagsState>().advancedModeEnabled,
      readingsDefinitions);

  // A feast alone has no celebration selector to long-press: its title
  // offers the passage to a local solemnity instead
  Widget? _localSolemnityButton(BuildContext context) =>
      _hasMultipleCelebrations(context)
          ? null
          : LocalSolemnityButton(
              celebrationMap: readingsDefinitions,
              selectedKey: celebrationKey,
              onPrecedenceOverridden: onPrecedenceOverridden,
            );

  bool _needsCommonSelection() {
    final d = readingsDefinition;
    if (d.commonList == null || d.commonList!.isEmpty) return false;
    if (['paschaloctave', 'christmasoctave'].contains(d.liturgicalTime)) {
      return false;
    }
    // Only when a Common supplies a text the proper lacks (see
    // CelebrationContext.commonMakesDifference)
    return d.hasProper && d.commonMakesDifference != false;
  }

  // Simplified mode never offers a common choice here (see
  // office_common_widgets.dart), so that part of the tab/section would be
  // empty — never show it for that reason in that mode. A celebration
  // choice (_hasMultipleCelebrations) can still apply, though: several
  // obligatory memorials colliding the same day.
  bool _hasOfficeTab(BuildContext context) {
    if (_hasMultipleCelebrations(context)) return true;
    if (!context.watch<FeatureFlagsState>().advancedModeEnabled) return false;
    if (!_needsCommonSelection()) return false;
    final d = readingsDefinition;
    return (d.commonList?.length ?? 0) > 1 || (d.precedence ?? 13) > 8;
  }

  @override
  Widget build(BuildContext context) {
    final content = context.watch<LiturgyState>().useScrollMode
        ? _buildScrollView(context)
        : DefaultTabController(
            length: _calculateTabCount(context),
            child: Column(
              children: [
                LiturgyTabBar(tabs: _buildTabs(context)),
                Expanded(
                  child: PinchZoomSelectionArea(
                    child: TabBarView(
                      children: ReadingScrollArea.each(_buildTabViews(context)),
                    ),
                  ),
                ),
              ],
            ),
          );
    return PdfExportRegistrar(
        export: () => _exportPdf(context), child: content);
  }

  /// Exports the Office of Readings exactly as currently displayed (hymn
  /// choice and Te Deum language included) to a PDF, then opens the OS
  /// share sheet — see buildReadingsOfficeContent for what's covered and its
  /// one remaining simplification (the biblical/patristic reading choice,
  /// when several are proposed, isn't threaded through from its own nested
  /// State).
  Future<void> _exportPdf(BuildContext context) async {
    final teDeumLatin = context.read<LiturgyState>().teDeumLatin;
    final fonts = await PdfFonts.load();
    final content = buildReadingsOfficeContent(
      definition: readingsDefinition,
      data: readingsData,
      calendar: calendar,
      date: date,
      teDeumLatin: teDeumLatin,
      selectedHymnIndex: selectedHymnIndex,
      fonts: fonts,
    );
    await shareOfficePdf(content, officePdfTitle('Office des lectures', date));
  }

  Widget _buildScrollView(BuildContext context) {
    final hasMultipleCelebrations = _hasMultipleCelebrations(context);
    final needsCommonSelection = _needsCommonSelection();
    final hasOfficeTab = _hasOfficeTab(context);
    final zoom = context.watch<CurrentZoom>().value;
    final renderedPsalmIndices = readingsData.psalmody
            ?.asMap()
            .entries
            .where((e) => e.value.psalm != null)
            .map((e) => e.key)
            .toList() ??
        [];
    return PinchZoomSelectionArea.scrollAnchored(
      builder: (context, scrollController) => SingleChildScrollView(
        controller: scrollController,
        // Inside the scroll view, so the scrollbar stays on the screen edge
        // and the margins still scroll.
        padding: EdgeInsets.symmetric(horizontal: officeSideMargin(context)),
        child: // Scrolling then only moves the text, without painting it
// again.
            RepaintBoundary(
                child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasOfficeTab) ...[
              _OfficeTab(
                celebrationKey: celebrationKey,
                readingsDefinition: readingsDefinition,
                readingsDefinitions: readingsDefinitions,
                selectedCommon: selectedCommon,
                onCelebrationChanged: onCelebrationChanged,
                onCommonChanged: onCommonChanged,
                onPrecedenceOverridden: onPrecedenceOverridden,
                hasMultipleCelebrations: hasMultipleCelebrations,
                needsCommonSelection: needsCommonSelection,
                shrinkWrap: true,
              ),
            ],
            _IntroductionTab(
              belowTitle: _localSolemnityButton(context),
              readingsDefinition: readingsDefinition,
              calendar: calendar,
              date: date,
              shrinkWrap: true,
            ),
            HymnsTabWidget(
              hymns: readingsData.hymn ?? [],
              selectedIndex: selectedHymnIndex,
              onSelected: onHymnChanged,
              emptyMessage: liturgyLabels['no-hymn']!,
              shrinkWrap: true,
            ),
            LiturgyPartTitle(
              liturgyLabels['psalmody'] ?? 'Psalmodie',
              left: LiturgyRowLeft.indent,
            ),
            if (readingsData.psalmody != null) ...[
              for (final (renderedIndex, i)
                  in renderedPsalmIndices.indexed) ...[
                if (renderedIndex > 0) SizedBox(height: 18.0 * zoom / 100),
                PsalmTabWidget(
                  psalm: readingsData.psalmody![i].psalmData,
                  antiphon1:
                      (readingsData.psalmody![i].antiphon?.isNotEmpty ?? false)
                          ? readingsData.psalmody![i].antiphon![0]
                          : null,
                  antiphon2:
                      (readingsData.psalmody![i].antiphon?.length ?? 0) > 1
                          ? readingsData.psalmody![i].antiphon![1]
                          : null,
                  verseAfter: i == 2 ? readingsData.verse : null,
                  shrinkWrap: true,
                ),
              ],
            ],
            _BiblicalReadingTab(
                readingsData: readingsData,
                liturgicalColor: readingsDefinition.liturgicalColor,
                shrinkWrap: true),
            _PatristicReadingTab(
                readingsData: readingsData,
                liturgicalColor: readingsDefinition.liturgicalColor,
                shrinkWrap: true),
            if (readingsData.teDeum != null)
              _TeDeumTab(readingsData: readingsData, shrinkWrap: true),
            _OrationTab(readingsData: readingsData, shrinkWrap: true),
            const OfficeFooterWidget(),
          ],
        )),
      ),
    );
  }

  int _calculateTabCount(BuildContext context) {
    return 2 // Intro + Hymn
        +
        (readingsData.psalmody?.length ?? 0) +
        1 // Biblical
        +
        1 // Patristic
        +
        (readingsData.teDeum != null ? 1 : 0) +
        1 // Oration
        +
        (_hasOfficeTab(context) ? 1 : 0);
  }

  List<Tab> _buildTabs(BuildContext context) {
    final tabs = <Tab>[];

    if (_hasOfficeTab(context)) {
      tabs.add(Tab(text: liturgyLabels['office'] ?? 'Office'));
    }

    tabs.add(Tab(text: liturgyLabels['introduction']));
    tabs.add(Tab(text: liturgyLabels['hymns']));

    if (readingsData.psalmody != null) {
      for (var psalmEntry in readingsData.psalmody!) {
        if (psalmEntry.psalm == null) continue;
        final tabText =
            getPsalmDisplayTitle(psalmEntry.psalmData, psalmEntry.psalm!);
        tabs.add(Tab(text: tabText));
      }
    }

    tabs.addAll([
      Tab(text: liturgyLabels['biblical_reading']),
      Tab(text: liturgyLabels['patristic_reading']),
    ]);

    if (readingsData.teDeum != null) {
      tabs.add(const Tab(text: 'Te Deum'));
    }

    tabs.add(Tab(text: liturgyLabels['oration']));

    return tabs;
  }

  List<Widget> _buildTabViews(BuildContext context) {
    final views = <Widget>[];
    final hasMultipleCelebrations = _hasMultipleCelebrations(context);
    final needsCommonSelection = _needsCommonSelection();

    if (_hasOfficeTab(context)) {
      views.add(_OfficeTab(
        celebrationKey: celebrationKey,
        readingsDefinition: readingsDefinition,
        readingsDefinitions: readingsDefinitions,
        selectedCommon: selectedCommon,
        onCelebrationChanged: onCelebrationChanged,
        onCommonChanged: onCommonChanged,
        onPrecedenceOverridden: onPrecedenceOverridden,
        hasMultipleCelebrations: hasMultipleCelebrations,
        needsCommonSelection: needsCommonSelection,
      ));
    }

    views.add(_IntroductionTab(
      belowTitle: _localSolemnityButton(context),
      readingsDefinition: readingsDefinition,
      calendar: calendar,
      date: date,
    ));

    views.add(HymnsTabWidget(
      hymns: readingsData.hymn ?? [],
      selectedIndex: selectedHymnIndex,
      onSelected: onHymnChanged,
      emptyMessage: liturgyLabels['no-hymn']!,
    ));

    if (readingsData.psalmody != null) {
      int psalmIndex = 0;
      for (var psalmEntry in readingsData.psalmody!) {
        if (psalmEntry.psalm == null) continue;
        final antiphons = psalmEntry.antiphon ?? [];

        views.add(PsalmTabWidget(
          psalm: psalmEntry.psalmData,
          antiphon1: antiphons.isNotEmpty ? antiphons[0] : null,
          antiphon2: antiphons.length > 1 ? antiphons[1] : null,
          verseAfter: psalmIndex == 2 ? readingsData.verse : null,
        ));
        psalmIndex++;
      }
    }

    views.addAll([
      _BiblicalReadingTab(
          readingsData: readingsData,
          liturgicalColor: readingsDefinition.liturgicalColor),
      _PatristicReadingTab(
          readingsData: readingsData,
          liturgicalColor: readingsDefinition.liturgicalColor),
    ]);

    if (readingsData.teDeum != null) {
      views.add(_TeDeumTab(readingsData: readingsData));
    }

    views.add(_OrationTab(readingsData: readingsData));

    return views;
  }
}

/// Office tab - displays celebration/common selectors and celebration description
class _OfficeTab extends StatelessWidget {
  const _OfficeTab({
    required this.celebrationKey,
    required this.readingsDefinition,
    required this.readingsDefinitions,
    required this.selectedCommon,
    required this.onCelebrationChanged,
    required this.onCommonChanged,
    required this.onPrecedenceOverridden,
    required this.hasMultipleCelebrations,
    required this.needsCommonSelection,
    this.shrinkWrap = false,
  });

  final String celebrationKey;
  final CelebrationContext readingsDefinition;
  final Map<String, CelebrationContext> readingsDefinitions;
  final String? selectedCommon;
  final ValueChanged<String> onCelebrationChanged;
  final ValueChanged<String?> onCommonChanged;
  final void Function(String key, int? precedence) onPrecedenceOverridden;
  final bool hasMultipleCelebrations;
  final bool needsCommonSelection;
  final bool shrinkWrap;

  // The Saturday memory of the Virgin Mary always takes her Common: no
  // "Pas de commun" (see CommonSelector.forceCommon)
  bool get _forceCommon =>
      readingsDefinition.celebrationCode == 'roman/virgin_mary_memory';

  @override
  Widget build(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    // A selector, nothing to copy: unlike the offices' texts, the whole
    // tab stays out of the reading view's text selection
    return SelectionContainer.disabled(
      child: ReadingListView(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
        padding: tabScrollPadding(zoom, shrinkWrap: shrinkWrap),
        children: [
          OfficeNameHeader('Office des lectures'),
          if (hasMultipleCelebrations) ...[
            OfficeSectionTitle(liturgyLabels['select-office']!),
            CelebrationSelector(
              celebrationMap: readingsDefinitions,
              selectedKey: celebrationKey,
              onCelebrationChanged: onCelebrationChanged,
              onPrecedenceOverridden: onPrecedenceOverridden,
            ),
            SizedBox(height: 12.0 * zoom / 100),
          ],
          if (hasMultipleCelebrations && needsCommonSelection)
            const Divider(height: 1),
          if (needsCommonSelection) ...[
            // A choice only between several Commons, or with "Pas de commun"
            if ((readingsDefinition.commonList?.length ?? 0) > 1 ||
                ((readingsDefinition.precedence ?? 13) > 8 && !_forceCommon))
              OfficeSectionTitle(liturgyLabels['select-common']!),
            CommonSelector(
              commonList: readingsDefinition.commonList ?? [],
              commonTitles: readingsDefinition.commonTitles,
              selectedCommon: selectedCommon,
              precedence: readingsDefinition.precedence ?? 13,
              onCommonChanged: onCommonChanged,
              forceCommon: _forceCommon,
              dayTextsDescription: CommonSelector.dayPsalmodyAndReading,
            ),
            SizedBox(height: 12.0 * zoom / 100),
          ],
          // Scroll mode: the same bar as under the office's title, closing
          // this part above it
          if (shrinkWrap &&
              (readingsDefinition.liturgicalColor ?? '').isNotEmpty) ...[
            SizedBox(height: 12.0 * zoom / 100),
            LiturgicalColorBar(color: readingsDefinition.liturgicalColor!),
          ],
        ],
      ),
    );
  }
}

/// Introduction tab
class _IntroductionTab extends StatelessWidget {
  const _IntroductionTab({
    required this.readingsDefinition,
    this.belowTitle,
    required this.calendar,
    required this.date,
    this.shrinkWrap = false,
  });

  final CelebrationContext readingsDefinition;
  // See OfficeHeaderDisplay.belowTitle
  final Widget? belowTitle;
  final Calendar calendar;
  final DateTime date;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    final isLent = readingsDefinition.liturgicalTime == 'lent' ||
        readingsDefinition.liturgicalTime == 'holyweek';
    final introText = isLent
        ? liturgyLabels['officeIntroductionLent']!
        : liturgyLabels['officeIntroduction']!;
    final additionalInfo =
        officeAdditionalInfo(readingsDefinition.liturgicalTime, calendar, date);

    return ReadingListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom, shrinkWrap: shrinkWrap),
      children: [
        OfficeHeaderDisplay(
          officeDescription: readingsDefinition.officeDescription,
          liturgicalColor: readingsDefinition.liturgicalColor,
          typeLabel: readingsDefinition.celebrationDisplayLabel,
          celebrationDescription: readingsDefinition.celebrationDescription,
          additionalInfo: additionalInfo,
          belowTitle: belowTitle,
        ),
        LiturgyPartTitle(liturgyLabels['introduction'],
            left: LiturgyRowLeft.indent),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, _) =>
              YamlTextFromString(introText, useSymbolColumn: true),
        ),
        SizedBox(height: 12.0 * zoom / 100),
      ],
    );
  }
}

class _BiblicalReadingTab extends StatefulWidget {
  const _BiblicalReadingTab(
      {required this.readingsData,
      required this.liturgicalColor,
      this.shrinkWrap = false});
  final Readings readingsData;
  final String? liturgicalColor;
  final bool shrinkWrap;

  @override
  State<_BiblicalReadingTab> createState() => _BiblicalReadingTabState();
}

class _BiblicalReadingTabState extends State<_BiblicalReadingTab>
    with AutomaticKeepAliveClientMixin {
  // The reading chosen among several (see ReadingChoiceSelector): kept
  // while swiping between tabs, back to the first for other readings
  int _selected = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(_BiblicalReadingTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.readingsData != widget.readingsData) _selected = 0;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final zoom = context.watch<CurrentZoom>().value;
    final shrinkWrap = widget.shrinkWrap;
    final biblicalReadings = widget.readingsData.biblicalReading;
    final selected = biblicalReadings == null || biblicalReadings.isEmpty
        ? null
        : biblicalReadings[_selected.clamp(0, biblicalReadings.length - 1)];
    final hasChoices = biblicalReadings != null && biblicalReadings.length > 1;
    return ReadingListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom,
          shrinkWrap: shrinkWrap,
          base: EdgeInsets.only(bottom: 16.0 * zoom / 100)),
      children: [
        if (hasChoices)
          ReadingChoiceSelector(
            label: liturgyLabels['biblical_reading']!,
            choices: [for (final r in biblicalReadings) (r.ref, r.subtitle)],
            selectedIndex: _selected,
            onSelected: (i) => setState(() => _selected = i),
          )
        else
          LiturgyPartTitle(liturgyLabels['biblical_reading'],
              left: LiturgyRowLeft.indent),
        if (selected != null)
          _buildBiblicalReading(selected, zoom: zoom, isChoice: hasChoices)
        else
          LiturgyRow(
            builder: (context, zoom) =>
                Text(liturgyLabels['no-biblical-reading']!),
          ),
      ],
    );
  }

  // [isChoice]: chosen among several, its title marked like a psalm's
  Widget _buildBiblicalReading(BiblicalReading reading,
      {required double zoom, required bool isChoice}) {
    Widget Function(double z)? refTrailing;
    if (reading.ref != null && reading.ref!.isNotEmpty) {
      refTrailing =
          (z) => BiblicalReferenceButton(reference: reading.ref!, zoom: z);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (readingAnnouncement(reading.ref) != null)
          LiturgyContentTitle(readingAnnouncement(reading.ref)!,
              showBullet: isChoice),
        if (reading.subtitle != null)
          OfflineLiturgyPartSubtitle(reading.subtitle,
              left: LiturgyRowLeft.indent),
        if (refTrailing != null)
          LiturgyRow(
            builder: (context, z) => Align(
              alignment: Alignment.centerRight,
              child: refTrailing!(zoom),
            ),
          ),
        if (reading.content != null) ...[
          SizedBox(height: 12.0 * zoom / 100),
          LiturgyRow(
            builder: (context, z) => YamlTextFromString(reading.content!,
                textAlign: TextAlign.justify, initialLetter: true),
          ),
        ],
        if (reading.responsory != null) ...[
          LiturgyPartTitle(liturgyLabels['responsory'],
              left: LiturgyRowLeft.indent),
          LiturgyRow(
            left: LiturgyRowLeft.none,
            builder: (context, z) =>
                YamlTextFromString(reading.responsory!, useSymbolColumn: true),
          ),
        ],
      ],
    );
  }
}

class _PatristicReadingTab extends StatefulWidget {
  const _PatristicReadingTab(
      {required this.readingsData,
      required this.liturgicalColor,
      this.shrinkWrap = false});
  final Readings readingsData;
  final String? liturgicalColor;
  final bool shrinkWrap;

  @override
  State<_PatristicReadingTab> createState() => _PatristicReadingTabState();
}

class _PatristicReadingTabState extends State<_PatristicReadingTab>
    with AutomaticKeepAliveClientMixin {
  // The reading chosen among several (see ReadingChoiceSelector): kept
  // while swiping between tabs, back to the first for other readings
  int _selected = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(_PatristicReadingTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.readingsData != widget.readingsData) _selected = 0;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final zoom = context.watch<CurrentZoom>().value;
    final shrinkWrap = widget.shrinkWrap;
    final patristicReadings = widget.readingsData.patristicReading;
    final selected = patristicReadings == null || patristicReadings.isEmpty
        ? null
        : patristicReadings[_selected.clamp(0, patristicReadings.length - 1)];
    final hasChoices =
        patristicReadings != null && patristicReadings.length > 1;
    return ReadingListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom,
          shrinkWrap: shrinkWrap,
          base: EdgeInsets.only(bottom: 16.0 * zoom / 100)),
      children: [
        if (hasChoices)
          ReadingChoiceSelector(
            label: liturgyLabels['patristic_reading']!,
            choices: [for (final r in patristicReadings) (r.title, r.subtitle)],
            selectedIndex: _selected,
            onSelected: (i) => setState(() => _selected = i),
            // Long titles in capitals: the author or the work
            boldTitles: false,
          )
        else
          LiturgyPartTitle(liturgyLabels['patristic_reading'],
              left: LiturgyRowLeft.indent),
        if (selected != null)
          _buildPatristicReading(selected, zoom: zoom, isChoice: hasChoices)
        else
          LiturgyRow(
            builder: (context, zoom) =>
                Text(liturgyLabels['no-patristic-reading']!),
          ),
      ],
    );
  }

  // [isChoice]: chosen among several, its title marked like a psalm's
  Widget _buildPatristicReading(PatristicReading reading,
      {required double zoom, required bool isChoice}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (reading.title != null)
          LiturgyContentTitle(reading.title!, showBullet: isChoice),
        if (reading.subtitle != null)
          OfflineLiturgyPartSubtitle(reading.subtitle,
              left: LiturgyRowLeft.indent),
        if (reading.content != null) ...[
          SizedBox(height: 12.0 * zoom / 100),
          LiturgyRow(
            builder: (context, z) => YamlTextFromString(reading.content!,
                textAlign: TextAlign.justify, initialLetter: true),
          ),
        ],
        if (reading.responsory != null) ...[
          LiturgyPartTitle(liturgyLabels['responsory'],
              left: LiturgyRowLeft.indent),
          LiturgyRow(
            left: LiturgyRowLeft.none,
            builder: (context, z) =>
                YamlTextFromString(reading.responsory!, useSymbolColumn: true),
          ),
        ],
      ],
    );
  }
}

class _TeDeumTab extends StatelessWidget {
  const _TeDeumTab({required this.readingsData, this.shrinkWrap = false});
  final Readings readingsData;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    final teDeum = readingsData.teDeum;
    final teDeumLatin = context.watch<LiturgyState>().teDeumLatin;
    final displayTeDeum = teDeumLatin ? (teDeum?.latin ?? teDeum) : teDeum;
    return ReadingListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom,
          shrinkWrap: shrinkWrap,
          base: EdgeInsets.only(bottom: 16.0 * zoom / 100)),
      children: [
        LiturgyPartTitle(liturgyLabels['te-deum'],
            left: LiturgyRowLeft.indent,
            trailing: teDeum?.latin != null
                ? (z) => TeDeumLanguageButton(zoom: z)
                : null),
        if (displayTeDeum != null) ...[
          LiturgyRow(
            left: LiturgyRowLeft.none,
            builder: (context, zoom) =>
                HymnContentDisplay(content: displayTeDeum.content),
          ),
        ] else
          LiturgyRow(
            builder: (context, zoom) => Text(liturgyLabels['no-te-deum']!),
          ),
      ],
    );
  }
}

class _OrationTab extends StatelessWidget {
  const _OrationTab({required this.readingsData, this.shrinkWrap = false});
  final Readings readingsData;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    return ReadingListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom,
          shrinkWrap: shrinkWrap,
          base: EdgeInsets.only(bottom: 16.0 * zoom / 100)),
      children: [
        LiturgyPartTitle(liturgyLabels['oration'], left: LiturgyRowLeft.indent),
        ...buildOrationWidgets(readingsData.oration, zoom: zoom),
        LiturgyPartTitle(liturgyLabels['blessing'],
            left: LiturgyRowLeft.indent),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, zoom) => YamlTextFromString(
            liturgyLabels['shortBlessing'] ?? 'shortBlessing',
            useSymbolColumn: true,
          ),
        ),
        if (!shrinkWrap) const OfficeFooterWidget(),
      ],
    );
  }
}
