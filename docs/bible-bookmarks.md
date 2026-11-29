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

### The store

The store loads every bookmark at startup and keeps them in memory: there are
few, and the chapter view reads them on every build. Saving a merge deletes
the merged bookmarks and writes the result in one transaction, so a crash
cannot lose them.

"Ordre Biblique" (Android's `BIBLE_ORDER_COMPARATOR`) follows the Bible menu:
Old Testament, then the Psalms, then the New Testament (`bibleIndexMap` lists
the Psalms last); chapters by number, then suffix (`9A` < `9B` < `10`); then
the position in the chapter.
