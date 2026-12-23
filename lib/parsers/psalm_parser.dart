import 'package:aelf_flutter/utils/divine_name.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/utils/theme_provider.dart';
import 'package:aelf_flutter/app_screens/liturgy_formatter.dart';
import 'package:aelf_flutter/widgets/bible_verse_id.dart';
import 'package:aelf_flutter/widgets/verse_id_placeholder.dart';
import 'package:aelf_flutter/parsers/yaml_text_parser.dart';
import 'package:aelf_flutter/widgets/reading_margin.dart';

/// ============================================
/// PSALM-SPECIFIC CONFIGURATION
/// ============================================
class PsalmConfig {
  static const double paragraphSpacing = 12.0;
  static const double lineSpacing = 1.2;
  static const double textSize = 16.0;
}

/// ============================================
/// DATA MODELS
/// ============================================

class TextSegment {
  final String text;
  final bool isUnderlined;
  final bool isItalic;
  final bool hasRightIndent;

  TextSegment({
    required this.text,
    this.isUnderlined = false,
    this.isItalic = false,
    this.hasRightIndent = false,
  });
}

class TextLine {
  final List<TextSegment> segments;
  final int indentLevel;
  TextLine({required this.segments, this.indentLevel = 0});
}

class Verse {
  final String? number;
  final List<TextLine> lines;
  Verse({this.number, required this.lines});
}

class PsalmParagraph {
  final List<Verse> verses;
  PsalmParagraph({required this.verses});
}

/// ============================================
/// PSALM PARSER
/// ============================================

class PsalmParser {
  static List<PsalmParagraph> parseContent(String content) {
    final paragraphs = <PsalmParagraph>[];
    String? currentVerseNumber;
    List<TextLine> currentLines = [];
    List<Verse> currentParagraphVerses = [];

    final lines = content.split('\n');

    for (var line in lines) {
      if (line.trim().isEmpty) {
        if (currentLines.isNotEmpty) {
          currentParagraphVerses.add(Verse(
              number: currentVerseNumber, lines: List.from(currentLines)));
          currentLines.clear();
        }
        if (currentParagraphVerses.isNotEmpty) {
          paragraphs
              .add(PsalmParagraph(verses: List.from(currentParagraphVerses)));
          currentParagraphVerses.clear();
        }
        currentVerseNumber = null;
        continue;
      }

      final verseMatch = RegExp(r'^\{([^}]+)\}').firstMatch(line);
      if (verseMatch != null) {
        if (currentLines.isNotEmpty) {
          currentParagraphVerses.add(Verse(
              number: currentVerseNumber, lines: List.from(currentLines)));
          currentLines.clear();
        }
        currentVerseNumber = verseMatch.group(1)!;
        line = line.substring(verseMatch.end);
      }

      if (line.trim().isNotEmpty) {
        currentLines.add(_parseLine(line));
      }
    }

    if (currentLines.isNotEmpty) {
      currentParagraphVerses
          .add(Verse(number: currentVerseNumber, lines: currentLines));
    }
    if (currentParagraphVerses.isNotEmpty) {
      paragraphs.add(PsalmParagraph(verses: currentParagraphVerses));
    }

    return paragraphs;
  }

  static TextLine _parseLine(String line) {
    final segments = <TextSegment>[];
    int indentLevel = 0;

    String trimmed = line.trimLeft();
    while (trimmed.startsWith('>')) {
      indentLevel++;
      trimmed = trimmed.substring(1).trimLeft();
    }
    line = trimmed;

    // _text_ for underline, %text% for italic, * displayed as liturgical symbol
    final regex = RegExp(r'(_|%|\*\*)(.*?)\1|(\*)|([^_*%]+)');
    final matches = regex.allMatches(line);

    for (var match in matches) {
      String? delimiter = match.group(1);
      String? content = match.group(2) ?? match.group(4);
      String? loneStar = match.group(3);

      if (loneStar != null) {
        segments.add(TextSegment(text: '*', hasRightIndent: indentLevel > 0));
      } else if (content != null && content.isNotEmpty) {
        segments.add(TextSegment(
          text: content,
          isUnderlined: delimiter == '_',
          isItalic: delimiter == '**' || delimiter == '%',
          hasRightIndent: indentLevel > 0,
        ));
      }
    }

    return TextLine(segments: segments, indentLevel: indentLevel);
  }
}

/// ============================================
/// UI WIDGETS
/// ============================================

class PsalmWidget extends StatelessWidget {
  final List<PsalmParagraph> paragraphs;
  final TextStyle? verseStyle;
  final Color symbolColor;
  final double zoom;
  final TextDirection? textDirection;

  const PsalmWidget({
    super.key,
    required this.paragraphs,
    required this.symbolColor,
    this.verseStyle,
    this.zoom = 100.0,
    this.textDirection,
  });

  @override
  Widget build(BuildContext context) {
    final scale = zoom / 100;
    final classic = context.watch<ThemeNotifier>().classicDisplay;
    final paragraphSpacing = PsalmConfig.paragraphSpacing * scale;
    final indentScale = indentScaleForWidth(MediaQuery.sizeOf(context).width);

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: paragraphs.asMap().entries.map((entry) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: entry.key < paragraphs.length - 1 ? paragraphSpacing : 0,
          ),
          child: _buildParagraph(entry.value, classic, indentScale),
        );
      }).toList(),
    );

    final direction = textDirection;
    return direction == null
        ? column
        : Directionality(textDirection: direction, child: column);
  }

  Widget _buildParagraph(
      PsalmParagraph paragraph, bool classic, double indentScale) {
    final List<Widget> lineWidgets = [];

    for (var verse in paragraph.verses) {
      for (int i = 0; i < verse.lines.length; i++) {
        final isFirstLine = i == 0;
        // Lead each line with the shared verse-id column so psalm verse
        // numbers align with the BibleVerseId column used app-wide. Lines
        // without a number (continuation lines, numberless verses) use the
        // matching-width placeholder.
        final Widget leading = isFirstLine && verse.number != null
            ? BibleVerseId(
                id: verse.number!,
                fontSize: verseFontSize * zoom / 100,
              )
            : verseIdPlaceholder(zoom: zoom);
        lineWidgets.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading,
              // Reserve the same fixed 15px right gap as LiturgyRow so verse
              // text lines up with antiphons/titles/refs on the right edge.
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: 15),
                  child: _buildLineText(verse.lines[i], classic, indentScale),
                ),
              ),
            ],
          ),
        );
      }
    }
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: lineWidgets);
  }

  static const _omissionMarker = r'\[\d+(?:–\d+)?\]';

  Widget _buildLineText(TextLine line, bool classic, double indentScale) {
    final spans = <InlineSpan>[];
    final baseStyle = verseStyle ??
        const TextStyle(
            fontSize: PsalmConfig.textSize, height: PsalmConfig.lineSpacing);
    final symbolRegex = RegExp(
        '(${YamlTextParser.responsePattern}|${YamlTextParser.versicleGlyph}|'
        '\\*|\\+|$_omissionMarker|\\[|\\])');

    for (var segment in line.segments) {
      final text = segment.text
          .replaceAll('R/', YamlTextParser.responseGlyph)
          .replaceAll('V/', YamlTextParser.versicleGlyph)
          .replaceAll('&nbsp;', ' ')
          .replaceAll(' :', ' :')
          .replaceAll(' !', ' !')
          .replaceAll(' ?', ' ?')
          .replaceAll(' ;', ' ;')
          .replaceAll(' *', ' *')
          .replaceAll(' +', ' +')
          .replaceAll("'", '’');

      final style = baseStyle.copyWith(
        decoration: segment.isUnderlined ? TextDecoration.underline : null,
        fontStyle: segment.isItalic ? FontStyle.italic : null,
      );

      // Optimized symbol rendering using splitMapJoin
      text.splitMapJoin(
        symbolRegex,
        onMatch: (m) {
          final match = m.group(0)!;
          // "[6–9]", left by the engine in place of omitted verses, reads
          // as verse numbers: same colour and size as the left column.
          if (match.length > 1 && match.startsWith('[')) {
            spans.add(TextSpan(
                text: match,
                style: style.copyWith(
                    color: symbolColor,
                    fontSize:
                        verseFontSize * zoom / 100 * verseIdFontSizeFactor)));
            return '';
          }
          if (match == '[' || match == ']') {
            spans.add(TextSpan(
                text: match, style: style.copyWith(color: symbolColor)));
            return '';
          }
          final fontSize = (style.fontSize ?? PsalmConfig.textSize) * 0.85;
          final glyphStyle = style.copyWith(
            color: symbolColor,
            fontFamily: 'LiturgicalSymbols',
            fontWeight: FontWeight.normal,
            fontSize: fontSize,
          );
          if (match == '*' || match == '+') {
            // Mediant/flex marks hang above the baseline rather than sitting
            // on it. The font's own ascent leaves a lot of headroom above
            // these glyphs, so PlaceholderAlignment.top ends up putting them
            // near the bottom of the line instead — anchor to the baseline.
            spans.add(WidgetSpan(
              alignment: PlaceholderAlignment.aboveBaseline,
              baseline: TextBaseline.alphabetic,
              child: Text(YamlTextParser.glyphFor(match), style: glyphStyle),
            ));
          } else {
            spans.add(
                YamlTextParser.symbolSpan(match, glyphStyle, classic: classic));
          }
          return '';
        },
        onNonMatch: (t) {
          if (t.isNotEmpty) spans.add(divineNameSpan(t, style));
          return '';
        },
      );
    }

    Widget widget = Text.rich(
      TextSpan(children: spans),
      textAlign: TextAlign.start,
      // Liturgical-symbol glyphs (R/, V/, *, +) come from a font with
      // taller vertical metrics than the body font; without a strut,
      // Flutter sizes the line box from those metrics and only lines
      // containing these symbols end up with a bigger interligne.
      strutStyle: StrutStyle(
        fontSize: baseStyle.fontSize ?? PsalmConfig.textSize,
        height: baseStyle.height ?? PsalmConfig.lineSpacing,
        forceStrutHeight: true,
      ),
    );
    if (line.indentLevel > 0) {
      final indent = (baseStyle.fontSize ?? PsalmConfig.textSize) *
          1.5 *
          indentScale *
          line.indentLevel;
      widget = Padding(
          padding: EdgeInsetsDirectional.only(start: indent), child: widget);
    }
    return widget;
  }
}

class PsalmFromMarkdown extends StatelessWidget {
  final String content;
  final TextStyle? verseStyle;
  final TextDirection? textDirection;

  const PsalmFromMarkdown({
    super.key,
    required this.content,
    this.verseStyle,
    this.textDirection,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<CurrentZoom>(
      builder: (context, currentZoom, child) {
        final zoom = currentZoom.value;
        final paragraphs = PsalmParser.parseContent(content);
        final accentColor = Theme.of(context).colorScheme.secondary;
        return PsalmWidget(
          paragraphs: paragraphs,
          symbolColor: accentColor,
          zoom: zoom,
          textDirection: textDirection,
          verseStyle: verseStyle ??
              TextStyle(
                fontSize: PsalmConfig.textSize * zoom / 100,
                height: PsalmConfig.lineSpacing,
              ),
        );
      },
    );
  }
}
