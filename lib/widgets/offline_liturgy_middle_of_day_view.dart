import 'package:flutter/material.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/base_office_view_state.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_header_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/scripture_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_footer_widget.dart';
import 'package:aelf_flutter/widgets/liturgy_part_title.dart';
import 'package:aelf_flutter/widgets/liturgy_row.dart';

import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/widgets/reading_margin.dart';
import 'package:aelf_flutter/widgets/pinch_zoom_area.dart';
import 'package:aelf_flutter/states/featureFlagsState.dart';
import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:provider/provider.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/pdf/middle_of_day_office_pdf.dart';
import 'package:aelf_flutter/pdf/office_pdf_export.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/widgets/pdf_export_registrar.dart';

/// Generic widget shared by TierceView, SexteView and NoneView.
/// [hymnSelector] extracts the relevant hymn list from [MiddleOfDay].
/// [hourOfficeSelector] extracts the relevant [HourOffice] from [MiddleOfDay].
class MiddleOfDayOfficeView extends StatefulWidget {
  const MiddleOfDayOfficeView({
    super.key,
    required this.officeName,
    required this.middleOfDayList,
    required this.date,
    required this.calendar,
    required this.hymnSelector,
    required this.hourOfficeSelector,
    required this.psalmodySelector,
  });

  // "Tierce", "Sexte" or "None", heading the Office tab
  final String officeName;
  final Map<String, CelebrationContext> middleOfDayList;
  final DateTime date;
  final Calendar calendar;
  final List<HymnEntry>? Function(MiddleOfDay) hymnSelector;
  final HourOffice? Function(MiddleOfDay) hourOfficeSelector;
  final List<PsalmEntry>? Function(MiddleOfDay) psalmodySelector;

  @override
  State<MiddleOfDayOfficeView> createState() => _MiddleOfDayOfficeViewState();
}

class _MiddleOfDayOfficeViewState
    extends BaseOfficeViewState<MiddleOfDayOfficeView, MiddleOfDay> {
  // The hymn chosen on screen (HymnSelectorWithTitle, now controlled from
  // here rather than its own State) — read by _OfficeDisplay's _exportPdf
  // the same way the celebration/common choice already is.
  int _selectedHymnIndex = 0;

  void _onHymnChanged(int index) => setState(() => _selectedHymnIndex = index);

  @override
  Map<String, CelebrationContext> get celebrationList => widget.middleOfDayList;

  @override
  DateTime get date => widget.date;

  @override
  Calendar get calendar => widget.calendar;

  @override
  String get debugOfficeName => 'MiddleOfDay';

  // middleOfDayDetection bakes the local solemnity override into which
  // celebration it picks (ferial vs. the solemnity), like vespersDetection
  // does for First Vespers — so raising/lowering one needs the list
  // LiturgyState detects again, not just this office's own re-render.
  @override
  bool get detectsLocalSolemnities => true;

  @override
  bool hasInputChanged(MiddleOfDayOfficeView oldWidget) =>
      oldWidget.date != widget.date ||
      oldWidget.middleOfDayList != widget.middleOfDayList;

  @override
  Future<MiddleOfDay> exportOffice(CelebrationContext ctx) =>
      middleOfDayExport(ctx);

  @override
  Widget buildOfficeDisplay(
    BuildContext context, {
    required String celebrationKey,
    required CelebrationContext definition,
    required MiddleOfDay officeData,
    required String? selectedCommon,
    required ValueChanged<String> onCelebrationChanged,
    required ValueChanged<String?> onCommonChanged,
    required void Function(String, int?) onPrecedenceOverridden,
  }) {
    return _OfficeDisplay(
      officeName: widget.officeName,
      celebrationKey: celebrationKey,
      definition: definition,
      officeData: officeData,
      selectedCommon: selectedCommon,
      middleOfDayList: widget.middleOfDayList,
      onCelebrationChanged: onCelebrationChanged,
      onCommonChanged: onCommonChanged,
      onPrecedenceOverridden: onPrecedenceOverridden,
      hymnSelector: widget.hymnSelector,
      hourOfficeSelector: widget.hourOfficeSelector,
      psalmodySelector: widget.psalmodySelector,
      calendar: widget.calendar,
      date: widget.date,
      selectedHymnIndex: _selectedHymnIndex,
      onHymnChanged: _onHymnChanged,
    );
  }
}

class _OfficeDisplay extends StatelessWidget {
  const _OfficeDisplay({
    required this.officeName,
    required this.celebrationKey,
    required this.definition,
    required this.officeData,
    required this.selectedCommon,
    required this.middleOfDayList,
    required this.onCelebrationChanged,
    required this.onCommonChanged,
    required this.onPrecedenceOverridden,
    required this.hymnSelector,
    required this.hourOfficeSelector,
    required this.psalmodySelector,
    required this.calendar,
    required this.date,
    required this.selectedHymnIndex,
    required this.onHymnChanged,
  });

  final String officeName;
  final String celebrationKey;
  final CelebrationContext definition;
  final MiddleOfDay officeData;
  final String? selectedCommon;
  final Map<String, CelebrationContext> middleOfDayList;
  final ValueChanged<String> onCelebrationChanged;
  final ValueChanged<String?> onCommonChanged;
  final void Function(String key, int? precedence) onPrecedenceOverridden;
  final List<HymnEntry>? Function(MiddleOfDay) hymnSelector;
  final HourOffice? Function(MiddleOfDay) hourOfficeSelector;
  final List<PsalmEntry>? Function(MiddleOfDay) psalmodySelector;
  // The hymn chosen on screen — see _MiddleOfDayOfficeViewState's own field.
  final int selectedHymnIndex;
  final ValueChanged<int> onHymnChanged;
  final Calendar calendar;
  final DateTime date;

  bool _hasMultipleCelebrations(BuildContext context) {
    return hasCelebrationChoice(
        context.watch<FeatureFlagsState>().advancedModeEnabled,
        middleOfDayList);
  }

  // A feast alone has no celebration selector to long-press: its title
  // offers the passage to a local solemnity instead
  Widget? _localSolemnityButton(BuildContext context) =>
      _hasMultipleCelebrations(context)
          ? null
          : LocalSolemnityButton(
              celebrationMap: middleOfDayList,
              selectedKey: celebrationKey,
              onPrecedenceOverridden: onPrecedenceOverridden,
            );

  bool _needsCommonSelection() {
    final commonList = definition.commonList;
    final liturgicalTime = definition.liturgicalTime;

    if (commonList == null || commonList.isEmpty) return false;
    if (liturgicalTime == 'paschaloctave' ||
        liturgicalTime == 'christmasoctave') {
      return false;
    }
    if (!definition.hasProper) return false;

    return true;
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
    return (definition.commonList?.length ?? 0) > 1 ||
        (definition.precedence ?? 13) > 8;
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
                    child: TabBarView(children: _buildTabViews(context)),
                  ),
                ),
              ],
            ),
          );
    return PdfExportRegistrar(export: _exportPdf, child: content);
  }

  /// Exports this hour (Tierce, Sexte or None) exactly as currently
  /// displayed (hymn choice included) to a PDF, then opens the OS share
  /// sheet — see buildMiddleOfDayOfficeContent for what's covered.
  Future<void> _exportPdf() async {
    final fonts = await PdfFonts.load();
    final content = buildMiddleOfDayOfficeContent(
      definition: definition,
      hymns: hymnSelector(officeData),
      hourOffice: hourOfficeSelector(officeData),
      psalmody: psalmodySelector(officeData),
      sharedOration: officeData.oration,
      selectedHymnIndex: selectedHymnIndex,
      calendar: calendar,
      date: date,
      fonts: fonts,
    );
    await shareOfficePdf(content, '${officeName.toLowerCase()}.pdf');
  }

  Widget _buildScrollView(BuildContext context) {
    final psalmody = psalmodySelector(officeData);
    final zoom = context.watch<CurrentZoom>().value;
    return PinchZoomSelectionArea.scrollAnchored(
      builder: (context, scrollController) => SingleChildScrollView(
        controller: scrollController,
        // Inside the scroll view, so the scrollbar stays on the screen edge
        // and the margins still scroll.
        padding: EdgeInsets.symmetric(horizontal: officeSideMargin(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_hasOfficeTab(context)) ...[
              _OfficeTab(
                officeName: officeName,
                celebrationKey: celebrationKey,
                definition: definition,
                middleOfDayList: middleOfDayList,
                selectedCommon: selectedCommon,
                onCelebrationChanged: onCelebrationChanged,
                onCommonChanged: onCommonChanged,
                onPrecedenceOverridden: onPrecedenceOverridden,
                hasMultipleCelebrations: _hasMultipleCelebrations(context),
                needsCommonSelection: _needsCommonSelection(),
                shrinkWrap: true,
              ),
            ],
            _IntroductionTab(
                belowTitle: _localSolemnityButton(context),
                definition: definition,
                calendar: calendar,
                date: date,
                shrinkWrap: true),
            HymnsTabWidget(
              hymns: hymnSelector(officeData) ?? [],
              selectedIndex: selectedHymnIndex,
              onSelected: onHymnChanged,
              emptyMessage: liturgyLabels['no-hymn']!,
              shrinkWrap: true,
            ),
            LiturgyPartTitle(
              liturgyLabels['psalmody'] ?? 'Psalmodie',
              left: LiturgyRowLeft.indent,
            ),
            if (psalmody != null)
              for (final (index, psalmEntry)
                  in psalmody.where((p) => p.psalm != null).indexed) ...[
                if (index > 0) SizedBox(height: 18.0 * zoom / 100),
                PsalmTabWidget(
                  psalm: psalmEntry.psalmData,
                  antiphon1: (psalmEntry.antiphon?.isNotEmpty ?? false)
                      ? psalmEntry.antiphon![0]
                      : null,
                  antiphon2: (psalmEntry.antiphon?.length ?? 0) > 1
                      ? psalmEntry.antiphon![1]
                      : null,
                  shrinkWrap: true,
                ),
              ],
            _CapituleTab(
              hourOffice: hourOfficeSelector(officeData),
              officeData: officeData,
              shrinkWrap: true,
            ),
            const OfficeFooterWidget(),
          ],
        ),
      ),
    );
  }

  int _calculateTabCount(BuildContext context) {
    // Introduction + Hymne + Psaumes + Capitule (+ Office tab if needed)
    // Only non-null psalms get a tab/view (see _buildTabs / _buildTabViews).
    final psalmTabs =
        psalmodySelector(officeData)?.where((p) => p.psalm != null).length ?? 0;
    return 3 + psalmTabs + (_hasOfficeTab(context) ? 1 : 0);
  }

  List<Tab> _buildTabs(BuildContext context) {
    final tabs = <Tab>[];
    if (_hasOfficeTab(context)) {
      tabs.add(Tab(text: liturgyLabels['office'] ?? 'Office'));
    }
    tabs.add(Tab(text: liturgyLabels['introduction']));
    tabs.add(Tab(text: liturgyLabels['hymns']));
    final psalmody = psalmodySelector(officeData);
    if (psalmody != null) {
      for (var psalmEntry in psalmody) {
        if (psalmEntry.psalm == null) continue;
        final tabText = getPsalmDisplayTitle(
          psalmEntry.psalmData,
          psalmEntry.psalm!,
        );
        tabs.add(Tab(text: tabText));
      }
    }
    tabs.add(Tab(text: liturgyLabels['capitule']));
    return tabs;
  }

  List<Widget> _buildTabViews(BuildContext context) {
    final views = <Widget>[];
    if (_hasOfficeTab(context)) {
      views.add(
        _OfficeTab(
          officeName: officeName,
          celebrationKey: celebrationKey,
          definition: definition,
          middleOfDayList: middleOfDayList,
          selectedCommon: selectedCommon,
          onCelebrationChanged: onCelebrationChanged,
          onCommonChanged: onCommonChanged,
          onPrecedenceOverridden: onPrecedenceOverridden,
          hasMultipleCelebrations: _hasMultipleCelebrations(context),
          needsCommonSelection: _needsCommonSelection(),
        ),
      );
    }
    views.add(_IntroductionTab(
        belowTitle: _localSolemnityButton(context),
        definition: definition,
        calendar: calendar,
        date: date));
    views.add(
      HymnsTabWidget(
        hymns: hymnSelector(officeData) ?? <HymnEntry>[],
        selectedIndex: selectedHymnIndex,
        onSelected: onHymnChanged,
        emptyMessage: liturgyLabels['no-hymn']!,
      ),
    );
    final psalmody = psalmodySelector(officeData);
    if (psalmody != null) {
      for (var psalmEntry in psalmody) {
        if (psalmEntry.psalm == null) continue;
        final antiphons = psalmEntry.antiphon ?? [];
        views.add(
          PsalmTabWidget(
            psalm: psalmEntry.psalmData,
            antiphon1: antiphons.isNotEmpty ? antiphons[0] : null,
            antiphon2: antiphons.length > 1 ? antiphons[1] : null,
          ),
        );
      }
    }
    views.add(
      _CapituleTab(
        hourOffice: hourOfficeSelector(officeData),
        officeData: officeData,
      ),
    );
    return views;
  }
}

class _OfficeTab extends StatelessWidget {
  const _OfficeTab({
    required this.officeName,
    required this.celebrationKey,
    required this.definition,
    required this.middleOfDayList,
    required this.selectedCommon,
    required this.onCelebrationChanged,
    required this.onCommonChanged,
    required this.onPrecedenceOverridden,
    required this.hasMultipleCelebrations,
    required this.needsCommonSelection,
    this.shrinkWrap = false,
  });

  final String officeName;
  final String celebrationKey;
  final CelebrationContext definition;
  final Map<String, CelebrationContext> middleOfDayList;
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
      child: ListView(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
        padding: tabScrollPadding(zoom, shrinkWrap: shrinkWrap),
        children: [
          OfficeNameHeader(officeName),
          if (hasMultipleCelebrations) ...[
            OfficeSectionTitle(liturgyLabels['select-office']!),
            CelebrationSelector(
              celebrationMap: middleOfDayList,
              selectedKey: celebrationKey,
              onCelebrationChanged: onCelebrationChanged,
              onPrecedenceOverridden: onPrecedenceOverridden,
            ),
            SizedBox(height: 12.0 * zoom / 100),
          ],
          if (hasMultipleCelebrations && needsCommonSelection)
            const Divider(height: 1),
          if (needsCommonSelection) ...[
            if ((definition.commonList?.length ?? 0) > 1 ||
                (definition.precedence ?? 13) > 8)
              OfficeSectionTitle(liturgyLabels['select-common']!),
            CommonSelector(
              commonList: definition.commonList ?? [],
              commonTitles: definition.commonTitles,
              selectedCommon: selectedCommon,
              precedence: definition.precedence ?? 13,
              onCommonChanged: onCommonChanged,
            ),
            SizedBox(height: 12.0 * zoom / 100),
          ],
          // Scroll mode: the same bar as under the office's title, closing
          // this part above it
          if (shrinkWrap && (definition.liturgicalColor ?? '').isNotEmpty) ...[
            SizedBox(height: 12.0 * zoom / 100),
            LiturgicalColorBar(color: definition.liturgicalColor!),
          ],
        ],
      ),
    );
  }
}

class _IntroductionTab extends StatelessWidget {
  const _IntroductionTab(
      {required this.definition,
      this.belowTitle,
      required this.calendar,
      required this.date,
      this.shrinkWrap = false});

  final CelebrationContext definition;
  // See OfficeHeaderDisplay.belowTitle
  final Widget? belowTitle;
  final Calendar calendar;
  final DateTime date;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    final isLent = definition.liturgicalTime == 'lent' ||
        definition.liturgicalTime == 'holyweek';
    final introText = isLent
        ? (liturgyLabels['officeIntroductionLent'] ?? '')
        : (liturgyLabels['officeIntroduction'] ?? '');
    final additionalInfo =
        officeAdditionalInfo(definition.liturgicalTime, calendar, date);

    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom, shrinkWrap: shrinkWrap),
      children: [
        OfficeHeaderDisplay(
          officeDescription: definition.officeDescription,
          liturgicalColor: definition.liturgicalColor,
          typeLabel: definition.celebrationDisplayLabel,
          celebrationDescription: definition.celebrationDescription,
          additionalInfo: additionalInfo,
          belowTitle: belowTitle,
        ),
        LiturgyPartTitle(liturgyLabels['introduction'] ?? 'Introduction',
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

class _CapituleTab extends StatelessWidget {
  const _CapituleTab(
      {required this.hourOffice,
      required this.officeData,
      this.shrinkWrap = false});
  final HourOffice? hourOffice;
  final MiddleOfDay officeData;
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
          title: liturgyLabels['word_of_god'] ?? 'Parole de Dieu',
          reference: hourOffice?.reading?.biblicalReference,
          content: hourOffice?.reading?.content,
        ),
        LiturgyPartTitle(liturgyLabels['responsory'] ?? 'Répons',
            left: LiturgyRowLeft.indent),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, zoom) => YamlTextFromString(
            hourOffice?.responsory ?? liturgyLabels['no-responsory']!,
            useSymbolColumn: true,
          ),
        ),
        LiturgyPartTitle(liturgyLabels['oration'] ?? 'Oraison',
            left: LiturgyRowLeft.indent),
        ...buildOrationWidgets(
          hourOffice?.oration != null
              ? [hourOffice!.oration!]
              : officeData.oration,
          zoom: zoom,
        ),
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
