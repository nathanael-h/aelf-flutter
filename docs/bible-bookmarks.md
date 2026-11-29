# Bible bookmarks

Lets the user save passages of the Bible ("signets") and find them again.
Ported from aelf-dailyreadings (the native Android app), commits `e12a1fb`
(data layer), `1507196` (chapter UI) and `0ad8a44` (Bible menu tab), and kept
as close to it as Flutter allows: same data, same menu labels, same merge
rules, same list.

Code map:

| Piece | File | Role |
| --- | --- | --- |
| `BibleBookmark` | `lib/utils/bible_bookmarks.dart` | One saved passage: Android's model, its table row and its JSON |
| `BibleBookmarks` | `lib/utils/bible_bookmarks.dart` | The store: `bible_bookmarks.db`, kept in memory, a `ChangeNotifier` provided app-wide by `main.dart` |
| `compareBibleOrder`, `compareLabels` | `lib/utils/bible_bookmarks.dart` | The "Ordre Biblique" sort |
| `ChapterBookmarks` | `lib/utils/bible_bookmarks.dart` | One chapter's bookmarks placed on its lines; Android positions ↔ lines; the merge rule |
| `BuildPage` | `lib/widgets/book_screen_build_page.dart` | The chapter view: selection toolbar, tap on a bookmark, opening on one |
| `BibleVerseText` | `lib/widgets/book_screen_build_page.dart` | Paints the bookmarked ranges, reports what is selected |
| `BibleBookmarksScreen` | `lib/app_screens/bible_bookmarks_screen.dart` | The Bible menu's 4th tab |

## Data: the Android model

Bookmarks are meant to be shared with the Android app (import, export,
sync), so the model is Android's, unchanged:

- **Table**: `bible_bookmarks.db`, in the documents directory next to
  `liturgy.db`, holds `BibleBookmarkHelper`'s table and index verbatim
  (`BibleBookmarks.schema`).
- **JSON**: `toJson()` writes what `toJsonObject()` writes; `fromJson()` reads
  what `fromJsonObject()` reads, the nested shape or the flat one, with the
  same defaults.
- **Ids**: version 4 UUIDs, like `UUID.randomUUID()`.

| Column | JSON | Content |
| --- | --- | --- |
| `id` | `id` | a UUID |
| `book_ref`, `chapter_ref` | `bookRef`, `chapterRef` | `Gn`, `1` — the Bible database's `book` and `chapter` (`Ps`/`9A`, `Si`/`0`) |
| `start_verse`, `start_offset` | `range.startVerse`, `range.startOffset` | where the passage starts: a verse number, and a character offset into that verse's text |
| `end_verse`, `end_offset` | `range.endVerse`, `range.endOffset` | where it ends, same shape, offset excluded |
| `exact`, `prefix`, `suffix` | `textQuote.*` | the passage's text, and the 30 characters before and after it |
| `created_at`, `updated_at` | `createdAt`, `updatedAt` | milliseconds since epoch |

### Positions

The Bible database stores a chapter as lines, one per row, labelled `1`, `2`…
but also `17a`, `17b` (87 lines, nearly all in Esther) or nothing (13
chapters open with an unlabelled line: "ELLE"/"LUI" in the Song of Songs,
"Alléluia", Sirach's prologue). Android identifies a position by an integer
verse and an offset, the way its WebView sees the chapter:

- `verse-17a` is verse **17** (`parseInt`). `ChapterBookmarks` therefore
  treats a verse as all the lines sharing its number — `17`, then `17a`,
  `17b`… — with the offset running on across them.
- The unlabelled opening line is verse **0**.
- Offsets count characters of the database text, as the WebView's text
  content does (the verse numbers are excluded on both sides).

Android's own handling of these lines is lossy: it records an offset from
the start of `17a`'s line but renders it from the start of `17`, and cannot
render past the end of `17`; it renders verse 0 from verse 1. So on those
lines, a bookmark made on Android shows in the same place in both apps (not
quite where it was made), and one made here shows right here but cut short
on Android. Everywhere else the positions are the same.

The two apps' `bible.db` are not identical: the same labels, but 520 of the
35,480 verse texts differ slightly. A bookmark made in one app may be off by a
few characters in the other on those verses. `exact`/`prefix`/`suffix` (a W3C
text-quote selector) are stored for that day: they let a bookmark be
re-anchored on its text. Nothing reads them yet.

### The store

The store loads every bookmark at startup and keeps them in memory: there are
few, and the chapter view reads them on every build. Saving a merge (see
"Chapter view") deletes the merged bookmarks and writes the result in one
transaction, so a crash cannot lose them.

"Ordre Biblique" (Android's `BIBLE_ORDER_COMPARATOR`) follows the Bible menu:
Old Testament, then the Psalms, then the New Testament (`bibleIndexMap` lists
the Psalms last); chapters by number, then suffix (`9A` < `9B` < `10`); then
the position in the chapter.

## Chapter view

The chapter is a `SelectionArea` over one `BibleVerseText` per line (line
numbers are not selectable). Each line's text sits in a `SelectionListener`,
which reports the selected range *in that line* — the Flutter equivalent of
bookmarks.js' `resolveNodeToVerseOffset`. The selection runs from the first
to the last line holding part of it.

The selection toolbar (long press on a phone, right click on the desktop)
gets the Android app's buttons, first, and loses "Tout sélectionner" to make
room for them:

| Selection | Buttons |
| --- | --- |
| touches no bookmark | **Ajouter un signet** |
| touches bookmarks | **Enregistrer**, **Supprimer** |

"Touches" includes ending exactly where a bookmark starts. **Enregistrer**
saves one bookmark covering the selection and every bookmark it touches, and
deletes the others: it keeps the first one's id and creation date, so
selecting across a bookmark and saving extends it. **Supprimer** deletes every
bookmark the selection touches.

Bookmarked ranges are painted yellow (`#FFE066`, `#665200` in the dark theme,
the Android colours) over the search/reference highlight, which stays as it
was. Tapping one opens a menu with **Supprimer le signet**.

### Differences with Android

- **Editing by tapping.** On Android, tapping a bookmark turns it back into a
  selection with handles, to move its ends. Flutter has no public API to
  select a range from code (`SelectableRegionState._selectStartTo` is
  private), so tapping offers to delete instead. Extending is done by
  selecting across the bookmark and **Enregistrer**; shortening, by deleting
  and selecting again.
- **Deleting from a selection** deletes every bookmark it touches; Android
  deletes the first one.
- A bookmark whose verses are not in the chapter is kept, not shown.

## Bible menu tab

The Bible menu gets a 4th tab, a bookmark icon, as on Android:

- **Empty**: Android's hint ("Aucun signet... pour le moment 😇", then how to
  create one).
- **Otherwise**: a switch styled like the search screen's, "Ordre Biblique" /
  "Date de création" (newest first), above the list. Each bookmark shows its
  chapter ("Livre de la Genèse, Chapitre 1", "Psaume 23"), its reference
  ("Gn 1, 3-5") and its text on one line, cut in the middle past 140
  characters (Android's `middleEllipsis`).

Android also filters by book there, as its search screen does; the Flutter
search screen has no such filter, so neither has this list.

Tapping a bookmark opens its chapter (`ExtractArgumentsScreen(bookmarkId:)`),
scrolled to it and flashing for 3 seconds (full, faint, full, faint, full:
Android's `aelf-bookmark-flash`). Every line of a chapter keeps the same
`GlobalKey` from its first build, so the one to scroll to can be found once
the bookmarks are known, without rebuilding the lines (a rebuilt line would
re-register its `SelectionListener`).
