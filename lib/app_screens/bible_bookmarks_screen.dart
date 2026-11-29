import 'dart:math';

import 'package:aelf_flutter/app_screens/book_screen.dart';
import 'package:aelf_flutter/utils/bible_bookmarks.dart';
import 'package:aelf_flutter/widgets/fr-fr_aelf.json.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// The Bible menu's bookmarks tab (docs/bible-bookmarks.md), as
/// aelf-dailyreadings' `BibleBookmarksScreen`: every bookmark, sorted in
/// Bible order or by creation date; tapping one opens its chapter on it.
class BibleBookmarksScreen extends StatefulWidget {
  const BibleBookmarksScreen({super.key});

  @override
  State<BibleBookmarksScreen> createState() => _BibleBookmarksScreenState();
}

class _BibleBookmarksScreenState extends State<BibleBookmarksScreen> {
  BookmarkSort _sort = BookmarkSort.bibleOrder;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BibleBookmarks>();
    if (store.isEmpty) return const _BookmarksHint();

    final bookmarks = store.sorted(_sort);
    final textColor = Theme.of(context).textTheme.bodyMedium!.color;
    // The search screen's order switch.
    final toggleWidth = min(MediaQuery.sizeOf(context).width, 600.0) * 0.95;
    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: 600,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: ToggleButtons(
                color: textColor,
                selectedColor: textColor,
                fillColor: Theme.of(context).textSelectionTheme.selectionColor,
                constraints: BoxConstraints.expand(
                    width: toggleWidth / 2 - 2, height: 30),
                borderRadius: BorderRadius.circular(4),
                isSelected: [
                  _sort == BookmarkSort.bibleOrder,
                  _sort == BookmarkSort.creationDate,
                ],
                onPressed: (index) => setState(() => _sort = index == 0
                    ? BookmarkSort.bibleOrder
                    : BookmarkSort.creationDate),
                children: const [
                  Text('Ordre Biblique'),
                  Text('Date de création'),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: bookmarks.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) =>
                    _BookmarkTile(bookmarks[index]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookmarkTile extends StatelessWidget {
  const _BookmarkTile(this.bookmark);

  final BibleBookmark bookmark;

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.bodyMedium!.color;
    return ListTile(
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              bookmarkTitle(bookmark),
              style: TextStyle(color: Theme.of(context).colorScheme.secondary),
            ),
          ),
          const SizedBox(width: 8),
          Text(bookmark.reference,
              style: TextStyle(color: textColor, fontSize: 12)),
        ],
      ),
      subtitle: Text(middleEllipsis(bookmark.exact),
          style: TextStyle(color: textColor)),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ExtractArgumentsScreen(
            bookNameShort: bookmark.book,
            bookChToOpen: bookmark.chapter,
            bookmarkId: bookmark.id,
          ),
        ),
      ),
    );
  }
}

/// What the tab shows before the first bookmark, as on Android.
class _BookmarksHint extends StatelessWidget {
  const _BookmarksHint();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    return Align(
      // Centred on the upper third.
      alignment: const Alignment(0, -1 / 3),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Aucun signet... pour le moment 😇', style: style),
            const SizedBox(height: 16),
            Text('Pour créer votre premier signet :', style: style),
            const SizedBox(height: 8),
            Text(
                ' 1. Ouvrez la Bible\n'
                ' 2. Sélectionnez un passage\n'
                ' 3. Cliquez sur « Ajouter un signet »',
                style: style),
          ],
        ),
      ),
    );
  }
}

/// `Livre de la Genèse, Chapitre 1`, or `Psaume 23`.
String bookmarkTitle(BibleBookmark bookmark) {
  if (bookmark.book == 'Ps') return 'Psaume ${bookmark.chapter}';
  final book = bibleIndexMap[bookmark.book]?['title'] ?? bookmark.book;
  return '$book, Chapitre ${bookmark.chapter}';
}

/// [text] on one line, shortened in its middle to about [maxLength]
/// characters, at word boundaries: Android's `middleEllipsis`.
String middleEllipsis(String text, {int maxLength = 140}) {
  text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.length <= maxLength) return text;
  final half = (maxLength - 7) ~/ 2;

  var left = text.lastIndexOf(' ', half);
  if (left < half ~/ 2) left = half;

  final rightTarget = text.length - half;
  var right = text.indexOf(' ', rightTarget);
  if (right == -1 || right > rightTarget + half) right = rightTarget;

  return '${text.substring(0, left).trimRight()} (...) '
      '${text.substring(right).trimLeft()}';
}
