import 'dart:convert';
import 'dart:math';
import 'package:aelf_flutter/utils/bibleDbHelper.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/utils/bible_bookmarks.dart';
import 'package:aelf_flutter/widgets/bible_verse_id.dart';
import 'package:after_layout/after_layout.dart';
import 'package:diacritic/diacritic.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SelectionStatus;
import 'package:provider/provider.dart';

class BuildPage extends StatefulWidget {
  const BuildPage({
    super.key,
    required this.verses,
    required this.keywords,
    required this.keys,
    required this.reference,
    this.targetBookmarkId,
  });

  final List<Verse> verses;
  final List<String> keywords;
  final List<GlobalKey> keys;
  final String reference;

  /// A bookmark to scroll to and flash, when opened from the bookmarks tab.
  final String? targetBookmarkId;

  @override
  State<BuildPage> createState() => _BuildPageState();
}

class _BuildPageState extends State<BuildPage>
    with AfterLayoutMixin<BuildPage>, SingleTickerProviderStateMixin {
  // Optimization: Store processed data to avoid heavy re-calculating in build()
  List<dynamic> _parsedReference = [];
  List<String> _cleanedKeywords = [];

  // For each verse index, the index into widget.keys to attach (a "match"), or
  // null if the verse is not highlighted. Precomputed once so itemBuilder stays
  // pure and idempotent (no mutable counter that breaks under lazy/out-of-order
  // or repeated builds).
  List<int?> _matchKeyIndex = [];

  // Bookmarks (docs/bible-bookmarks.md): this chapter's, placed on its
  // verses, and what is selected in each verse.
  late final BibleBookmarks _store = context.read<BibleBookmarks>();
  late ChapterBookmarks _bookmarks;
  Map<String, TapGestureRecognizer> _bookmarkTaps = {};
  late final List<SelectionListenerNotifier> _selection = [
    for (final _ in widget.verses) SelectionListenerNotifier()
  ];

  // The bookmark opened from the bookmarks tab, scrolled to once and
  // flashed. Every verse keeps the same key from the first build: a key
  // appearing later would rebuild the verse, and its SelectionListener.
  late final List<GlobalKey> _verseKeys = [
    for (var i = 0; i < widget.verses.length; i++)
      _matchKeyIndex[i] == null ? GlobalKey() : widget.keys[_matchKeyIndex[i]!]
  ];
  AnimationController? _flash;
  bool _targetShown = false;

  @override
  void initState() {
    super.initState();
    _prepareData();
    if (widget.targetBookmarkId != null) {
      _flash = AnimationController(
          vsync: this, duration: const Duration(seconds: 3));
    }
    _placeBookmarks();
    _store.addListener(_onBookmarksChanged);
  }

  @override
  void dispose() {
    _flash?.dispose();
    _store.removeListener(_onBookmarksChanged);
    for (final tap in _bookmarkTaps.values) {
      tap.dispose();
    }
    for (final notifier in _selection) {
      notifier.dispose();
    }
    super.dispose();
  }

  void _onBookmarksChanged() => setState(_placeBookmarks);

  void _placeBookmarks() {
    final book = widget.verses.firstOrNull?.book ?? '';
    final chapter = widget.verses.firstOrNull?.chapter ?? '';
    _bookmarks = ChapterBookmarks(
      book: book,
      chapter: chapter,
      labels: [for (final v in widget.verses) v.verse ?? ''],
      texts: [for (final v in widget.verses) v.text ?? ''],
      bookmarks: _store.forChapter(book, chapter),
    );
    for (final tap in _bookmarkTaps.values) {
      tap.dispose();
    }
    _bookmarkTaps = {
      for (final p in _bookmarks.placed)
        p.bookmark.id: TapGestureRecognizer()
          ..onTapUp = (details) => _onBookmarkTap(p, details.globalPosition)
    };

    final target = _bookmarks.placed
        .where((p) => p.bookmark.id == widget.targetBookmarkId)
        .firstOrNull;
    if (target != null && !_targetShown) {
      _targetShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final verse = _verseKeys[target.start.$1].currentContext;
        if (!mounted || verse == null) return;
        Scrollable.ensureVisible(verse, alignment: 0.2);
        _flash?.forward(from: 0);
      });
    }
  }

  /// The selected range, from the first to the last verse holding part of
  /// the selection, or null when nothing is selected.
  (ChapterPosition, ChapterPosition)? _selectedRange() {
    ChapterPosition? start, end;
    for (var i = 0; i < _selection.length; i++) {
      final notifier = _selection[i];
      if (!notifier.registered) continue;
      final range = notifier.selection.range;
      if (notifier.selection.status == SelectionStatus.none || range == null) {
        continue;
      }
      // Ranges run backwards when the selection was made backwards, and may
      // include the space BibleVerseText adds after the verse.
      final length = (widget.verses[i].text ?? '').length;
      final from = min(min(range.startOffset, range.endOffset), length);
      final to = min(max(range.startOffset, range.endOffset), length);
      if (from == to) continue;
      start ??= (i, from);
      end = (i, to);
    }
    return start == null ? null : (start, end!);
  }

  /// The selection toolbar, with the bookmark buttons of aelf-dailyreadings:
  /// "Ajouter un signet", or "Enregistrer" and "Supprimer" when the
  /// selection touches bookmarks.
  Widget _contextMenu(BuildContext context, SelectableRegionState region) {
    final selected = _selectedRange();
    final touched = selected == null
        ? const <PlacedBookmark>[]
        : _bookmarks.overlapping(selected.$1, selected.$2);
    void done() {
      region.hideToolbar();
      region.clearSelection();
    }

    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: region.contextMenuAnchors,
      buttonItems: [
        if (selected != null)
          ContextMenuButtonItem(
            label: touched.isEmpty ? 'Ajouter un signet' : 'Enregistrer',
            onPressed: () {
              done();
              final merge = _bookmarks.merge(selected.$1, selected.$2);
              _store.save(merge.bookmark, replacing: merge.replacing);
            },
          ),
        if (touched.isNotEmpty)
          ContextMenuButtonItem(
            label: 'Supprimer',
            onPressed: () {
              done();
              _store.delete([for (final p in touched) p.bookmark.id]);
            },
          ),
        // "Tout sélectionner" makes room for them, as on Android.
        for (final item in region.contextMenuButtonItems)
          if (item.type != ContextMenuButtonType.selectAll) item,
      ],
    );
  }

  /// Tapping a bookmark offers to delete it. (On Android it turns the
  /// bookmark back into an editable selection, which Flutter cannot do: to
  /// extend one, select across it and "Enregistrer".)
  Future<void> _onBookmarkTap(PlacedBookmark p, Offset position) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final delete = await showMenu<bool>(
      context: context,
      position: RelativeRect.fromRect(
          position & Size.zero, Offset.zero & overlay.size),
      items: const [
        PopupMenuItem(value: true, child: Text('Supprimer le signet')),
      ],
    );
    if (delete == true) await _store.delete([p.bookmark.id]);
  }

  /// Prepare search keywords and reference JSON once at startup
  void _prepareData() {
    // 1. Pre-decode reference JSON safely
    if (widget.reference.isNotEmpty) {
      try {
        _parsedReference = jsonDecode(widget.reference);
      } catch (e) {
        debugPrint("Error decoding reference JSON: $e");
      }
    }

    // 2. Pre-clean keywords (strip accents, lowercase)
    _cleanedKeywords = widget.keywords
        .map((k) => cleanString(k))
        .where((k) => k.isNotEmpty)
        .toList();

    // 3. Pre-assign a key index to each matching verse, in order.
    _matchKeyIndex = List<int?>.filled(widget.verses.length, null);
    int matchId = 0;
    for (int i = 0; i < widget.verses.length; i++) {
      final Verse v = widget.verses[i];
      final bool isMatch = _isSearchMatch(v.text ?? "") ||
          _isReferenceMatch(v.chapter ?? "", v.verse ?? "");
      if (isMatch) {
        _matchKeyIndex[i] = matchId++;
      }
    }
  }

  @override
  void afterFirstLayout(BuildContext context) => scrollToResult();

  @override
  Widget build(BuildContext context) {
    // Disable system text scaling to use our custom zoom instead
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: SafeArea(
        child: Consumer<CurrentZoom>(
          builder: (context, currentZoom, child) {
            final double fontSize = 16.0 * (currentZoom.value / 100);

            return SelectionArea(
              contextMenuBuilder: _contextMenu,
              child: ListView.builder(
                // IMPORTANT: shrinkWrap allows the list to be used inside scrolling parents
                shrinkWrap: true,
                // This page lives inside a SingleChildScrollView, so the inner
                // list must not scroll on its own.
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(5, 10, 20, 25),
                itemCount: widget.verses.length,
                itemBuilder: (context, index) {
                  final Verse v = widget.verses[index];
                  final int? keyIndex = _matchKeyIndex[index];
                  final bool isMatch = keyIndex != null;

                  final marks = [
                    for (final s in _bookmarks.segments(index))
                      BibleVerseMark(s.start, s.end,
                          recognizer: _bookmarkTaps[s.id],
                          flash: s.id == widget.targetBookmarkId),
                  ];

                  return BibleVerse(
                    key: _verseKeys[index],
                    id: v.verse ?? "",
                    text: v.text ?? "",
                    fontSize: fontSize,
                    highlight: isMatch,
                    selectionNotifier: _selection[index],
                    marks: marks,
                    flash: marks.any((m) => m.flash) ? _flash : null,
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  /// Logic to check if a verse is highlighted via a reference range
  bool _isReferenceMatch(String chapterStr, String verseStr) {
    if (_parsedReference.isEmpty) return false;

    final int currentChapter = int.tryParse(chapterStr) ?? 0;
    final int currentVerse = int.tryParse(verseStr) ?? 0;

    for (var range in _parsedReference) {
      final int startCh = range["chapter_start"] ?? -1;
      final int endCh = range["chapter_end"] ?? -1;
      final int startVs = range["verse_start"] ?? -1;
      final int endVs = range["verse_end"] ?? -1;

      if (currentChapter >= startCh && currentChapter <= endCh) {
        if (currentVerse >= startVs && currentVerse <= endVs) {
          return true;
        }
      }
    }
    return false;
  }

  /// Logic to check if a verse contains search keywords
  bool _isSearchMatch(String text) {
    if (_cleanedKeywords.isEmpty) return false;

    final String cleanedVerse = cleanString(text);
    for (String keyword in _cleanedKeywords) {
      if (cleanedVerse.contains(keyword)) return true;
    }
    return false;
  }

  /// Auto-scroll to the first highlighted result
  void scrollToResult() {
    if (widget.keys.isNotEmpty && widget.keys[0].currentContext != null) {
      try {
        Scrollable.ensureVisible(
          widget.keys[0].currentContext!,
          alignment: 0.2,
          duration: const Duration(milliseconds: 300),
        );
      } catch (e) {
        debugPrint("Scroll error: $e");
      }
    }
  }
}

// --- UI COMPONENTS ---

class BibleVerse extends StatelessWidget {
  final String id;
  final String text;
  final double fontSize;
  final bool highlight;
  final List<BibleVerseMark> marks;
  final SelectionListenerNotifier? selectionNotifier;
  final Animation<double>? flash;

  const BibleVerse({
    super.key,
    required this.id,
    required this.text,
    required this.fontSize,
    required this.highlight,
    this.marks = const [],
    this.selectionNotifier,
    this.flash,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: fontSize / 3.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BibleVerseId(id: id, fontSize: fontSize),
          BibleVerseText(
            text: text,
            fontSize: fontSize,
            highlight: highlight,
            marks: marks,
            selectionNotifier: selectionNotifier,
            flash: flash,
          ),
        ],
      ),
    );
  }
}

/// A bookmarked range of a verse's text, from [start] to [end] (excluded).
class BibleVerseMark {
  const BibleVerseMark(this.start, this.end,
      {this.recognizer, this.flash = false});

  final int start;
  final int end;
  final GestureRecognizer? recognizer;

  /// Pulses with [BibleVerseText.flash]: the bookmark just opened.
  final bool flash;
}

class BibleVerseText extends StatelessWidget {
  final String text;
  final double fontSize;
  final bool highlight;

  /// Bookmarked ranges, in order.
  final List<BibleVerseMark> marks;

  /// Reports what is selected in this verse, for the bookmark buttons.
  final SelectionListenerNotifier? selectionNotifier;

  /// Drives the pulse of the [BibleVerseMark.flash] marks.
  final Animation<double>? flash;

  static const double lineHeight = 1.2;
  static const Color highlightColor = Color.fromARGB(130, 223, 118, 118);

  /// The yellow of a bookmarked passage, as in aelf-dailyreadings.
  static Color bookmarkColor(Brightness brightness) =>
      brightness == Brightness.dark
          ? const Color(0xFF665200)
          : const Color(0xFFFFE066);

  /// The opacity of a flashing bookmark over [flash]'s run, from 0 to 1:
  /// full, faint, full, faint, full, as Android's `aelf-bookmark-flash`.
  static double flashOpacity(double t) =>
      0.15 + 0.85 * (0.5 + 0.5 * cos(4 * pi * t));

  const BibleVerseText({
    super.key,
    required this.text,
    required this.fontSize,
    required this.highlight,
    this.marks = const [],
    this.selectionNotifier,
    this.flash,
  });

  @override
  Widget build(BuildContext context) {
    final flash = this.flash;
    final Widget verse = flash == null
        ? _paragraph(context, 1)
        : AnimatedBuilder(
            animation: flash,
            builder: (context, _) =>
                _paragraph(context, flashOpacity(flash.value)));
    return Expanded(
      child: selectionNotifier == null
          ? verse
          : SelectionListener(
              selectionNotifier: selectionNotifier!, child: verse),
    );
  }

  Widget _paragraph(BuildContext context, double flashOpacity) {
    final color = bookmarkColor(Theme.of(context).brightness);
    final spans = <TextSpan>[];
    var at = 0;
    for (final mark in marks) {
      final start = max(mark.start, at), end = min(mark.end, text.length);
      if (start >= end) continue;
      spans
        ..add(TextSpan(text: text.substring(at, start)))
        ..add(TextSpan(
            text: text.substring(start, end),
            style: TextStyle(
                backgroundColor:
                    mark.flash ? color.withValues(alpha: flashOpacity) : color),
            recognizer: mark.recognizer));
      at = end;
    }
    spans.add(TextSpan(text: "${text.substring(at)} "));

    return Text.rich(
      TextSpan(children: spans),
      style: TextStyle(
        color: Theme.of(context).textTheme.bodyMedium?.color,
        fontSize: fontSize,
        height: lineHeight,
        backgroundColor: highlight ? highlightColor : Colors.transparent,
      ),
    );
  }
}

/// Helper function to normalize strings for search (accents, case)
String cleanString(String string) {
  if (string.isEmpty) return "";
  string = removeDiacritics(string).toLowerCase();
  return string.replaceAll(RegExp(r'[^\p{L}\p{M} ]+', unicode: true), '');
}
