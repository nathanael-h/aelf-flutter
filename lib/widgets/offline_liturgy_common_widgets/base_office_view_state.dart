import 'package:flutter/material.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:provider/provider.dart';
import 'package:aelf_flutter/states/featureFlagsState.dart';
import 'package:aelf_flutter/states/localSolemnitiesState.dart';
import 'package:aelf_flutter/states/selectedCelebrationState.dart';
import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:aelf_flutter/utils/bible_text_provider.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart';

/// Abstract base for all office view states (Morning, Vespers, Readings, MiddleOfDay).
///
/// Subclasses provide the data source, export function, and display widget;
/// this class owns the loading / error / shake-animation lifecycle.
abstract class BaseOfficeViewState<W extends StatefulWidget, T> extends State<W>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  String? _celebrationKey;
  CelebrationContext? _selectedDefinition;
  T? _officeData;
  String? _selectedCommon;
  String? _errorMessage;
  bool _imprecatoryVerses = false;
  bool _twoYearReadings = false;
  bool _psalmTones = false;
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;
  // Set when a local solemnity makes LiturgyState detect this office again:
  // the shake waits for the new list
  bool _shakeOnNextLoad = false;
  late LiturgyState _liturgyState;
  late FeatureFlagsState _featureFlagsState;
  late bool _advancedModeEnabled;

  // --- Abstract interface ---

  Map<String, CelebrationContext> get celebrationList;
  DateTime get date;
  Calendar get calendar;
  String get debugOfficeName;

  /// Whether this office depends on the two-year reading cycle setting
  /// (only the Office of Readings), and must reload when it changes.
  bool get usesTwoYearReadings => false;

  /// Tomorrow's celebrations which may be made a local solemnity from this
  /// office, though not celebrable until then (Vespers: their First Vespers).
  Map<String, CelebrationContext> get eveCandidates => const {};

  /// Whether this office's list itself depends on the local solemnities —
  /// LiturgyState then detects it again (Vespers) — rather than only the
  /// rank its export is given.
  bool get detectsLocalSolemnities => false;

  bool hasInputChanged(W oldWidget);

  Future<T> exportOffice(CelebrationContext ctx);

  Widget buildOfficeDisplay(
    BuildContext context, {
    required String celebrationKey,
    required CelebrationContext definition,
    required T officeData,
    required String? selectedCommon,
    required ValueChanged<String> onCelebrationChanged,
    required ValueChanged<String?> onCommonChanged,
    required void Function(String, int?) onPrecedenceOverridden,
  });

  // --- Lifecycle ---

  @override
  void initState() {
    super.initState();
    _liturgyState = context.read<LiturgyState>();
    _liturgyState.addListener(_onOfficeSettingsChanged);
    _featureFlagsState = context.read<FeatureFlagsState>();
    _advancedModeEnabled = _featureFlagsState.advancedModeEnabled;
    _featureFlagsState.addListener(_onFeatureFlagsChanged);
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -6.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -6.0, end: 6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 6.0, end: -6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -6.0, end: 6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 6.0, end: 0.0), weight: 1),
    ]).animate(
        CurvedAnimation(parent: _shakeController, curve: Curves.easeInOut));
    _loadOffice();
  }

  @override
  void dispose() {
    _liturgyState.removeListener(_onOfficeSettingsChanged);
    _featureFlagsState.removeListener(_onFeatureFlagsChanged);
    _shakeController.dispose();
    super.dispose();
  }

  void _onOfficeSettingsChanged() {
    if (_liturgyState.psalmSvgEnabled != _psalmTones ||
        _liturgyState.useImprecatoryVerses != _imprecatoryVerses ||
        (usesTwoYearReadings &&
            _liturgyState.useTwoYearReadings != _twoYearReadings)) {
      _loadOffice();
    }
  }

  // Simplified mode toggled while this office is already loaded: the
  // celebration/common it resolved to may no longer be the right one.
  void _onFeatureFlagsChanged() {
    if (_featureFlagsState.advancedModeEnabled != _advancedModeEnabled) {
      _advancedModeEnabled = _featureFlagsState.advancedModeEnabled;
      _loadOffice();
    }
  }

  @override
  void didUpdateWidget(W oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (hasInputChanged(oldWidget)) {
      _loadOffice();
    }
  }

  /// The entry actually opened when [entry]'s celebration is selected by
  /// default.
  @protected
  MapEntry<String, CelebrationContext> defaultEntry(
          MapEntry<String, CelebrationContext> entry) =>
      entry;

  // --- Data loading ---

  Future<void> _loadOffice() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Simplified mode: an optional memorial never wins by default, nor is
      // it offered as an alternative (see office_common_widgets.dart's
      // hiddenInSimplifiedMode). An obligatory memorial, by contrast, is
      // still picked here when alone — and still offered as a real choice
      // by CelebrationSelector when several collide the same day
      // (hasCelebrationChoice) — rather than silently resolved like
      // _defaultCommon below.
      final firstOption = celebrationList.entries
          .where((entry) =>
              entry.value.isCelebrable &&
              !hiddenInSimplifiedMode(_advancedModeEnabled, entry.value))
          .firstOrNull;

      if (firstOption == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = liturgyLabels['no-office']!;
        });
        return;
      }

      // The day's local solemnity, if celebrable, is the office's celebration
      final localSolemnities = context.read<LocalSolemnitiesState>();
      final localSolemnity = celebrationList.entries
          .where((e) =>
              e.value.isCelebrable &&
              localSolemnities.isLocalSolemnity(e.value))
          .firstOrNull;

      final globalKey = context.read<SelectedCelebrationState>().celebrationKey;
      final globalEntry = (globalKey != null)
          ? celebrationList.entries
              .where((e) =>
                  celebrationIdentity(e.value) == globalKey &&
                  e.value.isCelebrable &&
                  !hiddenInSimplifiedMode(_advancedModeEnabled, e.value))
              .firstOrNull
          : null;

      // Don't let a lower-priority global entry (e.g. ferial set by MiddleOfDay)
      // override a higher-priority firstOption (e.g. an optional memorial).
      final selectedEntry = defaultEntry(localSolemnity ??
          ((globalEntry != null &&
                  (globalEntry.value.precedence ?? 13) <=
                      (firstOption.value.precedence ?? 13))
              ? globalEntry
              : firstOption));
      final autoCommon =
          _defaultCommon(selectedEntry.value, inheritGlobal: true);
      _imprecatoryVerses = _liturgyState.useImprecatoryVerses;
      _twoYearReadings = _liturgyState.useTwoYearReadings;
      _psalmTones = _liturgyState.psalmSvgEnabled;

      await _applySelection(selectedEntry.key, selectedEntry.value, autoCommon,
          errorLabel: 'error-office');
      if (_shakeOnNextLoad && mounted) {
        _shakeOnNextLoad = false;
        _shakeController.forward(from: 0);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = '${liturgyLabels['error-office']!}: $e';
        });
      }
    }
  }

  /// Whether [definition], celebrated, always takes a Common, so that
  /// "no common" chosen in another office doesn't apply here: a votive
  /// office (of the Dedication, of the Dead), which has only its Common, and
  /// any feast or solemnity — as celebrated, a local solemnity included —,
  /// whose Common supplies what its proper lacks (the Dedication of the
  /// Lateran has no First Vespers of its own). Only a memorial may do
  /// without its Common, keeping the ferial day's psalmody.
  @protected
  bool requiresCommon(CelebrationContext definition) {
    if (definition.votiveOffice != null) return true;
    final precedence = context
            .read<LocalSolemnitiesState>()
            .precedenceOverride(definition.date, definition.celebrationCode) ??
        definition.precedence;
    return (precedence ?? 13) <= 9;
  }

  /// Common preselected for [definition]: none for a ferial day or a
  /// celebration without commons. Otherwise, when [inheritGlobal], the common
  /// last chosen in another office (including "no common", unless
  /// [requiresCommon]) if it applies here; else the first common of the list.
  String? _defaultCommon(CelebrationContext definition,
      {bool inheritGlobal = false}) {
    final commonList = definition.commonList;
    if (commonList == null || commonList.isEmpty) return null;
    if (!definition.hasProper) return null;

    // Simplified mode: no picker is shown (see CommonSelector), so the
    // common must be resolved silently — the Dedication's "outside the
    // consecrated church" common, else none for a memorial (requiresCommon
    // false), else the celebration's first common.
    if (!_advancedModeEnabled) {
      if (commonList.contains('dedicace_outside')) return 'dedicace_outside';
      return requiresCommon(definition) ? commonList.first : null;
    }

    final globalState = context.read<SelectedCelebrationState>();
    if (inheritGlobal && globalState.commonSet) {
      final globalCommon = globalState.common;
      if (globalCommon == null
          ? !requiresCommon(definition)
          : commonList.contains(globalCommon)) {
        return globalCommon;
      }
    }
    return commonList.first;
  }

  /// Whether a Common may be chosen for [definition] (see [_defaultCommon]).
  bool _offersCommons(CelebrationContext definition) =>
      (definition.commonList?.isNotEmpty ?? false) && definition.hasProper;

  /// Exports the office for [definition] hydrated with [common] (no common
  /// when null) and records this selection. The chip shown and the content
  /// hydrated both come from this single [common] value.
  Future<void> _applySelection(
    String key,
    CelebrationContext definition,
    String? common, {
    String errorLabel = 'error',
  }) async {
    final globalState = context.read<SelectedCelebrationState>();
    final localSolemnities = context.read<LocalSolemnitiesState>();
    // A day whose Commons were never a choice (no proper — the Easter octave
    // ferials carry the "easter" Common their psalmody lives in) keeps them:
    // only a selection actually offered ([_offersCommons]) may clear them.
    final exportCommons = common != null
        ? [common]
        : _offersCommons(definition)
            ? const <String>[]
            : definition.commonList ?? const <String>[];
    try {
      final officeData = await exportOffice(definition.copyWith(
        commonList: exportCommons,
        date: date,
        showImprecatoryVerses: _imprecatoryVerses,
        twoYearReadingCycle: _twoYearReadings,
        bibleTextProvider: AppBibleTextProvider.instance,
        precedence: localSolemnities.precedenceOverride(
                definition.date, definition.celebrationCode) ??
            definition.precedence,
        psalmTones: _psalmTones,
      ));

      if (mounted) {
        setState(() {
          _celebrationKey = key;
          _selectedDefinition = definition;
          _selectedCommon = common;
          _officeData = officeData;
          _isLoading = false;
        });
        globalState.setCelebration(celebrationIdentity(definition));
        // A celebration without Commons to choose from (a Sunday, a ferial
        // day) leaves the one chosen elsewhere: its "no common" was no
        // choice.
        if (_offersCommons(definition)) globalState.setCommon(common);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = '${liturgyLabels[errorLabel]!}: $e';
        });
      }
    }
  }

  Future<void> _onCelebrationChanged(String key) async {
    final definition = celebrationList[key];
    if (definition == null) return;

    // Choosing another celebration brings the one made a local solemnity
    // back to its own rank
    final localSolemnities = context.read<LocalSolemnitiesState>();
    final raised = celebrationList.values
        .where((c) => c != definition && localSolemnities.isLocalSolemnity(c))
        .toList();
    if (raised.isNotEmpty && detectsLocalSolemnities) {
      // The list LiturgyState detects again selects it
      context
          .read<SelectedCelebrationState>()
          .setCelebration(celebrationIdentity(definition));
      for (final c in raised) {
        localSolemnities.lower(c);
      }
      return;
    }
    for (final c in raised) {
      localSolemnities.lower(c);
    }

    setState(() => _isLoading = true);
    await _applySelection(key, definition, _defaultCommon(definition));
  }

  Future<void> _onPrecedenceOverridden(String key, int? newPrecedence) async {
    final definition = celebrationList[key] ?? eveCandidates[key];
    if (definition == null) return;
    final localSolemnities = context.read<LocalSolemnitiesState>();
    if (newPrecedence == null) {
      localSolemnities.lower(definition);
    } else {
      localSolemnities.raise(definition);
    }
    // A shake acknowledges the passage to a local solemnity
    if (detectsLocalSolemnities) {
      // The list LiturgyState detects again selects it
      context
          .read<SelectedCelebrationState>()
          .setCelebration(celebrationIdentity(definition));
      _shakeOnNextLoad = newPrecedence == 4;
      return;
    }
    await _onCelebrationChanged(key);
    if (newPrecedence == 4 && mounted) {
      _shakeController.forward(from: 0);
    }
  }

  Future<void> _onCommonChanged(String? common) async {
    final key = _celebrationKey;
    final definition = _selectedDefinition;
    if (key == null || definition == null) return;

    setState(() => _isLoading = true);
    await _applySelection(key, definition, common);
  }

  /// Exports the current selection again, with the same celebration and
  /// Common — after an option exportOffice reads has changed (the Mass's
  /// reading source).
  @protected
  Future<void> reloadSelection() => _onCommonChanged(_selectedCommon);

  // --- Build ---

  Widget _buildContent(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text(_errorMessage!),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadOffice,
              child: Text(liturgyLabels['retry']!),
            ),
          ],
        ),
      );
    }
    final celebrationKey = _celebrationKey;
    final selectedDefinition = _selectedDefinition;
    final officeData = _officeData;
    if (celebrationKey != null &&
        selectedDefinition != null &&
        officeData != null) {
      return buildOfficeDisplay(
        context,
        celebrationKey: celebrationKey,
        definition: selectedDefinition.copyWith(
          showImprecatoryVerses: _imprecatoryVerses,
          precedence: context.read<LocalSolemnitiesState>().precedenceOverride(
                  selectedDefinition.date,
                  selectedDefinition.celebrationCode) ??
              selectedDefinition.precedence,
        ),
        officeData: officeData,
        selectedCommon: _selectedCommon,
        onCelebrationChanged: _onCelebrationChanged,
        onCommonChanged: _onCommonChanged,
        onPrecedenceOverridden: _onPrecedenceOverridden,
      );
    }
    return Center(child: Text(liturgyLabels['no-data']!));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shakeAnimation,
      builder: (context, child) => Transform.translate(
        offset: Offset(_shakeAnimation.value, 0),
        child: child,
      ),
      child: _buildContent(context),
    );
  }
}
