import 'package:aelf_flutter/models/office_header_info.dart';
import 'package:aelf_flutter/states/featureFlagsState.dart';
import 'package:aelf_flutter/utils/small_caps.dart';
import 'package:aelf_flutter/utils/theme_provider.dart';
import 'package:aelf_flutter/widgets/aelf_drawer_header_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

/// Offices / Mass drawer header, ported from the Android native app's
/// `res/layout/navigation_drawer_header_offices.xml` in aelf-dailyreadings.
///
/// Layout: the day title (autosized) across the full width; below it the AELF
/// logo on the left, and to its right a column with the degree or season, the
/// liturgical time, and a region selector.
///
/// The data comes normalized through [OfficeHeaderInfo], so this widget is the
/// same whether the office is fetched from the online API or computed by the
/// offline_liturgy package. Text is sized in dp (scaling disabled) to match the
/// native layout; colours come from [AelfLectureColors] / [AelfLiturgicalColors].
class LeftMenuOfficeHeader extends StatelessWidget {
  const LeftMenuOfficeHeader({
    super.key,
    required this.info,
    this.selectedRegion,
    this.regionLabel,
    this.onRegionSelected,
    this.onRegionTap,
  });

  final OfficeHeaderInfo info;

  /// Current region id; when null the selector shows nothing selected.
  final String? selectedRegion;

  /// Explicit label for the region row (offline location name). When null the
  /// built-in online region label for [selectedRegion] is used.
  final String? regionLabel;

  /// Called with a region id when the user picks one from the built-in popup
  /// (online mode). Ignored when [onRegionTap] is provided.
  final ValueChanged<String>? onRegionSelected;

  /// Opens a custom region picker (offline location sheet) instead of the
  /// built-in popup. Takes precedence over [onRegionSelected].
  final VoidCallback? onRegionTap;

  /// `@drawable/aelf_logo_{light,dark}` ported to SVG. Recoloured per theme by
  /// [_AelfLogoColorMapper].
  static const String _logoAsset = 'assets/icons/aelf_logo.svg';

  // navigation_drawer_header_offices.xml
  static const double _paddingHorizontal = 16;
  static const double _paddingTop = 24;
  static const double _paddingBottom = 16;
  static const double _minHeight = 160;
  static const double _logoSize = 69;
  static const double _logoTranslationX = -8;
  static const double _dayMarginTop = -8;
  static const double _daySize = 34;

  /// Fixed height of the title band: one line at full size (line height 1.0),
  /// so what sits below doesn't move when a long title is shrunk to fit.
  static const double _dayHeight = _daySize;
  static const double _detailsMarginLeft = 2;
  static const double _timeSize = 14;
  static const double _regionSize = 14;
  static const double _squareSize = 9;

  // The degree/season line under the title. Its line height is fixed (not
  // inherited from the theme) and stays below the gap to the time line, so a
  // wrapped line reads as one block. The square sits on the first line's
  // baseline: its 9dp is about a capital's height, so it lines up with the
  // capitals and digits.
  static const double _degreeLineHeight = 1.0;
  static const double _degreeSquareTop = 2.5;

  // Space around the time line: [_timeMarginTop] sets the gap under the
  // degree/season line (wider than that line's own spacing), and
  // [_timeMarginBottom] keeps the region row where it was.
  static const double _timeMarginTop = 2.5;
  static const double _timeMarginBottom = 4;

  /// Region ids and labels, in the native dropdown order
  /// (`left_menu_light_liturgy_dropdown.png`).
  static const List<List<String>> regions = <List<String>>[
    <String>['france', 'France'],
    <String>['belgique', 'Belgique'],
    <String>['luxembourg', 'Luxembourg'],
    <String>['suisse', 'Suisse'],
    <String>['canada', 'Canada'],
    <String>['monaco', 'Monaco'],
    <String>['afrique', 'Afrique'],
    <String>['romain', 'Romain (Autres)'],
  ];

  static String _regionLabel(String? id) {
    for (final r in regions) {
      if (r[0] == id) return r[1];
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color foreground = AelfLectureColors.of(Theme.of(context)).text;
    final bool advancedModeEnabled =
        context.watch<FeatureFlagsState>().advancedModeEnabled;
    final bool showDayFeasts = info.dayFeasts.isNotEmpty;

    return AelfDrawerHeaderBackground(
      minHeight: _minHeight,
      child: Padding(
        padding: const EdgeInsets.only(
          left: _paddingHorizontal,
          right: _paddingHorizontal,
          top: _paddingTop,
          bottom: _paddingBottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _day(context, foreground),
            _logoAndDetails(context, foreground, isDark),
            if (showDayFeasts)
              _dayFeastsList(context, foreground, advancedModeEnabled),
          ],
        ),
      ),
    );
  }

  /// The day's full feast list: a square per celebration's liturgical colour
  /// plus its title, in addition to the retained celebration already
  /// headlined above. In simplified mode, tapping one opens a popup
  /// explaining that choosing among them requires "mode Avancé" — in
  /// advanced mode that popup would make no sense, so the rows are inert
  /// (picking among them there already goes through the office's own
  /// selector, not this static list).
  Widget _dayFeastsList(
      BuildContext context, Color foreground, bool advancedModeEnabled) {
    return Padding(
      padding: const EdgeInsets.only(top: _timeMarginTop),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final feast in info.dayFeasts)
            _dayFeastRow(context, feast, foreground, advancedModeEnabled),
        ],
      ),
    );
  }

  Widget _dayFeastRow(BuildContext context, DayFeastInfo feast,
      Color foreground, bool advancedModeEnabled) {
    final Color? square =
        resolveLiturgicalSquareColor(context, feast.colorName);
    final TextStyle style = TextStyle(
      fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
      fontWeight: FontWeight.w300,
      fontSize: _regionSize,
      color: foreground,
    );
    final Widget row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          if (square != null)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: SizedBox(
                width: _squareSize,
                height: _squareSize,
                child: ColoredBox(color: square),
              ),
            ),
          Expanded(
            child: Text.rich(
              TextSpan(children: _degreeSpans(feast.title, style)),
              textScaler: TextScaler.noScaling,
            ),
          ),
        ],
      ),
    );
    if (advancedModeEnabled) return row;
    return InkWell(onTap: () => _showAdvancedModeNotice(context), child: row);
  }

  void _showAdvancedModeNotice(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: const Text(
            'Pour accéder à ces fêtes, passez l\'application en « mode Avancé » dans les paramètres.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Widget _logoAndDetails(BuildContext context, Color foreground, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Transform.translate(
          offset: const Offset(_logoTranslationX, 0),
          child: SvgPicture.asset(
            _logoAsset,
            width: _logoSize,
            height: _logoSize,
            colorMapper: _AelfLogoColorMapper(isDark: isDark),
          ),
        ),
        const SizedBox(width: _detailsMarginLeft),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if ((info.degree ?? '').isNotEmpty)
                _degree(context, info.degree!, foreground)
              else if ((info.seasonText ?? '').isNotEmpty)
                _degree(context, info.seasonText!, foreground),
              if (info.timeText.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(
                    top: _timeMarginTop,
                    bottom: _timeMarginBottom,
                  ),
                  child:
                      _lightText(context, info.timeText, _timeSize, foreground),
                ),
              if (onRegionTap != null || onRegionSelected != null)
                _regionSelector(context, foreground),
            ],
          ),
        ),
      ],
    );
  }

  Widget _day(BuildContext context, Color foreground) {
    final String text = info.isLoading
        ? 'Chargement…'
        : info.isError
            ? 'Erreur'
            : (info.day ?? '');
    final TextStyle style = TextStyle(
      fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
      fontWeight: FontWeight.w500,
      fontSize: _daySize,
      height: 1.0,
      color: foreground,
    );
    // autoSize, gravity bottom: shrink to fit one line, aligned to the
    // bottom-left of a fixed-height band (kept even when there's no title).
    return Transform.translate(
      offset: const Offset(0, _dayMarginTop),
      child: SizedBox(
        height: _dayHeight,
        width: double.infinity,
        child: text.isEmpty
            ? null
            : FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: Text.rich(
                  TextSpan(children: _daySpans(text, style)),
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                ),
              ),
      ),
    );
  }

  Widget _regionSelector(BuildContext context, Color foreground) {
    final String label = regionLabel ?? _regionLabel(selectedRegion);
    final Widget row = Row(
      children: <Widget>[
        Expanded(child: _lightText(context, label, _regionSize, foreground)),
        Icon(Icons.arrow_drop_down, color: foreground, size: 24),
      ],
    );

    // Offline: a custom picker (the location sheet).
    if (onRegionTap != null) {
      return InkWell(onTap: onRegionTap, child: row);
    }

    // Online: the built-in 8-region popup.
    return PopupMenuButton<String>(
      initialValue: selectedRegion,
      tooltip: 'Choisir la région',
      padding: EdgeInsets.zero,
      onSelected: onRegionSelected,
      itemBuilder: (context) => regions
          .map((r) => PopupMenuItem<String>(
                value: r[0],
                child: Text(r[1]),
              ))
          .toList(),
      child: row,
    );
  }

  Widget _lightText(
      BuildContext context, String text, double size, Color color) {
    return Text(
      text,
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
        fontWeight: FontWeight.w300,
        fontSize: size,
        color: color,
      ),
    );
  }

  /// Splits the day title into spans: small caps for the lower-case runs
  /// (as [smallCapsSpan] alone would do), except each `^suffix` of an
  /// ordinal ("I^er") — kept as plain text, raised as a superscript sitting
  /// on the title's baseline, as in [_degreeSpans].
  static List<InlineSpan> _daySpans(String text, TextStyle style) {
    final double size = style.fontSize ?? _daySize;
    final TextStyle superscriptStyle =
        style.copyWith(fontSize: size * 0.65, height: 1.0);
    final spans = <InlineSpan>[];
    int last = 0;
    for (final m in _superscriptPattern.allMatches(text)) {
      if (m.start > last) {
        spans.add(
            smallCapsSpan(text.substring(last, m.start), style, ratio: 0.7));
      }
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: Transform.translate(
          offset: Offset(0, -size * 0.4),
          child: Text(
            m.group(1)!,
            textScaler: TextScaler.noScaling,
            style: superscriptStyle,
          ),
        ),
      ));
      last = m.end;
    }
    if (last < text.length) {
      spans.add(smallCapsSpan(text.substring(last), style, ratio: 0.7));
    }
    return spans;
  }

  /// Splits text into spans, rendering each `^suffix` of an ordinal
  /// ("27^e", "1^re") as a superscript sitting on the line's baseline,
  /// in whatever style (italic or not) [style] carries. Used for the
  /// degree line and, since titles carry the same `^` markup (e.g.
  /// "Saint Martin I^er"), for the simplified-mode day feast list too.
  static List<InlineSpan> _degreeSpans(String text, TextStyle style) {
    final double size = style.fontSize ?? _regionSize;
    final TextStyle superscriptStyle = style.copyWith(
      fontSize: size * 0.65,
      height: 1.0,
    );
    final spans = <InlineSpan>[];
    int last = 0;
    for (final m in _superscriptPattern.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start), style: style));
      }
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: Transform.translate(
          offset: Offset(0, -size * 0.4),
          child: Padding(
            // Leaves room for the slant of the preceding italic digit.
            padding: EdgeInsets.only(left: size * 0.1),
            child: Text(
              m.group(1)!,
              textScaler: TextScaler.noScaling,
              style: superscriptStyle,
            ),
          ),
        ),
      ));
      last = m.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last), style: style));
    }
    return spans;
  }

  static final RegExp _superscriptPattern = RegExp(r'\^([a-zéèêàâîïôûù]+)');

  /// The primary celebration's own degree or season/week line, right under
  /// the title, in a light italic. Wraps onto a second line rather than
  /// overflowing when it's long (e.g. "25^e semaine du Temps Ordinaire").
  /// Carries the liturgical-colour square.
  Widget _degree(BuildContext context, String text, Color color) {
    final style = TextStyle(
      fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
      fontWeight: FontWeight.w300,
      fontStyle: FontStyle.italic,
      fontSize: _regionSize,
      color: color,
      height: _degreeLineHeight,
      leadingDistribution: TextLeadingDistribution.even,
    );
    final Widget label = Text.rich(
      TextSpan(children: _degreeSpans(text, style)),
      textScaler: TextScaler.noScaling,
    );
    final Color? square = info.squareColor(context);
    if (square == null) return label;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(right: 6, top: _degreeSquareTop),
          child: SizedBox(
            width: _squareSize,
            height: _squareSize,
            child: ColoredBox(color: square),
          ),
        ),
        Flexible(child: label),
      ],
    );
  }
}

/// Remaps the two placeholder fills in `aelf_logo.svg` to the theme colours,
/// matching native `aelf_logo_light.xml` / `aelf_logo_dark.xml`:
/// the red stroke (`#BF252A`) and the "A" glyph (`#000000`).
class _AelfLogoColorMapper extends ColorMapper {
  const _AelfLogoColorMapper({required this.isDark});

  final bool isDark;

  static const Color _sourceRed = Color(0xFFBF252A);
  static const Color _sourceGlyph = Color(0xFF000000);

  // flutter_svg keys its loader on the mapper: it reloads and re-parses the
  // asset whenever a rebuild hands it a mapper that isn't ==. A new instance
  // is built each time, so equality has to be by value.
  @override
  bool operator ==(Object other) =>
      other is _AelfLogoColorMapper && other.isDark == isDark;

  @override
  int get hashCode => Object.hash(_AelfLogoColorMapper, isDark);

  @override
  Color substitute(
      String? id, String elementName, String attributeName, Color color) {
    if (color == _sourceRed) {
      return isDark ? const Color(0xFFD7464E) : const Color(0xFFBF252A);
    }
    if (color == _sourceGlyph) {
      return isDark ? const Color(0xFF4D4D4D) : const Color(0xFF000000);
    }
    return color;
  }
}
