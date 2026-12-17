# Text parsers

Two independent families live in `lib/parsers/`, one per data source. They share no code.

| Family | Source | Used by |
|---|---|---|
| `YamlTextParser` / `PsalmParser` | Offline liturgy (`offline_liturgy` package, YAML markup) | Offline office/mass views, PDF export |
| `LiturgyParserService` / `InformationParser` / `OfficeParser` / `MassParser` | Online AELF JSON API | `LiturgyFormatter` (online mode) |

The legacy HTML parsers (`FormattedTextParser` and the Hebrew/Greek psalm parsers) were removed: nothing used them.

## File structure

```
lib/
├── parsers/
│   ├── yaml_text_parser.dart         # YamlTextParser + YamlTextWidget + YamlTextFromString
│   ├── psalm_parser.dart             # PsalmParser + PsalmWidget + PsalmFromMarkdown
│   ├── liturgy_parser_service.dart   # online entry point: dispatches an AELF JSON to a parser
│   └── information_parser.dart       # online "information" tab
└── app_screens/
    ├── office_parser.dart            # online offices (laudes, vêpres, complies…)
    └── mass_parser.dart              # online mass
```

`OfficeParser` and `MassParser` sit in `app_screens/`, not `parsers/`; `LiturgyParserService` imports them from there.

## 1. YamlTextParser

Parses the YAML-based markup of the offline liturgy texts into structured data, then renders it.

```dart
YamlTextParser.parseText(String content, {bool inTextSymbol = false})
    -> List<YamlTextParagraph>   // paragraph -> YamlTextLine -> YamlTextSegment
```

### Markup

- A blank line separates paragraphs; a single newline separates lines.
- A leading `>` (repeatable) indents the line by one level per `>`.
- `[rubric]…[/rubric]` marks rubric text (red).
- `%` toggles italics.
- `^word` is a superscript segment.
- `R/` and `V/` are substituted by the codepoints of the `LiturgicalSymbols` font (see below). A number right after `R/` (`R/1`, `R/2`…) is kept and drawn as a subscript by `symbolSpan()`. `*` and `+` stay literal in the text and are mapped to glyphs at render time by `glyphFor()`.

When `inTextSymbol` is true, a leading symbol is left in the text instead of being pulled out into the `leadingSymbol` column.

### Widgets

- `YamlTextWidget`: renders already-parsed paragraphs.
- `YamlTextFromString`: convenience widget that parses and renders a string (e.g. `YamlTextFromString(text, useSymbolColumn: true)`).

Sizes follow the `CurrentZoom` provider (`fontSize * zoom / 100`), and R/V/A symbols follow `ThemeNotifier.classicDisplay`. See `docs/liturgical-symbols-font.md` for the glyph table.

## 2. PsalmParser

Parses psalms and canticles, keeping verse numbers.

```dart
PsalmParser.parseContent(String content) -> List<PsalmParagraph>   // paragraph -> Verse -> TextLine -> TextSegment
```

`PsalmParser` has its own `TextSegment`, `TextLine` and `Verse` models, defined in `psalm_parser.dart`; they are not shared with `YamlTextParser`. It leaves `R/` and `V/` as typed; `PsalmWidget` turns them into glyphs when rendering, and the PDF export (`lib/pdf/psalm_pdf.dart`) does the same on its side.

- `PsalmWidget`: renders the parsed paragraphs, with the verse numbers in a left column.
- `PsalmFromMarkdown`: convenience widget that parses and renders a string.

`PsalmParser.parseContent` is also what the PDF export uses (`psalmPdfWidgets(PsalmParser.parseContent(...), fonts)`), so changing the model affects both screen and PDF.

## 3. Online parsers

`LiturgyParserService.parse(Map? aelfJson)` is the entry point called by `LiturgyFormatter`. It returns a `LiturgyParseResult` (tab titles + `LiturgyTabData`), or a loading/error result when the JSON is null or malformed. It picks the parser from the JSON's keys:

- `messes` → `MassParser.parse`: the online mass.
- `informations` → `InformationParser.parse`: the information tab (liturgical day, year and psalter week, and each liturgical option's colour, name and degree).
- anything else → `OfficeParser.parse`: the JSON is an office, and each part of it becomes a tab.

The online liturgy is the original, working feature; keep it working for users who switch the offline version off.
