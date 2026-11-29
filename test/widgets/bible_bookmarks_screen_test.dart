import 'dart:io';

import 'package:aelf_flutter/app_screens/bible_bookmarks_screen.dart';
import 'package:aelf_flutter/app_screens/bible_lists_screen.dart';
import 'package:aelf_flutter/app_screens/book_screen.dart';
import 'package:aelf_flutter/states/biblePositionState.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/utils/bibleDbProvider.dart';
import 'package:aelf_flutter/utils/bible_bookmarks.dart';
import 'package:aelf_flutter/widgets/book_screen_build_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Widget app(BibleBookmarks store, Widget home) => MultiProvider(
      providers: [
        ChangeNotifierProvider<BibleBookmarks>.value(value: store),
        ChangeNotifierProvider<CurrentZoom>(create: (_) => CurrentZoom()),
        ChangeNotifierProvider<BiblePositionState>(
            create: (_) => BiblePositionState()),
      ],
      child: MaterialApp(home: Scaffold(body: home)),
    );

BibleBookmark bookmark(String book, String chapter, int verse,
        {int createdAt = 0, String exact = 'texte'}) =>
    BibleBookmark(
        book: book,
        chapter: chapter,
        startVerse: verse,
        startOffset: 0,
        endVerse: verse,
        endOffset: 8,
        exact: exact,
        createdAt: createdAt);

/// Pumps until [finder] matches, letting sqlite run: it needs real time,
/// which a widget test's fake clock does not give.
Future<void> pumpUntil(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
  expect(finder, findsWidgets);
}

/// The text spans painted in the bookmark yellow, at any opacity, with the
/// paragraph holding each.
List<(TextSpan, RenderParagraph)> yellowSpans(WidgetTester tester) {
  final yellow =
      BibleVerseText.bookmarkColor(Brightness.light).toARGB32() & 0xFFFFFF;
  final found = <(TextSpan, RenderParagraph)>[];
  for (final p
      in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
    p.text.visitChildren((span) {
      final color = span.style?.backgroundColor;
      if (span is TextSpan &&
          color != null &&
          color.toARGB32() & 0xFFFFFF == yellow) {
        found.add((span, p));
      }
      return true;
    });
  }
  return found;
}

/// The bookmarks tab of the Bible menu (docs/bible-bookmarks.md), and
/// opening a bookmark from it, over the real `assets/bible.db`.
void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    BibleDbSqfProvider.instance.db = await databaseFactory.openDatabase(
        File('assets/bible.db').absolute.path,
        options: OpenDatabaseOptions(readOnly: true));
  });
  tearDownAll(() async {
    await BibleDbSqfProvider.instance.db?.close();
    BibleDbSqfProvider.instance.db = null;
  });

  late BibleBookmarks store;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = BibleBookmarks(path: inMemoryDatabasePath);
    await store.ready;
  });
  tearDown(() => store.dispose());

  testWidgets('the Bible menu has a 4th tab, the bookmarks, hinting when empty',
      (tester) async {
    await tester.pumpWidget(app(store, BibleListsScreen()));
    expect(find.descendant(of: find.byType(TabBar), matching: find.byType(Tab)),
        findsNWidgets(4));

    await tester.tap(find.byIcon(Icons.bookmark_border));
    await tester.pumpAndSettle();
    expect(find.text('Aucun signet... pour le moment 😇'), findsOneWidget);
    expect(find.textContaining('Ajouter un signet'), findsOneWidget);
  });

  testWidgets('lists bookmarks in Bible order, or newest first',
      (tester) async {
    await tester.runAsync(() async {
      await store.save(bookmark('Mt', '5', 3, createdAt: 3));
      await store.save(bookmark('Gn', '1', 1, createdAt: 1));
      await store.save(bookmark('Ps', '23', 1, createdAt: 2));
    });
    await tester.pumpWidget(app(store, const BibleBookmarksScreen()));

    List<String> references() => [
          for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
            ((tile.title as Row).children.last as Text).data!
        ];
    expect(references(), ['Gn 1, 1', 'Ps 23, 1', 'Mt 5, 3']);

    await tester.tap(find.text('Date de création'));
    await tester.pumpAndSettle();
    expect(references(), ['Mt 5, 3', 'Ps 23, 1', 'Gn 1, 1']);

    await tester.tap(find.text('Ordre Biblique'));
    await tester.pumpAndSettle();
    expect(references(), ['Gn 1, 1', 'Ps 23, 1', 'Mt 5, 3']);
  });

  testWidgets('a bookmark shows its chapter, reference and passage',
      (tester) async {
    await tester.runAsync(() => store.save(bookmark('Ps', '23', 1,
        exact: 'Le Seigneur est mon berger :\nje ne manque de rien.')));
    await tester.pumpWidget(app(store, const BibleBookmarksScreen()));

    expect(find.text('Psaume 23'), findsOneWidget);
    expect(find.text('Ps 23, 1'), findsOneWidget);
    expect(find.text('Le Seigneur est mon berger : je ne manque de rien.'),
        findsOneWidget);
  });

  testWidgets('tapping a bookmark opens its chapter, scrolled to it, flashing',
      (tester) async {
    // Gn 1, 26, far down the chapter.
    await tester.runAsync(() => store.save(bookmark('Gn', '1', 26)));
    await tester.pumpWidget(app(store, const BibleBookmarksScreen()));
    expect(find.text('Livre de la Genèse, Chapitre 1'), findsOneWidget);

    await tester.tap(find.byType(ListTile));
    await pumpUntil(tester, find.byType(BuildPage));
    final screen = tester
        .widget<ExtractArgumentsScreen>(find.byType(ExtractArgumentsScreen));
    expect((screen.bookNameShort, screen.bookChToOpen), ('Gn', '1'));

    // The first frames: scrolled to the bookmark, which starts flashing.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 375));
    final (span, paragraph) = yellowSpans(tester).single;
    expect(span.text, paragraph.text.toPlainText().substring(0, 8));
    final top = paragraph.localToGlobal(Offset.zero).dy;
    final screenHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(top, inInclusiveRange(0, screenHeight - 20));
    expect(span.style!.backgroundColor!.a,
        closeTo(BibleVerseText.flashOpacity(0.125), 0.1));

    // Then it settles back to plain yellow.
    await tester.pump(const Duration(seconds: 3));
    expect(yellowSpans(tester).single.$1.style!.backgroundColor!.a, 1);
  });

  test('bookmarkTitle', () {
    expect(bookmarkTitle(bookmark('Gn', '1', 1)),
        'Livre de la Genèse, Chapitre 1');
    expect(bookmarkTitle(bookmark('Ps', '9A', 1)), 'Psaume 9A');
  });

  test('middleEllipsis keeps one line, cut in its middle on words', () {
    expect(middleEllipsis('  court\n texte  '), 'court texte');
    final long = List.generate(60, (i) => 'mot$i').join(' ');
    final short = middleEllipsis(long);
    expect(short.length, lessThanOrEqualTo(140));
    expect(short, startsWith('mot0 mot1 '));
    expect(short, contains(' (...) '));
    expect(short, endsWith(' mot58 mot59'));
    expect(short.split(' (...) ').every((half) => !half.endsWith(' ')), isTrue);
  });
}
