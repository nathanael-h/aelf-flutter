import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/utils/bibleDbHelper.dart';
import 'package:aelf_flutter/utils/bible_bookmarks.dart';
import 'package:aelf_flutter/widgets/book_screen_build_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const texts = [
  'Au commencement, Dieu créa le ciel et la terre.',
  'La terre était informe et vide, les ténèbres étaient au-dessus de l’abîme.',
  'Dieu dit : « Que la lumière soit. » Et la lumière fut.',
];

final verses = [
  for (var i = 0; i < texts.length; i++)
    Verse(book: 'Gn', chapter: '1', verse: '${i + 1}', text: texts[i]),
];

Widget page(BibleBookmarks store, {List<String> keywords = const []}) =>
    MultiProvider(
      providers: [
        ChangeNotifierProvider<BibleBookmarks>.value(value: store),
        ChangeNotifierProvider<CurrentZoom>(create: (_) => CurrentZoom()),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: BuildPage(
              verses: verses,
              keywords: keywords,
              keys: [for (final _ in verses) GlobalKey()],
              reference: '',
            ),
          ),
        ),
      ),
    );

RenderParagraph paragraph(WidgetTester tester, int verse) =>
    tester.renderObject<RenderParagraph>(find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText() == '${texts[verse]} '));

/// Where the caret before [offset] of [verse] sits, on screen.
Offset at(WidgetTester tester, int verse, int offset) {
  final p = paragraph(tester, verse);
  return p.localToGlobal(p.getOffsetForCaret(
          TextPosition(offset: offset), const Rect.fromLTWH(0, 0, 2, 20)) +
      const Offset(0, 8));
}

/// The text spans of [verse] painted in the bookmark yellow.
List<String> marked(WidgetTester tester, int verse) {
  final yellow = BibleVerseText.bookmarkColor(Brightness.light);
  final found = <String>[];
  paragraph(tester, verse).text.visitChildren((span) {
    if (span is TextSpan && span.style?.backgroundColor == yellow) {
      found.add(span.text!);
    }
    return true;
  });
  return found;
}

Future<void> longPress(WidgetTester tester, Offset position) async {
  final gesture = await tester.startGesture(position);
  // Two pumps: the press, then the long-press timer.
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
  await gesture.up();
  await tester.pumpAndSettle();
}

/// Selects with a mouse drag from [from] to [to], then opens the context
/// menu with a right click on the selection, as on the desktop.
Future<void> selectAndOpenMenu(
    WidgetTester tester, Offset from, Offset to) async {
  final drag = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
  await tester.pump();
  await drag.moveTo(to);
  await tester.pump();
  await drag.up();
  await drag.removePointer();
  await tester.pumpAndSettle();
  final click = await tester.startGesture(from.translate(4, 0),
      kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
  await click.up();
  await click.removePointer();
  await tester.pumpAndSettle();
}

/// Lets a database write started by the UI finish: sqlite needs real time,
/// which a widget test's fake clock does not give.
Future<void> settleStore(WidgetTester tester) async {
  await tester
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pumpAndSettle();
}

/// The chapter view's bookmarks (docs/bible-bookmarks.md): the selection
/// toolbar adds, extends and deletes them, and they are painted yellow.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  late BibleBookmarks store;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = BibleBookmarks(path: inMemoryDatabasePath);
    await store.ready;
  });
  tearDown(() => store.dispose());

  Future<void> saveBookmark(WidgetTester tester, int from, int fromOffset,
      int to, int toOffset) async {
    final placed = ChapterBookmarks(
        book: 'Gn',
        chapter: '1',
        labels: ['1', '2', '3'],
        texts: texts,
        bookmarks: []).merge((from, fromOffset), (to, toOffset));
    await tester.runAsync(() => store.save(placed.bookmark));
    await tester.pumpAndSettle();
  }

  testWidgets('a saved bookmark is painted yellow, across verses',
      (tester) async {
    await tester.pumpWidget(page(store));
    await saveBookmark(tester, 0, 17, 1, 8);
    expect(marked(tester, 0), ['Dieu créa le ciel et la terre.']);
    expect(marked(tester, 1), ['La terre']);
    expect(marked(tester, 2), isEmpty);
  });

  testWidgets('long press, "Ajouter un signet": the word is bookmarked',
      (tester) async {
    await tester.pumpWidget(page(store));
    await longPress(tester, at(tester, 2, 2)); // "Dieu"

    expect(find.text('Ajouter un signet'), findsOneWidget);
    expect(find.text('Supprimer'), findsNothing);
    // Removed to make room, as on Android.
    expect(find.text('Tout sélectionner'), findsNothing);
    expect(find.text('Select all'), findsNothing);

    await tester.tap(find.text('Ajouter un signet'));
    await settleStore(tester);

    final saved = store.forChapter('Gn', '1').single;
    expect((saved.startVerse, saved.startOffset), (3, 0));
    expect((saved.endVerse, saved.endOffset), (3, 4));
    expect(saved.exact, 'Dieu');
    expect(marked(tester, 2), ['Dieu']);
    expect(find.text('Ajouter un signet'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('a selection across verses is saved with its offsets',
      (tester) async {
    await tester.pumpWidget(page(store));
    await selectAndOpenMenu(tester, at(tester, 0, 17), at(tester, 1, 8));
    await tester.tap(find.text('Ajouter un signet'));
    await settleStore(tester);

    final saved = store.forChapter('Gn', '1').single;
    expect((saved.startVerse, saved.startOffset), (1, 17));
    expect((saved.endVerse, saved.endOffset), (2, 8));
    expect(saved.exact, 'Dieu créa le ciel et la terre. La terre');
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('selecting over a bookmark: "Enregistrer" extends it',
      (tester) async {
    await tester.pumpWidget(page(store));
    await saveBookmark(tester, 0, 17, 0, 21); // "Dieu"
    final id = store.forChapter('Gn', '1').single.id;

    await selectAndOpenMenu(tester, at(tester, 0, 19), at(tester, 0, 26));
    expect(find.text('Ajouter un signet'), findsNothing);
    expect(find.text('Supprimer'), findsOneWidget);
    await tester.tap(find.text('Enregistrer'));
    await settleStore(tester);

    final saved = store.forChapter('Gn', '1').single;
    expect(saved.id, id, reason: 'edited, not replaced by a new bookmark');
    expect(saved.exact, 'Dieu créa');
    expect(marked(tester, 0), ['Dieu créa']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('selecting over a bookmark: "Supprimer" deletes it',
      (tester) async {
    await tester.pumpWidget(page(store));
    await saveBookmark(tester, 0, 17, 0, 21);

    await selectAndOpenMenu(tester, at(tester, 0, 18), at(tester, 0, 20));
    await tester.tap(find.text('Supprimer'));
    await settleStore(tester);

    expect(store.isEmpty, isTrue);
    expect(marked(tester, 0), isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('tapping a bookmark offers to delete it', (tester) async {
    await tester.pumpWidget(page(store));
    await saveBookmark(tester, 1, 0, 1, 8); // "La terre"

    await tester.tapAt(at(tester, 1, 4));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer le signet'));
    await settleStore(tester);

    expect(store.isEmpty, isTrue);
    expect(marked(tester, 1), isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('the search highlight is still painted, bookmarks or not',
      (tester) async {
    await tester.pumpWidget(page(store, keywords: ['lumiere']));
    await saveBookmark(tester, 2, 0, 2, 4);
    final style = (paragraph(tester, 2).text as TextSpan).style;
    expect(style?.backgroundColor, BibleVerseText.highlightColor);
    expect(marked(tester, 2), ['Dieu']);
    expect((paragraph(tester, 0).text as TextSpan).style?.backgroundColor,
        Colors.transparent);
  });
}
