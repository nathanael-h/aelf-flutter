import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/base_office_view_state.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/canticle_language_button.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_header_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/scripture_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/evangelic_canticle_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/antiphon_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/antiphon_frame.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/choice_selectors.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_footer_widget.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/psalm_tone_widget.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/psalms_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/psalm_language_variant.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:aelf_flutter/widgets/liturgy_part_title.dart';
import 'package:aelf_flutter/widgets/liturgy_row.dart';

import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/parsers/psalm_parser.dart';
import 'package:offline_liturgy/classes/psalms_class.dart';
import 'package:provider/provider.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/widgets/reading_margin.dart';
import 'package:aelf_flutter/widgets/pinch_zoom_area.dart';
import 'package:aelf_flutter/states/featureFlagsState.dart';
import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:aelf_flutter/pdf/morning_office_pdf.dart';
import 'package:aelf_flutter/pdf/office_pdf_export.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/states/pdfExportState.dart';

/// Main entry point for the Morning Prayer (Lauds) view.
class MorningView extends StatefulWidget {
  const MorningView(
      {super.key,
      required this.morningList,
      required this.date,
      required this.calendar});

  final Map<String, CelebrationContext> morningList;
  final DateTime date;
  final Calendar calendar;

  @override
  State<MorningView> createState() => _MorningViewState();
}

class _MorningViewState extends BaseOfficeViewState<MorningView, Morning> {
  @override
  Map<String, CelebrationContext> get celebrationList => widget.morningList;

  @override
  DateTime get date => widget.date;

  @override
  Calendar get calendar => widget.calendar;

  @override
  String get debugOfficeName => 'Morning';

  @override
  bool hasInputChanged(MorningView oldWidget) =>
      oldWidget.date != widget.date ||
      oldWidget.morningList != widget.morningList;

  @override
  Future<Morning> exportOffice(CelebrationContext ctx) => morningExport(ctx);

  @override
  Widget buildOfficeDisplay(
    BuildContext context, {
    required String celebrationKey,
    required CelebrationContext definition,
    required Morning officeData,
    required String? selectedCommon,
    required ValueChanged<String> onCelebrationChanged,
    required ValueChanged<String?> onCommonChanged,
    required void Function(String, int?) onPrecedenceOverridden,
  }) {
    return MorningOfficeDisplay(
      celebrationKey: celebrationKey,
      morningDefinition: definition,
      morningData: officeData,
      selectedCommon: selectedCommon,
      morningList: widget.morningList,
      onCelebrationChanged: onCelebrationChanged,
      onCommonChanged: onCommonChanged,
      onPrecedenceOverridden: onPrecedenceOverridden,
      calendar: widget.calendar,
      date: widget.date,
    );
  }
}

/// Handles the TabBar navigation and layout of the Morning Office.
class MorningOfficeDisplay extends StatefulWidget {
  const MorningOfficeDisplay({
    super.key,
    required this.celebrationKey,
    required this.morningDefinition,
    required this.morningData,
    required this.selectedCommon,
    required this.morningList,
    required this.onCelebrationChanged,
    required this.onCommonChanged,
    required this.onPrecedenceOverridden,
    required this.calendar,
    required this.date,
  });

  final String celebrationKey;
  final CelebrationContext morningDefinition;
  final Morning morningData;
  final String? selectedCommon;
  final Map<String, CelebrationContext> morningList;
  final ValueChanged<String> onCelebrationChanged;
  final ValueChanged<String?> onCommonChanged;
  final void Function(String key, int? precedence) onPrecedenceOverridden;
  final Calendar calendar;
  final DateTime date;

  @override
  State<MorningOfficeDisplay> createState() => _MorningOfficeDisplayState();
}

class _MorningOfficeDisplayState extends State<MorningOfficeDisplay> {
  int _selectedInvitatoryPsalmIndex = 0;
  int _selectedHymnIndex = 0;
  PdfExportState? _pdfExportState;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Optional: absent from widget tests that don't provide it and have no
    // need for PDF export.
    try {
      _pdfExportState = context.read<PdfExportState>();
      _pdfExportState!.register(_exportPdf);
    } on ProviderNotFoundException {
      _pdfExportState = null;
    }
  }

  @override
  void dispose() {
    _pdfExportState?.register(null);
    super.dispose();
  }

  @override
  void didUpdateWidget(MorningOfficeDisplay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldKeys = (oldWidget.morningData.invitatory?.psalms ?? [])
        .map((e) => e.toString());
    final newKeys =
        (widget.morningData.invitatory?.psalms ?? []).map((e) => e.toString());
    if (!listEquals(oldKeys.toList(), newKeys.toList())) {
      _selectedInvitatoryPsalmIndex = 0;
    }
    final oldHymnCodes = (oldWidget.morningData.hymn ?? []).map((e) => e.code);
    final newHymnCodes = (widget.morningData.hymn ?? []).map((e) => e.code);
    if (!listEquals(oldHymnCodes.toList(), newHymnCodes.toList())) {
      _selectedHymnIndex = 0;
    }
  }

  bool get _hasMultipleCelebrations => hasCelebrationChoice(
      context.watch<FeatureFlagsState>().advancedModeEnabled,
      widget.morningList);

  // A feast alone has no celebration selector to long-press: its title
  // offers the passage to a local solemnity instead
  Widget? get _localSolemnityButton => _hasMultipleCelebrations
      ? null
      : LocalSolemnityButton(
          celebrationMap: widget.morningList,
          selectedKey: widget.celebrationKey,
          onPrecedenceOverridden: widget.onPrecedenceOverridden,
        );

  bool get _needsCommonSelection {
    final d = widget.morningDefinition;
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
  bool get _hasOfficeTab {
    if (_hasMultipleCelebrations) return true;
    if (!context.watch<FeatureFlagsState>().advancedModeEnabled) return false;
    if (!_needsCommonSelection) return false;
    final d = widget.morningDefinition;
    return (d.commonList?.length ?? 0) > 1 || (d.precedence ?? 13) > 8;
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<LiturgyState>().useScrollMode) {
      return _buildScrollView(context);
    }
    return DefaultTabController(
      length: _calculateTabCount(),
      child: Column(
        children: [
          LiturgyTabBar(tabs: _buildTabs()),
          Expanded(
            child: PinchZoomSelectionArea(
              child: TabBarView(children: _buildTabViews()),
            ),
          ),
        ],
      ),
    );
  }

  /// Exports the office exactly as currently displayed (invitatory psalm
  /// and hymn choice, and Our Father text, included) to a PDF, then opens
  /// the OS share sheet — see buildMorningOfficeContent for what's covered.
  /// Registered with PdfExportState so the app bar's "Partager" button can
  /// trigger it.
  Future<void> _exportPdf() async {
    final liturgyState = context.read<LiturgyState>();
    final ourFatherContent = liturgyState.displayedOurFather.content;
    final canticleLanguage = liturgyState.canticleLanguage;
    final definition = widget.morningDefinition;
    final data = widget.morningData;
    final calendar = widget.calendar;
    final date = widget.date;
    final selectedIndex = _selectedInvitatoryPsalmIndex;

    final fonts = await PdfFonts.load();
    final content = buildMorningOfficeContent(
      definition: definition,
      data: data,
      calendar: calendar,
      date: date,
      selectedInvitatoryPsalmIndex: selectedIndex,
      selectedHymnIndex: _selectedHymnIndex,
      ourFatherContent: ourFatherContent,
      canticleLanguage: canticleLanguage,
      fonts: fonts,
    );
    await shareOfficePdf(content, 'laudes.pdf');
  }

  Widget _buildScrollView(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    final useOriginalPsalmLanguage =
        context.watch<LiturgyState>().useOriginalPsalmLanguage;
    final morningData = widget.morningData;
    final morningDefinition = widget.morningDefinition;
    final hasMultipleCelebrations = _hasMultipleCelebrations;
    final needsCommonSelection = _needsCommonSelection;

    final invitatory = morningData.invitatory;
    final psalmsList =
        (invitatory?.psalms ?? []).map((e) => e.toString()).toList();
    final antiphons =
        (invitatory?.antiphon ?? []).map((e) => e.toString()).toList();
    final additionalInfo = officeAdditionalInfo(
        morningDefinition.liturgicalTime, widget.calendar, widget.date);
    final psalmsData = invitatory?.psalmsData;
    final selectedPsalm = (psalmsData != null &&
            _selectedInvitatoryPsalmIndex < psalmsData.length)
        ? psalmsData[_selectedInvitatoryPsalmIndex]
        : null;
    final psalmsSvgData = invitatory?.psalmsSvgData;
    final selectedSvgData = (psalmsSvgData != null &&
            _selectedInvitatoryPsalmIndex < psalmsSvgData.length)
        ? psalmsSvgData[_selectedInvitatoryPsalmIndex]
        : null;
    final hasSvg = selectedSvgData != null && selectedSvgData.isNotEmpty;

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
              if (_hasOfficeTab) ...[
                SliverToBoxAdapter(
                  child: _OfficeTab(
                    celebrationKey: widget.celebrationKey,
                    morningDefinition: morningDefinition,
                    morningList: widget.morningList,
                    selectedCommon: widget.selectedCommon,
                    onCelebrationChanged: widget.onCelebrationChanged,
                    onCommonChanged: widget.onCommonChanged,
                    onPrecedenceOverridden: widget.onPrecedenceOverridden,
                    hasMultipleCelebrations: hasMultipleCelebrations,
                    needsCommonSelection: needsCommonSelection,
                    shrinkWrap: true,
                  ),
                ),
              ],

              // Introduction: static header (office info + intro text + antiphon + chips)
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OfficeHeaderDisplay(
                      officeDescription: morningDefinition.officeDescription,
                      liturgicalColor: morningDefinition.liturgicalColor,
                      typeLabel: morningDefinition.celebrationDisplayLabel,
                      celebrationDescription:
                          morningDefinition.celebrationDescription,
                      additionalInfo: additionalInfo,
                      belowTitle: _localSolemnityButton,
                    ),
                    if (invitatory == null)
                      Center(child: Text(liturgyLabels['no-invitatory']!))
                    else ...[
                      LiturgyPartTitle(
                        liturgyLabels['introduction'],
                        left: LiturgyRowLeft.indent,
                      ),
                      LiturgyRow(
                        left: LiturgyRowLeft.none,
                        builder: (context, _) => YamlTextFromString(
                          liturgyLabels['invitatoryIntroduction'] ??
                              'officeIntroduction',
                          useSymbolColumn: true,
                        ),
                      ),
                      LiturgyPartTitle(
                        liturgyLabels['invitatory'] ?? 'Invitatory',
                        left: LiturgyRowLeft.indent,
                      ),
                      if (antiphons.isNotEmpty) ...[
                        SizedBox(height: 8.0 * zoom / 100),
                        AntiphonFrame(
                          child: AntiphonWidget(
                            antiphon1: antiphons[0],
                            antiphon2:
                                antiphons.length > 1 ? antiphons[1] : null,
                            antiphon3:
                                antiphons.length > 2 ? antiphons[2] : null,
                          ),
                        ),
                        SizedBox(height: 16.0 * zoom / 100),
                      ],
                      if (psalmsList.isNotEmpty) ...[
                        SegmentedChoice(
                          labels: [
                            for (final (i, psalmKey) in psalmsList.indexed)
                              getPsalmDisplayTitle(
                                  psalmsData != null && i < psalmsData.length
                                      ? psalmsData[i]
                                      : null,
                                  psalmKey),
                          ],
                          selectedIndex: _selectedInvitatoryPsalmIndex,
                          onSelected: (i) =>
                              setState(() => _selectedInvitatoryPsalmIndex = i),
                        ),
                        SizedBox(height: 20.0 * zoom / 100),
                      ],
                    ],
                  ],
                ),
              ),

              // Invitatory psalm body (with or without sticky SVG)
              if (invitatory != null &&
                  psalmsList.isNotEmpty &&
                  selectedPsalm != null) ...[
                if (hasSvg)
                  SliverStickyHeader(
                    header: ColoredBox(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      child: PsalmToneWidget(svgData: selectedSvgData),
                    ),
                    sliver: SliverToBoxAdapter(
                      child: _buildInvitatoryPsalmBody(selectedPsalm, antiphons,
                          useOriginalPsalmLanguage, zoom),
                    ),
                  )
                else
                  SliverToBoxAdapter(
                    child: _buildInvitatoryPsalmBody(selectedPsalm, antiphons,
                        useOriginalPsalmLanguage, zoom),
                  ),
              ],

              SliverToBoxAdapter(
                child: HymnsTabWidget(
                  hymns: morningData.hymn ?? [],
                  selectedIndex: _selectedHymnIndex,
                  onSelected: (i) => setState(() => _selectedHymnIndex = i),
                  emptyMessage: liturgyLabels['no-hymn']!,
                  shrinkWrap: true,
                ),
              ),
              SliverToBoxAdapter(
                child: LiturgyPartTitle(
                  liturgyLabels['psalmody'] ?? 'Psalmodie',
                  left: LiturgyRowLeft.indent,
                ),
              ),
              if (morningData.psalmody != null)
                for (final (index, psalmEntry) in morningData.psalmody!
                    .where((p) => p.psalm != null)
                    .indexed) ...[
                  if (index > 0)
                    SliverToBoxAdapter(
                        child: SizedBox(height: 18.0 * zoom / 100)),
                  if (psalmEntry.svgData == null || psalmEntry.svgData!.isEmpty)
                    SliverToBoxAdapter(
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
                    SliverToBoxAdapter(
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
                      sliver: SliverToBoxAdapter(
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
              SliverToBoxAdapter(
                  child:
                      _ReadingTab(morningData: morningData, shrinkWrap: true)),
              if (morningData.canticleSvgData == null ||
                  morningData.canticleSvgData!.isEmpty ||
                  morningData.evangelicCanticle == null)
                SliverToBoxAdapter(
                    child: _CanticleTab(
                        morningData: morningData, shrinkWrap: true))
              else ...[
                SliverToBoxAdapter(
                  child: CanticleHeader(
                    psalm: morningData.evangelicCanticle!,
                    antiphons: morningData.evangelicAntiphon ?? {},
                  ),
                ),
                SliverStickyHeader(
                  header: ColoredBox(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    child:
                        PsalmToneWidget(svgData: morningData.canticleSvgData!),
                  ),
                  sliver: SliverToBoxAdapter(
                    child: CanticleBody(
                      psalm: morningData.evangelicCanticle!,
                      antiphons: morningData.evangelicAntiphon ?? {},
                    ),
                  ),
                ),
              ],
              SliverToBoxAdapter(
                  child: _IntercessionTab(
                      morningData: morningData, shrinkWrap: true)),
              SliverToBoxAdapter(
                  child:
                      _OrationTab(morningData: morningData, shrinkWrap: true)),
              const SliverToBoxAdapter(child: OfficeFooterWidget()),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _buildInvitatoryPsalmBody(Psalm psalm, List<String> antiphons,
      bool useOriginalPsalmLanguage, double zoom) {
    final language = resolvePsalmLanguage(psalm, useOriginalPsalmLanguage);
    final displayPsalm = displayPsalmFor(psalm, language);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PsalmFromMarkdown(
          content: displayPsalm.content,
          verseStyle: verseStyleFor(language, zoom),
          textDirection: textDirectionFor(language),
        ),
        if (antiphons.isNotEmpty) ...[
          SizedBox(height: 14.0 * zoom / 100),
          AntiphonFrame(
            child: AntiphonWidget(
              antiphon1: antiphons[0],
              antiphon2: antiphons.length > 1 ? antiphons[1] : null,
              antiphon3: antiphons.length > 2 ? antiphons[2] : null,
            ),
          ),
        ],
      ],
    );
  }

  int _calculateTabCount() {
    final psalmTabs =
        widget.morningData.psalmody?.where((p) => p.psalm != null).length ?? 0;
    return 6 + psalmTabs + (_hasOfficeTab ? 1 : 0);
  }

  List<Tab> _buildTabs() {
    final tabs = <Tab>[];
    if (_hasOfficeTab) {
      tabs.add(Tab(text: liturgyLabels['office'] ?? 'Office'));
    }
    tabs.add(Tab(text: liturgyLabels['introduction']));
    tabs.add(Tab(text: liturgyLabels['hymns']));
    if (widget.morningData.psalmody != null) {
      for (var psalmEntry in widget.morningData.psalmody!) {
        if (psalmEntry.psalm == null) continue;
        final tabText = getPsalmDisplayTitle(
          psalmEntry.psalmData,
          psalmEntry.psalm!,
        );
        tabs.add(Tab(text: tabText));
      }
    }
    tabs.addAll([
      Tab(text: liturgyLabels['capitule']),
      const Tab(text: 'Benedictus'),
      Tab(text: liturgyLabels['intercession']),
      Tab(text: liturgyLabels['oration']),
    ]);
    return tabs;
  }

  List<Widget> _buildTabViews() {
    final views = <Widget>[];
    final hasMultipleCelebrations = _hasMultipleCelebrations;
    final needsCommonSelection = _needsCommonSelection;
    if (_hasOfficeTab) {
      views.add(
        _OfficeTab(
          celebrationKey: widget.celebrationKey,
          morningDefinition: widget.morningDefinition,
          morningList: widget.morningList,
          selectedCommon: widget.selectedCommon,
          onCelebrationChanged: widget.onCelebrationChanged,
          onCommonChanged: widget.onCommonChanged,
          onPrecedenceOverridden: widget.onPrecedenceOverridden,
          hasMultipleCelebrations: hasMultipleCelebrations,
          needsCommonSelection: needsCommonSelection,
        ),
      );
    }
    views.add(
      _IntroductionTab(
        belowTitle: _localSolemnityButton,
        morningDefinition: widget.morningDefinition,
        morningData: widget.morningData,
        calendar: widget.calendar,
        date: widget.date,
        selectedPsalmIndex: _selectedInvitatoryPsalmIndex,
        onPsalmSelected: (index) =>
            setState(() => _selectedInvitatoryPsalmIndex = index),
      ),
    );
    views.add(
      HymnsTabWidget(
        hymns: widget.morningData.hymn ?? [],
        selectedIndex: _selectedHymnIndex,
        onSelected: (i) => setState(() => _selectedHymnIndex = i),
        emptyMessage: liturgyLabels['no-hymn']!,
      ),
    );
    if (widget.morningData.psalmody != null) {
      for (var psalmEntry in widget.morningData.psalmody!) {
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
      _ReadingTab(morningData: widget.morningData),
      _CanticleTab(morningData: widget.morningData),
      _IntercessionTab(morningData: widget.morningData),
      _OrationTab(morningData: widget.morningData),
    ]);
    return views;
  }
}

class _OfficeTab extends StatelessWidget {
  const _OfficeTab({
    required this.celebrationKey,
    required this.morningDefinition,
    required this.morningList,
    required this.selectedCommon,
    required this.onCelebrationChanged,
    required this.onCommonChanged,
    required this.onPrecedenceOverridden,
    required this.hasMultipleCelebrations,
    required this.needsCommonSelection,
    this.shrinkWrap = false,
  });

  final String celebrationKey;
  final CelebrationContext morningDefinition;
  final Map<String, CelebrationContext> morningList;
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
      morningDefinition.celebrationCode == 'roman/virgin_mary_memory';

  @override
  Widget build(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    // A selector, nothing to copy: unlike the offices' texts, the whole
    // tab stays out of the reading view's text selection
    return SelectionContainer.disabled(
      child: ListView(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
        padding: tabScrollPadding(zoom, shrinkWrap: shrinkWrap),
        children: [
          OfficeNameHeader('Laudes'),
          if (hasMultipleCelebrations) ...[
            OfficeSectionTitle(liturgyLabels['select-office']!),
            CelebrationSelector(
              celebrationMap: morningList,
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
            if ((morningDefinition.commonList?.length ?? 0) > 1 ||
                ((morningDefinition.precedence ?? 13) > 8 && !_forceCommon))
              OfficeSectionTitle(liturgyLabels['select-common']!),
            CommonSelector(
              commonList: morningDefinition.commonList ?? [],
              commonTitles: morningDefinition.commonTitles,
              selectedCommon: selectedCommon,
              precedence: morningDefinition.precedence ?? 13,
              onCommonChanged: onCommonChanged,
              forceCommon: _forceCommon,
              dayTextsDescription: CommonSelector.dayPsalmody,
            ),
            SizedBox(height: 12.0 * zoom / 100),
          ],
          // Scroll mode: the same bar as under the office's title, closing
          // this part above it
          if (shrinkWrap &&
              (morningDefinition.liturgicalColor ?? '').isNotEmpty) ...[
            SizedBox(height: 12.0 * zoom / 100),
            LiturgicalColorBar(color: morningDefinition.liturgicalColor!),
          ],
        ],
      ),
    );
  }
}

class _IntroductionTab extends StatelessWidget {
  const _IntroductionTab({
    required this.morningDefinition,
    this.belowTitle,
    required this.morningData,
    required this.calendar,
    required this.date,
    required this.selectedPsalmIndex,
    required this.onPsalmSelected,
  });

  final CelebrationContext morningDefinition;
  // See OfficeHeaderDisplay.belowTitle
  final Widget? belowTitle;
  final Morning morningData;
  final Calendar calendar;
  final DateTime date;
  final int selectedPsalmIndex;
  final ValueChanged<int> onPsalmSelected;

  @override
  Widget build(BuildContext context) {
    final invitatory = morningData.invitatory;
    if (invitatory == null) {
      return Center(child: Text(liturgyLabels['no-invitatory']!));
    }

    final List<String> psalmsList =
        (invitatory.psalms ?? []).map((e) => e.toString()).toList();
    final List<String> antiphons =
        (invitatory.antiphon ?? []).map((e) => e.toString()).toList();

    final additionalInfo =
        officeAdditionalInfo(morningDefinition.liturgicalTime, calendar, date);
    final zoom = context.watch<CurrentZoom>().value;
    final useOriginalPsalmLanguage =
        context.select<LiturgyState, bool>((s) => s.useOriginalPsalmLanguage);

    final psalmsData = invitatory.psalmsData;
    final psalm = (psalmsData != null &&
            selectedPsalmIndex >= 0 &&
            selectedPsalmIndex < psalmsData.length)
        ? psalmsData[selectedPsalmIndex]
        : null;

    final psalmsSvgData = invitatory.psalmsSvgData;
    final svgData =
        (psalmsSvgData != null && selectedPsalmIndex < psalmsSvgData.length)
            ? psalmsSvgData[selectedPsalmIndex]
            : null;
    final hasSvg = svgData != null && svgData.isNotEmpty;

    final antiphonWidget = antiphons.isNotEmpty
        ? AntiphonFrame(
            child: AntiphonWidget(
              antiphon1: antiphons[0],
              antiphon2: antiphons.length > 1 ? antiphons[1] : null,
              antiphon3: antiphons.length > 2 ? antiphons[2] : null,
            ),
          )
        : null;

    final headerContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        OfficeHeaderDisplay(
          officeDescription: morningDefinition.officeDescription,
          liturgicalColor: morningDefinition.liturgicalColor,
          typeLabel: morningDefinition.celebrationDisplayLabel,
          celebrationDescription: morningDefinition.celebrationDescription,
          additionalInfo: additionalInfo,
          belowTitle: belowTitle,
        ),
        LiturgyPartTitle(
          liturgyLabels['introduction'],
          left: LiturgyRowLeft.indent,
        ),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, zoom) => YamlTextFromString(
            liturgyLabels['invitatoryIntroduction'] ?? 'officeIntroduction',
            useSymbolColumn: true,
          ),
        ),
        LiturgyPartTitle(
          liturgyLabels['invitatory'] ?? 'Invitatory',
          left: LiturgyRowLeft.indent,
        ),
        if (antiphonWidget != null) ...[
          SizedBox(height: 8.0 * zoom / 100),
          antiphonWidget,
          SizedBox(height: 16.0 * zoom / 100),
        ],
        if (psalmsList.isNotEmpty) ...[
          _buildPsalmChoice(psalmsList, invitatory),
          SizedBox(height: 20.0 * zoom / 100),
        ],
      ],
    );

    final language = psalm != null
        ? resolvePsalmLanguage(psalm, useOriginalPsalmLanguage)
        : PsalmLanguage.french;
    final displayPsalm =
        psalm != null ? displayPsalmFor(psalm, language) : null;
    final verseStyle = verseStyleFor(language, zoom);
    final textDirection = textDirectionFor(language);

    if (hasSvg && displayPsalm != null) {
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: headerContent),
          SliverStickyHeader(
            header: ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: PsalmToneWidget(svgData: svgData),
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  PsalmFromMarkdown(
                    content: displayPsalm.content,
                    verseStyle: verseStyle,
                    textDirection: textDirection,
                  ),
                  if (antiphonWidget != null) ...[
                    SizedBox(height: 14.0 * zoom / 100),
                    antiphonWidget,
                  ],
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: 24.0 * zoom / 100)),
        ],
      );
    }

    return ListView(
      padding: EdgeInsets.only(bottom: 24.0 * zoom / 100),
      children: [
        headerContent,
        if (psalmsList.isNotEmpty) ...[
          if (displayPsalm != null) ...[
            if (svgData != null && svgData.isNotEmpty)
              PsalmToneWidget(svgData: svgData),
            PsalmFromMarkdown(
              content: displayPsalm.content,
              verseStyle: verseStyle,
              textDirection: textDirection,
            ),
            if (antiphonWidget != null) ...[
              SizedBox(height: 14.0 * zoom / 100),
              antiphonWidget,
            ],
          ] else
            Text(liturgyLabels['no-psalm']!),
        ],
      ],
    );
  }

  Widget _buildPsalmChoice(List<String> psalmsList, Invitatory invitatory) {
    final psalmsData = invitatory.psalmsData;
    return SegmentedChoice(
      labels: [
        for (final (i, psalmKey) in psalmsList.indexed)
          getPsalmDisplayTitle(
              psalmsData != null && i < psalmsData.length
                  ? psalmsData[i]
                  : null,
              psalmKey),
      ],
      selectedIndex: selectedPsalmIndex,
      onSelected: onPsalmSelected,
    );
  }
}

class _ReadingTab extends StatelessWidget {
  const _ReadingTab({required this.morningData, this.shrinkWrap = false});
  final Morning morningData;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom,
          shrinkWrap: shrinkWrap,
          base: EdgeInsets.only(bottom: 16.0 * zoom / 100)),
      children: [
        ScriptureWidget(
          title: liturgyLabels['word_of_god'] ?? 'Word of God',
          reference: morningData.reading?.biblicalReference,
          content: morningData.reading?.content,
        ),
        LiturgyPartTitle(liturgyLabels['responsory'] ?? 'Responsory',
            left: LiturgyRowLeft.indent),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, zoom) => YamlTextFromString(
            morningData.responsory ?? liturgyLabels['no-responsory']!,
            useSymbolColumn: true,
          ),
        ),
      ],
    );
  }
}

class _CanticleTab extends StatelessWidget {
  const _CanticleTab({required this.morningData, this.shrinkWrap = false});
  final Morning morningData;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    final canticle = morningData.evangelicCanticle;
    if (canticle == null) {
      return Center(child: Text(liturgyLabels['no-canticle']!));
    }

    final svgData = morningData.canticleSvgData;
    final hasSvg = svgData != null && svgData.isNotEmpty;

    if (hasSvg && !shrinkWrap) {
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: CanticleHeader(
              psalm: canticle,
              antiphons: morningData.evangelicAntiphon ?? {},
            ),
          ),
          SliverStickyHeader(
            header: ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: PsalmToneWidget(svgData: svgData),
            ),
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(bottom: 16.0 * zoom / 100),
                child: CanticleBody(
                  psalm: canticle,
                  antiphons: morningData.evangelicAntiphon ?? {},
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: 24.0 * zoom / 100)),
        ],
      );
    }

    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom,
          shrinkWrap: shrinkWrap,
          base: EdgeInsets.only(bottom: 16.0 * zoom / 100)),
      children: [
        if (hasSvg) PsalmToneWidget(svgData: svgData),
        CanticleWidget(
          antiphons: morningData.evangelicAntiphon ?? {},
          psalm: canticle,
        ),
      ],
    );
  }
}

class _IntercessionTab extends StatelessWidget {
  const _IntercessionTab({required this.morningData, this.shrinkWrap = false});
  final Morning morningData;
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
    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom,
          shrinkWrap: shrinkWrap,
          base: EdgeInsets.only(bottom: 16.0 * zoom / 100)),
      children: [
        LiturgyPartTitle(liturgyLabels['intercession'] ?? 'Intercession',
            left: LiturgyRowLeft.indent),
        if (morningData.intercession?.content != null) ...[
          LiturgyRow(
            left: LiturgyRowLeft.none,
            builder: (context, zoom) => YamlTextFromString(
              morningData.intercession!.content!,
              textAlign: TextAlign.justify,
              useSymbolColumn: true,
            ),
          ),
        ],
        SizedBox(height: 24.0 * zoom / 100),
        CollapsibleLiturgyText(
          title: liturgyLabels['our_father'] ?? 'Lord\'s Prayer',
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
  const _OrationTab({required this.morningData, this.shrinkWrap = false});
  final Morning morningData;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom,
          shrinkWrap: shrinkWrap,
          base: EdgeInsets.only(bottom: 16.0 * zoom / 100)),
      children: [
        LiturgyPartTitle(liturgyLabels['oration'] ?? 'Concluding Prayer',
            left: LiturgyRowLeft.indent),
        ...buildOrationWidgets(morningData.oration, zoom: zoom),
        LiturgyPartTitle(liturgyLabels['blessing'] ?? 'Blessing',
            left: LiturgyRowLeft.indent),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, zoom) => YamlTextFromString(
            liturgyLabels['officeBenediction'] ?? 'officeBenediction',
            useSymbolColumn: true,
          ),
        ),
        if (!shrinkWrap) const OfficeFooterWidget(),
      ],
    );
  }
}
