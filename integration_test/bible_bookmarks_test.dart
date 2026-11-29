import 'package:aelf_flutter/utils/bible_bookmarks.dart';
import 'package:aelf_flutter/widgets/book_screen_build_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';

import 'helpers/app_harness.dart';

/// The Bible bookmarks end to end (docs/bible-bookmarks.md), in the real
/// app: select a passage, "Ajouter un signet", find it in the bookmarks tab,
/// open it, delete it. Bookmarks live in the real `bible_bookmarks.db`, so
/// the test deletes the one it creates, and asserts nothing about the others.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a bookmark is created, listed, opened and deleted',
      (tester) async {
    await launchApp(tester);
    await tapSection(tester, 'Bible');
    final store = Provider.of<BibleBookmarks>(
        tester.element(find.byType(Scaffold).first),
        listen: false);
    // The store is created on first read: let it load what the user has.
    await store.ready;
    final before = {for (final b in store.forChapter('Gn', '1')) b.id};
    // The app closes the database when the test ends: clean up before.
    try {
      // --- Genesis 1: select in verse 1, "Ajouter un signet" ----------------
      await tester.tap(find.text('Livre de la Genèse'));
      await waitFor(tester, find.byType(BuildPage));
      await settle(tester);

      final verse1 = _paragraphs(tester).first;
      final from = _at(verse1, 3), to = _at(verse1, 12);
      final drag =
          await tester.startGesture(from, kind: PointerDeviceKind.mouse);
      await tester.pump();
      await drag.moveTo(to);
      await tester.pump();
      await drag.up();
      await drag.removePointer();
      await settle(tester, duration: const Duration(milliseconds: 500));
      final click = await tester.startGesture(from.translate(4, 0),
          kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
      await click.up();
      await click.removePointer();
      await waitFor(tester, find.text('Ajouter un signet'));
      await tester.tap(find.text('Ajouter un signet'));
      await settle(tester);

      final created = store
          .forChapter('Gn', '1')
          .where((b) => !before.contains(b.id))
          .single;
      expect((created.startVerse, created.startOffset), (1, 3));
      expect((created.endVerse, created.endOffset), (1, 12));
      expect(_yellowSpans(tester), isNotEmpty);

      // --- the bookmarks tab lists it; tapping it opens Genesis 1 ---------
      await goBack(tester);
      await tester.tap(find.byIcon(Icons.bookmark_border));
      await settle(tester);
      final tile = find.widgetWithText(ListTile, 'Gn 1, 1');
      await waitFor(tester, tile);
      expect(find.text('Livre de la Genèse, Chapitre 1'), findsWidgets);

      await tester.tap(tile.first);
      await waitFor(tester, find.byType(BuildPage));
      await settle(tester);
      expect(_yellowSpans(tester), isNotEmpty);

      // --- tapping it offers to delete it --------------------------------
      final verse = _paragraphs(tester).first;
      await tester.tapAt(_at(verse, 6));
      await waitFor(tester, find.text('Supprimer le signet'));
      await tester.tap(find.text('Supprimer le signet'));
      await settle(tester);

      expect(store.forChapter('Gn', '1').map((b) => b.id),
          isNot(contains(created.id)));
      expect(tester.takeException(), isNull);
    } finally {
      await store.delete([
        for (final b in store.forChapter('Gn', '1'))
          if (!before.contains(b.id)) b.id
      ]);
    }
  });
}

/// The verse texts on screen, in order.
List<RenderParagraph> _paragraphs(WidgetTester tester) => tester
    .renderObjectList<RenderParagraph>(find.descendant(
        of: find.byType(BibleVerseText), matching: find.byType(RichText)))
    .toList();

/// Where the caret before [offset] sits, on screen.
Offset _at(RenderParagraph paragraph, int offset) =>
    paragraph.localToGlobal(paragraph.getOffsetForCaret(
            TextPosition(offset: offset), const Rect.fromLTWH(0, 0, 2, 20)) +
        const Offset(0, 8));

List<TextSpan> _yellowSpans(WidgetTester tester) {
  final yellows = {
    for (final b in Brightness.values)
      BibleVerseText.bookmarkColor(b).toARGB32() & 0xFFFFFF
  };
  final found = <TextSpan>[];
  for (final p in _paragraphs(tester)) {
    p.text.visitChildren((span) {
      final color = span.style?.backgroundColor;
      if (span is TextSpan &&
          color != null &&
          yellows.contains(color.toARGB32() & 0xFFFFFF)) {
        found.add(span);
      }
      return true;
    });
  }
  return found;
}
