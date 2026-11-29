import 'dart:convert';
import 'dart:io';

import 'package:aelf_flutter/utils/bible_bookmarks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

BibleBookmark bookmark(String book, String chapter, int verse,
        {int offset = 0, int? endVerse, int? createdAt, String? id}) =>
    BibleBookmark(
      id: id,
      book: book,
      chapter: chapter,
      startVerse: verse,
      startOffset: offset,
      endVerse: endVerse ?? verse,
      endOffset: offset + 5,
      exact: 'texte',
      createdAt: createdAt,
    );

/// The bookmark store: what the bookmarks tab lists and the chapter view
/// highlights. Bookmarks are user data, so the load-bearing tests are the
/// ones checking nothing is lost (across a restart, when a merge replaces
/// several bookmarks by one) and that they stay readable by aelf-dailyreadings
/// (same table, same JSON, same positions).
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    // No isolate: database calls complete within the test's own event loop.
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  late BibleBookmarks store;
  setUp(() async {
    store = BibleBookmarks(path: inMemoryDatabasePath);
    await store.ready;
  });
  tearDown(() => store.dispose());

  test('starts empty', () {
    expect(store.isEmpty, isTrue);
    expect(store.sorted(BookmarkSort.bibleOrder), isEmpty);
  });

  test('saves, lists per chapter, updates and deletes', () async {
    final gn1 = bookmark('Gn', '1', 3);
    final gn2 = bookmark('Gn', '2', 1);
    await store.save(gn1);
    await store.save(gn2);
    expect(store.forChapter('Gn', '1').map((b) => b.id), [gn1.id]);
    expect(store.forChapter('Ex', '1'), isEmpty);

    // Same id: replaced, not duplicated.
    await store.save(BibleBookmark(
        id: gn1.id,
        book: 'Gn',
        chapter: '1',
        startVerse: 3,
        startOffset: 0,
        endVerse: 4,
        endOffset: 2,
        exact: 'plus long',
        createdAt: gn1.createdAt));
    expect(store.forChapter('Gn', '1').single.endVerse, 4);

    await store.delete([gn1.id]);
    expect(store.forChapter('Gn', '1'), isEmpty);
    expect(store.forChapter('Gn', '2'), hasLength(1));
  });

  test('a merge replaces the merged bookmarks in one save', () async {
    final a = bookmark('Gn', '1', 3), b = bookmark('Gn', '1', 5);
    await store.save(a);
    await store.save(b);

    final merged = BibleBookmark(
        id: a.id,
        book: 'Gn',
        chapter: '1',
        startVerse: 3,
        startOffset: 0,
        endVerse: 5,
        endOffset: 5,
        exact: 'tout',
        createdAt: a.createdAt);
    await store.save(merged, replacing: [a.id, b.id]);

    expect(store.forChapter('Gn', '1').map((x) => x.id), [a.id]);
    expect(store.forChapter('Gn', '1').single.exact, 'tout');
  });

  test('notifies listeners on every change', () async {
    var notified = 0;
    store.addListener(() => notified++);
    final b = bookmark('Gn', '1', 1);
    await store.save(b);
    await store.delete([b.id]);
    expect(notified, 2);
  });

  test('bookmarks survive a restart, every field intact', () async {
    final dir = Directory.systemTemp.createTempSync('bible_bookmarks_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/bible_bookmarks.db';

    final saved = BibleBookmark(
      book: 'Est',
      chapter: '4',
      startVerse: 17,
      startOffset: 3,
      endVerse: 17,
      endOffset: 120,
      exact: 'Seigneur, mon roi',
      prefix: 'avant ',
      suffix: ' après',
      createdAt: 1000,
      updatedAt: 2000,
    );
    final first = BibleBookmarks(path: path);
    await first.ready;
    await first.save(saved);
    first.dispose();

    final second = BibleBookmarks(path: path);
    await second.ready;
    addTearDown(second.dispose);
    expect(second.forChapter('Est', '4').single.toMap(), saved.toMap());
  });

  test('sorts by creation date, newest first', () async {
    await store.save(bookmark('Mt', '1', 1, createdAt: 1, id: 'old'));
    await store.save(bookmark('Gn', '1', 1, createdAt: 3, id: 'new'));
    await store.save(bookmark('Ps', '23', 1, createdAt: 2, id: 'mid'));
    expect(store.sorted(BookmarkSort.creationDate).map((b) => b.id),
        ['new', 'mid', 'old']);
  });

  test('sorts in the order of the Bible menu: OT, Psalms, NT', () async {
    final expected = [
      bookmark('Gn', '1', 1),
      bookmark('Gn', '2', 1),
      bookmark('Gn', '10', 1),
      bookmark('Jb', '1', 1),
      bookmark('Si', '0', 1), // the prologue comes first
      bookmark('Si', '1', 1),
      bookmark('Ml', '3', 1),
      bookmark('Ps', '9A', 1),
      bookmark('Ps', '9B', 1),
      bookmark('Ps', '10', 1),
      bookmark('Ps', '113A', 1),
      bookmark('Mt', '1', 2),
      bookmark('Mt', '1', 2, offset: 4),
      bookmark('Mt', '1', 10),
      bookmark('Ap', '22', 1),
    ];
    for (final b in expected.reversed) {
      await store.save(b);
    }
    expect(store.sorted(BookmarkSort.bibleOrder).map((b) => b.id),
        expected.map((b) => b.id));
  });

  test('compareLabels orders chapters by number, then suffix', () {
    final labels = ['10', '9B', '0', '9A', '2'];
    labels.sort(compareLabels);
    expect(labels, ['0', '2', '9A', '9B', '10']);
  });

  test('reference, as on Android', () {
    expect(bookmark('Gn', '1', 3, endVerse: 5).reference, 'Gn 1, 3-5');
    expect(bookmark('Ps', '9A', 2).reference, 'Ps 9A, 2');
    expect(bookmark('Ct', '2', 0).reference, 'Ct 2');
  });

  test('ids are UUIDs (version 4), like UUID.randomUUID()', () {
    final ids = {for (var i = 0; i < 100; i++) bookmark('Gn', '1', 1).id};
    expect(ids, hasLength(100));
    expect(
        ids.first,
        matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-'
            r'[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
  });

  group('compatible with aelf-dailyreadings', () {
    test("the table is BibleBookmarkHelper's, column for column", () async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath);
      addTearDown(db.close);
      for (final statement in BibleBookmarks.schema) {
        await db.execute(statement);
      }
      final columns = [
        for (final c in await db.rawQuery('PRAGMA table_info(bible_bookmarks)'))
          '${c['name']} ${c['type']} notnull=${c['notnull']} '
              'default=${c['dflt_value']} pk=${c['pk']}'
      ];
      expect(columns, [
        'id TEXT notnull=1 default=null pk=1',
        'book_ref TEXT notnull=1 default=null pk=0',
        'chapter_ref TEXT notnull=1 default=null pk=0',
        'start_verse INTEGER notnull=1 default=null pk=0',
        'start_offset INTEGER notnull=1 default=null pk=0',
        'end_verse INTEGER notnull=1 default=null pk=0',
        'end_offset INTEGER notnull=1 default=null pk=0',
        'exact TEXT notnull=1 default=null pk=0',
        "prefix TEXT notnull=1 default='' pk=0",
        "suffix TEXT notnull=1 default='' pk=0",
        'created_at INTEGER notnull=1 default=null pk=0',
        'updated_at INTEGER notnull=1 default=null pk=0',
      ]);
      final index = await db
          .rawQuery("PRAGMA index_info('idx_bible_bookmarks_book_chapter')");
      expect([for (final c in index) c['name']], ['book_ref', 'chapter_ref']);
    });

    // The vectors of Android's BibleBookmarkTest.kt.
    test('JSON round trip (testSerializationRoundtrip)', () {
      final original = BibleBookmark(
        id: 'test-id-123',
        book: 'Gn',
        chapter: '1',
        startVerse: 1,
        startOffset: 5,
        endVerse: 3,
        endOffset: 20,
        exact: 'Au commencement, Dieu créa le ciel et la terre.',
        prefix: 'Text before ',
        suffix: ' text after',
        createdAt: 1000000,
        updatedAt: 2000000,
      );
      final json = jsonEncode(original.toJson());
      expect(
          BibleBookmark.fromJson(jsonDecode(json)).toMap(), original.toMap());
    });

    test("toJson has toJsonObject's shape", () {
      final json = BibleBookmark(
        id: 'x',
        book: 'Ex',
        chapter: '3',
        startVerse: 2,
        startOffset: 10,
        endVerse: 4,
        endOffset: 15,
        exact: 'e',
        prefix: 'p',
        suffix: 's',
        createdAt: 1,
        updatedAt: 2,
      ).toJson();
      expect(json, {
        'id': 'x',
        'bookRef': 'Ex',
        'chapterRef': '3',
        'range': {
          'startVerse': 2,
          'startOffset': 10,
          'endVerse': 4,
          'endOffset': 15,
        },
        'textQuote': {'exact': 'e', 'prefix': 'p', 'suffix': 's'},
        'createdAt': 1,
        'updatedAt': 2,
      });
    });

    test('reads the nested JS format (testJsNestedFormatDeserialization)', () {
      final b = BibleBookmark.fromJson(jsonDecode('''
        {
          "id": "bookmark-456",
          "bookRef": "Ex",
          "chapterRef": "3",
          "createdAt": 1700000000000,
          "range": {"startVerse": 2, "startOffset": 10,
                    "endVerse": 4, "endOffset": 15},
          "textQuote": {
            "exact": "Le buisson était enflammé",
            "prefix": "et voici ",
            "suffix": " mais ne se consumait pas"
          }
        }'''));
      expect(b.id, 'bookmark-456');
      expect((b.book, b.chapter), ('Ex', '3'));
      expect((b.startVerse, b.startOffset, b.endVerse, b.endOffset),
          (2, 10, 4, 15));
      expect((
        b.exact,
        b.prefix,
        b.suffix
      ), (
        'Le buisson était enflammé',
        'et voici ',
        ' mais ne se consumait pas'
      ));
      expect(b.createdAt, 1700000000000);
    });

    test('reads the flat format, with defaults (testDefaultValuesWhenMissing)',
        () {
      final b = BibleBookmark.fromJson({
        'bookRef': 'Ps',
        'chapterRef': '23',
        'exact': 'Le Seigneur est mon berger',
        'startVerse': 1,
        'endVerse': 2,
      });
      expect(b.id, isNotEmpty);
      expect((b.book, b.chapter, b.exact),
          ('Ps', '23', 'Le Seigneur est mon berger'));
      expect(
          (b.startVerse, b.startOffset, b.endVerse, b.endOffset), (1, 0, 2, 0));
      expect(b.prefix, '');
    });
  });

  group('ChapterBookmarks', () {
    // Shaped like Esther 4: an unnumbered opening line, and a verse 17 going
    // on with 17a, 17b.
    const labels = ['', '1', '2', '17', '17a', '17b', '18'];
    const texts = [
      'ELLE',
      'Un deux trois.',
      'Quatre cinq.',
      'Six.',
      'Sept huit.',
      'Neuf.',
      'Dix onze.',
    ];

    ChapterBookmarks chapter(List<BibleBookmark> bookmarks) => ChapterBookmarks(
        book: 'Est',
        chapter: '4',
        labels: labels,
        texts: texts,
        bookmarks: bookmarks);

    BibleBookmark span(int from, int fromOffset, int to, int toOffset,
            {String? id}) =>
        BibleBookmark(
            id: id,
            book: 'Est',
            chapter: '4',
            startVerse: from,
            startOffset: fromOffset,
            endVerse: to,
            endOffset: toOffset,
            exact: '');

    test('places bookmarks on the lines, in order', () {
      final c =
          chapter([span(18, 0, 18, 3, id: 'b'), span(1, 3, 2, 6, id: 'a')]);
      expect(c.placed.map((p) => p.bookmark.id), ['a', 'b']);
      expect((c.placed.first.start, c.placed.first.end), ((1, 3), (2, 6)));
      expect((c.placed.last.start, c.placed.last.end), ((6, 0), (6, 3)));
    });

    test('a verse runs on across its lettered lines, as on Android', () {
      // Verse 17 is "Six." + "Sept huit." + "Neuf.": offset 6 is in 17a.
      final c = chapter([span(17, 6, 17, 15, id: 'x')]);
      expect(c.placed.single.start, (4, 2));
      expect(c.placed.single.end, (5, 1));
      final saved = c.merge((4, 2), (5, 1)).bookmark;
      expect((saved.startVerse, saved.startOffset), (17, 6));
      expect((saved.endVerse, saved.endOffset), (17, 15));
    });

    test('the unnumbered opening line is verse 0', () {
      final m = chapter([]).merge((0, 0), (1, 2));
      expect((m.bookmark.startVerse, m.bookmark.startOffset), (0, 0));
      expect((m.bookmark.endVerse, m.bookmark.endOffset), (1, 2));
      expect(m.bookmark.reference, 'Est 4');
    });

    test('a line boundary: a start goes to the next line, an end stays', () {
      final c = chapter([span(17, 4, 17, 4)]);
      expect(c.placed.single.start, (4, 0));
      expect(c.placed.single.end, (3, 4));
    });

    test('skips a bookmark whose verses are gone, clamps its offsets', () {
      final c = chapter([span(40, 0, 40, 2), span(2, 0, 2, 999)]);
      expect(c.placed, hasLength(1));
      expect(c.placed.single.end, (2, texts[2].length));
    });

    test('segments split a multi-line bookmark per line', () {
      final c = chapter([span(1, 3, 17, 2, id: 'x')]);
      expect(c.segments(0), isEmpty);
      expect(c.segments(1), [(start: 3, end: texts[1].length, id: 'x')]);
      expect(c.segments(2), [(start: 0, end: texts[2].length, id: 'x')]);
      expect(c.segments(3), [(start: 0, end: 2, id: 'x')]);
      expect(c.segments(4), isEmpty);
    });

    test('overlapping: touching counts, disjoint does not', () {
      final c = chapter([span(2, 0, 2, 6, id: 'x')]);
      expect(c.overlapping((1, 6), (2, 0)), hasLength(1)); // touches the start
      expect(c.overlapping((2, 6), (3, 1)), hasLength(1)); // touches the end
      expect(c.overlapping((2, 7), (3, 1)), isEmpty);
      expect(c.overlapping((0, 0), (1, 5)), isEmpty);
    });

    test('a new selection becomes a new bookmark quoting its text', () {
      final m = chapter([]).merge((1, 3), (2, 6));
      expect(m.replacing, isEmpty);
      final b = m.bookmark;
      expect((b.book, b.chapter), ('Est', '4'));
      expect(
          (b.startVerse, b.startOffset, b.endVerse, b.endOffset), (1, 3, 2, 6));
      expect(b.exact, 'deux trois. Quatre');
      // The chapter's text, lines run together, as bookmarks.js reads it.
      expect(b.prefix, 'ELLEUn ');
      expect(b.suffix, ' cinq.Six.Sept huit.Neuf.Dix o');
    });

    test('a selection over bookmarks merges them, keeping the first', () {
      final first = span(1, 0, 1, 2, id: 'first');
      final c = chapter([span(17, 0, 18, 3, id: 'second'), first]);
      final m = c.merge((1, 1), (4, 2));
      expect(m.replacing, ['first', 'second']);
      expect(m.bookmark.id, 'first');
      expect(m.bookmark.createdAt, first.createdAt);
      expect((m.bookmark.startVerse, m.bookmark.startOffset), (1, 0));
      expect((m.bookmark.endVerse, m.bookmark.endOffset), (18, 3));
      expect(m.bookmark.exact,
          'Un deux trois. Quatre cinq. Six. Sept huit. Neuf. Dix');
    });

    test('a selection inside a bookmark keeps it whole', () {
      final c = chapter([span(1, 0, 2, 6, id: 'x')]);
      final m = c.merge((1, 3), (1, 5));
      expect(m.bookmark.id, 'x');
      expect(
          (m.bookmark.startOffset, m.bookmark.endVerse, m.bookmark.endOffset),
          (0, 2, 6));
    });
  });
}
