import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/utils/liturgical_colors.dart';
import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:offline_liturgy/classes/compline_class.dart';
import 'package:offline_liturgy/classes/calendar_class.dart';
import 'package:offline_liturgy/offices/compline/compline_export.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_header_display.dart';
import 'package:aelf_flutter/widgets/reading_margin.dart';
import 'package:aelf_flutter/widgets/pinch_zoom_area.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/evangelic_canticle_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/scripture_display.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/choice_selectors.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_footer_widget.dart';
import 'package:aelf_flutter/widgets/liturgy_part_commentary.dart';
import 'package:aelf_flutter/widgets/liturgy_part_title.dart';
import 'package:aelf_flutter/widgets/liturgy_row.dart';
import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:aelf_flutter/utils/settings.dart';
import 'package:aelf_flutter/pdf/compline_office_pdf.dart';
import 'package:aelf_flutter/pdf/office_pdf_export.dart';
import 'package:aelf_flutter/pdf/pdf_fonts.dart';
import 'package:aelf_flutter/widgets/pdf_export_registrar.dart';

/// Compline View
class ComplineView extends StatefulWidget {
  const ComplineView({
    super.key,
    required this.complineDefinitionsList,
    required this.calendar,
    required this.date,
  });

  final Map<String, ComplineDefinition> complineDefinitionsList;
  final Calendar calendar;
  final DateTime date;

  @override
  State<ComplineView> createState() => _ComplineViewState();
}

class _ComplineViewState extends State<ComplineView> {
  String? selectedComplineKey;
  Compline? currentCompline;
  bool _isLoading = true;
  bool _imprecatoryVerses = false;
  // The hymn and closing Marial hymn chosen on screen (HymnSelectorWithTitle,
  // now controlled from here rather than its own State) — read by
  // ComplineOfficeDisplay's _exportPdf the same way the Compline choice
  // itself already is.
  int _selectedHymnIndex = 0;
  int _selectedMarialHymnIndex = 0;

  void _onHymnChanged(int index) => setState(() => _selectedHymnIndex = index);

  void _onMarialHymnChanged(int index) =>
      setState(() => _selectedMarialHymnIndex = index);

  @override
  void initState() {
    super.initState();
    _initializeSelection();
  }

  @override
  void didUpdateWidget(ComplineView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If the list of definitions changes (e.g. date changed), we re-initialize
    if (oldWidget.complineDefinitionsList != widget.complineDefinitionsList) {
      _initializeSelection();
    }
  }

  void _initializeSelection() {
    if (widget.complineDefinitionsList.isNotEmpty) {
      final sundayEntry = widget.complineDefinitionsList.entries
          .where((e) => e.value.dayOfCompline == 'sunday')
          .firstOrNull;
      selectedComplineKey =
          (sundayEntry ?? widget.complineDefinitionsList.entries.first).key;
      _loadCompline();
    }
  }

  Future<void> _loadCompline() async {
    // 1. On vérifie qu'une clé est bien sélectionnée
    if (selectedComplineKey == null) return;

    setState(() => _isLoading = true);

    try {
      // 2. On récupère la définition dans la Map passée au Widget
      // Note: on utilise widget.complineDefinitionsList car on est dans le State
      final definition = widget.complineDefinitionsList[selectedComplineKey]!;
      _imprecatoryVerses = await getImprecatoryVerses();

      // 3. On appelle la fonction d'export que nous avons créée
      // Elle prend la définition et le dataLoader
      final Compline compiledCompline = await complineExport(
        definition.copyWith(showImprecatoryVerses: _imprecatoryVerses),
      );

      if (mounted) {
        setState(() {
          currentCompline = compiledCompline;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("${liturgyLabels['error-office']}: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _onComplineChanged(String? newKey) {
    if (newKey != null && newKey != selectedComplineKey) {
      setState(() {
        selectedComplineKey = newKey;
      });
      _loadCompline();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && currentCompline == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (currentCompline == null) {
      return Center(child: Text(liturgyLabels['error-office']!));
    }

    return Stack(
      children: [
        ComplineOfficeDisplay(
          compline: currentCompline!,
          complineDefinitionsList: widget.complineDefinitionsList,
          selectedKey: selectedComplineKey!,
          onComplineChanged: _onComplineChanged,
          calendar: widget.calendar,
          date: widget.date,
          selectedHymnIndex: _selectedHymnIndex,
          onHymnChanged: _onHymnChanged,
          selectedMarialHymnIndex: _selectedMarialHymnIndex,
          onMarialHymnChanged: _onMarialHymnChanged,
        ),
        if (_isLoading)
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(minHeight: 2),
          ),
      ],
    );
  }
}

/// Pure display widget for Compline
class ComplineOfficeDisplay extends StatelessWidget {
  const ComplineOfficeDisplay({
    super.key,
    required this.compline,
    required this.complineDefinitionsList,
    required this.selectedKey,
    required this.onComplineChanged,
    required this.calendar,
    required this.date,
    required this.selectedHymnIndex,
    required this.onHymnChanged,
    required this.selectedMarialHymnIndex,
    required this.onMarialHymnChanged,
  });

  final Compline compline;
  final Map<String, ComplineDefinition> complineDefinitionsList;
  final String selectedKey;
  final ValueChanged<String?> onComplineChanged;
  final Calendar calendar;
  final DateTime date;
  // The hymn and closing Marial hymn chosen on screen — see
  // _ComplineViewState's own fields.
  final int selectedHymnIndex;
  final ValueChanged<int> onHymnChanged;
  final int selectedMarialHymnIndex;
  final ValueChanged<int> onMarialHymnChanged;

  bool _hasOfficeTab() => complineDefinitionsList.length > 1;

  @override
  Widget build(BuildContext context) {
    final content = context.watch<LiturgyState>().useScrollMode
        ? _buildScrollView(context)
        : DefaultTabController(
            length: _calculateTabCount(),
            child: Column(
              children: [
                LiturgyTabBar(tabs: _buildTabs()),
                Expanded(
                    child: PinchZoomSelectionArea(child: _buildTabBarView())),
              ],
            ),
          );
    return PdfExportRegistrar(
        export: () => _exportPdf(context), child: content);
  }

  /// Exports Compline exactly as currently displayed (hymn and closing
  /// Marial hymn choice included) to a PDF, then opens the OS share sheet —
  /// see buildComplineOfficeContent for what's covered.
  Future<void> _exportPdf(BuildContext context) async {
    final definition = complineDefinitionsList[selectedKey]!;
    final canticleLanguage = context.read<LiturgyState>().canticleLanguage;
    final fonts = await PdfFonts.load();
    final content = buildComplineOfficeContent(
      definition: definition,
      data: compline,
      calendar: calendar,
      canticleLanguage: canticleLanguage,
      selectedHymnIndex: selectedHymnIndex,
      selectedMarialHymnIndex: selectedMarialHymnIndex,
      fonts: fonts,
    );
    // An eve Compline is dated the next day, like a First Vespers
    final officeName =
        definition.isEveCompline ? 'Complies de la veille' : 'Complies';
    await shareOfficePdf(
        content, officePdfTitle(officeName, definition.context.date));
  }

  Widget _buildScrollView(BuildContext context) {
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
            if (_hasOfficeTab()) ...[
              _OfficeTab(
                complineDefinitionsList: complineDefinitionsList,
                selectedKey: selectedKey,
                onComplineChanged: onComplineChanged,
                shrinkWrap: true,
              ),
            ],
            _IntroductionTab(
              compline: compline,
              complineDefinitionsList: complineDefinitionsList,
              selectedKey: selectedKey,
              calendar: calendar,
              date: date,
              shrinkWrap: true,
            ),
            HymnsTabWidget(
              hymns: compline.hymns ?? [],
              selectedIndex: selectedHymnIndex,
              onSelected: onHymnChanged,
              emptyMessage: liturgyLabels['no-hymn']!,
              shrinkWrap: true,
            ),
            LiturgyPartTitle(
              liturgyLabels['psalmody'] ?? 'Psalmodie',
              left: LiturgyRowLeft.indent,
            ),
            if (compline.psalmody != null)
              for (final (index, psalmEntry) in compline.psalmody!.indexed) ...[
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
            _ReadingTab(compline: compline, shrinkWrap: true),
            _CanticleTab(compline: compline, shrinkWrap: true),
            _OrationTab(compline: compline, shrinkWrap: true),
            HymnsTabWidget(
              hymns: compline.marialHymnRef ?? [],
              selectedIndex: selectedMarialHymnIndex,
              onSelected: onMarialHymnChanged,
              emptyMessage: liturgyLabels['no-marial-hymn']!,
              shrinkWrap: true,
            ),
            const OfficeFooterWidget(),
          ],
        ),
      ),
    );
  }

  int _calculateTabCount() =>
      6 + (compline.psalmody?.length ?? 0) + (_hasOfficeTab() ? 1 : 0);

  List<Tab> _buildTabs() {
    final tabs = <Tab>[];

    if (_hasOfficeTab()) {
      tabs.add(Tab(text: liturgyLabels['office'] ?? 'Office'));
    }

    tabs.addAll([
      Tab(text: liturgyLabels['introduction']),
      Tab(text: liturgyLabels['hymns']),
    ]);

    if (compline.psalmody != null) {
      for (var psalmEntry in compline.psalmody!) {
        final tabText =
            getPsalmDisplayTitle(psalmEntry.psalmData, psalmEntry.psalm ?? '');
        tabs.add(Tab(text: tabText));
      }
    }

    tabs.addAll([
      Tab(text: liturgyLabels['reading']),
      Tab(text: liturgyLabels['simeon_canticle']),
      Tab(text: liturgyLabels['oration']),
      Tab(text: liturgyLabels['marial_hymns']),
    ]);

    return tabs;
  }

  Widget _buildTabBarView() {
    final views = <Widget>[];

    if (_hasOfficeTab()) {
      views.add(_OfficeTab(
        complineDefinitionsList: complineDefinitionsList,
        selectedKey: selectedKey,
        onComplineChanged: onComplineChanged,
      ));
    }

    views.add(_IntroductionTab(
      compline: compline,
      complineDefinitionsList: complineDefinitionsList,
      selectedKey: selectedKey,
      calendar: calendar,
      date: date,
    ));

    views.add(HymnsTabWidget(
      hymns: compline.hymns ?? [],
      selectedIndex: selectedHymnIndex,
      onSelected: onHymnChanged,
      emptyMessage: liturgyLabels['no-hymn']!,
    ));

    if (compline.psalmody != null) {
      for (var psalmEntry in compline.psalmody!) {
        final antiphons = psalmEntry.antiphon ?? [];
        views.add(PsalmTabWidget(
          psalm: psalmEntry.psalmData,
          antiphon1: antiphons.isNotEmpty ? antiphons[0] : null,
          antiphon2: antiphons.length > 1 ? antiphons[1] : null,
        ));
      }
    }

    views.addAll([
      _ReadingTab(compline: compline),
      _CanticleTab(compline: compline),
      _OrationTab(compline: compline),
      HymnsTabWidget(
        hymns: compline.marialHymnRef ?? [],
        selectedIndex: selectedMarialHymnIndex,
        onSelected: onMarialHymnChanged,
        emptyMessage: liturgyLabels['no-marial-hymn']!,
        footer: const OfficeFooterWidget(),
      ),
    ]);

    return TabBarView(children: views);
  }
}

// --- SUB-WIDGETS ---

class _OfficeTab extends StatelessWidget {
  const _OfficeTab({
    required this.complineDefinitionsList,
    required this.selectedKey,
    required this.onComplineChanged,
    this.shrinkWrap = false,
  });

  final Map<String, ComplineDefinition> complineDefinitionsList;
  final String selectedKey;
  final ValueChanged<String?> onComplineChanged;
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
          OfficeNameHeader('Complies'),
          Padding(
            padding: EdgeInsets.only(
                top: 16.0 * zoom / 100, bottom: 8.0 * zoom / 100),
            child: LiturgyRow(
              builder: (context, _) => Text(
                liturgyLabels['select-compline']!,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14 * zoom / 100,
                ),
              ),
            ),
          ),
          ChoiceList(rows: [
            for (final entry in complineDefinitionsList.entries)
              ChoiceRow(
                title: entry.value.complineDescription,
                selected: selectedKey == entry.key,
                showDot: true,
                dotColor: entry.value.liturgicalColor,
                markColor: choiceMarkColor(context),
                barColor: getLiturgicalColor(entry.value.liturgicalColor),
                onTap: () => onComplineChanged(entry.key),
              ),
          ]),
          SizedBox(height: 16.0 * zoom / 100),
          // Scroll mode: the same bar as under the office's title, closing
          // this part above it
          if (shrinkWrap && complineDefinitionsList[selectedKey] != null) ...[
            SizedBox(height: 12.0 * zoom / 100),
            LiturgicalColorBar(
                color: complineDefinitionsList[selectedKey]!.liturgicalColor),
          ],
        ],
      ),
    );
  }
}

class _IntroductionTab extends StatelessWidget {
  const _IntroductionTab({
    required this.compline,
    required this.complineDefinitionsList,
    required this.selectedKey,
    required this.calendar,
    required this.date,
    this.shrinkWrap = false,
  });

  final Compline compline;
  final Map<String, ComplineDefinition> complineDefinitionsList;
  final String selectedKey;
  final Calendar calendar;
  final DateTime date;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final zoom = context.watch<CurrentZoom>().value;
    final definition = complineDefinitionsList[selectedKey]!;

    final isLent = definition.liturgicalTime == 'lent' ||
        definition.liturgicalTime == 'holyweek';
    // An eve Compline's own date is already tomorrow's (see
    // compline_detection.dart) — read from there, not the screen's date, so
    // the year/week shown agree with the celebration actually headlined.
    final additionalInfo = officeAdditionalInfo(
        definition.liturgicalTime, calendar, definition.context.date);

    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom, shrinkWrap: shrinkWrap),
      children: [
        OfficeHeaderDisplay(
          officeDescription: definition.complineDescription,
          liturgicalColor: definition.liturgicalColor,
          additionalInfo: additionalInfo,
        ),
        if (compline.commentary != null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: LiturgyPartCommentary(compline.commentary!),
          ),
          SizedBox(height: 12.0 * zoom / 100),
        ],
        LiturgyPartTitle(liturgyLabels['introduction'],
            left: LiturgyRowLeft.indent),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, zoom) => YamlTextFromString(
            isLent
                ? (liturgyLabels['officeIntroductionLent'] ?? '')
                : (liturgyLabels['officeIntroduction'] ?? ''),
            useSymbolColumn: true,
          ),
        ),
        SizedBox(height: 16.0 * zoom / 100),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, zoom) => YamlTextFromString(
            liturgyLabels['complineIntroduction'] ?? '',
            useSymbolColumn: true,
          ),
        ),
        if (compline.confiteor != null) ...[
          SizedBox(height: 24.0 * zoom / 100),
          CollapsibleLiturgyText(
            title: compline.confiteor!.title,
            content: compline.confiteor!.content,
          ),
        ],
      ],
    );
  }
}

class _ReadingTab extends StatelessWidget {
  const _ReadingTab({required this.compline, this.shrinkWrap = false});
  final Compline compline;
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
          title: liturgyLabels['word_of_god']!,
          reference: compline.reading?.biblicalReference,
          content: compline.reading?.content,
        ),
        LiturgyPartTitle(liturgyLabels['responsory'],
            left: LiturgyRowLeft.indent),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, zoom) => YamlTextFromString(
            compline.responsory ?? '',
            useSymbolColumn: true,
          ),
        ),
      ],
    );
  }
}

class _CanticleTab extends StatelessWidget {
  const _CanticleTab({required this.compline, this.shrinkWrap = false});
  final Compline compline;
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
        CanticleWidget(
            antiphons: compline.evangelicAntiphon ?? {},
            psalm: compline.evangelicCanticle!),
      ],
    );
  }
}

class _OrationTab extends StatelessWidget {
  const _OrationTab({required this.compline, this.shrinkWrap = false});
  final Compline compline;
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
        LiturgyPartTitle(liturgyLabels['oration'], left: LiturgyRowLeft.indent),
        ...buildOrationWidgets(compline.oration, zoom: zoom),
        LiturgyPartTitle(liturgyLabels['blessing'],
            left: LiturgyRowLeft.indent),
        LiturgyRow(
          left: LiturgyRowLeft.none,
          builder: (context, zoom) => YamlTextFromString(
            liturgyLabels['complineConclusion'] ?? '',
            useSymbolColumn: true,
          ),
        ),
      ],
    );
  }
}
