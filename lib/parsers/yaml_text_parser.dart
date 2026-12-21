import 'package:aelf_flutter/app_screens/liturgy_formatter.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/utils/bible_reference_fetcher.dart';
import 'package:aelf_flutter/utils/theme_provider.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/antiphon_marker_icon.dart';
import 'package:aelf_flutter/widgets/reading_margin.dart';

class YamlTextSegment {
  final String text;
  final bool isItalic;
  final bool isRubric;
  final bool isSuperscript;

  /// The opening letter of a reading, drawn red and larger.
  final bool isInitial;

  /// A biblical reference written `((Jr 4, 4))` after a quotation: [text]
  /// holds the reference alone, drawn as a small Bible icon opening it.
  final bool isReference;

  YamlTextSegment({
    required this.text,
    this.isItalic = false,
    this.isRubric = false,
    this.isSuperscript = false,
    this.isInitial = false,
    this.isReference = false,
  });
}

/// The verses a text has already given a reference for, so that a quotation
/// repeated or continued further down does not get its icon again.
class _CitedVerses {
  static final RegExp _referenceRegExp =
      RegExp(r'^(\S+)\s+(\d+[A-Za-z]?),\s*(.+)$');
  static final RegExp _versesRegExp = RegExp(r'^(\d+)[a-z]?(?:-(\d+)[a-z]?)?$');

  final Map<String, Set<int>> _byChapter = {};
  final Set<String> _unparsed = {};

  /// Records [reference]; false when every verse it names was already cited
  /// in this text. A reference in an unknown notation is only compared
  /// letter for letter.
  bool addsVerse(String reference) {
    final verses = _versesOf(reference);
    if (verses == null) return _unparsed.add(reference);
    return verses.$2.fold<bool>(
        false,
        (added, verse) =>
            (_byChapter[verses.$1] ??= <int>{}).add(verse) || added);
  }

  /// The chapter ("Ez 34") and verse numbers of e.g. "Ez 34, 13-14.16".
  static (String, Set<int>)? _versesOf(String reference) {
    final match = _referenceRegExp.firstMatch(reference.trim());
    if (match == null) return null;
    final verses = <int>{};
    for (final part in match.group(3)!.split(RegExp(r'[.;]'))) {
      final range = _versesRegExp.firstMatch(part.trim());
      if (range == null) return null;
      final first = int.parse(range.group(1)!);
      final last = int.parse(range.group(2) ?? range.group(1)!);
      if (last < first || last - first > 200) return null;
      for (var verse = first; verse <= last; verse++) {
        verses.add(verse);
      }
    }
    return ('${match.group(1)} ${match.group(2)}', verses);
  }
}

class YamlTextLine {
  final List<YamlTextSegment> segments;
  final int indentLevel;
  final String? leadingSymbol;

  YamlTextLine({
    required this.segments,
    this.indentLevel = 0,
    this.leadingSymbol,
  });
}

class YamlTextParagraph {
  final List<YamlTextLine> lines;

  YamlTextParagraph({required this.lines});
}

class YamlTextParser {
  static final RegExp _paragraphRegExp = RegExp(r'\n\s*\n');
  // A biblical reference `((Jr 4, 4))`, with the space that sets it apart
  // from the quotation it follows.
  static const String _referencePattern = r'\s*\(\(([^()]+)\)\)';
  static final RegExp _lineRegExp = RegExp(r'(§R)|(§E)|(%)|'
      r'(\^([a-zA-Z0-9éèêâàîïôûù]+))|'
      '($_referencePattern)|'
      '((?:(?!$_referencePattern)[^%^§])+)');

  // Liturgical marks rendered through the LiturgicalSymbols font. R/ and V/
  // are pre-substituted to these codepoints by _applyTypography; a number
  // right after R/ (R/1, R/2...) is kept and drawn as a subscript by
  // symbolSpan. '*' and '+' are translated at render time via glyphFor
  // since they stay literal in the source text.
  static const String responseGlyph = '\u{E000}'; // R/
  static const String versicleGlyph = '\u{E002}'; // V/
  // Sans-serif R/ and V/, swapped in at render time for the modern display.
  static const String responseSansGlyph = '\u{E010}'; // R/
  static const String versicleSansGlyph = '\u{E012}'; // V/
  static const String starGlyph = '\u{E00E}'; // *
  static const String daggerGlyph = '\u{E00D}'; // +
  static const String outlinedCrossGlyph =
      '\u{E00F}'; // hand-drawn cross, e.g. before the Gospel announcement

  /// R/ glyph with its optional subscript number.
  static const String responsePattern = '$responseGlyph[0-9]*';

  static final RegExp _symbolRegex =
      RegExp('($responsePattern|$versicleGlyph|\\+|/|\\*)');
  static final RegExp _leadingSymbolRegex =
      RegExp('^($responsePattern|$versicleGlyph|\\*)\\s*');

  /// Glyph drawing [symbol]; R/ and V/ get their sans-serif form outside
  /// the [classic] display.
  static String glyphFor(String symbol, {bool classic = true}) {
    if (symbol == '*') return starGlyph;
    if (symbol == '+') return daggerGlyph;
    if (!classic && symbol == responseGlyph) return responseSansGlyph;
    if (!classic && symbol == versicleGlyph) return versicleSansGlyph;
    return symbol;
  }

  /// Span for a liturgical symbol drawn with [glyphStyle]: a number following
  /// R/ (R/1, R/2...) is drawn as a subscript, like the A/ antiphon markers.
  static InlineSpan symbolSpan(String symbol, TextStyle glyphStyle,
      {required bool classic}) {
    if (!symbol.startsWith(responseGlyph) ||
        symbol.length == responseGlyph.length) {
      return TextSpan(
          text: glyphFor(symbol, classic: classic), style: glyphStyle);
    }
    return TextSpan(
        text: glyphFor(responseGlyph, classic: classic),
        style: glyphStyle,
        children: [
          glyphSubscript(symbol.substring(responseGlyph.length),
              glyphStyle.fontSize ?? 14.0, glyphStyle.color,
              classic: classic),
        ]);
  }

  static final RegExp _letterRegex = RegExp(r'\p{L}', unicode: true);

  /// Marks the first letter of [paragraphs] as the opening initial of a
  /// reading. Lines that come before the text itself are skipped: a line
  /// holding a rubric (e.g. "(Stance)"), and a leading source in italic
  /// parentheses (`%(…)%`, possibly over several lines). In the chosen line,
  /// verse numbers are skipped and leading punctuation such as an opening
  /// quote keeps its normal size. Returns [paragraphs] unchanged when that
  /// line has no letter.
  static List<YamlTextParagraph> withInitialLetter(
      List<YamlTextParagraph> paragraphs) {
    var inSource = false;
    var first = true;
    for (var p = 0; p < paragraphs.length; p++) {
      final lines = paragraphs[p].lines;
      for (var l = 0; l < lines.length; l++) {
        final segments = lines[l].segments;
        final visible = segments
            .where((s) =>
                !s.isSuperscript && !s.isReference && s.text.trim().isNotEmpty)
            .toList();
        if (visible.isEmpty) continue;
        if (segments.any((s) => s.isRubric)) continue;
        if (first) {
          first = false;
          inSource = visible.first.isItalic &&
              visible.first.text.trimLeft().startsWith('(');
        }
        if (inSource) {
          if (visible.every((s) => s.isItalic)) continue;
          inSource = false;
        }
        // On a line that closes the source, the text starts after it.
        final skipItalic = visible.first.isItalic &&
            visible.first.text.trimLeft().startsWith('(');
        final marked = _markInitial(lines[l], skipItalic: skipItalic);
        if (marked == null) return paragraphs;
        return [
          ...paragraphs.sublist(0, p),
          YamlTextParagraph(lines: [
            ...lines.sublist(0, l),
            marked,
            ...lines.sublist(l + 1),
          ]),
          ...paragraphs.sublist(p + 1),
        ];
      }
    }
    return paragraphs;
  }

  /// [line] with its first letter split off into an initial segment, or
  /// null when it has none. With [skipItalic], letters in italic runs (a
  /// source closing on this line) are passed over.
  static YamlTextLine? _markInitial(YamlTextLine line,
      {bool skipItalic = false}) {
    final segments = line.segments;
    for (var i = 0; i < segments.length; i++) {
      final segment = segments[i];
      if (segment.isRubric || segment.isSuperscript || segment.isReference) {
        continue;
      }
      if (skipItalic && segment.isItalic) continue;
      final match = _letterRegex.firstMatch(segment.text);
      if (match == null) continue;

      YamlTextSegment part(String text, {bool isInitial = false}) =>
          YamlTextSegment(
              text: text, isItalic: segment.isItalic, isInitial: isInitial);
      return YamlTextLine(
        segments: [
          ...segments.sublist(0, i),
          if (match.start > 0) part(segment.text.substring(0, match.start)),
          part(match.group(0)!, isInitial: true),
          if (match.end < segment.text.length)
            part(segment.text.substring(match.end)),
          ...segments.sublist(i + 1),
        ],
        indentLevel: line.indentLevel,
        leadingSymbol: line.leadingSymbol,
      );
    }
    return null;
  }

  /// With [inTextSymbol], a symbol starting a line (e.g. R/ in an antiphon)
  /// stays inline in the text instead of moving to the leading symbol column.
  static List<YamlTextParagraph> parseText(String content,
      {bool inTextSymbol = false}) {
    if (content.isEmpty) return [];

    // Shared by the whole text: a reference is given once per verse quoted.
    final citedVerses = _CitedVerses();
    return content
        .split(_paragraphRegExp)
        .where((p) => p.trim().isNotEmpty)
        .map((p) => YamlTextParagraph(
            lines: _parseParagraph(p, citedVerses, inTextSymbol: inTextSymbol)))
        .toList();
  }

  static List<YamlTextLine> _parseParagraph(
      String paragraphText, _CitedVerses citedVerses,
      {bool inTextSymbol = false}) {
    String processed = _applyTypography(paragraphText)
        .replaceAll('[rubric]', '§R')
        .replaceAll('[/rubric]', '§E');

    final rawLines = processed.split('\n');
    List<YamlTextLine> parsedLines = [];
    bool isCurrentlyItalic = false;
    bool isCurrentlyRubric = false;

    for (var rawLine in rawLines) {
      if (rawLine.trim().isEmpty && rawLines.length > 1) continue;

      int indentLevel = 0;
      String lineToParse = rawLine.trimLeft();
      while (lineToParse.startsWith('>')) {
        indentLevel++;
        lineToParse = lineToParse.substring(1).trimLeft();
      }
      if (indentLevel == 0) lineToParse = rawLine;

      final leadingMatch =
          inTextSymbol ? null : _leadingSymbolRegex.firstMatch(lineToParse);
      final String? leadingSymbol = leadingMatch?.group(1);
      if (leadingSymbol != null) {
        lineToParse = lineToParse.substring(leadingMatch!.end);
      }

      final matches = _lineRegExp.allMatches(lineToParse);
      List<YamlTextSegment> segments = [];

      for (final match in matches) {
        if (match.group(1) != null) {
          isCurrentlyRubric = true;
        } else if (match.group(2) != null) {
          isCurrentlyRubric = false;
        } else if (match.group(3) != null) {
          isCurrentlyItalic = !isCurrentlyItalic;
        } else if (match.group(4) != null) {
          segments.add(YamlTextSegment(
            text: match.group(5)!,
            isSuperscript: true,
            isItalic: isCurrentlyItalic,
            isRubric: isCurrentlyRubric,
          ));
        } else if (match.group(6) != null) {
          final reference = match.group(7)!.trim();
          if (citedVerses.addsVerse(reference)) {
            segments.add(YamlTextSegment(text: reference, isReference: true));
          }
        } else if (match.group(8) != null) {
          String text = match.group(8)!;
          if (text.isNotEmpty) {
            segments.add(YamlTextSegment(
              text: text,
              isItalic: isCurrentlyItalic,
              isRubric: isCurrentlyRubric,
            ));
          }
        }
      }
      parsedLines.add(YamlTextLine(
          segments: segments,
          indentLevel: indentLevel,
          leadingSymbol: leadingSymbol));
    }
    return parsedLines;
  }

  static String _applyTypography(String text) {
    return text
        .replaceAll('R/', responseGlyph)
        .replaceAll('V/', versicleGlyph)
        .replaceAll(' :', ' :')
        .replaceAll(' !', ' !')
        .replaceAll(' ?', ' ?')
        .replaceAll(' ;', ' ;')
        .replaceAll("'", '’');
  }
}

/// Size of a reading's opening letter relative to its text.
const double initialLetterScale = 1.6;

class YamlTextWidget extends StatelessWidget {
  final List<YamlTextParagraph> paragraphs;
  final TextStyle? textStyle;
  final double paragraphSpacing;
  final TextAlign textAlign;
  final Color? redColor;
  final bool useSymbolColumn;
  final double rightIndentMultiplier;

  const YamlTextWidget({
    super.key,
    required this.paragraphs,
    this.textStyle,
    this.paragraphSpacing = 12.0,
    this.textAlign = TextAlign.left,
    this.redColor,
    this.useSymbolColumn = false,
    this.rightIndentMultiplier = 1.5,
  });

  @override
  Widget build(BuildContext context) {
    final Color effectiveRed =
        redColor ?? Theme.of(context).colorScheme.secondary;
    final classic = context.watch<ThemeNotifier>().classicDisplay;
    final rawBaseStyle = textStyle ??
        DefaultTextStyle.of(context)
            .style
            .copyWith(fontSize: 16.0, height: 1.2);
    // Sans-serif (system) display reads 1pt smaller than the serif one, at
    // every size used throughout the app (title, body, footer...).
    final baseStyle = classic
        ? rawBaseStyle
        : rawBaseStyle.copyWith(
            fontSize: (rawBaseStyle.fontSize ?? 16.0) - 1.0);

    final indentScale = indentScaleForWidth(MediaQuery.sizeOf(context).width);
    final hasAnyLeadingSymbol =
        paragraphs.any((p) => p.lines.any((l) => l.leadingSymbol != null));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < paragraphs.length; i++)
          Padding(
            padding: EdgeInsets.only(
              bottom: i < paragraphs.length - 1 ? paragraphSpacing : 0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: paragraphs[i]
                  .lines
                  .map((l) => _buildLine(l, baseStyle, effectiveRed, classic,
                      useSymbolColumn || hasAnyLeadingSymbol, indentScale))
                  .toList(),
            ),
          ),
      ],
    );
  }

  Widget _buildLine(
      YamlTextLine line, TextStyle baseStyle, Color redColor, bool classic,
      [bool effectiveSymbolColumn = false, double indentScale = 1.0]) {
    final spans = <InlineSpan>[];

    for (int i = 0; i < line.segments.length; i++) {
      final segment = line.segments[i];

      if (segment.isReference) {
        spans.add(_buildReferenceSpan(segment.text, baseStyle, redColor));
        continue;
      }

      if (i + 1 < line.segments.length && line.segments[i + 1].isSuperscript) {
        final nextSegment = line.segments[i + 1];
        final currentText = segment.text;
        final lastSpaceIdx = currentText.lastIndexOf(' ');

        if (lastSpaceIdx != -1) {
          spans.add(_buildTextSpan(
            YamlTextSegment(
                text: currentText.substring(0, lastSpaceIdx + 1),
                isItalic: segment.isItalic,
                isRubric: segment.isRubric,
                isInitial: segment.isInitial),
            baseStyle,
            redColor,
            classic,
          ));
          spans.add(_createNonBreakingSuperscript(
            currentText.substring(lastSpaceIdx + 1),
            segment,
            nextSegment,
            baseStyle,
            redColor,
            classic,
          ));
        } else {
          spans.add(_createNonBreakingSuperscript(
              currentText, segment, nextSegment, baseStyle, redColor, classic));
        }
        i++;
        continue;
      }

      spans.add(segment.isSuperscript
          ? _buildSuperscriptSpan(segment, baseStyle, redColor)
          : _buildTextSpan(segment, baseStyle, redColor, classic));
    }

    final textWidget = Container(
      width: double.infinity,
      padding: EdgeInsets.only(
          left: (baseStyle.fontSize ?? 16.0) *
              rightIndentMultiplier *
              indentScale *
              line.indentLevel),
      child: Text.rich(
        TextSpan(children: spans),
        textAlign: textAlign,
        // Liturgical-symbol glyphs (R/, V/, *, +) come from a font with
        // taller vertical metrics than the body font; without a strut,
        // Flutter sizes the line box from those metrics and only lines
        // containing these symbols end up with a bigger interligne.
        strutStyle: StrutStyle(
          fontSize: baseStyle.fontSize ?? 16.0,
          height: baseStyle.height ?? 1.2,
          forceStrutHeight: true,
        ),
      ),
    );

    if (!effectiveSymbolColumn) return textWidget;

    final symbolColWidth = 10.0 + (baseStyle.fontSize ?? verseFontSize);
    final symbol = line.leadingSymbol;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        SizedBox(
          width: symbolColWidth,
          child: symbol != null
              ? Text.rich(
                  YamlTextParser.symbolSpan(
                    symbol,
                    baseStyle.copyWith(
                      color: redColor,
                      fontFamily: 'LiturgicalSymbols',
                      fontWeight: FontWeight.normal,
                      fontSize: (baseStyle.fontSize ?? 16.0) * 0.85,
                    ),
                    classic: classic,
                  ),
                  textAlign: TextAlign.center,
                )
              : null,
        ),
        Expanded(child: textWidget),
      ],
    );
  }

  WidgetSpan _createNonBreakingSuperscript(String word, YamlTextSegment wordSeg,
      YamlTextSegment superSeg, TextStyle base, Color red, bool classic) {
    return WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: Text.rich(
        TextSpan(children: [
          _buildTextSpan(
              YamlTextSegment(
                  text: word,
                  isItalic: wordSeg.isItalic,
                  isRubric: wordSeg.isRubric,
                  isInitial: wordSeg.isInitial),
              base,
              red,
              classic),
          _buildSuperscriptSpan(superSeg, base, red),
        ]),
        textWidthBasis: TextWidthBasis.longestLine,
        softWrap: false,
      ),
    );
  }

  InlineSpan _buildTextSpan(YamlTextSegment segment, TextStyle baseStyle,
      Color redColor, bool classic) {
    final subSpans = <InlineSpan>[];
    final parts = segment.text.split(YamlTextParser._symbolRegex);
    final matches =
        YamlTextParser._symbolRegex.allMatches(segment.text).toList();

    for (int i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) {
        subSpans.add(TextSpan(
          text: parts[i],
          style: _getSegmentStyle(segment, baseStyle, redColor),
        ));
      }
      if (i < matches.length) {
        final rawSymbol = matches[i].group(0)!;
        if (rawSymbol == '/') {
          // Literal repeat-marker slash in responsory text, not a font glyph.
          subSpans.add(TextSpan(
            text: rawSymbol,
            style: _getSegmentStyle(segment, baseStyle, redColor)
                .copyWith(color: redColor),
          ));
        } else if (rawSymbol == '*' || rawSymbol == '+') {
          // Mediant/flex marks hang above the baseline rather than sitting
          // on it. The font's own ascent leaves a lot of headroom above
          // these glyphs, so PlaceholderAlignment.top ends up putting them
          // near the bottom of the line instead — anchor to the baseline.
          subSpans.add(WidgetSpan(
            alignment: PlaceholderAlignment.aboveBaseline,
            baseline: TextBaseline.alphabetic,
            child: Text(
              YamlTextParser.glyphFor(rawSymbol),
              style: _getSegmentStyle(segment, baseStyle, redColor).copyWith(
                color: redColor,
                fontFamily: 'LiturgicalSymbols',
                fontWeight: FontWeight.normal,
                fontSize: (baseStyle.fontSize ?? 16.0) * 0.85,
              ),
            ),
          ));
        } else {
          // R/ and V/ stay upright even inside italic text (e.g. antiphons).
          subSpans.add(YamlTextParser.symbolSpan(
            rawSymbol,
            _getSegmentStyle(segment, baseStyle, redColor).copyWith(
              color: redColor,
              fontFamily: 'LiturgicalSymbols',
              fontWeight: FontWeight.normal,
              fontStyle: FontStyle.normal,
              fontSize: (baseStyle.fontSize ?? 16.0) * 0.85,
            ),
            classic: classic,
          ));
        }
      }
    }
    return TextSpan(children: subSpans);
  }

  /// The small Bible icon standing for a quotation's [reference]: a tap
  /// opens it in the Bible, a long press (or the pointer) names it.
  InlineSpan _buildReferenceSpan(
      String reference, TextStyle baseStyle, Color redColor) {
    final fontSize = baseStyle.fontSize ?? 16.0;
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Builder(
        builder: (context) => Tooltip(
          message: reference,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => refButtonPressed(reference, context),
            child: Padding(
              padding: EdgeInsets.only(left: fontSize * 0.2),
              child: Icon(Icons.menu_book,
                  size: fontSize * 0.8,
                  color: redColor,
                  semanticLabel: reference),
            ),
          ),
        ),
      ),
    );
  }

  InlineSpan _buildSuperscriptSpan(
      YamlTextSegment segment, TextStyle baseStyle, Color redColor) {
    return WidgetSpan(
      alignment: PlaceholderAlignment.top,
      child: Transform.translate(
        offset: Offset(0, -(baseStyle.fontSize ?? 16.0) * 0.45),
        child: Text(
          segment.text,
          // Fixed: Restored textWidthBasis for correct sizing inside WidgetSpan
          textWidthBasis: TextWidthBasis.longestLine,
          style: _getSegmentStyle(segment, baseStyle, redColor).copyWith(
            fontSize: (baseStyle.fontSize ?? 16.0) * 0.65,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  TextStyle _getSegmentStyle(
      YamlTextSegment segment, TextStyle base, Color red) {
    if (segment.isRubric) {
      return base.copyWith(
          color: red,
          fontStyle: FontStyle.italic,
          fontSize: (base.fontSize ?? 16.0) - 3.0);
    }
    final style =
        segment.isItalic ? base.copyWith(fontStyle: FontStyle.italic) : base;
    // The line's strut keeps the larger initial from pushing lines apart.
    return segment.isInitial
        ? style.copyWith(
            color: red, fontSize: (base.fontSize ?? 16.0) * initialLetterScale)
        : style;
  }
}

class YamlTextFromString extends StatefulWidget {
  final String content;
  final TextStyle? textStyle;
  final TextAlign textAlign;
  final double paragraphSpacing;
  final bool useSymbolColumn;
  final double rightIndentMultiplier;

  /// Draws the text's first letter red and larger, as the opening of a
  /// reading.
  final bool initialLetter;

  const YamlTextFromString(
    this.content, {
    super.key,
    this.textStyle,
    this.textAlign = TextAlign.left,
    this.paragraphSpacing = 12.0,
    this.useSymbolColumn = false,
    this.rightIndentMultiplier = 1.5,
    this.initialLetter = false,
  });

  @override
  State<YamlTextFromString> createState() => _YamlTextFromStringState();
}

class _YamlTextFromStringState extends State<YamlTextFromString> {
  late List<YamlTextParagraph> _parsedParagraphs;

  @override
  void initState() {
    super.initState();
    _parseContent();
  }

  @override
  void didUpdateWidget(YamlTextFromString oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content != widget.content ||
        oldWidget.initialLetter != widget.initialLetter) {
      _parseContent();
    }
  }

  void _parseContent() {
    final paragraphs = YamlTextParser.parseText(widget.content);
    _parsedParagraphs = widget.initialLetter
        ? YamlTextParser.withInitialLetter(paragraphs)
        : paragraphs;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<CurrentZoom>(
      builder: (context, currentZoom, _) {
        final zoom = currentZoom.value;
        return YamlTextWidget(
          paragraphs: _parsedParagraphs,
          textStyle: widget.textStyle ??
              TextStyle(fontSize: 16.0 * zoom / 100, height: 1.2),
          textAlign: widget.textAlign,
          paragraphSpacing: widget.paragraphSpacing * zoom / 100,
          redColor: Theme.of(context).colorScheme.secondary,
          useSymbolColumn: widget.useSymbolColumn,
          rightIndentMultiplier: widget.rightIndentMultiplier,
        );
      },
    );
  }
}
