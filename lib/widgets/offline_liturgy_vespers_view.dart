import 'package:flutter/material.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:aelf_flutter/widgets/reading_sliver.dart';
import 'package:aelf_flutter/widgets/reading_list_view.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/base_office_view_state.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/canticle_language_button.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_header_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/scripture_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/evangelic_canticle_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_footer_widget.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/psalm_tone_widget.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/psalms_display.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:aelf_flutter/widgets/reading_margin.dart';
import 'package:aelf_flutter/widgets/pinch_zoom_area.dart';
import 'package:aelf_flutter/widgets/reading_scroll_area.dart';
import 'package:aelf_flutter/widgets/liturgy_part_title.dart';
import 'package:aelf_flutter/widgets/liturgy_row.dart';

import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/states/featureFlagsState.dart';
import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:provider/provider.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/pdf/vespers_office_pdf.dart';
import 'package:aelf_flutter/pdf/office_pdf_export.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/widgets/pdf_export_registrar.dart';

/// Vespers View
///
/// Architecture:
/// 1. VespersView (StatefulWidget) - Manages UI state and data loading
/// 2. VespersOfficeDisplay (StatelessWidget) - Pure display widget
class VespersView extends StatefulWidget {
  const VespersView(
      {super.key,
      required this.vespersList,
      this.eveCandidates = const {},
      required this.date,
      required this.calendar});

  final Map<String, CelebrationContext> vespersList;
  // See EveCandidatesList
  final Map<String, CelebrationContext> eveCandidates;
  final DateTime date;
  final Calendar calendar;

  @override
  State<VespersView> createState() => _VespersViewState();
}

class _VespersViewState extends BaseOfficeViewState<VespersView, Vespers> {
  // The hymn chosen on screen (HymnSelectorWithTitle, now controlled from
  // here rather than its own State) — read by VespersOfficeDisplay's
  // _exportPdf the same way the celebration/common choice already is.
  int _selectedHymnIndex = 0;

  void _onHymnChanged(int index) => setState(() => _selectedHymnIndex = index);

  @override
  Map<String, CelebrationContext> get celebrationList => widget.vespersList;

  @override
  Map<String, CelebrationContext> get eveCandidates => widget.eveCandidates;

  @override
  bool get detectsLocalSolemnities => true;

  @override
  DateTime get date => widget.date;

  @override
  Calendar get calendar => widget.calendar;

  @override
  String get debugOfficeName => 'Vespers';

  @override
  bool hasInputChanged(VespersView oldWidget) =>
      oldWidget.date != widget.date ||
      oldWidget.vespersList != widget.vespersList ||
      oldWidget.eveCandidates != widget.eveCandidates;

  @override
  Future<Vespers> exportOffice(CelebrationContext ctx) => vespersExport(ctx);

  @override
  Widget buildOfficeDisplay(
    BuildContext context, {
    required String celebrationKey,
    required CelebrationContext definition,
    required Vespers officeData,
    required String? selectedCommon,
    required ValueChanged<String> onCelebrationChanged,
    required ValueChanged<String?> onCommonChanged,
    required void Function(String, int?) onPrecedenceOverridden,
  }) {
    return VespersOfficeDisplay(
      celebrationKey: celebrationKey,
      vespersDefinition: definition,
      vespersData: officeData,
      selectedCommon: selectedCommon,
      vespersList: widget.vespersList,
      eveCandidates: widget.eveCandidates,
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

/// Pure display widget - receives all data, no async logic
class VespersOfficeDisplay extends StatelessWidget {
  const VespersOfficeDisplay({
    super.key,
    required this.celebrationKey,
    required this.vespersDefinition,
    required this.vespersData,
    required this.selectedCommon,
    required this.vespersList,
    this.eveCandidates = const {},
    required this.onCelebrationChanged,
    required this.onCommonChanged,
    required this.onPrecedenceOverridden,
    required this.calendar,
    required this.date,
    required this.selectedHymnIndex,
    required this.onHymnChanged,
  });

  final String celebrationKey;
  final CelebrationContext vespersDefinition;
  final Vespers vespersData;
  final String? selectedCommon;
  final Map<String, CelebrationContext> vespersList;
  final Map<String, CelebrationContext> eveCandidates;
  final ValueChanged<String> onCelebrationChanged;
  final ValueChanged<String?> onCommonChanged;
  final void Function(String key, int? precedence) onPrecedenceOverridden;
  final Calendar calendar;
  final DateTime date;
  // The hymn chosen on screen — see _VespersViewState's own field.
  final int selectedHymnIndex;
  final ValueChanged<int> onHymnChanged;

  bool _hasMultipleCelebrations(BuildContext context) => hasCelebrationChoice(
      context.watch<FeatureFlagsState>().advancedModeEnabled, vespersList);

  // A feast alone has no celebration selector to long-press: its title
  // offers the passage to a local solemnity instead, and so tomorrow's
  // memorials and feasts their First Vespers
  Widget? _localSolemnityButton(BuildContext context) =>
      _hasMultipleCelebrations(context)
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                LocalSolemnityButton(
                  celebrationMap: vespersList,
                  selectedKey: celebrationKey,
                  onPrecedenceOverridden: onPrecedenceOverridden,
                ),
                EveCandidatesList(
                  candidates: eveCandidates,
                  onPrecedenceOverridden: onPrecedenceOverridden,
                ),
              ],
            );

  bool _needsCommonSelection() {
    final d = vespersDefinition;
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
    final d = vespersDefinition;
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
                        children:
                            ReadingScrollArea.each(_buildTabViews(context))),
                  ),
                ),
              ],
            ),
          );
    return PdfExportRegistrar(
        export: () => _exportPdf(context), child: content);
  }

  /// Exports Vespers exactly as currently displayed (hymn choice and Our
  /// Father text included) to a PDF, then opens the OS share sheet — see
  /// buildVespersOfficeContent for what's covered.
  Future<void> _exportPdf(BuildContext context) async {
    final liturgyState = context.read<LiturgyState>();
    final ourFatherContent = liturgyState.displayedOurFather.content;
    final canticleLanguage = liturgyState.canticleLanguage;
    final fonts = await PdfFonts.load();
    final content = buildVespersOfficeContent(
      definition: vespersDefinition,
      data: vespersData,
      calendar: calendar,
      ourFatherContent: ourFatherContent,
      canticleLanguage: canticleLanguage,
      selectedHymnIndex: selectedHymnIndex,
      fonts: fonts,
    );
    // vespersDefinition.date, not the screen's own date: already tomorrow's
    // for a First Vespers, same as buildVespersOfficeContent's own
    // additionalInfo (see vespers_office_pdf.dart).
    final officeName =
        vespersDefinition.isFirstVespers ? 'Premières Vêpres' : 'Vêpres';
    await shareOfficePdf(
        content, officePdfTitle(officeName, vespersDefinition.date));
  }

  Widget _buildScrollView(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    return PinchZoomSelectionArea.scrollAnchored(
      builder: (context, scrollController) => CustomScrollView(
        controller: scrollController,
        slivers: [
          // Inside the scroll view, so the scrollbar stays on the screen
          // edge and the margins still scroll.
          SliverPadding(
            padding:
                EdgeInsets.symmetric(horizontal: officeSideMargin(context)),
            sliver: SliverMainAxisGroup(slivers: [
              if (_hasOfficeTab(context)) ...[
                ReadingSliver(
                  child: _OfficeTab(
                    celebrationKey: celebrationKey,
                    vespersDefinition: vespersDefinition,
                    vespersList: vespersList,
                    eveCandidates: eveCandidates,
                    selectedCommon: selectedCommon,
                    onCelebrationChanged: onCelebrationChanged,
                    onCommonChanged: onCommonChanged,
                    onPrecedenceOverridden: onPrecedenceOverridden,
                    hasMultipleCelebrations: _hasMultipleCelebrations(context),
                    needsCommonSelection: _needsCommonSelection(),
                    shrinkWrap: true,
                  ),
                ),
              ],
              ReadingSliver(
                child: _IntroductionTab(
                  belowTitle: _localSolemnityButton(context),
                  vespersDefinition: vespersDefinition,
                  vespersData: vespersData,
                  calendar: calendar,
                  date: date,
                  shrinkWrap: true,
                ),
              ),
              ReadingSliver(
                child: HymnsTabWidget(
                  hymns: vespersData.hymn ?? [],
                  selectedIndex: selectedHymnIndex,
                  onSelected: onHymnChanged,
                  emptyMessage: liturgyLabels['no-hymn']!,
                  shrinkWrap: true,
                ),
              ),
              ReadingSliver(
                child: LiturgyPartTitle(
                  liturgyLabels['psalmody'] ?? 'Psalmodie',
                  left: LiturgyRowLeft.indent,
                ),
              ),
              if (vespersData.psalmody != null)
                for (final (index, psalmEntry) in vespersData.psalmody!
                    .where((p) => p.psalm != null)
                    .indexed) ...[
                  if (index > 0)
                    ReadingSliver(child: SizedBox(height: 18.0 * zoom / 100)),
                  if (psalmEntry.svgData == null || psalmEntry.svgData!.isEmpty)
                    ReadingSliver(
                      child: PsalmTabWidget(
                        psalm: psalmEntry.psalmData,
                        antiphon1: (psalmEntry.antiphon?.isNotEmpty ?? false)
                            ? psalmEntry.antiphon![0]
                            : null,
                        antiphon2: (psalmEntry.antiphon?.length ?? 0) > 1
                            ? psalmEntry.antiphon![1]
                            : null,
                        shrinkWrap: true,
                      ),
                    )
                  else ...[
                    ReadingSliver(
                      child: PsalmDisplayHeader(
                        psalm: psalmEntry.psalmData,
                        antiphon1: (psalmEntry.antiphon?.isNotEmpty ?? false)
                            ? psalmEntry.antiphon![0]
                            : null,
                        antiphon2: (psalmEntry.antiphon?.length ?? 0) > 1
                            ? psalmEntry.antiphon![1]
                            : null,
                        isScrollMode: true,
                      ),
                    ),
                    SliverStickyHeader(
                      header: ColoredBox(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        child: PsalmToneWidget(svgData: psalmEntry.svgData!),
                      ),
                      sliver: ReadingSliver(
                        child: PsalmDisplayBody(
                          psalm: psalmEntry.psalmData,
                          antiphon1: (psalmEntry.antiphon?.isNotEmpty ?? false)
                              ? psalmEntry.antiphon![0]
                              : null,
                          antiphon2: (psalmEntry.antiphon?.length ?? 0) > 1
                              ? psalmEntry.antiphon![1]
                              : null,
                        ),
                      ),
                    ),
                  ],
                ],
              ReadingSliver(
                  child:
                      _ReadingTab(vespersData: vespersData, shrinkWrap: true)),
              if (vespersData.canticleSvgData == null ||
                  vespersData.canticleSvgData!.isEmpty ||
                  vespersData.evangelicCanticle == null)
                ReadingSliver(
                    child: _CanticleTab(
                        vespersData: vespersData, shrinkWrap: true))
              else ...[
                ReadingSliver(
                  child: CanticleHeader(
                    psalm: vespersData.evangelicCanticle!,
                    antiphons: vespersData.evangelicAntiphon ?? {},
                  ),
                ),
                SliverStickyHeader(
                  header: ColoredBox(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    child:
                        PsalmToneWidget(svgData: vespersData.canticleSvgData!),
                  ),
                  sliver: ReadingSliver(
                    child: CanticleBody(
                      psalm: vespersData.evangelicCanticle!,
                      antiphons: vespersData.evangelicAntiphon ?? {},
                    ),
                  ),
                ),
              ],
              ReadingSliver(
                  child: _IntercessionTab(
                      vespersData: vespersData, shrinkWrap: true)),
              ReadingSliver(
                  child:
                      _OrationTab(vespersData: vespersData, shrinkWrap: true)),
              const ReadingSliver(child: OfficeFooterWidget()),
            ]),
          ),
        ],
      ),
    );
  }

  int _calculateTabCount(BuildContext context) {
    // (Office), Introduction, Hymnes, Psalms..., Lecture, Magnificat, Intercession, Oraison
    // Only non-null psalms get a tab/view (see _buildTabs / _buildTabViews).
    final psalmTabs =
        vespersData.psalmody?.where((p) => p.psalm != null).length ?? 0;
    return 6 + psalmTabs + (_hasOfficeTab(context) ? 1 : 0);
  }

  List<Tab> _buildTabs(BuildContext context) {
    final tabs = <Tab>[];

    if (_hasOfficeTab(context)) {
      tabs.add(Tab(text: liturgyLabels['office'] ?? 'Office'));
    }

    tabs.add(Tab(text: liturgyLabels['introduction']));
    tabs.add(Tab(text: liturgyLabels['hymns']));

    if (vespersData.psalmody != null) {
      for (var psalmEntry in vespersData.psalmody!) {
        if (psalmEntry.psalm == null) continue;
        final tabText = getPsalmDisplayTitle(
          psalmEntry.psalmData,
          psalmEntry.psalm!,
        );
        tabs.add(Tab(text: tabText));
      }
    }

    tabs.addAll([
      Tab(text: liturgyLabels['reading']),
      const Tab(text: 'Magnificat'),
      Tab(text: liturgyLabels['intercession']),
      Tab(text: liturgyLabels['oration']),
    ]);

    return tabs;
  }

  List<Widget> _buildTabViews(BuildContext context) {
    final views = <Widget>[];

    if (_hasOfficeTab(context)) {
      views.add(
        _OfficeTab(
          celebrationKey: celebrationKey,
          vespersDefinition: vespersDefinition,
          vespersList: vespersList,
          eveCandidates: eveCandidates,
          selectedCommon: selectedCommon,
          onCelebrationChanged: onCelebrationChanged,
          onCommonChanged: onCommonChanged,
          onPrecedenceOverridden: onPrecedenceOverridden,
          hasMultipleCelebrations: _hasMultipleCelebrations(context),
          needsCommonSelection: _needsCommonSelection(),
        ),
      );
    }

    views.add(
      _IntroductionTab(
        belowTitle: _localSolemnityButton(context),
        vespersDefinition: vespersDefinition,
        vespersData: vespersData,
        calendar: calendar,
        date: date,
      ),
    );

    views.add(
      HymnsTabWidget(
        hymns: vespersData.hymn ?? [],
        selectedIndex: selectedHymnIndex,
        onSelected: onHymnChanged,
        emptyMessage: liturgyLabels['no-hymn']!,
      ),
    );

    if (vespersData.psalmody != null) {
      for (var psalmEntry in vespersData.psalmody!) {
        if (psalmEntry.psalm == null) continue;
        final antiphons = psalmEntry.antiphon ?? [];

        views.add(
          PsalmTabWidget(
            psalm: psalmEntry.psalmData,
            antiphon1: antiphons.isNotEmpty ? antiphons[0] : null,
            antiphon2: antiphons.length > 1 ? antiphons[1] : null,
            svgData: psalmEntry.svgData,
          ),
        );
      }
    }

    views.addAll([
      _ReadingTab(vespersData: vespersData),
      _CanticleTab(vespersData: vespersData),
      _IntercessionTab(vespersData: vespersData),
      _OrationTab(vespersData: vespersData),
    ]);

    return views;
  }
}

/// Office tab - displays celebration/common selectors and celebration description
class _OfficeTab extends StatelessWidget {
  const _OfficeTab({
    required this.celebrationKey,
    required this.vespersDefinition,
    required this.vespersList,
    required this.eveCandidates,
    required this.selectedCommon,
    required this.onCelebrationChanged,
    required this.onCommonChanged,
    required this.onPrecedenceOverridden,
    required this.hasMultipleCelebrations,
    required this.needsCommonSelection,
    this.shrinkWrap = false,
  });

  final String celebrationKey;
  final CelebrationContext vespersDefinition;
  final Map<String, CelebrationContext> vespersList;
  final Map<String, CelebrationContext> eveCandidates;
  final String? selectedCommon;
  final ValueChanged<String> onCelebrationChanged;
  final ValueChanged<String?> onCommonChanged;
  final void Function(String key, int? precedence) onPrecedenceOverridden;
  final bool hasMultipleCelebrations;
  final bool needsCommonSelection;
  final bool shrinkWrap;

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
          OfficeNameHeader('Vêpres'),
          if (hasMultipleCelebrations) ...[
            OfficeSectionTitle(liturgyLabels['select-office']!),
            CelebrationSelector(
              celebrationMap: vespersList,
              selectedKey: celebrationKey,
              onCelebrationChanged: onCelebrationChanged,
              onPrecedenceOverridden: onPrecedenceOverridden,
              eveCandidates: eveCandidates,
            ),
            SizedBox(height: 12.0 * zoom / 100),
          ],
          if (hasMultipleCelebrations && needsCommonSelection)
            const Divider(height: 1),
          if (needsCommonSelection) ...[
            if ((vespersDefinition.commonList?.length ?? 0) > 1 ||
                (vespersDefinition.precedence ?? 13) > 8)
              OfficeSectionTitle(liturgyLabels['select-common']!),
            CommonSelector(
              commonList: vespersDefinition.commonList ?? [],
              commonTitles: vespersDefinition.commonTitles,
              selectedCommon: selectedCommon,
              precedence: vespersDefinition.precedence ?? 13,
              onCommonChanged: onCommonChanged,
              dayTextsDescription: CommonSelector.dayPsalmody,
            ),
            SizedBox(height: 12.0 * zoom / 100),
          ],
          // Scroll mode: the same bar as under the office's title, closing
          // this part above it
          if (shrinkWrap &&
              (vespersDefinition.liturgicalColor ?? '').isNotEmpty) ...[
            SizedBox(height: 12.0 * zoom / 100),
            LiturgicalColorBar(color: vespersDefinition.liturgicalColor!),
          ],
        ],
      ),
    );
  }
}

/// Introduction tab - displays office header and introduction text
class _IntroductionTab extends StatelessWidget {
  const _IntroductionTab({
    required this.vespersDefinition,
    this.belowTitle,
    required this.vespersData,
    required this.calendar,
    required this.date,
    this.shrinkWrap = false,
  });

  final CelebrationContext vespersDefinition;
  // See OfficeHeaderDisplay.belowTitle
  final Widget? belowTitle;
  final Vespers vespersData;
  final Calendar calendar;
  final DateTime date;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    final isLent = vespersDefinition.liturgicalTime == 'lent' ||
        vespersDefinition.liturgicalTime == 'holyweek';
    final introText = isLent
        ? (liturgyLabels['officeIntroductionLent'] ?? '')
        : (liturgyLabels['officeIntroduction'] ?? '');
    // First Vespers' own date is already tomorrow's (see
    // vespers_detection.dart) — read from there, not the screen's date, so
    // the year/week shown agree with the celebration actually headlined.
    final additionalInfo = officeAdditionalInfo(
        vespersDefinition.liturgicalTime, calendar, vespersDefinition.date);

    return ReadingListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom, shrinkWrap: shrinkWrap),
      children: [
        OfficeHeaderDisplay(
          officeDescription: vespersDefinition.officeDescription,
          liturgicalColor: vespersDefinition.liturgicalColor,
          typeLabel: vespersDefinition.celebrationDisplayLabel,
          celebrationDescription: vespersDefinition.celebrationDescription,
          additionalInfo: additionalInfo,
          belowTitle: belowTitle,
        ),
        LiturgyPartTitle(liturgyLabels['introduction'] ?? 'introduction',
            left: LiturgyRowLeft.indent),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, zoom) =>
              YamlTextFromString(introText, useSymbolColumn: true),
        ),
        SizedBox(height: 12.0 * zoom / 100),
      ],
    );
  }
}

class _ReadingTab extends StatelessWidget {
  const _ReadingTab({required this.vespersData, this.shrinkWrap = false});
  final Vespers vespersData;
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
        ScriptureWidget(
          title: liturgyLabels['word_of_god'] ?? 'Parole de Dieu',
          reference: vespersData.reading?.biblicalReference,
          content: vespersData.reading?.content,
        ),
        LiturgyPartTitle(liturgyLabels['responsory'] ?? 'Répons',
            left: LiturgyRowLeft.indent),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, zoom) => YamlTextFromString(
            vespersData.responsory ?? liturgyLabels['no-responsory']!,
            useSymbolColumn: true,
          ),
        ),
        SizedBox(height: 12.0 * zoom / 100),
      ],
    );
  }
}

class _CanticleTab extends StatelessWidget {
  const _CanticleTab({required this.vespersData, this.shrinkWrap = false});
  final Vespers vespersData;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    final canticle = vespersData.evangelicCanticle;
    if (canticle == null) {
      return Center(child: Text(liturgyLabels['no-canticle']!));
    }

    final svgData = vespersData.canticleSvgData;
    final hasSvg = svgData != null && svgData.isNotEmpty;

    if (hasSvg && !shrinkWrap) {
      return CustomScrollView(
        slivers: [
          ReadingSliver(
            child: CanticleHeader(
              psalm: canticle,
              antiphons: vespersData.evangelicAntiphon ?? {},
            ),
          ),
          SliverStickyHeader(
            header: ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: PsalmToneWidget(svgData: svgData),
            ),
            sliver: ReadingSliver(
              child: Padding(
                padding: EdgeInsets.only(bottom: 16.0 * zoom / 100),
                child: CanticleBody(
                  psalm: canticle,
                  antiphons: vespersData.evangelicAntiphon ?? {},
                ),
              ),
            ),
          ),
          ReadingSliver(child: SizedBox(height: 24.0 * zoom / 100)),
        ],
      );
    }

    return ReadingListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom,
          shrinkWrap: shrinkWrap,
          base: EdgeInsets.only(bottom: 16.0 * zoom / 100)),
      children: [
        if (hasSvg) PsalmToneWidget(svgData: svgData),
        CanticleWidget(
          antiphons: vespersData.evangelicAntiphon ?? {},
          psalm: canticle,
        ),
      ],
    );
  }
}

class _IntercessionTab extends StatelessWidget {
  const _IntercessionTab({required this.vespersData, this.shrinkWrap = false});
  final Vespers vespersData;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    final liturgyState = context.watch<LiturgyState>();
    final ourFather = liturgyState.displayedOurFather;
    final hasOurFatherLanguageToggle = liturgyState.ourFatherLatin != null ||
        liturgyState.ourFatherGreek != null;
    final isOurFatherGreek =
        liturgyState.canticleLanguage == CanticleLanguage.greek &&
            liturgyState.ourFatherGreek != null;
    return ReadingListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom,
          shrinkWrap: shrinkWrap,
          base: EdgeInsets.only(bottom: 16.0 * zoom / 100)),
      children: [
        LiturgyPartTitle(liturgyLabels['intercession'] ?? 'Intercession',
            left: LiturgyRowLeft.indent),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, zoom) => vespersData.intercession?.content != null
              ? YamlTextFromString(
                  vespersData.intercession!.content!,
                  textAlign: TextAlign.justify,
                  useSymbolColumn: true,
                )
              : Text(liturgyLabels['no-intercession']!),
        ),
        SizedBox(height: 24.0 * zoom / 100),
        CollapsibleLiturgyText(
          title: liturgyLabels['our_father'] ?? 'Notre Père',
          content: ourFather.content,
          contentStyle: greekContentStyle(isOurFatherGreek, zoom),
          languageToggle: hasOurFatherLanguageToggle
              ? (z) => CanticleLanguageButton(zoom: z)
              : null,
        ),
      ],
    );
  }
}

class _OrationTab extends StatelessWidget {
  const _OrationTab({required this.vespersData, this.shrinkWrap = false});
  final Vespers vespersData;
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
        LiturgyPartTitle(liturgyLabels['oration'] ?? 'Oraison',
            left: LiturgyRowLeft.indent),
        ...buildOrationWidgets(vespersData.oration, zoom: zoom),
        LiturgyPartTitle(liturgyLabels['blessing'] ?? 'Bénédiction',
            left: LiturgyRowLeft.indent),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, zoom) => YamlTextFromString(
            liturgyLabels['officeBenediction'] ?? 'officeBenediction',
            useSymbolColumn: true,
          ),
        ),
        if (vespersData.note != null)
          LiturgyRow(
            left: LiturgyRowLeft.none,
            builder: (context, zoom) => YamlTextFromString(vespersData.note!),
          ),
        if (!shrinkWrap) const OfficeFooterWidget(),
      ],
    );
  }
}
