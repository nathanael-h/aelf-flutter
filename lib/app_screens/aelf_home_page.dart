import 'dart:async';
import 'package:aelf_flutter/app_screens/about_screen.dart';
import 'package:aelf_flutter/app_screens/bible_lists_screen.dart';
import 'package:aelf_flutter/app_screens/bible_search_screen.dart';
import 'package:aelf_flutter/app_screens/liturgy_screen.dart';
import 'package:aelf_flutter/app_screens/settings_screen.dart';
import 'package:aelf_flutter/data/app_sections.dart';
import 'package:aelf_flutter/data/popup_menu_choices.dart';
import 'package:aelf_flutter/utils/current_office.dart';
import 'package:aelf_flutter/utils/office_schedule.dart';
import 'package:aelf_flutter/utils/datepicker.dart';
import 'package:aelf_flutter/models/popup_menu_choice.dart';
import 'package:aelf_flutter/utils/settings.dart';
import 'package:aelf_flutter/utils/geolocalisation_service.dart';
import 'package:aelf_flutter/states/featureFlagsState.dart';
import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:aelf_flutter/states/officeScheduleState.dart';
import 'package:aelf_flutter/states/pageState.dart';
import 'package:aelf_flutter/states/pdfExportState.dart';
import 'package:aelf_flutter/utils/share_helper.dart';
import 'package:aelf_flutter/utils/system_bars.dart';
import 'package:aelf_flutter/widgets/geolocation_access_banner.dart';
import 'package:aelf_flutter/widgets/left_menu.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AelfHomePage extends StatefulWidget {
  const AelfHomePage({super.key});

  @override
  AelfHomePageState createState() => AelfHomePageState();
}

class AelfHomePageState extends State<AelfHomePage>
    with WidgetsBindingObserver {
  final _pageController = PageController(initialPage: 1);
  String? chapter;
  String? version;

  // Custom date picker helper
  final DatePickerHelper _datePickerHelper = DatePickerHelper();

  String? selectedDateMenu; // Label shown in the AppBar
  String? selectedDateRaw; // ISO string for API calls (YYYY-MM-DD)
  /// When the change of liturgical day was last checked, to follow it while
  /// the app stays open.
  DateTime _lastDayCheck = DateTime.now();

  /// When the app last went to the background, to reopen on the current
  /// office if it stayed there long enough.
  DateTime? _leftAt;
  Timer? _timer;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  DateTime? _lastGeoCheck;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    applySystemBars();

    // Initialize version info
    _getPackageVersion();

    // Network connectivity logic — intentionally not awaited: listener setup
    // runs in background and does not block widget initialization.
    _startNetworkLogic();

    // Initial date setup
    selectedDateRaw = _datePickerHelper.getRawDateString();
    selectedDateMenu = _datePickerHelper.formatToPrettyString(longView: false);

    // Determine which office to show based on current time
    _computeCurrentOffice();

    // Follows the change of liturgical day (at the start of the Readings, see
    // officeDateAt) if the app stays open across it.
    _timer = Timer.periodic(
        const Duration(minutes: 1), (Timer t) => _followOfficeDate());

    WidgetsBinding.instance
        .addPostFrameCallback((_) => _maybeDetectGeolocation());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySub?.cancel();
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _leftAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      applySystemBars();
      _maybeDetectGeolocation();
      final leftAt = _leftAt;
      _leftAt = null;
      final section =
          appSections[context.read<PageState>().activeAppSection].name;
      if (leftAt != null &&
          shouldReopenOnCurrentOffice(leftAt, DateTime.now(),
              section: section,
              offlineEnabled:
                  context.read<FeatureFlagsState>().offlineLiturgyEnabled)) {
        _computeCurrentOffice();
      }
    }
  }

  // NOTE: two distinct fullscreen mechanisms coexist and are orthogonal:
  //  - applySystemBars() controls the OS system bars (always on).
  //  - liturgyState.isFullScreen hides the in-app AppBar/menu (offline only).
  @override
  void didChangeMetrics() => applySystemBars();

  /// Moves to the new liturgical day when it starts while the app is open,
  /// unless the reader had picked another date: someone praying Compline at
  /// 23h50 stays on it past midnight, and the next morning's offices come at
  /// the start of the Readings (see [officeDateAt]).
  void _followOfficeDate() {
    final now = DateTime.now();
    final change =
        officeDayChange(_lastDayCheck, now, schedule: _officeSchedule);
    _lastDayCheck = now;
    if (change == null) return;
    final liturgyState = context.read<LiturgyState>();
    if (liturgyState.date == _rawDate(change.from)) {
      liturgyState.updateDate(_rawDate(change.to));
    }
  }

  /// The times set by the reader for the offline offices; the online ones keep
  /// the default times.
  OfficeSchedule get _officeSchedule =>
      context.read<FeatureFlagsState>().offlineLiturgyEnabled
          ? context.read<OfficeScheduleState>().schedule
          : OfficeSchedule.standard;

  static String _rawDate(DateTime date) =>
      DateFormat('yyyy-MM-dd').format(date);

  Future<void> _maybeDetectGeolocation() async {
    final now = DateTime.now();
    if (_lastGeoCheck != null &&
        now.difference(_lastGeoCheck!) < const Duration(hours: 1)) {
      return;
    }
    if (!mounted || !GeolocalisationService.isSupportedPlatform) return;
    // The settings screen only shows the toggle while the offline liturgy is
    // on (it drives offline_region, which the online liturgy ignores) — stay
    // just as dormant here rather than detecting for a setting the user has
    // no way to see or turn off.
    if (!context.read<FeatureFlagsState>().offlineLiturgyEnabled) return;
    final enabled = await getOfflineGeolocation();
    if (!enabled || !mounted) return;
    _lastGeoCheck = now;
    await GeolocalisationService.detectAndPropose(context);
  }

  /// Starts connectivity reporting, which is best-effort.
  ///
  /// On Linux connectivity_plus reaches NetworkManager over D-Bus. Where there
  /// is no system bus or no NetworkManager — a minimal desktop, a CI container
  /// — that fails, and it fails *asynchronously*: the error surfaces from a
  /// D-Bus signal-stream listener rather than from the future we await, so a
  /// plain try/catch around the call does not see it. Unguarded it becomes an
  /// unhandled async error, which crashes an integration test and logs noise
  /// for users.
  ///
  /// [runZonedGuarded] contains it. The app works fine without connectivity;
  /// it just stops refreshing the liturgy by itself when the network returns,
  /// and the user can still change date or office to trigger a fetch.
  void _startNetworkLogic() {
    runZonedGuarded(_initNetworkLogic, (error, stack) {
      debugPrint('connectivity unavailable, continuing without it: $error');
    });
  }

  /// Groups network initialization for clarity
  Future<void> _initNetworkLogic() async {
    // Check initial state
    var connectivityResults = await Connectivity().checkConnectivity();
    _handleConnectivityChange(connectivityResults);

    // Listen for changes
    _connectivitySub =
        Connectivity().onConnectivityChanged.listen(_handleConnectivityChange);
  }

  void _handleConnectivityChange(List<ConnectivityResult> results) {
    // The stream can fire after the widget is disposed; guard the context use.
    if (!mounted) return;

    bool hasConnection = results.any((r) =>
        r == ConnectivityResult.mobile ||
        r == ConnectivityResult.wifi ||
        r == ConnectivityResult.ethernet);

    final liturgyState = context.read<LiturgyState>();
    // Offline types load from local assets — connectivity is irrelevant.
    if (hasConnection && !liturgyState.liturgyType.startsWith('offline_')) {
      liturgyState.updateLiturgy();
    }
  }

  /// Logic to auto-select the current prayer office based on time
  ///
  /// The rule lives in `utils/current_office.dart` so the whole clock can be
  /// walked in a test instead of waiting for the right hour.
  Future<void> _computeCurrentOffice() async {
    final userSchedule = context.read<OfficeScheduleState>().schedule;
    final offlineEnabled = await getFeatureOfflineLiturgy();
    final now = DateTime.now();
    final String sectionName = currentOfficeSection(
      now,
      offlineEnabled: offlineEnabled,
      schedule: userSchedule,
    );
    final officeDate = officeDateAt(now,
        schedule: offlineEnabled ? userSchedule : OfficeSchedule.standard);

    // Scheduling UI update after the first frame to avoid provider conflicts
    Future.microtask(() {
      if (!mounted) return;

      final int sectionIdx = _getAppSectionFromName(sectionName);
      // indexWhere returns -1 if the section is unknown; bail out rather than
      // throwing a RangeError on appSections[sectionIdx].
      if (sectionIdx < 0) return;
      final section = appSections[sectionIdx];

      context
          .read<LiturgyState>()
          .showOffice(sectionName, _rawDate(officeDate));
      _lastDayCheck = now;

      context.read<PageState>().changeSectionAll(
            section: sectionIdx,
            searchVisible: section.searchVisible,
            datePickerVisible: section.datePickerVisible,
            title: section.title,
          );
      // Leaves the Bible (page 0) when coming back to the app on an office.
      if (_pageController.hasClients) _pageController.jumpToPage(sectionIdx);
    });
  }

  int _getAppSectionFromName(String name) {
    return appSections.indexWhere((e) => e.name.toLowerCase() == name);
  }

  /// Opens the Date Picker and syncs the UI/State
  Future<void> _handleDatePicker() async {
    bool hasChanged = await _datePickerHelper.selectDate(context);

    if (hasChanged && mounted) {
      String newRawDate = _datePickerHelper.getRawDateString();

      // Update data state
      context.read<LiturgyState>().updateDate(newRawDate);

      // Update UI state
      setState(() {
        selectedDateRaw = newRawDate;
        selectedDateMenu =
            _datePickerHelper.formatToPrettyString(longView: false);
      });
    }
  }

  void _onMenuChoiceSelected(PopupMenuChoice choice) {
    choice.onSelected?.call();
    if (choice.title == 'À propos') {
      showAboutPopup(context, version);
    } else if (choice.title == 'Paramètres') {
      Navigator.push(
          context, MaterialPageRoute(builder: (context) => SettingsMenu()));
    }
  }

  void _getPackageVersion() async {
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    if (mounted) {
      setState(() {
        version = '${packageInfo.version}.${packageInfo.buildNumber}';
      });
      _showAboutPopUp();
    }
  }

  void _showAboutPopUp() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? lastVersion = prefs.getString(keyLastVersionInstalled);

    if (version != null && lastVersion != version) {
      // Small delay to ensure the UI is ready
      // TODO: persist keyLastVersionInstalled even if unmounted within 500ms,
      // otherwise the "what's new" popup reappears on the next launch.
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          showAboutPopup(context, version);
          prefs.setString(keyLastVersionInstalled, version!);
        }
      });
    }
  }

  void _pushBibleSearchScreen() {
    Navigator.push(
        context, MaterialPageRoute(builder: (context) => BibleSearchScreen()));
  }

  // TODO(share): add _isSharing guard to prevent double-tap opening two share sheets.
  Future<void> _handleShare() async {
    final liturgyState = context.read<LiturgyState>();
    if (pdfExportableLiturgyTypes.contains(liturgyState.liturgyType)) {
      await context.read<PdfExportState>().export();
      return;
    }
    final pageState = context.read<PageState>();
    await ShareHelper.shareLiturgy(
      title: pageState.title,
      liturgyType: liturgyState.liturgyType,
      date: liturgyState.date,
      region: liturgyState.region,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Check if we are on a tablet/desktop to adapt layout
    final screenSize = MediaQuery.of(context).size;
    bool isBigScreen = (screenSize.width > 800);

    return Consumer<PageState>(
      builder: (context, pageState, child) {
        // TODO: guard activeAppSection against an out-of-range index for
        // consistency with the `sectionIdx < 0` check in _computeCurrentOffice.
        final sectionName = appSections[pageState.activeAppSection].name;
        final liturgyState = context.watch<LiturgyState>();
        // Keep the AppBar date label in sync when something other than the
        // date picker changes LiturgyState.date (e.g. tapping a feast in the
        // liturgical calendar view jumps straight to its Mass).
        if (liturgyState.date != selectedDateRaw) {
          _datePickerHelper.selectedDate = DateTime.parse(liturgyState.date);
          selectedDateRaw = liturgyState.date;
          selectedDateMenu =
              _datePickerHelper.formatToPrettyString(longView: false);
        }
        final shareVisible = sectionName != 'bible' &&
            (ShareHelper.slugFor(liturgyState.liturgyType) != null ||
                pdfExportableLiturgyTypes.contains(liturgyState.liturgyType));
        final isExportingPdf = context.watch<PdfExportState>().isExporting;
        final isFullScreen = liturgyState.isFullScreen;
        final showFullScreenButton =
            liturgyState.liturgyType.startsWith('offline_') &&
                liturgyState.liturgyType != 'offline_calendar';
        return Scaffold(
          appBar: isFullScreen
              ? null
              : AppBar(
                  title: Text(pageState.title),
                  actions: <Widget>[
                    // Bible Search Button
                    Visibility(
                        visible: pageState.searchVisible,
                        child: IconButton(
                          tooltip: "Rechercher dans la Bible",
                          onPressed: _pushBibleSearchScreen,
                          icon: const Icon(Icons.search, color: Colors.white),
                        )),

                    // Date Picker Button
                    Visibility(
                      visible: pageState.datePickerVisible,
                      child: TextButton(
                        onPressed: _handleDatePicker,
                        child: Text(
                          selectedDateMenu ?? "Aujourd'hui",
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ),

                    // Share Button (exports a PDF instead of sharing a
                    // link for the office types in pdfExportableLiturgyTypes)
                    Visibility(
                      visible: shareVisible,
                      child: IconButton(
                        tooltip: "Partager",
                        onPressed: isExportingPdf ? null : _handleShare,
                        icon: isExportingPdf
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.share, color: Colors.white),
                      ),
                    ),

                    // Settings/About Menu
                    PopupMenuButton<PopupMenuChoice>(
                      color: Theme.of(context).drawerTheme.backgroundColor ??
                          Theme.of(context).colorScheme.surface,
                      icon: const Icon(Icons.more_vert, color: Colors.white),
                      onSelected: _onMenuChoiceSelected,
                      itemBuilder: (BuildContext context) {
                        final theme = Theme.of(context);
                        return [
                          for (final choice
                              in buildPopupMenuChoices(context)) ...[
                            if (choice.dividerBefore) const PopupMenuDivider(),
                            // Every entry inset alike, so that the active
                            // one's highlight keeps the titles aligned
                            PopupMenuItem<PopupMenuChoice>(
                              value: choice,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 6),
                                color: choice.selected
                                    ? theme.colorScheme.secondary
                                        .withValues(alpha: 0.12)
                                    : null,
                                child: Row(
                                  children: [
                                    if (choice.customIconBuilder != null) ...[
                                      choice.customIconBuilder!(
                                          theme.textTheme.bodyMedium?.color),
                                      const SizedBox(width: 12),
                                    ] else if (choice.customIconText !=
                                        null) ...[
                                      SizedBox(
                                        width: 20,
                                        child: Center(
                                          child: Text(choice.customIconText!,
                                              style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                  color: theme.textTheme
                                                      .bodyMedium?.color)),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                    ] else if (choice.icon != null) ...[
                                      Icon(choice.icon,
                                          size: 20,
                                          color: theme
                                              .textTheme.bodyMedium?.color),
                                      const SizedBox(width: 12),
                                    ],
                                    Text(choice.title!,
                                        style: TextStyle(
                                            color: theme
                                                .textTheme.bodyMedium?.color,
                                            fontWeight: choice.selected
                                                ? FontWeight.bold
                                                : FontWeight.normal)),
                                    const Spacer(),
                                    choice.widget ?? const SizedBox.shrink(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ];
                      },
                    )
                  ],
                ),
          body: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                Row(
                  children: [
                    // Persistent Side Menu for wide screens
                    if (isBigScreen && !isFullScreen) ...[
                      SizedBox(
                        // Width of the native app's drawer, which the menu
                        // header is laid out for (see LeftMenuHeader).
                        width: 280,
                        child: LeftMenu(pageController: _pageController),
                      ),
                      const VerticalDivider(width: 1),
                    ],

                    // Main Content Area
                    // FIXME: this PageView builds only 10 pages, but there are
                    // 18 app sections (offline offices 10-16, calendar 17).
                    // left_menu.jumpToPage(sectionIndex) only "works" because the
                    // jump clamps to the last page and pages 1-9 are identical
                    // LiturgyScreen()s driven by liturgyType. Use
                    // appSections.length, or restructure to 2 pages (bible +
                    // a single liturgy page) since content is liturgyType-driven.
                    // Full screen gets its side margins inside the office
                    // scroll views (see officeSideMargin), so the scrollbar
                    // stays on the screen edge.
                    Expanded(
                      child: PageView(
                        controller: _pageController,
                        physics: const NeverScrollableScrollPhysics(),
                        children: List.generate(
                            10,
                            (index) => index == 0
                                ? BibleListsScreen()
                                : LiturgyScreen()),
                      ),
                    ),
                  ],
                ),
                if (GeolocalisationService.isSupportedPlatform)
                  const GeolocationAccessBanner(),
                if (showFullScreenButton)
                  Positioned(
                    right: 12,
                    // Above the system navigation bar (edge-to-edge).
                    bottom: 12 + MediaQuery.viewPaddingOf(context).bottom,
                    child: Opacity(
                      opacity: 0.5,
                      child: Tooltip(
                        message: isFullScreen
                            ? 'Quitter le plein écran'
                            : 'Plein écran',
                        child: Material(
                          elevation: 2,
                          shape: const CircleBorder(),
                          // TODO: move this hardcoded brand red to a theme constant.
                          color: const Color(0xFFBF2329),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: isFullScreen
                                ? liturgyState.exitFullScreen
                                : liturgyState.enterFullScreen,
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                isFullScreen
                                    ? Icons.fullscreen_exit
                                    : Icons.fullscreen,
                                size: 20,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          drawer: (isBigScreen || isFullScreen)
              ? null
              : Drawer(child: LeftMenu(pageController: _pageController)),
        );
      },
    );
  }
}
