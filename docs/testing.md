# Testing

Two lanes, split by how fast they are and what they protect.

| Lane | Runs | Command | Time |
| --- | --- | --- | --- |
| Unit + widget (`test/`) | Every commit | `flutter test` (or `dart tool/test_runner.dart`) | ~15s |
| Integration (`integration_test/`) | On demand, by hand | `scripts/run_integration_tests.sh` | ~2.5min |

## Why this split

The offline liturgy (`offline_liturgy_*` views, the `offline_liturgy` package)
sits behind the `feature_offline_liturgy` flag, which is now **on by default**
("Lancer la nouvelle version de AELF" in the settings). Users who switch it off
get the online AELF API path — mass, the Divine Office hours and the liturgical
informations — and a lot of UI is shared by both.

So the tests exist mainly to answer one question: *did this change break the
online liturgy, or the widgets both liturgies share?* The unit lane answers it
in seconds on every commit; the integration lane can confirm it against the real
app, when run by hand. Tests that need the online path seed the flag to `false`
explicitly rather than relying on the default.

## Unit and widget tests — every commit

`flutter test`. No device, no network, no emulator.

`flutter test` interleaves everything the app prints (API downloads, liturgy
state logs) with its progress lines. For a readable run, use the wrapper CI
uses:

```
dart tool/test_runner.dart                        # like `flutter test`
dart tool/test_runner.dart -- test/utils          # any flutter test args after --
dart tool/test_runner.dart --junit build/test-results/unit.xml -- --coverage
dart tool/test_runner.dart --verbose              # also echo every print
```

It prints nothing for passing tests; for each failure, the output captured
during *that* test, then the error and stack; then a per-file summary and the
`flutter test … --plain-name …` commands to rerun what failed. `--junit` writes
a JUnit XML report. It honours `FLUTTER` (e.g. `FLUTTER="fvm flutter"`).

```
test/
  fixtures/      AELF API payloads, shaped exactly as they reach the parsers
  parsers/       MassParser, OfficeParser, InformationParser, routing
  utils/         correctAelfHTML, settings defaults, share URLs, colours,
                 region sync, current office, user agent
  models/        OfficeHeaderInfo.fromApi (the drawer header)
  states/        FeatureFlagsState, CurrentZoom, LiturgyState coherence,
                 offline header helpers (primary celebration, season text)
  widgets/       extractVerses, drawer visibility, verse alignment, rendering,
                 about popup (latest changelog entry as « Nouvelle version »)
  data/          appSections integrity
  pdf/           PDF export: YamlTextParser/PsalmParser → package:pdf
                 renderers, psalm-tone SVG scores, and the per-office content
                 assemblers (Mass, Lauds, Vespers, Compline,
                 Tierce/Sexte/None, Readings)
```

The load-bearing ones:

- **`test/fixtures/`** — trimmed but structurally faithful captures of the
  online API. `LiturgyState._getAELFLiturgyOnWeb` strips every key but the
  requested type, so each fixture has a single top-level key. If a test reading
  one of these fails, the online rendering changed.
- **`parsers/`** — characterization tests over the three parsers that turn API
  payloads into liturgy tabs. Tab order, antiphon lookup, the répons stitching,
  the doxology, degraded payloads.
- **`widgets/online_liturgy_rendering_test.dart`** — the widest net: fixture
  JSON → `LiturgyParserService` → `LiturgyWidgetBuilder`, pumped the way
  `LiturgyFormatter` pumps it. Every tab must build without throwing.
- **`utils/settings_test.dart` + `states/feature_flags_state_test.dart`** — the
  offline flag is on on a fresh install (the font is sans-serif, Flutter's
  default), and `FeatureFlagsState` agrees synchronously, before the async
  prefs load resolves, or with the value `main()` preloaded.
- **`widgets/left_menu_sections_test.dart`** — nothing offline is listed while
  the flag is off; every online office it replaces has an offline twin to step
  into when the flag is on. Only the Bible never swaps: every office, Mass
  included, has an offline twin (`messes` → `offline_mass`).
- **`widgets/french_ui_labels_test.dart`** — the Bible catalogue and search
  expose sentence-case French labels without changing book navigation or sorting.
  The Bible search test opens the bundled database read-only, verifies actual
  chapter titles and checks that both sorting buttons still work.
  `models/office_header_info_test.dart`, `widgets/shared_office_header_test.dart`,
  `widgets/office_additional_info_test.dart` and `parsers/information_parser_test.dart`
  distinguish the lowercase weekday cycle adjectives from the uppercase Sunday
  cycle letters, in both offline and online paths. Known generic historical
  API headings use French casing while named feasts retain their proper names.
  The shared psalm/antiphon
  widget test checks the full, red rubric « On ne reprend pas l’antienne. ».
- **`widgets/verse_alignment_test.dart`** — the layout invariant from
  `CLAUDE.md`: `BibleVerseId`, `verseIdPlaceholder` and `liturgyRowIndentWidth`
  measure the same width at every zoom level, and the right gap stays 15px.
- **`pdf/`** — the PDF export (the "Partager" button, for every offline
  office). `yaml_text_pdf_test.dart` and `psalm_pdf_test.dart` check the two
  package:pdf renderers against `YamlTextParser`/`PsalmParser`'s own parsed
  output (not against raw text — the parsing rules themselves are covered by
  `parsers/yaml_text_parser_test.dart`), including a real `pw.Document.save()`
  round-trip so an unencodable glyph (e.g. a font that can't render the
  curly apostrophe) fails the test instead of only surfacing on a device.
  `office_pdf_widgets_test.dart` checks the A/ antiphon marker rules
  (`pdfAntiphonsFrame`/`pdfEvangelicAntiphonsFrame`) against
  `AntiphonWidget`/`evangelic_canticle_display.dart`'s own marker logic
  (single/first/second/third, or yearA/B/C for an evangelic canticle),
  the same round-trip way. It also unit-tests `displayCanticleFor` — the
  Benedictus/Magnificat/Nunc dimittis' Latin/Greek variant picked for
  `LiturgyState.canticleLanguage`, the same way
  `evangelic_canticle_display.dart`'s `_displayPsalm` does — directly
  against the expected title/content, since the office-level tests below
  only prove each language renders without throwing, not which text came
  out.
  `office_pdf_export_test.dart` checks the exported file's title and the
  page footer's alternating sides (`pdfFooterEnds`).
  `psalm_tone_pdf_test.dart` checks `pdfPsalmTone`/`pdfPsalmTones` against a
  score shaped like a real `assets/svg/psalm-tones/*.svg` file (a `<style>`
  element, a bold red mediant mark using the antiphon-red
  `color="rgba(...)"` notation, an embedded MIDI `<metadata>` block) the
  same round-trip way, so a font-lookup or XML regression throws here
  rather than only in a shared PDF.
  `morning_office_pdf_test.dart`, `mass_office_pdf_test.dart`,
  `vespers_office_pdf_test.dart`, `compline_office_pdf_test.dart`,
  `middle_of_day_office_pdf_test.dart` and `readings_office_pdf_test.dart`
  each assemble a representative office end to end the same way, including
  a psalm-tone score on a psalmody entry (and, for Lauds/Vespers, on the
  invitatory and the canticle) to prove `buildXxxOfficeContent` wires
  `PsalmEntry.svgData`/`Invitatory.psalmsSvgData`/`HourPrayer.canticleSvgData`
  in at the same place `PsalmToneWidget` occupies on screen — present only
  when the app's `psalmTones` setting loaded them, which today is only ever
  true for Lauds and Vespers (see `CelebrationContext.psalmTones` in
  `offline_liturgy`).

  Every office's hymn choice (Lauds, Vespers, Compline — both its own hymn
  and its closing Marian hymn —, Tierce/Sexte/None, Readings) now exports
  the one actually chosen on screen: `HymnSelectorWithTitle` was lifted from
  an uncontrolled widget owning its own `selectedIndex` to a controlled one
  (`selectedIndex`/`onSelected`, the same shape as `ReadingChoiceSelector`),
  with the index itself held by the office's own top-level State — directly
  (`_MorningOfficeDisplayState`, which is a true `StatefulWidget` like
  Mass's `_MassOfficeDisplayState`) or, for the offices whose display widget
  is deliberately `StatelessWidget` (Vespers, Compline, Tierce/Sexte/None,
  Readings), one level up, in their `_XxxViewState`
  (`BaseOfficeViewState`/`_ComplineViewState`). Each `buildXxxOfficeContent`
  now takes a `selectedHymnIndex` (Compline also a `selectedMarialHymnIndex`)
  and picks the hymn with the shared `selectedHymnEntry` helper
  (`office_pdf_widgets.dart`), clamped exactly like
  `HymnSelectorWithTitle`/`ReadingChoiceSelector` already clamp it on
  screen — unit-tested directly in `office_pdf_widgets_test.dart`, the same
  way `displayCanticleFor` is. `test/widgets/hymn_selector_test.dart` checks
  the controlled widget itself: picking an item calls `onSelected` rather
  than changing its own display, and a rebuild with a new `selectedIndex` is
  what actually changes what's shown. Each office-level PDF test adds a
  "every hymn offered renders" case the same way the canticle-language ones
  do.

  One deliberate simplification remains, documented inline at its call site
  (`readings_office_pdf.dart`) and deferred rather than fixed: the Office of
  Readings' biblical/patristic reading choice, when a memorial proposes more
  than one, always exports the first proposed one — that choice lives in a
  nested widget's own State (`_BiblicalReadingTabState`/
  `_PatristicReadingTabState`), one level *below* the office's own
  `_ReadingsViewState`, with no non-invasive way to read it from the export
  code. Fixing it would mean the same kind of lift the hymn choice just got.

  `pdf_page_break_test.dart` checks `pdfWithPageBreaks`
  (`pdf_page_break.dart`): a title falling in the last quarter of a page
  starts the next one, titles in a row stay together, and the rest of the
  text flows freely.

### Region, location and office coherence

The riskiest coupling between the online and offline liturgies is the region
pair, and it has its own tests.

The app carries two region notions of very different sizes:

| | Count | Source |
| --- | --- | --- |
| Online regions | 8 | what `api.aelf.org` accepts |
| Offline locations | ~65 | the `offline_liturgy` tree: continents, countries, every French diocese |

Picking an offline location therefore has to be *translated* into an online
region, because the online path (offices, Mass, liturgical informations) is
what everyone sees while the flag is off. `lib/utils/region_sync.dart` owns
that rule: walk the location up its parent chain until a known country is
reached, treat any id containing `africa` as `afrique`, and fall back to
`romain` at a root.

- **`test/utils/region_sync_test.dart`** runs it over the **real** location
  tree. The load-bearing assertion is that *every* node resolves to a region
  the API accepts — and to one `ShareHelper` accepts, so a share link cannot
  quietly point at the wrong calendar. A new diocese cannot slip through.
- **`test/utils/current_office_test.dart`** walks all 24 hours for a Sunday and
  a weekday, with the flag both ways, and checks every result is a section
  `appSections` defines *and* one `LeftMenu` lists for that flag state.
  Opening on a hidden section would strand the user. It also checks the date
  of the office (the previous day's Compline before the Readings, 3h by
  default, across month and year
  boundaries) and the delay before reopening on the current office: 1 hour,
  2 hours with the online liturgy. With start times set by the reader, it
  checks that the offices, Sunday Mass and the change of day follow them, that
  the online liturgy ignores them, and that moving the start of the Readings
  does not by itself change the day shown.
- **`test/utils/office_schedule_test.dart`** keeps those start times
  consistent (offices in the order of the day, Sunday Mass between the
  Readings and Sext) and checks their storage: the defaults (Readings 3h,
  Lauds 7h, Sunday Mass 8h, Terce 9h, Sext 12h, None 15h, Vespers 18h, Compline
  21h) on a fresh install or an unreadable value.
- **`test/widgets/office_hours_screen_test.dart`** sets a time in the settings
  screen, resets it, and checks a time breaking the order is refused.
- **`test/widgets/movable_feasts_screen_test.dart`** checks each choice of the
  movable feasts screen changes its own feast's date.
- **`test/states/liturgy_state_coherence_test.dart`** builds a real
  `LiturgyState` and checks it applies all of that: startup defaults, an
  invalid stored region being replaced and written back, `selectOfflineLocation`
  syncing the online region, the two selections persisting independently, and
  the cache date arithmetic.
- **`test/states/legacy_download_test.dart`** — the online offices are
  downloaded ahead only in the legacy (online) mode, every office of the
  coming days, and a dropped connection (`SocketException`, as api.aelf.org
  resets some of the parallel requests) only skips that office instead of
  escaping as an unhandled error — which is what made `feature_flag_test`
  fail intermittently.

That last one needs a little setup, which the file does for you: `sqflite_ffi`
as the database factory and a mocked `path_provider` channel. Plugins that stay
unmocked (`device_info`, `connectivity`) are expected to fail there — the
production code degrades rather than throwing, and that degradation is itself
asserted.

Geolocation picks the offline location automatically instead of the user
doing it by hand — see `docs/geolocation.md` for the full workflow (every OS
permission state, what happens when it is revoked after being granted,
ambiguous detection when the position matches more than one registered
location, the no-renag-until-it-changes rule, the Android/iOS-only platform
gate). Covered by **`test/widgets/geolocation_setting_test.dart`** (the
settings toggle) and **`test/widgets/geolocation_access_banner_test.dart`**
(the app-wide warning when access is revoked after being granted), both
mocking the geolocator method channel rather than touching a real device
position; **`test/widgets/ambiguous_detection_dialog_test.dart`** (the
multi-candidate dialog) and **`test/utils/geolocalisation_service_test.dart`**
(the `proposalSignature` dedup key), neither needing a position at all.

### Celebration and common selection across offices

`SelectedCelebrationState` and `LocalSolemnitiesState` (see `docs/office_display.md` §10) make a
choice made in one office carry over to the others, and to Mass — exactly the kind of
cross-widget state that's easy to get right for one office and silently wrong for another one
keyed differently (that happened once: Mass keys its own celebration map differently from every
other office, so comparing raw map keys instead of `celebrationIdentity` dropped the user's
selection when switching between an office and Mass).

- **`widgets/office_celebration_choice_test.dart`** — choosing another celebration brings the one
  held as a local solemnity back to its own rank, in every office (and at Vespers, whose list
  `LiturgyState` detects again).
- **`widgets/inherited_common_test.dart`** — the Common inherited from another office (including
  "no common"), with the Sunday-Vespers trap case: a Sunday's own Vespers never show a Common
  selection, so a Common picked elsewhere must not leak into a Sunday's own First/Second Vespers.
- **`widgets/local_solemnity_test.dart`** — promoting a celebration to a local solemnity (long
  press / checkbox) and its 36h lifetime.
- **`widgets/reading_choice_test.dart`** — choosing among several alternative readings, including
  Mass's day-vs-feast reading source choice.
- **`states/resolve_primary_celebration_test.dart`** — `LiturgyState.resolvePrimaryCelebration`
  must honour `SelectedCelebrationState` under the exact same rule `BaseOfficeViewState._loadOffice`
  applies, or the drawer header would name a different celebration than the one on screen.

### Liturgical languages: Hebrew, Greek and Latin psalms and canticles

Offline-only (`psalms_display.dart`, `evangelic_canticle_display.dart`,
`popup_menu_choices.dart`): a psalm/canticle may carry a Hebrew or Greek
variant (never both), and the three evangelic canticles (Benedictus,
Magnificat, Nunc dimittis) may carry Latin and Greek ones. The two
preferences are independent and each text resolves its own language on its
own — the risk is one text's missing variant leaking the previous text's
font or text direction instead of falling back to French.

- **`widgets/original_psalm_language_toggle_test.dart`** — the shared
  French/original-language preference for psalms and OT/NT canticles:
  content, font and `TextDirection` always agree; subtitle and commentary
  stay French even when the variant has none; the regression case is a
  Hebrew-only psalm and a Greek-only NT canticle rendered together, where
  turning the preference on must not paint the Greek text with the Hebrew
  font/RTL direction.
- **`widgets/canticle_language_toggle_test.dart`** — the evangelic
  canticles' own French → Latin → Greek → French rotation, independent of
  the psalms/OT-NT-canticles preference above and, unlike it, shown
  regardless of "mode développé"/"mode simplifié".
- **`widgets/popup_menu_choices_test.dart`** — the "Psaumes et Cantiques en
  langues anciennes" 3-dot menu entry that drives the psalms/canticles
  preference: hidden outside "mode développé", unhighlighted by default,
  and highlighted (like a selected votive office) after selection.

### Optional imprecatory verses

`widgets/imprecatory_brackets_test.dart` checks that only the square brackets in a
psalm use the rubric color, in both light and dark themes. Parentheses, text
outside the psalm renderer, and PDF output remain unchanged. The widget
tests also check at phone width that Psalm 58 retains its surrounding text
when filtered by the engine, and that the markers left in place of omitted
verses (`[6–9]`) use the rubric color and the verse number size.

### Scrolling and zooming long texts

Offices and Bible chapters carry a scrollbar whose thumb can be dragged
(`reading_scroll_area.dart`). Each scroll view (office tab, Bible page) needs
its own controller: with a shared one, the thumb cannot tell which text it
moves. The pinch zoom anchors the text under the fingers across all of these
controllers (`scroll_anchor.dart`).

- **`widgets/reading_scroll_area_test.dart`** — the thumb moves through the
  text in scroll mode and in tabs, each tab keeping its own position; every
  tab of a real office has exactly one scroll view, of a height known from
  the start (the thumb must not change size while scrolling); the thumb stays long
  enough to be grabbed; a tab kept alive off screen is not the one anchored
  by a zoom; scrolling, in tabs
  or in scroll mode, does not repaint the text; the thumb is hidden while a
  pinch magnifies the content;
  desktop platforms add no second scrollbar.
- **`widgets/pinch_zoom_area_test.dart`** — pinching zooms even over a scroll
  view, and leaves the text under the fingers in place, in every layout.

### Shared widgets and the theme

A lot of the UI is used by *both* liturgies, so a change made while building
the offline one lands straight on the online one users see today:

| Shared | Used by | Test |
| --- | --- | --- |
| `theme_provider.dart` | every screen | `utils/theme_provider_test.dart` |
| `LeftMenuOfficeHeader` | online API + offline header | `widgets/shared_office_header_test.dart` |
| `LiturgyRow`, `LiturgyPartTitle` | all online parts + 10 offline widgets | `widgets/shared_liturgy_parts_test.dart` |
| `BibleVerseId`, `verseIdPlaceholder` | online content + offline psalms | `widgets/verse_alignment_test.dart` |
| drawer chrome | every section | `widgets/shared_drawer_chrome_test.dart` |
| `YamlTextParser` | shared titles + all offline text | `parsers/yaml_text_parser_test.dart` |

The theme's two `ThemeExtension`s are the subtle part. Widgets reach them
through `AelfLectureColors.of` / `AelfLiturgicalColors.of`, which **fall back
to a hardcoded palette** when the extension is missing rather than failing — so
forgetting to register one on a theme changes colours silently. The tests
assert both themes carry both extensions, and that `ThemeNotifier.currentTheme`
keeps them through its `copyWith`.

`LeftMenuOfficeHeader` is the clearest shared surface: the same widget renders
the header whether the office came from the API or from `offline_liturgy`,
because both are normalized through `OfficeHeaderInfo` first. One test renders
the same day from both sources and checks they come out identical; another
checks an English offline colour name resolves to the same colour as its French
API equivalent.

### Adding a fixture

Drop the JSON in `test/fixtures/`, keep a single top-level key, and load it
with `loadFixture('name.json')`. See `test/fixtures/README.md`.

## Integration tests — on demand

They drive the real app on a real device or desktop. They are slow and crashed
CI, so neither CI nor the pre-push hook runs them: launch them by hand.

```
scripts/run_integration_tests.sh                    # everything, on linux
scripts/run_integration_tests.sh linux              # same, explicit
scripts/run_integration_tests.sh emulator-5554      # on an Android device
scripts/run_integration_tests.sh linux integration_test/feature_flag_test.dart
scripts/run_integration_tests.sh macos integration_test/feature_flag_test.dart
```

On a Mac without the project team's Apple certificate (the CI VMs, most
contributors), sign the app ad hoc through the build settings Flutter passes to
xcodebuild — the project files stay untouched:

```
FLUTTER_XCODE_CODE_SIGN_IDENTITY=- FLUTTER_XCODE_CODE_SIGN_STYLE=Manual \
  FLUTTER_XCODE_DEVELOPMENT_TEAM= \
  scripts/run_integration_tests.sh macos integration_test/feature_flag_test.dart
```

`scripts/ci_integration_tests.sh <files>` sets these for you. On Linux, `ci_integration_tests.sh` installs the GTK
toolchain and runs the files on `linux` under Xvfb.

Run one file at a time. `flutter test integration_test -d linux` starts a fresh
app instance per file and they race for the same debug connection — the script
exists to avoid that. Each file goes through `tool/test_runner.dart` and gets
its own report in `build/test-results/integration-<file>.xml`.

| File | What it protects | CI |
| --- | --- | --- |
| `app_launch_test.dart` | the app boots, the shell renders, navigation works | blocking |
| `online_liturgy_test.dart` | with the flag off, every online office opens; nothing offline leaks in | blocking |
| `feature_flag_test.dart` | fresh install is on the offline offices; the menu swaps correctly both ways; the settings open the office hours and movable feasts screens | blocking |
| `offline_liturgy_test.dart` | the in-development offline offices | non-blocking |

`offline_liturgy_test.dart` is `allow_failure: true`: a half-finished offline
office should report itself without holding up a merge request that only
touches the online liturgy. Being non-blocking also means a real failure can
sit there unnoticed, as one did: *"each offline office opens and renders
something"* failed for an asset the app handles perfectly well
(`psalms/greek/PSALM_109.yaml` — a psalm has no Greek original), because
asking the bundle for an absent asset reports an error to
`FlutterError.onError`, and the suite fails on any error that arrives during
a test, even after it has completed. `FlutterDataLoader` now checks the asset
manifest before reading, so an expected miss stays quiet
(`test/utils/flutter_data_loader_test.dart` pins the contract; the
integration test is what actually caught it, since a plain `flutter test`
does not report those).

### Conventions

The drawer only builds the rows near the screen, and its last one
("Calendrier Liturgique") is below the fold of the default desktop window: the
harness scrolls the drawer to tap a section (`tapSection`, `tapSectionByName`)
and to list them (`listedSections`, `listedSectionNames`, both async). Reading
the built rows alone misses sections, and makes an "is not listed" assertion
pass for the wrong reason.

Two rules keep the suite stable — `integration_test/helpers/app_harness.dart`
has the details:

1. **One app launch per file**, inside a single `testWidgets`. The app owns
   timers, a connectivity listener and in-flight AELF requests; relaunching it
   in the same process stacks those and leaks errors between tests.
2. **No assertions on liturgy text.** These tests assert navigation and
   feature-flag behaviour, so they pass with or without a reachable AELF API.
   Content correctness belongs in the unit lane.

The harness also handles the two things that otherwise break every run:

- `launchApp()` calls `runAelfApp()`, not `main()` — `main()` installs a
  binding and the integration binding is already installed.
- It seeds `keyLastVersionInstalled` so the "what's new" dialog does not open;
  its modal barrier swallows every tap. Pass `showWhatsNew: true` to test it.

- `tapSection()` / `tapSectionByName()` scroll the menu entry into view
  before tapping it. The last entries (Complies, the offline calendar) sit
  below the fold of a short window — the macOS VMs, arm64 Linux — and a tap
  there lands outside the list, so the page never changes and the test times
  out with "the app bar still shows …".

`pumpAndSettle` is unusable here: the app keeps a one-minute periodic timer
alive, so the frame queue never drains. Use `settle()`, `waitFor()` or
`waitForStableTitle()` from the harness instead.

### flutter drive

`test_driver/integration_test.dart` exists for the cases `flutter test` cannot
cover — screenshots, or a device only the driver can reach:

```
flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/online_liturgy_test.dart \
  -d linux
```

## Rules and the pre-push gate

Every change ships with tests, the tests are run locally before pushing, and
this document is updated when the suite changes. `CLAUDE.md` spells this out
for coding agents; `scripts/git-hooks/pre-push` enforces it for everyone who
installs it:

```
git config core.hooksPath scripts/git-hooks     # once per clone
```

For the commits being pushed (compared with what the remote already has, or
with `master` for a new branch) it blocks the push when:

| Check | Blocks when |
| --- | --- |
| tests follow code | `lib/` changed by 100+ lines (`AELF_BIG_CHANGE_LINES`) and nothing under `test/` or `integration_test/` did |
| docs follow tests | a `*_test.dart` was added, removed or renamed, or `tool/test_runner.dart`, `scripts/run_integration_tests.sh`, `integration_test/helpers/` or `.gitlab-ci.yml` changed, and this file did not |
| formatting | a pushed `.dart` file is not `dart format`ted (only the files in the push) |
| unit + widget | `dart tool/test_runner.dart` fails |

A push that touches no code (docs, assets…) skips the checks. Tests run against
the working tree, and uncommitted changes are listed.

The hook does not run the integration tests: they launch the app and take too
long. It sticks to bash 3.2 (macOS's `/bin/bash`), as does
`scripts/run_integration_tests.sh`: no `mapfile`, and no `"${arr[@]}"` on an
array that may be empty (`set -u` calls it unbound there; use
`${arr[@]+"${arr[@]}"}`).

Overrides are for deliberate exceptions only: `AELF_ALLOW_NO_TEST_CHANGES=1`
(e.g. a pure move or rename), `AELF_ALLOW_NO_DOC_CHANGES=1`, and
`git push --no-verify` for everything. Agents must not use them unless the
user asks.

## Marionette

`marionette_flutter` exposes the running app to an MCP client for interactive
exploration — inspecting the widget tree, tapping, entering text, hot reload.
It is a **development** tool, not part of CI: it needs an app someone already
started, and it has no assertions.

It is a `dev_dependency` and is not wired into `lib/main.dart`, so it never
ships in a release build. Its entry point is `tool/main_marionette.dart`, which
installs `MarionetteBinding` and then calls `runAelfApp()`.

Use it to work out how to reach a screen, then encode what you learned as an
`integration_test/` case.

```
flutter run -d linux -t tool/main_marionette.dart   # note the VM service URI it prints
```

Most widgets carry no `ValueKey`, so Marionette matches them by text or type.
Add keys where you need reliable targeting.

## CI

`.gitlab-ci.yml`, `test` stage:

| Job | When | Blocking |
| --- | --- | --- |
| `format` | branch push + MR | no (pre-existing) |
| `analyze` | branch push + MR | yes (`--no-fatal-infos`) |
| `unit-test` | branch push + MR | yes |

`analyze` passes `--no-fatal-infos` because the tree carries pre-existing style
lints; new warnings and errors still fail the job.

Runners: every job runs by default on the self-hosted Mac mini, in a
throwaway macOS VM (Tart, image `aelf-ios`). The jobs source
`scripts/ci_flutter_env.sh` to get Flutter on `PATH`. When the Mac is down, **Run pipeline** with
`RUNNER=gitlab` sends the same jobs to GitLab's shared Linux runners
(`saas-linux-small-amd64` / `saas-linux-medium-amd64`). See
`docs/ci-macos-runner.md`.

### Test reports

`unit-test` uploads its JUnit files
(`build/test-results/*.xml`, also kept as artifacts for a week, pass or fail)
as `artifacts:reports:junit`. GitLab shows them in the pipeline's **Tests** tab
and in the merge request's **Test summary**, compared against `master`. Each
test case carries the output captured while it ran, so a failure's app logs are
one click away rather than somewhere in the job log.

### One pipeline per ref

Feature branches only run in merge request pipelines: pushing a branch without
an MR runs nothing, and opening the MR starts its single pipeline. `master` and
tags run on push, and **Build > Pipelines > Run pipeline** still works on any
branch (e.g. for a manual `build-android` without an MR). Pipelines superseded
by a newer commit are auto-cancelled (`interruptible: true` by default;
`deploy-ios` opts out).

Don't go back to keying branch pipelines on `$CI_OPEN_MERGE_REQUESTS`: pushing
a branch and opening its MR right after races, and runs both pipelines.

- **`test/utils/divine_name_test.dart`** and the divine-name case in
  **`test/pdf/yaml_text_pdf_test.dart`**: render the existing uppercase
  `SEIGNEUR` marker as a full S plus smaller capitals, in Bible verses,
  offline readings (including a decorated initial) and online HTML. Ordinary
  `Seigneur`, whole-capital incipits and the copied source remain intact.
  PDF keeps the word together rather than wrapping between its two sizes.
