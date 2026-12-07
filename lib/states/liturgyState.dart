import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'package:aelf_flutter/models/office_header_info.dart';
import 'package:aelf_flutter/states/localSolemnitiesState.dart';
import 'package:aelf_flutter/states/selectedCelebrationState.dart';
import 'package:aelf_flutter/utils/flutter_data_loader.dart';
import 'package:aelf_flutter/utils/liturgyDbHelper.dart';
import 'package:aelf_flutter/utils/location_service.dart';
import 'package:aelf_flutter/utils/region_sync.dart';
import 'package:aelf_flutter/utils/settings.dart';
import 'package:aelf_flutter/utils/user_agent.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:offline_liturgy/offline_liturgy.dart';
import 'package:offline_liturgy/assets/libraries/french_liturgy_labels.dart';
import 'package:offline_liturgy/assets/libraries/hymns_library.dart';
import 'package:offline_liturgy/classes/hymns_class.dart';
import 'package:logger/logger.dart';

final logger = Logger(
  printer: PrettyPrinter(),
);

/// Language the evangelic canticles (Benedictus/Magnificat/Nunc dimittis)
/// are displayed in. [CanticleLanguageButton] cycles through these in order.
enum CanticleLanguage {
  french,
  latin,
  greek;

  CanticleLanguage get next =>
      CanticleLanguage.values[(index + 1) % CanticleLanguage.values.length];
}

class LiturgyState extends ChangeNotifier {
  String date = "${DateTime.now().toLocal()}".split(' ')[0];
  String region = 'romain';
  String offlineRegion = 'romain';

  /// French display name of the current offline location (e.g. "France",
  /// "Lyon", "Calendrier romain"), cached synchronously so the drawer header can
  /// render it without awaiting [locationDisplayLabel].
  String offlineRegionLabel = 'Calendrier romain';

  /// The offline-liturgy location id for the current [offlineRegion]
  /// (e.g. belgique -> belgium). See `utils/region_sync.dart`.
  String get _liturgyId => liturgyIdFor(offlineRegion);

  /// Infers the online region string from an offline locationId by walking up
  /// the parent chain. Returns 'romain' if no match is found.
  ///
  /// The rule itself lives in `utils/region_sync.dart` so it can be asserted
  /// against the whole real location tree without building a [LiturgyState].
  Future<String> inferOnlineRegion(String locationId) async {
    final data = await _liturgyData;
    return inferOnlineRegionFor(locationId, data.locationData);
  }

  /// The office shown, until the home page picks the one of the hour: the
  /// Mass of the mode in use, so that the offline liturgy, the default, makes
  /// no request to the online API at launch.
  String liturgyType;
  final LiturgyDbHelper liturgyDbHelper = LiturgyDbHelper.instance;
  // aelf settings
  String apiAelf = 'api.aelf.org';
  String apiEpitreCo = 'api.app.epitre.co';
  Map? aelfJson;

  /// The `informations` block for the current [date] + [region], powering the
  /// online offices/mass drawer header (day, liturgical year/week, region).
  /// Loaded by [_loadInformations]; null until the first
  /// online office loads, or when offline/unreachable. See
  /// `LeftMenuOfficeHeader` / `OfficeHeaderInfo.fromApi`.
  Map? informationsJson;
  // Latest in-flight informations request, so a slow older response cannot
  // overwrite a newer date/region (mirrors the sequencing gap noted below).
  String? _informationsRequestKey;
  String userAgent = '';
  Calendar offlineCalendar = Calendar();
  // Region for which offlineCalendar was last computed — used to detect cache invalidation
  String? _calendarRegion;
  // In-flight calendar computation — concurrent callers await this instead of starting a new one.
  Future<void>? _calendarFuture;
  // Loaded once at startup; all calendar builds wait on this future.
  late final Future<LiturgyData> _liturgyData;
  Map<String, ComplineDefinition> offlineComplines = {};
  Map<String, CelebrationContext> offlineMorning = {};
  Map<String, CelebrationContext> offlineReadings = {};
  Map<String, CelebrationContext> offlineMiddleOfDay = {};
  Map<String, CelebrationContext> offlineVespers = {};
  // The day's full feast list (including non-celebrable or office-unused
  // ones), used to show the static feast list in the drawer header's
  // simplified mode — see offlineHeaderInfo().
  List<CelebrationContext> offlineDayFeasts = [];
  // The office of the Dedication or of the Dead celebrated in place of the
  // day's celebrations (see setVotiveOffice), or null
  VotiveOffice? votiveOffice;
  // Tomorrow's memorials and feasts whose First Vespers this evening are
  // only prayed once one is made a local solemnity (vespersEveCandidates)
  Map<String, CelebrationContext> offlineVespersEveCandidates = {};
  Map<String, CelebrationContext> offlineMass = {};
  // Set when an offline_* fetch below fails; cleared at the start of the
  // next updateLiturgy() call. Lets the UI show an error instead of an
  // indefinite spinner (the Map staying empty looks identical to "still loading").
  String? offlineLoadError;
  bool useImprecatoryVerses = false;
  bool useTwoYearReadings = false;
  CanticleLanguage canticleLanguage = CanticleLanguage.french;
  bool useOriginalPsalmLanguage = false;
  bool teDeumLatin = false;
  Hymns? ourFatherFrench;
  Hymns? ourFatherLatin;
  Hymns? ourFatherGreek;

  // Only reachable for the instant between app startup and
  // initOurFatherTexts() resolving — notifyListeners() then corrects the
  // view, same as the brief null window already tolerated for
  // ourFatherLatin/ourFatherGreek.
  static const _loadingOurFather = Hymns(title: '', content: '');

  /// The Our Father in [canticleLanguage] — the evangelic canticles' own
  /// preference, shared with it rather than given its own, since both are
  /// the same kind of display choice the user makes once. Falls back to
  /// French when the chosen language has no variant loaded (yet).
  Hymns get displayedOurFather {
    final french = ourFatherFrench ?? _loadingOurFather;
    switch (canticleLanguage) {
      case CanticleLanguage.latin:
        return ourFatherLatin ?? french;
      case CanticleLanguage.greek:
        return ourFatherGreek ?? french;
      case CanticleLanguage.french:
        return french;
    }
  }

  bool useScrollMode = false;
  bool psalmSvgEnabled = false;
  bool isFullScreen = false;
  bool? _scrollModeBeforeFullScreen;
  String? epiphanyDateOverride;
  String? ascensionDateOverride;
  String? corpusDominiDateOverride;
  // Effective values from the selected location (used as display default when no override is set).
  String locationEpiphanyDate = 'day';
  String locationAscensionDate = 'thursday';
  String locationCorpusDominiDate = 'sunday';

  // get today date
  final today = DateTime.now();
  // AutoSave params
  List<String> types = [
    "messes",
    "lectures",
    "laudes",
    "tierce",
    "sexte",
    "none",
    "vepres",
    "complies",
    "informations"
  ];
  int nbDaysSaved = 20;
  int nbDaysSavedBefore = 20;

  /// The local solemnities the evening offices are detected with: their
  /// First Vespers, and the Compline of their eve and of their day.
  final LocalSolemnitiesState? localSolemnities;

  /// [offlineLiturgyEnabled]: the setting as read before the first frame
  /// (see main()); the offline liturgy unless the legacy mode is enabled.
  LiturgyState({this.localSolemnities, bool offlineLiturgyEnabled = true})
      : liturgyType = offlineLiturgyEnabled ? 'offline_mass' : 'messes' {
    print("LiturgyState init 1");
    localSolemnities?.addListener(_onLocalSolemnitiesChanged);
    _liturgyData = LiturgyData.loadFromDataLoader(FlutterDataLoader());
    // FIXME: both initRegion() and initImprecatoryVerses() call updateLiturgy()
    // + autoSaveLiturgy(), so each runs twice (concurrently) at startup —
    // duplicate DB/network work. Consolidate to a single post-init trigger.
    // TODO: these init*() are `async void`; errors are swallowed. Convert to
    // Future<void> and await them in a single orchestrating initializer.
    initRegion();
    initOfflineRegion();
    initUserAgent();
    initImprecatoryVerses();
    initTwoYearReadings();
    initCanticleLanguage();
    initOriginalPsalmLanguage();
    initTeDeumLatin();
    initOurFatherTexts();
    initScrollMode();
    initEpiphanyAscension();
    initPsalmSvg();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    localSolemnities?.removeListener(_onLocalSolemnitiesChanged);
    super.dispose();
  }

  /// The evening offices list the local solemnities' First Vespers and
  /// eve's Compline, and the Middle of Day office picks its celebration
  /// (ferial vs. the solemnity) from the same override: all detected again
  /// when it changes.
  void _onLocalSolemnitiesChanged() {
    if (liturgyType == 'offline_vespers' ||
        liturgyType == 'offline_complines' ||
        liturgyType == 'offline_tierce' ||
        liturgyType == 'offline_sexte' ||
        liturgyType == 'offline_none') {
      updateLiturgy();
    }
  }

  /// Several fetches finish through `.then()` / `await` continuations that
  /// outlive the state (see the sequencing FIXME in [updateLiturgy]). Dropping
  /// the notification once disposed keeps a late AELF response from throwing
  /// "A LiturgyState was used after being disposed" instead of being ignored.
  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  void updateDate(String newDate) {
    if (date != newDate) {
      date = newDate;
      votiveOffice = null;
      updateLiturgy();
      notifyListeners();
    } else {
      log('date == newDate');
    }
  }

  void updateRegion(String newRegion) {
    if (region != newRegion) {
      log('updateRegion to $newRegion');
      region = newRegion;
      setRegion(newRegion);
      updateLiturgy();
      notifyListeners();
    } else {
      log('region == newRegion');
    }
  }

  void updateLiturgyType(String newLiturgyType) {
    if (liturgyType != newLiturgyType) {
      liturgyType = newLiturgyType;
      if (isFullScreen) exitFullScreen();
      updateLiturgy();
      notifyListeners();
      log('liturgyType set to $newLiturgyType');
    } else {
      log('liturgyType == newLiturgyType, $newLiturgyType');
    }
  }

  /// Switches to [newLiturgyType] on [newDate] with a single reload, rather
  /// than [updateLiturgyType] then [updateDate], whose two loads could
  /// resolve out of order (see the request sequencing note in
  /// [updateLiturgy]).
  void showOffice(String newLiturgyType, String newDate) {
    if (liturgyType == newLiturgyType && date == newDate) return;
    if (liturgyType != newLiturgyType && isFullScreen) exitFullScreen();
    liturgyType = newLiturgyType;
    if (date != newDate) votiveOffice = null;
    date = newDate;
    updateLiturgy();
    notifyListeners();
    log('showOffice: $newLiturgyType on $newDate');
  }

  /// Celebrates [office] (the Dedication or the Office of the Dead) in place
  /// of the day's celebrations, in every office and the Mass, or the day's
  /// own celebrations again when null. Left on a change of date, and not
  /// kept across launches.
  void setVotiveOffice(VotiveOffice? office) {
    if (votiveOffice == office) return;
    votiveOffice = office;
    updateLiturgy();
    notifyListeners();
  }

  Future<void> updateLiturgy() async {
    final offlineEnabled = await getFeatureOfflineLiturgy();

    if (!offlineEnabled && liturgyType.startsWith('offline_')) {
      _clearOfflineData();
      notifyListeners();
      return;
    }

    // FIXME: the offline branches below assign their .then() result
    // unconditionally with no request sequencing. Rapid date/region/type
    // changes can let an older future resolve after a newer one and overwrite
    // with stale content. Add a per-request token (capture a sequence int and
    // ignore results that aren't the latest) like the AELF branch's guard.
    final parsedDate = DateTime.parse(date);
    if (liturgyType.startsWith('offline_') &&
        liturgyType != 'offline_calendar') {
      offlineLoadError = null;
      // Drives the drawer header's simplified-mode static feast list — kept
      // separate from the per-office maps below since it's the same, full,
      // unarbitrated list regardless of which office is open. A failure here
      // only loses that decoration, so it's logged rather than surfaced as
      // offlineLoadError.
      getOfflineDayFeasts(parsedDate, _liturgyId).then<void>((value) {
        offlineDayFeasts = value;
        notifyListeners();
      }).catchError((Object e, StackTrace st) {
        log('getOfflineDayFeasts failed: $e\n$st');
      });
    }
    void onOfflineLoadError(Object e, StackTrace st) {
      log('updateLiturgy($liturgyType) failed: $e\n$st');
      offlineLoadError = e.toString();
      notifyListeners();
    }

    switch (liturgyType) {
      case 'offline_complines':
        gotOfflineComplines(liturgyType, parsedDate, _liturgyId)
            .then<void>((value) {
          offlineComplines = value;
          notifyListeners();
        }).catchError(onOfflineLoadError);

      case 'offline_morning':
        getOfflineMorning(parsedDate, _liturgyId).then<void>((value) {
          offlineMorning = value;
          notifyListeners();
        }).catchError(onOfflineLoadError);

      case 'offline_readings':
        getOfflineReadings(parsedDate, _liturgyId).then<void>((value) {
          offlineReadings = value;
          notifyListeners();
        }).catchError(onOfflineLoadError);

      case 'offline_tierce':
      case 'offline_sexte':
      case 'offline_none':
        getOfflineMiddleOfDay(parsedDate, _liturgyId).then<void>((value) {
          offlineMiddleOfDay = value;
          notifyListeners();
        }).catchError(onOfflineLoadError);

      case 'offline_vespers':
        getOfflineVespers(parsedDate, _liturgyId).then<void>((value) {
          offlineVespersEveCandidates = value.eveCandidates;
          offlineVespers = value.vespers;
          notifyListeners();
        }).catchError(onOfflineLoadError);

      case 'offline_mass':
        getOfflineMass(parsedDate, _liturgyId).then<void>((value) {
          offlineMass = value;
          notifyListeners();
        }).catchError(onOfflineLoadError);

      case 'offline_calendar':
        break; // calendar builds its own data — no server fetch needed.

      default:
        _getAELFLiturgy(liturgyType, date, region).then((value) {
          if (aelfJson != value) {
            aelfJson = value;
            notifyListeners();
          } else {
            log('aelfJson == newAelfJson');
          }
        });
        // Refresh the drawer-header metadata alongside the office content.
        _loadInformations();
    }
  }

  /// Loads the `informations` block for the current [date] + [region] into
  /// [informationsJson] (drawer header only — independent of the office
  /// content). Additive: never touches [aelfJson] or the offline data.
  Future<void> _loadInformations() async {
    final key = '$date|$region';
    _informationsRequestKey = key;
    try {
      final value = await _getAELFLiturgy('informations', date, region);
      // Drop a stale response that resolved after a newer date/region change.
      if (_informationsRequestKey != key) return;
      final block = value?['informations'];
      final Map? newInformations = block is Map ? block : null;
      if (informationsJson != newInformations) {
        informationsJson = newInformations;
        notifyListeners();
      }
    } catch (e) {
      log('_loadInformations failed: $e');
    }
  }

  /// The `CelebrationContext` map of the active offline office, or null for
  /// offices with none loaded (calendar).
  Map<String, CelebrationContext>? get _activeOfflineOfficeMap {
    switch (liturgyType) {
      case 'offline_morning':
        return offlineMorning;
      case 'offline_readings':
        return offlineReadings;
      case 'offline_tierce':
      case 'offline_sexte':
      case 'offline_none':
        return offlineMiddleOfDay;
      case 'offline_vespers':
        return offlineVespers;
      case 'offline_mass':
        return offlineMass;
      case 'offline_complines':
        return complineContextMap(offlineComplines);
      default:
        return null;
    }
  }

  /// Unwraps a Compline office map — keyed the same way as the other
  /// offices' maps, but holding a [ComplineDefinition] (a [CelebrationContext]
  /// plus Compline-specific fields) rather than a bare [CelebrationContext]
  /// — into the shape [_activeOfflineOfficeMap] needs, so the header can
  /// name the day's celebration for Compline too.
  @visibleForTesting
  static Map<String, CelebrationContext> complineContextMap(
    Map<String, ComplineDefinition> complines,
  ) =>
      complines.map((key, def) => MapEntry(key, def.context));

  /// Picks which celebration heads the offline drawer header.
  ///
  /// [officeMap] is the active office's own detected celebrations — keyed
  /// however that office keys them (Mass's own map keys include the mass
  /// name, unlike the other offices), so entries are matched by
  /// [celebrationIdentity], not by their map key. [selectedKey] is the
  /// global selection, set by whichever office the user last picked a
  /// concurring celebration in (see `BaseOfficeViewState._loadOffice`,
  /// which applies the identical rule so the header always agrees with
  /// what's actually on screen).
  ///
  /// Prefers the entry for [selectedKey] when it's still present, celebrable
  /// today, and not lower priority than this office's own top celebration —
  /// that guard keeps a stale selection from another, less important day
  /// from hiding a real feast. Otherwise falls back to the top celebrable
  /// entry, or the map's first entry if none is flagged celebrable.
  @visibleForTesting
  static CelebrationContext? resolvePrimaryCelebration(
    Map<String, CelebrationContext> officeMap,
    String? selectedKey,
  ) {
    if (officeMap.isEmpty) return null;
    final celebrable =
        officeMap.entries.where((e) => e.value.isCelebrable).toList();
    final CelebrationContext firstOption =
        celebrable.isNotEmpty ? celebrable.first.value : officeMap.values.first;

    final selectedEntry = selectedKey == null
        ? null
        : celebrable
            .where((e) => celebrationIdentity(e.value) == selectedKey)
            .firstOrNull;
    if (selectedEntry == null) return firstOption;

    final selectedOutranksFirst = (selectedEntry.value.precedence ?? 13) <=
        (firstOption.precedence ?? 13);
    return selectedOutranksFirst ? selectedEntry.value : firstOption;
  }

  static const _frenchWeekdays = <String>[
    'lundi',
    'mardi',
    'mercredi',
    'jeudi',
    'vendredi',
    'samedi',
    'dimanche',
  ];

  static const _allSoulsCode =
      'roman/commemoration_of_all_the_faithful_departed';

  /// The header degree label for an offline celebration, matching the online
  /// wording. `precedence` follows the offline_liturgy scale (see
  /// `getCelebrationTypeLabel`); ferial ranks (≥ 13) show "Férie".
  static String? _offlineDegree(int? precedence) {
    switch (precedence) {
      case 3:
      case 4:
        return 'Solennité';
      case 5:
      case 7:
      case 8:
        return 'Fête';
      case 10:
      case 11:
        return 'Mémoire obligatoire';
      case 12:
        return 'Mémoire facultative';
    }
    return (precedence ?? 13) >= 13 ? 'Férie' : null;
  }

  /// Matches "dimanche" (case-insensitive) inside a Sunday's celebration
  /// title, e.g. "Vingt-cinquième Dimanche du Temps Ordinaire" — used to
  /// shorten it to "Vingt-cinquième Dimanche", the season itself coming from
  /// [liturgicalTimeLabels] instead (so it reads "Temps Ordinaire", not
  /// "du Temps Ordinaire" — the title's own trailing wording varies with the
  /// connector each season uses: "du", "de", "de l'"…).
  static final RegExp _sundayMarker = RegExp('dimanche', caseSensitive: false);

  /// The short title ("Vingt-cinquième Dimanche") from a Sunday's [title],
  /// or null when [title] doesn't contain "dimanche" (i.e. it's not a
  /// Sunday-of-season title but a named feast's own title instead).
  static String? _sundayShortTitle(String title) {
    final match = _sundayMarker.firstMatch(title);
    return match == null ? null : title.substring(0, match.end);
  }

  /// Seasons whose ferial days are counted in numbered weeks. Christmas time
  /// has no such count in common usage, so its ferials show the season name
  /// alone.
  static const _numberedWeekSeasons = <String>{
    'ot',
    'advent',
    'lent',
    'paschaltime',
  };

  /// Matches a ferial code `season_week_day` (e.g. "ot_25_4"), optionally
  /// dated (Advent 17–24: "advent-18_3_5") or followed by a variant suffix
  /// ("easter_6_3_before_ascension"), capturing the liturgical week.
  static final RegExp _ferialCodePattern =
      RegExp(r'^[a-z]+(?:-\d+)?_(\d+)_\d+(?:_.+)?$');

  /// Whether the day's primary celebration is a plain ferial day, i.e. there
  /// is no feast to headline (the header then shows the weekday). True for
  /// precedence 13, and for the privileged ferials of Lent and of Advent
  /// 17–24 (precedence 9) as long as the ferial itself is what's celebrated.
  /// Ash Wednesday, Holy Week and the Easter/Christmas octaves are not: their
  /// own titles carry information.
  @visibleForTesting
  static bool isPlainFerial({
    int? precedence,
    String? celebrationCode,
    String? ferialCode,
    String? liturgicalTime,
  }) {
    final rank = precedence ?? 13;
    if (rank >= 13) return true;
    return rank == 9 &&
        celebrationCode == ferialCode &&
        (liturgicalTime == 'lent' || liturgicalTime == 'advent');
  }

  /// The season/week line of a ferial day: "{n}^e semaine {season}" (e.g.
  /// "25^e semaine du Temps Ordinaire"), with [n] the *liturgical* week read
  /// from [ferialCode] — not the 1–4 breviary (psalter) week. Falls back to
  /// the season name alone ("Carême", "Temps de Noël") when the season has no
  /// numbered weeks or [ferialCode] carries none (e.g. "lent_0_4", the days
  /// after Ash Wednesday). Null when [liturgicalTime] is unknown.
  @visibleForTesting
  static String? ferialSeasonText(String? liturgicalTime, String? ferialCode) {
    final seasonName = liturgicalTimeLabels[liturgicalTime];
    if (!_numberedWeekSeasons.contains(liturgicalTime)) return seasonName;
    final match = _ferialCodePattern.firstMatch(ferialCode ?? '');
    final week = match == null ? 0 : int.parse(match.group(1)!);
    if (week == 0) return seasonName;
    final ordinal = week == 1 ? '1^re' : '$week^e';
    return '$ordinal semaine ${liturgicalTimeLabelsDative[liturgicalTime]}';
  }

  /// Assembles the offline offices/mass drawer header: the day's primary
  /// celebration as title + degree, a Sunday's short title + season, or the
  /// plain weekday + season/week on a ferial day; liturgical year
  /// (paire/impaire) and psalter week. Region-only until the office + calendar
  /// have loaded for [date].
  ///
  /// [selectedCelebrationKey] is [SelectedCelebrationState.celebrationKey] —
  /// pass it so the header names the same celebration the user is actually
  /// viewing, not just this office's own default (see
  /// [resolvePrimaryCelebration]). [precedenceOverride] is
  /// [LocalSolemnitiesState.precedenceOverride], so a celebration made a
  /// local solemnity is headlined as one.
  OfficeHeaderInfo offlineHeaderInfo({
    String? selectedCelebrationKey,
    PrecedenceOverride? precedenceOverride,
  }) {
    final parsedDate = DateTime.tryParse(date);
    final officeMap = _activeOfflineOfficeMap ?? const {};
    final primary =
        resolvePrimaryCelebration(officeMap, selectedCelebrationKey);
    final precedence = (primary == null
            ? null
            : precedenceOverride?.call(
                primary.date, primary.celebrationCode)) ??
        primary?.precedence;
    // A plain ferial day has nothing to headline, so fall back to the weekday.
    final bool isFerial = isPlainFerial(
      precedence: precedence,
      celebrationCode: primary?.celebrationCode,
      ferialCode: primary?.ferialCode,
      liturgicalTime: primary?.liturgicalTime,
    );
    final String? primaryTitle = primary?.celebrationTitle;
    final bool hasPrimaryTitle =
        !isFerial && primaryTitle != null && primaryTitle.isNotEmpty;

    String? day;
    String? degree;
    String? seasonText;
    final sundayTitle =
        hasPrimaryTitle ? _sundayShortTitle(primaryTitle) : null;
    if (sundayTitle != null) {
      day = sundayTitle;
      seasonText = liturgicalTimeLabels[primary?.liturgicalTime];
    } else if (hasPrimaryTitle) {
      day = primaryTitle;
      // The Office of the Dead has no rank, and All Souls only ranks as a
      // solemnity for its priority over the day: it is officially a memorial
      degree = primary?.votiveOffice == VotiveOffice.departed
          ? null
          : primary?.celebrationCode == _allSoulsCode
              ? 'Mémoire'
              : _offlineDegree(precedence);
    } else if (parsedDate != null) {
      day = _frenchWeekdays[parsedDate.weekday - 1];
    }

    // primary's own breviaryWeek/liturgicalYear come first: for First
    // Vespers they are already tomorrow's (see vespers_detection.dart,
    // "First Vespers belong to tomorrow's celebration"), while
    // offlineCalendar.getDayContent(parsedDate) is always today's — the
    // calendar-day fallback only matters before primary has loaded, since
    // every other office's primary already matches its own day's content.
    int? week = primary?.breviaryWeek;
    int? liturgicalYear = primary?.liturgicalYear;
    if ((week == null || liturgicalYear == null) && parsedDate != null) {
      final dayContent = offlineCalendar.getDayContent(parsedDate);
      if (dayContent != null) {
        week ??= dayContent.breviaryWeek;
        liturgicalYear ??= dayContent.liturgicalYear;
      }
    }
    // From First Vespers of a Sunday onward (primary's date already says
    // tomorrow — see vespers_detection.dart / compline_detection.dart) the
    // weekday two-year cycle (paire/impaire) is meaningless: the Sunday
    // lectionary cycle (A/B/C) is what actually governs that day.
    final bool isSunday =
        (primary?.date ?? parsedDate)?.weekday == DateTime.sunday;
    final String? yearLabel = liturgicalYear == null
        ? null
        : (isSunday
            ? sundayCycle(liturgicalYear)
            : (liturgicalYear.isEven ? 'paire' : 'impaire'));

    // Plain ferial day: no title to split, so build the season/week line
    // from the liturgical week ([week] is the psalter week, shown separately).
    if (degree == null && seasonText == null) {
      seasonText =
          ferialSeasonText(primary?.liturgicalTime, primary?.ferialCode);
    }

    // offlineDayFeasts is today's full feast list — meaningless once First
    // Vespers or an eve Compline has already moved the headlined celebration
    // to tomorrow (primary's own date says so), and just as meaningless for
    // any Compline: by the time it is prayed, the day is already over.
    final bool hasMovedToTomorrow =
        primary != null && parsedDate != null && primary.date != parsedDate;
    final bool hideDayFeasts =
        hasMovedToTomorrow || liturgyType == 'offline_complines';

    return OfficeHeaderInfo.fromOfflineDay(
      day: day,
      degree: degree,
      seasonText: seasonText,
      colorName: primary?.liturgicalColor,
      liturgicalYear: yearLabel,
      psalterWeek: week,
      region: offlineRegion,
      // The celebration already headlined above (day/degree/seasonText) would
      // otherwise also appear in this list, duplicating it.
      dayFeasts: hideDayFeasts
          ? const []
          : [
              for (final c in offlineDayFeasts)
                if (c.celebrationCode != primary?.celebrationCode)
                  DayFeastInfo(
                    title: c.celebrationTitle ?? c.celebrationCode,
                    colorName: c.liturgicalColor,
                  ),
            ],
    );
  }

  void _clearOfflineData() {
    offlineComplines = {};
    offlineMorning = {};
    offlineReadings = {};
    offlineMiddleOfDay = {};
    offlineVespers = {};
    offlineVespersEveCandidates = {};
    offlineDayFeasts = [];
    offlineMass = {};
    offlineLoadError = null;
  }

  static const _validOnlineRegions = kValidOnlineRegions;

  void initRegion() async {
    log('initRegion');
    await getRegion().then((savedRegion) {
      if (_validOnlineRegions.contains(savedRegion)) {
        region = savedRegion;
      } else {
        region = 'france';
        setRegion('france');
      }
    });
    updateLiturgy();
    autoSaveLiturgy();
  }

  void initOfflineRegion() async {
    log('initOfflineRegion');
    offlineRegion = await getOfflineRegion();
    await _refreshOfflineRegionLabel();
    notifyListeners();
  }

  /// Recomputes [offlineRegionLabel] from the current [offlineRegion] using the
  /// location tree. Mirrors [locationDisplayLabel] but caches the result.
  Future<void> _refreshOfflineRegionLabel() async {
    if (offlineRegion == 'romain' || offlineRegion.isEmpty) {
      offlineRegionLabel = 'Calendrier romain';
      return;
    }
    final data = await _liturgyData;
    offlineRegionLabel =
        data.locationData[_liturgyId]?.frenchName ?? 'Calendrier romain';
  }

  /// Selects an offline location from the drawer header's location sheet, using
  /// the same flow as the settings screen (`_onLocationSelected`): persist it,
  /// switch the offline region, and keep the online region roughly aligned by
  /// inference so the API-backed liturgy keeps working.
  Future<void> selectOfflineLocation(String locationId) async {
    await LocationService.setSelectedLocation(locationId);
    updateOfflineRegion(locationId);
    final onlineRegion = await inferOnlineRegion(locationId);
    updateRegion(onlineRegion);
  }

  void initEpiphanyAscension() async {
    log('initEpiphanyAscension');
    epiphanyDateOverride = await getEpiphanyDateOverride();
    ascensionDateOverride = await getAscensionDateOverride();
    corpusDominiDateOverride = await getCorpusDominiDateOverride();
    final data = await _liturgyData;
    locationEpiphanyDate = getEpiphanyDate(_liturgyId, data.locationData);
    locationAscensionDate = getAscensionDate(_liturgyId, data.locationData);
    locationCorpusDominiDate =
        getCorpusDominiDate(_liturgyId, data.locationData);
    notifyListeners();
  }

  void updateEpiphanyDate(String value) {
    if (epiphanyDateOverride != value) {
      log('updateEpiphanyDate to $value');
      epiphanyDateOverride = value;
      setEpiphanyDateOverride(value);
      _calendarRegion = null;
      if (liturgyType.startsWith('offline_')) updateLiturgy();
      notifyListeners();
    }
  }

  void updateAscensionDate(String value) {
    if (ascensionDateOverride != value) {
      log('updateAscensionDate to $value');
      ascensionDateOverride = value;
      setAscensionDateOverride(value);
      _calendarRegion = null;
      if (liturgyType.startsWith('offline_')) updateLiturgy();
      notifyListeners();
    }
  }

  void updateCorpusDominiDate(String value) {
    if (corpusDominiDateOverride != value) {
      log('updateCorpusDominiDate to $value');
      corpusDominiDateOverride = value;
      setCorpusDominiDateOverride(value);
      _calendarRegion = null;
      if (liturgyType.startsWith('offline_')) updateLiturgy();
      notifyListeners();
    }
  }

  /// Simplified mode: clears every advanced-mode setting back to its
  /// standard default (votive office, imprecatory verses, two-year
  /// readings, and the three movable-feast date overrides).
  void resetAdvancedSettings() {
    setVotiveOffice(null);
    updateImprecatoryVerses(false);
    updateTwoYearReadings(false);
    // Every text goes back to French
    updateOriginalPsalmLanguage(false);
    canticleLanguage = CanticleLanguage.french;
    setCanticleLanguage(canticleLanguage.name);
    teDeumLatin = false;
    setTeDeumLatin(false);
    var liturgyNeedsUpdate = false;
    if (epiphanyDateOverride != null) {
      log('resetAdvancedSettings: clearing epiphanyDateOverride');
      epiphanyDateOverride = null;
      clearEpiphanyDateOverride();
      liturgyNeedsUpdate = true;
    }
    if (ascensionDateOverride != null) {
      log('resetAdvancedSettings: clearing ascensionDateOverride');
      ascensionDateOverride = null;
      clearAscensionDateOverride();
      liturgyNeedsUpdate = true;
    }
    if (corpusDominiDateOverride != null) {
      log('resetAdvancedSettings: clearing corpusDominiDateOverride');
      corpusDominiDateOverride = null;
      clearCorpusDominiDateOverride();
      liturgyNeedsUpdate = true;
    }
    if (liturgyNeedsUpdate) {
      _calendarRegion = null;
      if (liturgyType.startsWith('offline_')) updateLiturgy();
    }
    notifyListeners();
  }

  void updateOfflineRegion(String newRegion) {
    if (offlineRegion != newRegion) {
      log('updateOfflineRegion to $newRegion');
      offlineRegion = newRegion;
      setOfflineRegion(newRegion);
      // Invalidate the calendar cache so it is recomputed for the new region
      _calendarRegion = null;
      // Refresh location defaults for the new region (used as display default in settings).
      // Use _liturgyId (not newRegion) so app region ids are mapped to offline-liturgy
      // location ids (e.g. belgique->belgium, suisse->switzerland).
      _liturgyData.then((data) {
        locationEpiphanyDate = getEpiphanyDate(_liturgyId, data.locationData);
        locationAscensionDate = getAscensionDate(_liturgyId, data.locationData);
        locationCorpusDominiDate =
            getCorpusDominiDate(_liturgyId, data.locationData);
        offlineRegionLabel =
            (offlineRegion == 'romain' || offlineRegion.isEmpty)
                ? 'Calendrier romain'
                : (data.locationData[_liturgyId]?.frenchName ??
                    'Calendrier romain');
        notifyListeners();
      });
      if (liturgyType.startsWith('offline_')) {
        updateLiturgy();
      }
      notifyListeners();
    } else {
      log('offlineRegion == newRegion');
    }
  }

  void initUserAgent() async {
    // private String buildUserAgent() {
    //     return String.format(Locale.ROOT,
    //             "%s %s (%s); %s %s; Android %s",
    //             BuildConfig.APPLICATION_ID,
    //             BuildConfig.VERSION_CODE,
    //             BuildConfig.BUILD_TYPE,
    //             Build.MANUFACTURER,
    //             Build.MODEL,
    //             Build.VERSION.RELEASE
    //     );
    // }

    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    String applicationId = packageInfo.packageName;
    String version = '${packageInfo.version}.${packageInfo.buildNumber}';
    String buildType = "buildTypeUndefined";
    DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    String manufacturer = "ManufacturerUndefined";
    String model = "";
    String os = Platform.operatingSystem;
    String osVersion = "";

    if (kDebugMode) {
      buildType = "Debug";
    } else if (kReleaseMode) {
      buildType = "Release";
    } else if (kProfileMode) {
      buildType = "Profile";
    }

    WidgetsFlutterBinding.ensureInitialized();

    // Per platform info for
    // - manufacturer
    // - model
    // - osVersion
    // device_info is best-effort: it is a plugin, so it is unavailable in
    // tests and can fail on an unusual host. initUserAgent is called
    // unawaited from the constructor, so an escaping error would surface as an
    // unhandled async exception; a vaguer User-Agent is a much better outcome.
    try {
      switch (os) {
        case 'linux':
          LinuxDeviceInfo linuxDeviceInfo = await deviceInfo.linuxInfo;
          model = linuxDeviceInfo.id;
          try {
            final File file = File('/sys/devices/virtual/dmi/id/sys_vendor');
            manufacturer = file.readAsLinesSync()[0];
          } catch (e) {
            print("Couldn't read file /sys/devices/virtual/dmi/id/sys_vendor");
          }
          try {
            final File file = File('/sys/devices/virtual/dmi/id/product_name');
            model = file.readAsLinesSync()[0];
          } catch (e) {
            print(
                "Couldn't read file /sys/devices/virtual/dmi/id/product_name");
          }
          // See linuxOsVersion: BUILD_ID is absent on Debian-family systems.
          osVersion = linuxOsVersion(linuxDeviceInfo.id,
              linuxDeviceInfo.buildId, linuxDeviceInfo.versionId);
          break;
        case 'android':
          AndroidDeviceInfo androidDeviceInfo = await deviceInfo.androidInfo;
          manufacturer = androidDeviceInfo.manufacturer;
          model = androidDeviceInfo.model;
          osVersion = androidDeviceInfo.version.toString();
          break;
        case 'ios':
          IosDeviceInfo iosDeviceInfo = await deviceInfo.iosInfo;
          manufacturer = "Apple";
          model = iosDeviceInfo.model;
          osVersion = iosDeviceInfo.systemVersion;
          break;
        default:
      }
    } catch (e) {
      log('device info unavailable, User-Agent will be less specific: $e');
    }
    // AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
    // print('Running on ${androidInfo.model}'); // e.g. "Moto G (4)"
    // LinuxDeviceInfo linuxDeviceInfo = await deviceInfo.linuxInfo;
    // IosDeviceInfo iosInfo = await deviceInfo.iosInfo;
    // print('Running on ${iosInfo.utsname.machine}'); // e.g. "iPod7,1"
    userAgent += "$applicationId ";
    userAgent += "$version ";
    userAgent += "($buildType); ";
    userAgent += "$manufacturer ";
    userAgent += "$model; ";
    userAgent += "$os ";
    userAgent += osVersion;
    print('userAgent = $userAgent');
  }

  /// Whether the device reports a usable connection.
  ///
  /// Connectivity reporting is best-effort, and on Linux it is fragile:
  /// connectivity_plus reaches NetworkManager over D-Bus, so it fails wherever
  /// there is no system bus, no NetworkManager, or no permission to reach it —
  /// a minimal desktop, a confined snap, a CI container.
  ///
  /// It fails badly. The error surfaces from a D-Bus signal-stream listener
  /// rather than from the future we await, so a try/catch never sees it *and
  /// the future never completes*. Awaiting it directly would hang
  /// [_getAELFLiturgy] forever and the liturgy would simply never appear.
  ///
  /// So: run the check in a guarded zone, and complete from whichever comes
  /// first — the answer, the orphaned error, or a timeout. When in doubt
  /// assume connected; the HTTP request reports its own failure as an
  /// `erreur_technique`, which beats refusing to try.
  Future<bool> _hasNetwork() {
    final completer = Completer<bool>();
    void finish(bool value) {
      if (!completer.isCompleted) completer.complete(value);
    }

    runZonedGuarded(() async {
      final results = await Connectivity().checkConnectivity();
      finish(results.isEmpty || results.first != ConnectivityResult.none);
    }, (error, stack) {
      log('connectivity check failed, assuming online: $error');
      finish(true);
    });

    return completer.future.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        log('connectivity check timed out, assuming online');
        return true;
      },
    );
  }

  Future<Map?> _getAELFLiturgy(String type, String date, String region) async {
    print('$date $type $region');
    // rep - server or db response
    Liturgy? rep = await liturgyDbHelper.getRow(date, type, region);

    if (rep != null) {
      Map? obj = json.decode(rep.content!);
      //_displayAelfLiturgy(obj);
      print("db yes");
      return obj;
    } else {
      print("db no");
      //check internet connection
      if (await _hasNetwork()) {
        return _getAELFLiturgyOnWeb(type, date, region);
      } else {
        //_displayMessage("Connectez-vous pour voir cette lecture.");
        return {
          "erreur_technique":
              "Un accès à Internet est requis pour consulter cette lecture."
        };

        // clear actualy date to refresh page when connect to internet
      }
    }
  }

  Future<List<LocationNode>> get locationTree async {
    final data = await _liturgyData;
    return data.locationTree;
  }

  /// Ensures offlineCalendar covers [date] for [region].
  /// Recomputes only when the region changed or the date falls outside
  /// the already-computed range. Uses getDayContent() as a range probe
  /// since getCalendar() covers ~2 liturgical years.
  Future<void> _ensureCalendar(DateTime date, String region) async {
    // If a computation is already running, wait for it before re-checking.
    final ongoing = _calendarFuture;
    if (ongoing != null) {
      await ongoing;
      if (_calendarRegion == region &&
          offlineCalendar.getDayContent(date) != null) {
        log('Calendar satisfied after coalescing: $date / $region');
        return;
      }
    }

    if (_calendarRegion == region &&
        offlineCalendar.getDayContent(date) != null) {
      log('Calendar cache hit: $date / $region');
      return;
    }

    log('Calendar compute: $date / $region');
    _calendarFuture = () async {
      final data = await _liturgyData;
      offlineCalendar = getCalendar(Calendar(), date, region, data,
          epiphanyOverride: epiphanyDateOverride,
          ascensionOverride: ascensionDateOverride,
          corpusDominiOverride: corpusDominiDateOverride);
      _calendarRegion = region;
    }();
    try {
      await _calendarFuture;
    } finally {
      _calendarFuture = null;
    }
  }

  Future<Map<String, ComplineDefinition>> gotOfflineComplines(
      String type, DateTime dateTime, String region) async {
    print("getNewOfflineCompline called for $type, $dateTime, $region");

    // Create Flutter DataLoader
    final dataLoader = FlutterDataLoader();

    await _ensureCalendar(dateTime, region);
    //  String calendarDisplay = offlineCalendar.formattedDisplay;
    //  logger.d(calendarDisplay);

    // Retrieving and returning the list of possible Complines
    final votive = votiveOffice;
    Map<String, ComplineDefinition> possibleComplines = votive != null
        ? await votiveComplineDetection(
            offlineCalendar, dateTime, dataLoader, votive)
        : await complineDetection(offlineCalendar, dateTime, dataLoader,
            precedenceOverride: localSolemnities?.precedenceOverride);

    return possibleComplines;
    /*
  Map<String, Compline> complineTextCompiled =
      complineTextCompilation(possibleComplines);
  return complineTextCompiled;
  */
  }

  /// The day's full, unarbitrated feast list — see [offlineDayFeasts].
  Future<List<CelebrationContext>> getOfflineDayFeasts(
      DateTime dateTime, String region) async {
    await _ensureCalendar(dateTime, region);
    final dataLoader = FlutterDataLoader();
    return detectCelebrations(offlineCalendar, dateTime, dataLoader);
  }

  Future<Map<String, CelebrationContext>> getOfflineMorning(
      DateTime dateTime, String region) async {
    print("getOfflineMorning called for $dateTime, $region");

    // Create Flutter DataLoader
    final dataLoader = FlutterDataLoader();
    await _ensureCalendar(dateTime, region);
    //  String calendarDisplay = offlineCalendar.formattedDisplay;
    //  logger.d(calendarDisplay);
    final votive = votiveOffice;
    Map<String, CelebrationContext> offlineMorning = votive != null
        ? await votiveOfficeDetection(
            offlineCalendar, dateTime, dataLoader, votive, 'morning')
        : await morningDetection(offlineCalendar, dateTime, dataLoader);
    return offlineMorning;
  }

  Future<Map<String, CelebrationContext>> getOfflineReadings(
      DateTime dateTime, String region) async {
    print("getOfflineReadings called for $dateTime, $region");

    // Create Flutter DataLoader
    final dataLoader = FlutterDataLoader();
    await _ensureCalendar(dateTime, region);
    //  String calendarDisplay = offlineCalendar.formattedDisplay;
    //  logger.d(calendarDisplay);
    final votive = votiveOffice;
    Map<String, CelebrationContext> offlineReadings = votive != null
        ? await votiveOfficeDetection(
            offlineCalendar, dateTime, dataLoader, votive, 'readings')
        : await readingsDetection(offlineCalendar, dateTime, dataLoader);
    return offlineReadings;
  }

  Future<Map<String, CelebrationContext>> getOfflineMiddleOfDay(
      DateTime dateTime, String region) async {
    print("getOfflineMiddleOfDay called for $dateTime, $region");

    final dataLoader = FlutterDataLoader();
    await _ensureCalendar(dateTime, region);
    final votive = votiveOffice;
    Map<String, CelebrationContext> offlineMiddleOfDay = votive != null
        ? await votiveOfficeDetection(
            offlineCalendar, dateTime, dataLoader, votive, 'middleOfDay')
        : await middleOfDayDetection(offlineCalendar, dateTime, dataLoader,
            precedenceOverride: localSolemnities?.precedenceOverride);
    return offlineMiddleOfDay;
  }

  Future<
      ({
        Map<String, CelebrationContext> vespers,
        Map<String, CelebrationContext> eveCandidates,
      })> getOfflineVespers(DateTime dateTime, String region) async {
    print("getOfflineVespers called for $dateTime, $region");

    // Create Flutter DataLoader
    final dataLoader = FlutterDataLoader();
    await _ensureCalendar(dateTime, region);
    final votive = votiveOffice;
    if (votive != null) {
      return (
        vespers: await votiveVespersDetection(
            offlineCalendar, dateTime, dataLoader, votive),
        eveCandidates: <String, CelebrationContext>{},
      );
    }
    final precedenceOverride = localSolemnities?.precedenceOverride;
    final [vespers, eveCandidates] = await Future.wait([
      vespersDetection(offlineCalendar, dateTime, dataLoader,
          precedenceOverride: precedenceOverride),
      vespersEveCandidates(offlineCalendar, dateTime, dataLoader,
          precedenceOverride: precedenceOverride),
    ]);
    return (vespers: vespers, eveCandidates: eveCandidates);
  }

  Future<Map<String, CelebrationContext>> getOfflineMass(
      DateTime dateTime, String region) async {
    print("getOfflineMass called for $dateTime, $region");

    // Create Flutter DataLoader
    final dataLoader = FlutterDataLoader();
    await _ensureCalendar(dateTime, region);
    final votive = votiveOffice;
    Map<String, CelebrationContext> offlineMass = votive != null
        ? await votiveMassDetection(
            offlineCalendar, dateTime, dataLoader, votive)
        : await massDetection(offlineCalendar, dateTime, dataLoader);
    return offlineMass;
  }

// TODO: add a internet listener so that when internet comes back, it loads what needed.
  Future<Map?> _getAELFLiturgyOnWeb(
      String? type, String date, String region) async {
    Uri uri;
    type == 'informations'
        ? uri = Uri.https(
            apiEpitreCo, '82/office/$type/$date.json', {'region': region})
        : uri = Uri.https(apiAelf, 'v1/$type/$date/$region');
    // get aelf content in their web api
    // TODO: move this http client upper, so that it would be used for bulk downloads.
    final httpClient = HttpClient();
    httpClient.userAgent = userAgent;
    print('downloading: $uri');
    final request = await httpClient.getUrl(
      uri,
    );
    final response = await request.close();
    final data = await response.transform(utf8.decoder).join();
    httpClient.close();
    if (response.statusCode == 200) {
      Map obj = json.decode(data);
      obj.removeWhere((key, value) => key != type);
      return obj;
    } else if (response.statusCode == 404) {
      // this liturgy does not exist -> return message
      Map? obj = json.decode(
          """{"$type": {"erreur_technique": "Nous n'avons pas trouvé cette lecture."}}""");
      return obj;
    } else {
      // If the server did not return a 200 OK response,
      Map? obj = json.decode(
          """{"$type": {"erreur_technique": "La connexion au serveur a échoué."}}""");
      return obj;
    }
  }

  /// Downloads ahead the online liturgy of the next [nbDaysSaved] days, then
  /// deletes the saved days older than [nbDaysSavedBefore].
  ///
  /// The online liturgy is the legacy mode, enabled in the settings: with the
  /// offline liturgy (the default), the offices come from the offline_liturgy
  /// package and nothing is downloaded; the online days saved before expire
  /// by themselves.
  void autoSaveLiturgy() async {
    print("auto save");
    if (!await getFeatureOfflineLiturgy()) _downloadOnlineDays();
    // Despite its name, deleteBibleDbBeforeDays empties the saved liturgy days.
    String deleteDate = getDifferedDateSub(nbDaysSavedBefore);
    liturgyDbHelper.deleteBibleDbBeforeDays(deleteDate);
  }

  /// Saves every online liturgy [types] of the next [nbDaysSaved] days that
  /// the database does not have yet.
  void _downloadOnlineDays() {
    for (int i = 0; i < nbDaysSaved; i++) {
      String saveDate = getDifferedDateAdd(i);
      for (var type in types) {
        liturgyDbHelper.checkIfExist(saveDate, type, region).then((rep) {
          if (!rep) {
            // get content from aelf server
            _getAELFLiturgyOnWeb(type, saveDate, region).then((content) {
              if (content.toString().contains("erreur_technique")) {
                print(
                    "_getAELFLiturgyOnWeb: $content, $saveDate, $type, $region");
              } else {
                // save liturgy
                saveToDb(type, saveDate, json.encode(content), region);
              }
            }).catchError((Object error) {
              // A background download ahead: a network error (api.aelf.org
              // resets some of these parallel requests) only skips this
              // office, which is fetched when opened or at the next auto save.
              print("_downloadOnlineDays: $saveDate, $type, $region: $error");
            });
          }
        });
      }
    }
  }

  // Calendar days, not nbDays × 24 h: across a daylight saving change a
  // Duration lands an hour off, i.e. on the wrong day near midnight
  String getDifferedDateAdd(int nbDays) {
    return DateTime(today.year, today.month, today.day + nbDays)
        .toString()
        .substring(0, 10);
  }

  String getDifferedDateSub(int nbDays) {
    return getDifferedDateAdd(-nbDays);
  }

  void saveToDb(String type, String date, String content, String region) {
    Liturgy element = Liturgy(
      date: date,
      type: type,
      content: content,
      region: region,
    );
    liturgyDbHelper.insert(element);
    // ignore: prefer_interpolation_to_compose_strings
    print("saved " + date + ' ' + type + ' ' + region);
  }

  /// Builds a full calendar for the liturgical year ending in [year].
  /// Returns a new Calendar without touching offlineCalendar.
  Future<Calendar> buildCalendarForYear(int year) async {
    final data = await _liturgyData;
    return getCalendar(
      Calendar(),
      DateTime(year, 7, 1),
      _liturgyId,
      data,
      epiphanyOverride: epiphanyDateOverride,
      ascensionOverride: ascensionDateOverride,
      corpusDominiOverride: corpusDominiDateOverride,
    );
  }

  /// French display label for the current offline region.
  Future<String> get locationDisplayLabel async {
    if (offlineRegion == 'romain' || offlineRegion.isEmpty) {
      return 'Calendrier romain';
    }
    final data = await _liturgyData;
    final loc = data.locationData[_liturgyId];
    return loc?.frenchName ?? 'Calendrier romain';
  }

  void initImprecatoryVerses() async {
    log('initImprecatoryVerses');
    await getImprecatoryVerses().then((savedImprecatoryVerses) {
      useImprecatoryVerses = savedImprecatoryVerses;
    });
    updateLiturgy();
    autoSaveLiturgy();
  }

  void updateImprecatoryVerses(bool bool) {
    if (useImprecatoryVerses != bool) {
      log('updateImprecatoryVerses to $bool');
      useImprecatoryVerses = bool;
      setImprecatoryVerses(bool);
      updateLiturgy();
      notifyListeners();
    } else {
      log('updateImprecatoryVerses is already set to $bool');
    }
  }

  void initTwoYearReadings() async {
    useTwoYearReadings = await getTwoYearReadings();
    notifyListeners();
  }

  void initCanticleLanguage() async {
    final stored = await getCanticleLanguage();
    canticleLanguage = CanticleLanguage.values.firstWhere(
        (language) => language.name == stored,
        orElse: () => CanticleLanguage.french);
    notifyListeners();
  }

  /// Cycles the evangelic canticles (Benedictus/Magnificat/Nunc dimittis)
  /// and the Our Father through French, Latin and Greek — a single shared
  /// preference, since both are the same kind of display choice. Purely a
  /// display choice: all variants are already loaded alongside the French
  /// one, so no office reload is needed.
  void cycleCanticleLanguage() {
    canticleLanguage = canticleLanguage.next;
    setCanticleLanguage(canticleLanguage.name);
    notifyListeners();
  }

  /// Loads the Our Father's French, Latin and Greek texts once at startup:
  /// unlike the evangelic canticles' variants, which come with the office
  /// data resolved for that day, the Our Father is a fixed text read
  /// directly by the views (see [displayedOurFather]), so it has no
  /// per-office loading step of its own to piggyback on.
  void initOurFatherTexts() async {
    final dataLoader = FlutterDataLoader();
    final (french, latin, greek) = await (
      hymnsLibrary.get('notre-pere', dataLoader),
      hymnsLibrary.get('pater-noster', dataLoader),
      hymnsLibrary.get('pater-noster-greek', dataLoader),
    ).wait;
    ourFatherFrench = french;
    ourFatherLatin = latin;
    ourFatherGreek = greek;
    notifyListeners();
  }

  void initTeDeumLatin() async {
    teDeumLatin = await getTeDeumLatin();
    notifyListeners();
  }

  /// Toggles the Te Deum (not the evangelic canticles — see
  /// [cycleCanticleLanguage] — nor the psalms — see
  /// [updateOriginalPsalmLanguage]) between French and Latin: it has no
  /// Greek version, so a plain two-way toggle rather than a cycle. Purely a
  /// display choice: the Latin variant is already loaded alongside the
  /// French one, so no office reload is needed.
  void toggleTeDeumLatin() {
    teDeumLatin = !teDeumLatin;
    setTeDeumLatin(teDeumLatin);
    notifyListeners();
  }

  void initOriginalPsalmLanguage() async {
    useOriginalPsalmLanguage = await getOriginalPsalmLanguage();
    notifyListeners();
  }

  /// Toggles every psalm and Old/New Testament canticle (not the evangelic
  /// ones — see [cycleCanticleLanguage]) between French and its original
  /// language: Hebrew for a psalm or proto-canonical OT canticle, Greek for
  /// an NT canticle, whichever this specific text has (never both). A
  /// single shared preference, so the whole office follows together.
  /// Purely a display choice: both variants are already loaded alongside
  /// the French one, so no office reload is needed.
  ///
  /// Also drives the evangelic canticles' own language (one-way: their
  /// rotation never affects this preference) to Greek when enabled, French
  /// when disabled, so both follow the same intent by default; the
  /// evangelic canticles' rotation button stays free to pick Latin by hand
  /// afterwards, until this switch is toggled again.
  void updateOriginalPsalmLanguage(bool enabled) {
    if (useOriginalPsalmLanguage == enabled) return;
    useOriginalPsalmLanguage = enabled;
    setOriginalPsalmLanguage(enabled);
    canticleLanguage =
        enabled ? CanticleLanguage.greek : CanticleLanguage.french;
    setCanticleLanguage(canticleLanguage.name);
    notifyListeners();
  }

  void updateTwoYearReadings(bool enabled) {
    if (useTwoYearReadings == enabled) return;
    log('updateTwoYearReadings to $enabled');
    useTwoYearReadings = enabled;
    setTwoYearReadings(enabled);
    notifyListeners();
  }

  void initScrollMode() async {
    useScrollMode = await getScrollMode();
    notifyListeners();
  }

  void updateScrollMode(bool value) {
    if (useScrollMode != value) {
      useScrollMode = value;
      setScrollMode(value);
      notifyListeners();
    }
  }

  void initPsalmSvg() async {
    psalmSvgEnabled = await getPsalmSvgEnabled();
    notifyListeners();
    await removeObsoletePsalmSvgSource();
  }

  void updatePsalmSvgEnabled(bool value) {
    if (psalmSvgEnabled != value) {
      psalmSvgEnabled = value;
      setPsalmSvgEnabled(value);
      notifyListeners();
    }
  }

  void enterFullScreen() {
    _scrollModeBeforeFullScreen = useScrollMode;
    useScrollMode = true;
    isFullScreen = true;
    notifyListeners();
  }

  void exitFullScreen() {
    final previous = _scrollModeBeforeFullScreen ?? false;
    useScrollMode = previous;
    setScrollMode(previous);
    _scrollModeBeforeFullScreen = null;
    isFullScreen = false;
    notifyListeners();
  }
}
