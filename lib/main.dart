import 'package:aelf_flutter/app_screens/aelf_home_page.dart';
import 'package:aelf_flutter/utils/bibleDbProvider.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:aelf_flutter/states/localSolemnitiesState.dart';
import 'package:aelf_flutter/states/pageState.dart';
import 'package:aelf_flutter/states/featureFlagsState.dart';
import 'package:aelf_flutter/states/selectedCelebrationState.dart';
import 'package:aelf_flutter/states/biblePositionState.dart';
import 'package:aelf_flutter/utils/settings.dart';
import 'package:aelf_flutter/utils/system_bars.dart';
import 'package:aelf_flutter/utils/theme_provider.dart';
import 'package:aelf_flutter/utils/tone_player.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:aelf_flutter/app_screens/bible_lists_screen.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:marionette_flutter/marionette_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

void main() {
  // Initialize Marionette only in debug mode
  if (kDebugMode) {
    MarionetteBinding.ensureInitialized();
  } else {
    WidgetsFlutterBinding.ensureInitialized();
  }
  runAelfApp();
}

/// Everything [main] does once a binding is installed: system UI mode, the
/// widget tree, and the sqflite FFI setup the Bible database needs.
///
/// Split out of [main] because the integration suite installs its own binding
/// (`IntegrationTestWidgetsFlutterBinding`) before the app starts, and
/// initializing a second binding trips an assertion in `BindingBase`. Those
/// tests call this directly; nothing else should.
Future<void> runAelfApp() async {
  applySystemBars();
  // Read before the first frame so providers gating UI on this flag (e.g.
  // FeatureFlagsState / the "Mode défilement" toggle) start with the right
  // value instead of flashing while their own async load is still pending.
  // Same for the theme and the font, so the app doesn't open on the default
  // ones and switch to the user's.
  // FIXME: the native launch screen, shown before the Flutter engine draws
  // its first frame, is still the template's white one, by day as by night:
  // a dark theme user briefly sees white before the app. Add a dark variant
  // used when the system is dark (Android `res/drawable-night/
  // launch_background.xml`, iOS `LaunchScreen.storyboard`). A theme forced
  // in the app can't reach that native screen, though.
  final offlineLiturgyEnabled = await getFeatureOfflineLiturgy();
  final themeMode = await getThemeMode();
  final classicDisplay = await getClassicDisplay();
  runApp(MyApp(
    initialOfflineLiturgyEnabled: offlineLiturgyEnabled,
    initialThemeMode: themeMode,
    initialClassicDisplay: classicDisplay,
  ));
  // Initialize FFI
  sqfliteFfiInit();
  // Change the default factory
  databaseFactory = databaseFactoryFfi;
  // Initialize database
  ensureDatabase();
}

class MyApp extends StatelessWidget {
  final bool? initialOfflineLiturgyEnabled;
  final ThemeMode? initialThemeMode;
  final bool? initialClassicDisplay;

  MyApp(
      {super.key,
      this.initialOfflineLiturgyEnabled,
      this.initialThemeMode,
      this.initialClassicDisplay});

  // This widget is the root of your application.

  @override
  Widget build(BuildContext context) {
    // Prevent screen to be locked
    if (defaultTargetPlatform != TargetPlatform.linux) {
      WakelockPlus.enable();
    }
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<CurrentZoom>(create: (_) => CurrentZoom()),
        ChangeNotifierProvider<LocalSolemnitiesState>(
            create: (_) => LocalSolemnitiesState()),
        ChangeNotifierProvider<LiturgyState>(
            create: (context) => LiturgyState(
                localSolemnities: context.read<LocalSolemnitiesState>(),
                offlineLiturgyEnabled: initialOfflineLiturgyEnabled ?? true)),
        ChangeNotifierProvider<PageState>(create: (_) => PageState()),
        ChangeNotifierProvider<FeatureFlagsState>(
            create: (_) => FeatureFlagsState(
                initialOfflineLiturgyEnabled: initialOfflineLiturgyEnabled)),
        ChangeNotifierProvider<SelectedCelebrationState>(
            create: (_) => SelectedCelebrationState()),
        ChangeNotifierProvider<BiblePositionState>(
            create: (_) => BiblePositionState()),
        // Created at the first score that carries a MIDI; sets the audio up
        // at the first tone only.
        ChangeNotifierProvider<TonePlayer>(create: (_) => TonePlayer()),
      ],
      child: ChangeNotifierProvider(
        create: (_) => ThemeNotifier(
            initialThemeMode: initialThemeMode,
            initialClassicDisplay: initialClassicDisplay),
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            onGenerateRoute: (settings) {
              // If you push the PassArguments route
              if (settings.name == PassArgumentsScreen.routeName) {
                // Cast the arguments to the correct type: ScreenArguments.
                final ScreenArguments? args =
                    settings.arguments as ScreenArguments?;

                // Then, extract the required data from the arguments and
                // pass the data to the correct screen.
                return MaterialPageRoute(
                  builder: (context) {
                    return PassArgumentsScreen(
                      title: args!.title,
                      message: args.message,
                    );
                  },
                );
              }
              return null;
            },
            localizationsDelegates: [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              DefaultCupertinoLocalizations.delegate
            ],
            supportedLocales: [
              const Locale('en', 'US'),
              const Locale('fr', 'FR'),
            ],
            // Use builder to inject the dynamic theme without rebuilding MaterialApp.
            // This prevents open overlays (popups, dialogs) from being dismissed
            // when the theme changes. platformBrightnessOf rebuilds it as soon
            // as the system's setting changes, for the system theme mode.
            builder: (context, child) {
              return Consumer<ThemeNotifier>(
                builder: (context, notifier, _) => Theme(
                  data: notifier
                      .themeFor(MediaQuery.platformBrightnessOf(context)),
                  child: child!,
                ),
              );
            },
            // Disable dynamic font size as it is now possible to pinch to zoom
            // source https://stackoverflow.com/a/54489680
            home: AelfHomePage()),
      ),
    );
  }
}

void ensureDatabase() async {
  await BibleDbSqfProvider.instance.ensureDatabase();
}
