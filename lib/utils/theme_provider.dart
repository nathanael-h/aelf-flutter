import 'package:aelf_flutter/utils/settings.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Source : https://codesource.io/building-theme-switcher-using-provider-and-shared-preferences/

/// The native app's "lecture" palette (`colorLectureText`,
/// `colorLectureBackground` and `colorLectureBackgroundDarker` in
/// aelf-dailyreadings' `colors.xml`), used by the widgets ported from it — for
/// now the Bible drawer header, see `LeftMenuHeader`.
///
/// These live in an extension rather than in [ColorScheme] because the dark
/// values are the native app's own, distinct from this app's dark surfaces.
@immutable
class AelfLectureColors extends ThemeExtension<AelfLectureColors> {
  const AelfLectureColors({
    required this.background,
    required this.backgroundDarker,
    required this.text,
  });

  final Color background;
  final Color backgroundDarker;
  final Color text;

  static const AelfLectureColors lightColors = AelfLectureColors(
    background: Color(0xFFEFE3CE),
    backgroundDarker: Color(0xFFD6CBB8),
    text: Color(0xFF5D451A),
  );

  static const AelfLectureColors darkColors = AelfLectureColors(
    background: Color(0xFF1D1E23),
    backgroundDarker: Color(0xFF1D1E23),
    text: Color(0xFFF8F7FA),
  );

  /// For contexts whose theme carries no extension, e.g. a bare [ThemeData].
  static AelfLectureColors of(ThemeData theme) =>
      theme.extension<AelfLectureColors>() ??
      (theme.brightness == Brightness.dark ? darkColors : lightColors);

  @override
  AelfLectureColors copyWith({
    Color? background,
    Color? backgroundDarker,
    Color? text,
  }) {
    return AelfLectureColors(
      background: background ?? this.background,
      backgroundDarker: backgroundDarker ?? this.backgroundDarker,
      text: text ?? this.text,
    );
  }

  @override
  AelfLectureColors lerp(AelfLectureColors? other, double t) {
    if (other == null) return this;
    return AelfLectureColors(
      background: Color.lerp(background, other.background, t)!,
      backgroundDarker:
          Color.lerp(backgroundDarker, other.backgroundDarker, t)!,
      text: Color.lerp(text, other.text, t)!,
    );
  }
}

/// The native app's liturgical colour palette (`colors_liturgical.xml` in
/// aelf-dailyreadings), used for the small colour square in the offices/mass
/// drawer header. Two of them (green, red) differ between light and dark.
///
/// [resolve] maps the colour *name* carried by liturgy data — from either the
/// online API (`informations.couleur`, French names) or the offline_liturgy
/// package (`CelebrationContext.liturgicalColor`, English names) — to the
/// theme-correct [Color]. Unknown / missing names fall back to [unknown]
/// (transparent), so the square silently disappears rather than mis-colouring.
@immutable
class AelfLiturgicalColors extends ThemeExtension<AelfLiturgicalColors> {
  const AelfLiturgicalColors({
    required this.white,
    required this.green,
    required this.red,
    required this.purple,
    required this.pink,
    required this.black,
    required this.unknown,
  });

  final Color white;
  final Color green;
  final Color red;
  final Color purple;
  final Color pink;
  final Color black;
  final Color unknown;

  static const AelfLiturgicalColors lightColors = AelfLiturgicalColors(
    white: Color(0xFFFFFFFF),
    green: Color(0xFF319464),
    red: Color(0xFFBF2529),
    purple: Color(0xFF991E66),
    pink: Color(0xFFEB3FC5),
    black: Color(0xFF050505),
    unknown: Color(0x00000000),
  );

  static const AelfLiturgicalColors darkColors = AelfLiturgicalColors(
    white: Color(0xFFFFFFFF),
    green: Color(0xFF27754F),
    red: Color(0xFFD7464E),
    purple: Color(0xFF991E66),
    pink: Color(0xFFEB3FC5),
    black: Color(0xFF050505),
    unknown: Color(0x00000000),
  );

  /// For contexts whose theme carries no extension, e.g. a bare [ThemeData].
  static AelfLiturgicalColors of(ThemeData theme) =>
      theme.extension<AelfLiturgicalColors>() ??
      (theme.brightness == Brightness.dark ? darkColors : lightColors);

  /// Resolves an AELF colour name (French API or English offline) to a [Color].
  Color resolve(String? name) {
    switch (name?.toLowerCase().trim()) {
      case 'blanc':
      case 'white':
        return white;
      case 'vert':
      case 'green':
        return green;
      case 'rouge':
      case 'red':
        return red;
      case 'violet':
      case 'purple':
        return purple;
      case 'rose':
      case 'pink':
        return pink;
      case 'noir':
      case 'black':
        return black;
      default:
        return unknown;
    }
  }

  @override
  AelfLiturgicalColors copyWith({
    Color? white,
    Color? green,
    Color? red,
    Color? purple,
    Color? pink,
    Color? black,
    Color? unknown,
  }) {
    return AelfLiturgicalColors(
      white: white ?? this.white,
      green: green ?? this.green,
      red: red ?? this.red,
      purple: purple ?? this.purple,
      pink: pink ?? this.pink,
      black: black ?? this.black,
      unknown: unknown ?? this.unknown,
    );
  }

  @override
  AelfLiturgicalColors lerp(AelfLiturgicalColors? other, double t) {
    if (other == null) return this;
    return AelfLiturgicalColors(
      white: Color.lerp(white, other.white, t)!,
      green: Color.lerp(green, other.green, t)!,
      red: Color.lerp(red, other.red, t)!,
      purple: Color.lerp(purple, other.purple, t)!,
      pink: Color.lerp(pink, other.pink, t)!,
      black: Color.lerp(black, other.black, t)!,
      unknown: Color.lerp(unknown, other.unknown, t)!,
    );
  }
}

ThemeData light = ThemeData(
  // This is the theme of your application.
  //
  // Try running your application with "flutter run". You'll see the
  // application has a red toolbar. Then, without quitting the app, try
  // changing the primarySwatch below to Colors.green and then invoke
  // "hot reload" (press "r" in the console where you ran "flutter run",
  // or simply save your changes to "hot reload" in a Flutter IDE).
  useMaterial3: false,
  primaryColor: Color(0xFFBF2329),
  scaffoldBackgroundColor: Color(0xFFEFE3CE),
  tabBarTheme: TabBarThemeData(
      labelColor: Color(0xFFEFE3CE),
      //unselectedLabelColor: Color.fromRGBO(191, 35, 41, 0.4), //0.4-->66
      unselectedLabelColor: Color(0xFFEFE3CE)),
  appBarTheme: AppBarTheme(backgroundColor: Color(0xFF1E2024)),
  textTheme: TextTheme(
      bodySmall: TextStyle(color: Color(0xFF5D451A)),
      bodyMedium: TextStyle(color: Color(0xFF5D451A), height: 1.3),
      bodyLarge:
          TextStyle(color: Colors.black), // Used in drawer with white backgroud
      titleSmall: TextStyle(color: Color(0xFF5D451A)),
      titleMedium: TextStyle(color: Color(0xFF5D451A)),
      titleLarge: TextStyle(
          color: Colors
              .white), // Historically used for drawer and popup backgrounds
      displayLarge: TextStyle(color: Color(0xFF5D451A)),
      displayMedium: TextStyle(color: Color(0xFF5D451A)),
      displaySmall: TextStyle(color: Color(0xFF5D451A)),
      headlineLarge: TextStyle(color: Color(0xFF5D451A)),
      headlineMedium: TextStyle(color: Color(0xFF5D451A)),
      headlineSmall: TextStyle(color: Color(0xFF5D451A)),
      labelLarge: TextStyle(color: Color(0xFF5D451A)),
      labelMedium: TextStyle(color: Color(0xFF5D451A)),
      labelSmall: TextStyle(color: Color(0xFF5D451A))),
  dividerColor: Colors.grey,
  sliderTheme: SliderThemeData(
    activeTrackColor: Color(0xFFBF2328),
    inactiveTrackColor: Color(0xFFBF2328).withAlpha(85),
    thumbColor: Color(0xFFBF2328),
    overlayColor: Color(0x29BF2328),
    valueIndicatorColor: Color(0xFFBF2328),
  ),
  textSelectionTheme: TextSelectionThemeData(
    cursorColor: Color(0xFFBF2329),
    selectionColor: Color.fromARGB(80, 191, 35, 41),
    selectionHandleColor: Color(0xFFBF2329),
  ),
  colorScheme: ColorScheme.fromSwatch(brightness: Brightness.light).copyWith(
      primary: Color(0xFFBF2328),
      secondary: Color(0xFFBF2328),
      // keep the same surface color that was previously stored in textTheme.titleLarge.color
      surface: Colors.white,
      onSurface: Colors.black),
  // The colour of the drawer headers (AelfDrawerHeaderBackground), for the
  // whole drawer and the popup menu of the app bar.
  drawerTheme: DrawerThemeData(
      backgroundColor: AelfLectureColors.lightColors.backgroundDarker),
  extensions: const <ThemeExtension<dynamic>>[
    AelfLectureColors.lightColors,
    AelfLiturgicalColors.lightColors,
  ],
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ButtonStyle(
      backgroundColor:
          WidgetStateProperty.all(Color.fromARGB(255, 240, 229, 210)),
      foregroundColor: WidgetStateProperty.all(Color(0xFF5D451A)),
      textStyle:
          WidgetStateProperty.all(TextStyle(fontStyle: FontStyle.italic)),
    ),
  ),
  //platform: TargetPlatform.iOS,
);

ThemeData dark = ThemeData(
  useMaterial3: false,
  primaryColor: Color(0xFF1E2024),
  scaffoldBackgroundColor: Color(0xFF13171F),
  tabBarTheme: TabBarThemeData(
    labelColor: Color(0xFFf9787e),
    unselectedLabelColor: Color(0xB3f9787e),
  ),
  appBarTheme: AppBarTheme(backgroundColor: Color(0xFF1E2024)),
  textTheme: TextTheme(
    bodySmall: TextStyle(color: Colors.white70),
    bodyMedium: TextStyle(color: Color(0xDDEFE9DE), height: 1.3),
    bodyLarge: TextStyle(color: Colors.white70),
    titleLarge: TextStyle(
        color: Color(0xFF1E2024)), // Historically used for drawer background
    titleMedium: TextStyle(color: Color(0xDDEFE9DE)),
    headlineSmall: TextStyle(color: Color(0xDDEFE9DE)),
  ),
  dividerColor: Colors.grey,
  sliderTheme: SliderThemeData(
    activeTrackColor: Color(0xFFf9787e),
    inactiveTrackColor: Color(0xFFf9787e).withAlpha(85),
    thumbColor: Color(0xFFf9787e),
    overlayColor: Color(0x29f9787e),
    valueIndicatorColor: Color(0xFFf9787e),
  ),
  textSelectionTheme: TextSelectionThemeData(
    cursorColor: Color.fromARGB(255, 249, 120, 126),
    selectionColor: Color.fromARGB(80, 249, 120, 126),
    selectionHandleColor: Color(0xFFf9787e),
  ),
  colorScheme: ColorScheme.fromSwatch(brightness: Brightness.dark).copyWith(
    primary: Color(0xFF1E2024),
    secondary: Color(0xFFf9787e),
    // preserve previous surface used in UI
    surface: Color(0xFF1E2024),
    onSurface: Colors.white70,
  ),
  drawerTheme: DrawerThemeData(
      backgroundColor: AelfLectureColors.darkColors.backgroundDarker),
  extensions: const <ThemeExtension<dynamic>>[
    AelfLectureColors.darkColors,
    AelfLiturgicalColors.darkColors,
  ],
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ButtonStyle(
      backgroundColor: WidgetStateProperty.all(Color.fromARGB(255, 38, 41, 49)),
      foregroundColor: WidgetStateProperty.all(Color(0xDDEFE9DE)),
      textStyle:
          WidgetStateProperty.all(TextStyle(fontStyle: FontStyle.italic)),
    ),
  ),
  // The text color: the default, primary, is the dialogs' background color
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(foregroundColor: Color(0xDDEFE9DE)),
  ),
  cupertinoOverrideTheme: CupertinoThemeData(
    // https://api.flutter.dev/flutter/material/TextSelectionThemeData/selectionHandleColor.html
    // Needed to define selection handle color on iOS, as per this doc page.
    primaryColor: Color(0xFFf9787e),
  ),
  //platform: TargetPlatform.iOS,
  datePickerTheme: DatePickerThemeData(
    cancelButtonStyle: TextButton.styleFrom(
      foregroundColor: Color(0xDDEFE9DE),
    ),
    confirmButtonStyle: TextButton.styleFrom(
      foregroundColor: Color(0xDDEFE9DE),
    ),
  ),
);

/// The stored theme mode. Read before the first frame (see `runAelfApp`) so
/// the app doesn't open on one theme and switch to another.
Future<ThemeMode> getThemeMode() async {
  final prefs = await SharedPreferences.getInstance();
  return ThemeMode.values.asNameMap()[prefs.getString(keyThemeMode)] ??
      // Not chosen since the system option came: the former dark mode
      // switch's value, dark if it was never touched either.
      ((prefs.getBool(keyLegacyDarkTheme) ?? true)
          ? ThemeMode.dark
          : ThemeMode.light);
}

class ThemeNotifier extends ChangeNotifier {
  ThemeMode _themeMode;
  bool _classicDisplay;

  /// Forced light, forced dark, or following the system's setting.
  ThemeMode get themeMode => _themeMode;

  /// Classic display: Libertinus Serif text and calligraphic R/, V/, A/
  /// symbols. Otherwise modern display: Roboto Liturgy text and sans-serif
  /// symbols.
  bool get classicDisplay => _classicDisplay;

  /// The theme to show; [platformBrightness] (the system's setting, see
  /// [MediaQuery.platformBrightnessOf]) only decides in [ThemeMode.system].
  ThemeData themeFor(Brightness platformBrightness) {
    final isDark = switch (_themeMode) {
      ThemeMode.light => false,
      ThemeMode.dark => true,
      ThemeMode.system => platformBrightness == Brightness.dark,
    };
    final base = isDark ? dark : light;
    // TEST: system font instead of RobotoLiturgy for the modern display.
    // '.SF Pro Text' is Apple's private name for resolving to the actual San
    // Francisco system font without bundling it; null falls back to
    // Flutter/Material's default, which on Android already is Roboto (the
    // real system font there).
    final fontFamily = _classicDisplay
        ? 'LibertinusSerif'
        : (defaultTargetPlatform == TargetPlatform.iOS ? '.SF Pro Text' : null);
    // Roboto Liturgy is drawn at the size of Libertinus Serif (see
    // scripts/font/build_roboto_liturgy.py): with the same line height, both
    // displays show text at the same size and spacing.
    final fontFeatures = _classicDisplay ? _libertinusFeatures : null;
    return base.copyWith(
      textTheme: _applyFont(base.textTheme, fontFamily, fontFeatures),
      // useMaterial3 is false, so TabBar (and other M2 widgets) take their
      // default text style from primaryTextTheme, not textTheme — patch it
      // too or the tab labels never follow classicDisplay.
      primaryTextTheme:
          _applyFont(base.primaryTextTheme, fontFamily, fontFeatures),
    );
  }

  static const _libertinusFeatures = [
    FontFeature.enable('liga'), // ligatures standard (fi, fl, ff…)
    FontFeature.enable('calt'), // alternates contextuels (Q suivi de u)
  ];

  static TextTheme _applyFont(
      TextTheme base, String? fontFamily, List<FontFeature>? fontFeatures) {
    TextStyle apply(TextStyle? s) => (s ?? const TextStyle()).copyWith(
          fontFamily: fontFamily,
          fontFeatures: fontFeatures,
          height: 1.2,
          leadingDistribution: TextLeadingDistribution.even,
        );
    return base.copyWith(
      bodySmall: apply(base.bodySmall),
      bodyMedium: apply(base.bodyMedium),
      bodyLarge: apply(base.bodyLarge),
      titleSmall: apply(base.titleSmall),
      titleMedium: apply(base.titleMedium),
      titleLarge: apply(base.titleLarge),
      displayLarge: apply(base.displayLarge),
      displayMedium: apply(base.displayMedium),
      displaySmall: apply(base.displaySmall),
      headlineLarge: apply(base.headlineLarge),
      headlineMedium: apply(base.headlineMedium),
      headlineSmall: apply(base.headlineSmall),
      labelLarge: apply(base.labelLarge),
      labelMedium: apply(base.labelMedium),
      labelSmall: apply(base.labelSmall),
    );
  }

  /// The initial values, read before the first frame, avoid a flash of the
  /// defaults while the stored ones load.
  ThemeNotifier({ThemeMode? initialThemeMode, bool? initialClassicDisplay})
      : _themeMode = initialThemeMode ?? ThemeMode.dark,
        _classicDisplay = initialClassicDisplay ?? false {
    _loadFromPrefs();
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    _saveThemeMode();
    notifyListeners();
  }

  void toggleClassicDisplay() {
    _classicDisplay = !_classicDisplay;
    setClassicDisplay(_classicDisplay);
    notifyListeners();
  }

  Future<void> _loadFromPrefs() async {
    _themeMode = await getThemeMode();
    _classicDisplay = await getClassicDisplay();
    notifyListeners();
  }

  Future<void> _saveThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keyThemeMode, _themeMode.name);
  }
}
