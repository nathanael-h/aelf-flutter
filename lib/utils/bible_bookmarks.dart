import 'dart:math';

import 'package:aelf_flutter/widgets/fr-fr_aelf.json.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// A passage of a Bible chapter the user bookmarked.
///
/// The model of aelf-dailyreadings' `BibleBookmark.kt`, field for field, so
/// bookmarks can be shared between the two apps: same table, same JSON, same
/// positions (see docs/bible-bookmarks.md). A position is a verse number and
/// a character offset into that verse's text. [exact], [prefix] and [suffix]
/// quote the passage and the 30 characters around it.
class BibleBookmark {
  BibleBookmark({
    String? id,
    required this.book,
    required this.chapter,
    required this.startVerse,
    required this.startOffset,
    required this.endVerse,
    required this.endOffset,
    required this.exact,
    this.prefix = '',
    this.suffix = '',
    int? createdAt,
    int? updatedAt,
  })  : id = id ?? _newId(),
        createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch,
        updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  /// A UUID, like `UUID.randomUUID()` on Android.
  final String id;

  /// `bookRef` and `chapterRef` on Android: `Gn`, `1`; `Ps`, `9A`.
  final String book;
  final String chapter;

  final int startVerse;
  final int startOffset;
  final int endVerse;

  /// Excluded.
  final int endOffset;

  final String exact;
  final String prefix;
  final String suffix;

  /// Milliseconds since epoch.
  final int createdAt;
  final int updatedAt;

  factory BibleBookmark.fromMap(Map<String, Object?> row) => BibleBookmark(
        id: row['id'] as String,
        book: row['book_ref'] as String,
        chapter: row['chapter_ref'] as String,
        startVerse: row['start_verse'] as int,
        startOffset: row['start_offset'] as int,
        endVerse: row['end_verse'] as int,
        endOffset: row['end_offset'] as int,
        exact: row['exact'] as String,
        prefix: row['prefix'] as String,
        suffix: row['suffix'] as String,
        createdAt: row['created_at'] as int,
        updatedAt: row['updated_at'] as int,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'book_ref': book,
        'chapter_ref': chapter,
        'start_verse': startVerse,
        'start_offset': startOffset,
        'end_verse': endVerse,
        'end_offset': endOffset,
        'exact': exact,
        'prefix': prefix,
        'suffix': suffix,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  /// The JSON of Android's `toJsonObject`, for sharing and export.
  Map<String, Object?> toJson() => {
        'id': id,
        'bookRef': book,
        'chapterRef': chapter,
        'range': {
          'startVerse': startVerse,
          'startOffset': startOffset,
          'endVerse': endVerse,
          'endOffset': endOffset,
        },
        'textQuote': {'exact': exact, 'prefix': prefix, 'suffix': suffix},
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  /// Reads what Android's `fromJsonObject` reads: [toJson]'s nested shape or
  /// a flat one, with its defaults for anything missing.
  factory BibleBookmark.fromJson(Map<String, Object?> json) {
    final range = json['range'] is Map ? json['range'] as Map : json;
    final quote = json['textQuote'] is Map ? json['textQuote'] as Map : json;
    int number(Map map, String key) => (map[key] as num?)?.toInt() ?? 0;
    final id = json['id'] as String? ?? '';
    return BibleBookmark(
      id: id.isEmpty ? null : id,
      book: json['bookRef'] as String? ?? '',
      chapter: json['chapterRef'] as String? ?? '',
      startVerse: number(range, 'startVerse'),
      startOffset: number(range, 'startOffset'),
      endVerse: number(range, 'endVerse'),
      endOffset: number(range, 'endOffset'),
      exact: quote['exact'] as String? ?? '',
      prefix: quote['prefix'] as String? ?? '',
      suffix: quote['suffix'] as String? ?? '',
      createdAt: (json['createdAt'] as num?)?.toInt(),
      updatedAt: (json['updatedAt'] as num?)?.toInt(),
    );
  }

  /// `Gn 1, 3-5`, `Gn 1, 3`, or `Ct 2` from verse 0, as on Android.
  String get reference {
    final end = max(startVerse, endVerse);
    final verses = startVerse <= 0
        ? ''
        : startVerse == end
            ? ', $startVerse'
            : ', $startVerse-$end';
    return '$book $chapter$verses';
  }

  static String _newId() {
    final random = Random.secure();
    final bytes = [for (var i = 0; i < 16; i++) random.nextInt(256)];
    bytes[6] = bytes[6] & 0x0f | 0x40; // version 4
    bytes[8] = bytes[8] & 0x3f | 0x80; // IETF variant
    final hex =
        bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}

enum BookmarkSort { bibleOrder, creationDate }

/// Books in the order of the Bible menu: Old Testament, Psalms, New
/// Testament. `bibleIndexMap` lists the Psalms last.
final List<String> _bookOrder = () {
  final books = [
    for (final book in bibleIndexMap.keys)
      if (book != 'Ps') book
  ];
  return books..insert(books.indexOf('Mt'), 'Ps');
}();

final RegExp _label = RegExp(r'^(\d*)(.*)$', dotAll: true);

/// Orders chapters by number, then suffix: `0` < `9A` < `9B` < `10`.
int compareLabels(String a, String b) {
  final ma = _label.firstMatch(a)!, mb = _label.firstMatch(b)!;
  final byNumber =
      (int.tryParse(ma[1]!) ?? 0).compareTo(int.tryParse(mb[1]!) ?? 0);
  return byNumber != 0 ? byNumber : ma[2]!.compareTo(mb[2]!);
}

int _bookRank(String book) {
  final rank = _bookOrder.indexOf(book);
  return rank < 0 ? _bookOrder.length : rank;
}

/// Bible order, as Android's `BIBLE_ORDER_COMPARATOR`: book, chapter, then
/// position in the chapter.
int compareBibleOrder(BibleBookmark a, BibleBookmark b) {
  for (final order in [
    _bookRank(a.book).compareTo(_bookRank(b.book)),
    compareLabels(a.chapter, b.chapter),
    a.startVerse.compareTo(b.startVerse),
    a.startOffset.compareTo(b.startOffset),
    a.endVerse.compareTo(b.endVerse),
    a.endOffset.compareTo(b.endOffset),
  ]) {
    if (order != 0) return order;
  }
  return 0;
}

/// The user's Bible bookmarks, stored in `bible_bookmarks.db` and kept in
/// memory: there are few of them, and the Bible screens read them on every
/// build. Listeners are notified on every change.
class BibleBookmarks extends ChangeNotifier {
  /// [path] defaults to `bible_bookmarks.db` in the documents directory, next
  /// to `liturgy.db`. Tests pass `inMemoryDatabasePath` or a temporary file.
  BibleBookmarks({String? path}) : _path = path {
    ready = _load();
  }

  static const table = 'bible_bookmarks';

  /// Android's `BibleBookmarkHelper` schema, column for column.
  static const schema = [
    '''
CREATE TABLE IF NOT EXISTS `bible_bookmarks` (
    `id` TEXT PRIMARY KEY NOT NULL,
    `book_ref` TEXT NOT NULL,
    `chapter_ref` TEXT NOT NULL,
    `start_verse` INTEGER NOT NULL,
    `start_offset` INTEGER NOT NULL,
    `end_verse` INTEGER NOT NULL,
    `end_offset` INTEGER NOT NULL,
    `exact` TEXT NOT NULL,
    `prefix` TEXT NOT NULL DEFAULT '',
    `suffix` TEXT NOT NULL DEFAULT '',
    `created_at` INTEGER NOT NULL,
    `updated_at` INTEGER NOT NULL
)''',
    '''
CREATE INDEX IF NOT EXISTS `idx_bible_bookmarks_book_chapter`
ON `bible_bookmarks` (`book_ref`, `chapter_ref`)''',
  ];

  final String? _path;
  Database? _db;
  List<BibleBookmark> _bookmarks = const [];

  /// Completes once the stored bookmarks are loaded.
  late final Future<void> ready;

  bool get isEmpty => _bookmarks.isEmpty;

  List<BibleBookmark> forChapter(String book, String chapter) => [
        for (final b in _bookmarks)
          if (b.book == book && b.chapter == chapter) b
      ];

  List<BibleBookmark> sorted(BookmarkSort sort) =>
      [..._bookmarks]..sort(sort == BookmarkSort.bibleOrder
          ? compareBibleOrder
          : (a, b) => b.createdAt.compareTo(a.createdAt));

  Future<void> _load() async {
    try {
      final path = _path ??
          join((await getApplicationDocumentsDirectory()).path,
              'bible_bookmarks.db');
      _db = await openDatabase(path, version: 1, onCreate: (db, _) async {
        for (final statement in schema) {
          await db.execute(statement);
        }
      });
      _bookmarks = [
        for (final row in await _db!.query(table)) BibleBookmark.fromMap(row)
      ];
      notifyListeners();
    } catch (e) {
      debugPrint('Bible bookmarks unavailable: $e');
    }
  }

  /// Stores [bookmark], replacing the one with the same id, and deletes the
  /// bookmarks in [replacing] (those it was merged with) in the same
  /// transaction.
  Future<void> save(BibleBookmark bookmark,
      {Iterable<String> replacing = const []}) async {
    await ready;
    final gone = {...replacing}..remove(bookmark.id);
    await _db!.transaction((txn) async {
      for (final id in gone) {
        await txn.delete(table, where: 'id = ?', whereArgs: [id]);
      }
      await txn.insert(table, bookmark.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
    });
    _bookmarks = [
      for (final b in _bookmarks)
        if (b.id != bookmark.id && !gone.contains(b.id)) b,
      bookmark,
    ];
    notifyListeners();
  }

  Future<void> delete(Iterable<String> ids) async {
    await ready;
    final gone = ids.toSet();
    await _db!.transaction((txn) async {
      for (final id in gone) {
        await txn.delete(table, where: 'id = ?', whereArgs: [id]);
      }
    });
    _bookmarks = [
      for (final b in _bookmarks)
        if (!gone.contains(b.id)) b
    ];
    notifyListeners();
  }

  @override
  void dispose() {
    _db?.close();
    super.dispose();
  }
}

/// A position in a chapter as displayed: an index into its lines (one per
/// row of the Bible database) and a character offset into that line's text.
typedef ChapterPosition = (int line, int offset);

int comparePositions(ChapterPosition a, ChapterPosition b) =>
    a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2);

/// A bookmark placed on a chapter's lines.
class PlacedBookmark {
  PlacedBookmark(this.bookmark, this.start, this.end);

  final BibleBookmark bookmark;
  final ChapterPosition start;
  final ChapterPosition end;
}

/// The bookmarks of one chapter placed on its lines: what the chapter view
/// highlights, and the selection rules of aelf-dailyreadings' bookmarks.js.
///
/// Converts between lines and Android's verse positions. A verse is the
/// lines sharing its number: `17`, then `17a`, `17b`… (Esther), offsets
/// running on across them; the unnumbered line some chapters open with
/// ("ELLE", "Alléluia") is verse 0.
class ChapterBookmarks {
  ChapterBookmarks({
    required this.book,
    required this.chapter,
    required List<String> labels,
    required this.texts,
    required List<BibleBookmark> bookmarks,
  }) {
    var verse = 0, offset = 0;
    for (var line = 0; line < texts.length; line++) {
      final number = int.tryParse(_label.firstMatch(labels[line])![1]!);
      if (number != null && number != verse) {
        verse = number;
        offset = 0;
      }
      _verse.add(verse);
      _lineStart.add(offset);
      offset += texts[line].length;
    }
    for (final b in bookmarks) {
      final start = _toLine(b.startVerse, b.startOffset, isEnd: false);
      final end = _toLine(b.endVerse, b.endOffset, isEnd: true);
      // A bookmark the chapter no longer matches is kept, just not shown.
      if (start == null || end == null) continue;
      placed.add(PlacedBookmark(b, start, end));
    }
    placed.sort((a, b) => comparePositions(a.start, b.start));
  }

  final String book;
  final String chapter;

  /// The text of each line, in display order.
  final List<String> texts;

  final List<PlacedBookmark> placed = [];

  /// Each line's verse number, and where in that verse the line starts.
  final List<int> _verse = [];
  final List<int> _lineStart = [];

  /// The line holding [offset] of [verse]. On the boundary between two lines,
  /// an end stays on the first line, a start moves to the second.
  ChapterPosition? _toLine(int verse, int offset, {required bool isEnd}) {
    var line = _verse.indexOf(verse);
    if (line < 0) return null;
    bool beyond(int line) {
      final lineEnd = _lineStart[line] + texts[line].length;
      return isEnd ? offset > lineEnd : offset >= lineEnd;
    }

    while (
        line + 1 < texts.length && _verse[line + 1] == verse && beyond(line)) {
      line++;
    }
    return (line, (offset - _lineStart[line]).clamp(0, texts[line].length));
  }

  /// The bookmarked ranges of [line]'s text, in order.
  List<({int start, int end, String id})> segments(int line) => [
        for (final p in placed)
          if (p.start.$1 <= line && line <= p.end.$1)
            (
              start: p.start.$1 == line ? p.start.$2 : 0,
              end: p.end.$1 == line ? p.end.$2 : texts[line].length,
              id: p.bookmark.id,
            )
      ];

  /// The bookmarks the range [start]-[end] touches. Touching counts, as in
  /// bookmarks.js: saving then merges adjacent bookmarks.
  List<PlacedBookmark> overlapping(
          ChapterPosition start, ChapterPosition end) =>
      [
        for (final p in placed)
          if (comparePositions(start, p.end) <= 0 &&
              comparePositions(p.start, end) <= 0)
            p
      ];

  /// What saving the selection [start]-[end] stores: one bookmark covering it
  /// and every bookmark it touches, which it replaces. It keeps the first
  /// one's id and creation date, so saving over a bookmark edits it.
  ({BibleBookmark bookmark, List<String> replacing}) merge(
      ChapterPosition start, ChapterPosition end) {
    final merged = overlapping(start, end);
    for (final p in merged) {
      if (comparePositions(p.start, start) < 0) start = p.start;
      if (comparePositions(p.end, end) > 0) end = p.end;
    }
    final kept = merged.firstOrNull?.bookmark;
    // The 30 characters around the passage, as bookmarks.js quotes them:
    // the chapter's text, lines run together.
    final before =
        texts.take(start.$1).join() + texts[start.$1].substring(0, start.$2);
    final after =
        texts[end.$1].substring(end.$2) + texts.skip(end.$1 + 1).join();
    return (
      bookmark: BibleBookmark(
        id: kept?.id,
        createdAt: kept?.createdAt,
        book: book,
        chapter: chapter,
        startVerse: _verse[start.$1],
        startOffset: _lineStart[start.$1] + start.$2,
        endVerse: _verse[end.$1],
        endOffset: _lineStart[end.$1] + end.$2,
        exact: textBetween(start, end),
        prefix: before.substring(max(0, before.length - 30)),
        suffix: after.substring(0, min(30, after.length)),
      ),
      replacing: [for (final p in merged) p.bookmark.id],
    );
  }

  /// The text from [start] to [end], lines joined by a space.
  String textBetween(ChapterPosition start, ChapterPosition end) => [
        for (var line = start.$1; line <= end.$1; line++)
          texts[line].substring(line == start.$1 ? start.$2 : 0,
              line == end.$1 ? end.$2 : texts[line].length)
      ].join(' ').trim();
}
