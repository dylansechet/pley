# Instructions for coding agents

Pley is a self-hosted media server: a Rust server (`apps/server`) with the
React web app it embeds (`apps/web`), a separate Rust transcoder that runs
FFmpeg (`apps/transcoder`), and apps for desktop, Android, Kodi, Roku,
Samsung TV, LG TV and Xbox. [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) has the
architecture, the repository's layout and every build and test command.

## Before you change something

Read the doc for the part you touch; they say how things work and why.

| Part | Read |
|---|---|
| Anything people see or set | Its page in the [user guide](docs/guide/quick-start.md) (`docs/guide`, whose pages [pages.json](docs/guide/pages.json) lists) |
| Server, its HTTP API, app sign-in | [docs/API.md](docs/API.md), the OpenAPI description in [apps/server/openapi](apps/server/openapi), [SECURITY.md](SECURITY.md) |
| Scans, metadata, NFO and `.strm` files, the Plex import | [How the server works](docs/DEVELOPMENT.md#how-the-server-works) |
| Transcoder and its protocol | [docs/TRANSCODER.md](docs/TRANSCODER.md) |
| Quality, Automatic, playback decisions | [docs/QUALITY.md](docs/QUALITY.md) |
| Themes, colors, the look of every app | [docs/THEMES.md](docs/THEMES.md) |
| Data folder, caches, backups | [docs/STORAGE.md](docs/STORAGE.md) |
| Plex- and Jellyfin-compatible APIs, tokens for other apps | [docs/COMPATIBILITY.md](docs/COMPATIBILITY.md) |
| Android, Kodi, Roku, Samsung, LG and Xbox apps | [docs/ANDROID.md](docs/ANDROID.md), [docs/KODI.md](docs/KODI.md), [docs/ROKU.md](docs/ROKU.md), [docs/TV_PLATFORMS.md](docs/TV_PLATFORMS.md) (Samsung), [docs/LG.md](docs/LG.md), [docs/XBOX.md](docs/XBOX.md) |
| Apple apps (iPhone, iPad, Mac, Apple TV) | [docs/APPLE.md](docs/APPLE.md) |
| Docker, Unraid, Windows, services | [deploy/README.md](deploy/README.md) |
| Licenses and dependencies | [LICENSING.md](LICENSING.md) |
| Versions, changelogs, CI | [docs/RELEASING.md](docs/RELEASING.md) |

## Check your work

Run the checks for what you changed before you call it done; CI runs them
too, each app's workflow when that app changes.

| You changed | Run |
|---|---|
| Rust (server, transcoder, protocol) | `cargo clippy --workspace --all-targets`, `cargo fmt --all`, `cargo test -p <crate>` (the whole workspace before a large change) |
| A Rust dependency | `scripts/check-licenses.ps1` and `cargo deny check licenses` |
| An API route, its fields or who may call it | `bun scripts/openapi.mjs --check`, and `cargo test -p pley-server`, which holds the server's answers to `apps/server/openapi` |
| Web or desktop app | `bun run check` (type check, ESLint, Vitest) |
| Docs, or an app's English words | `bun scripts/check-spelling.mjs` |
| Docs, or a page of the guide | `bun scripts/check-docs.mjs` (links, headings and `pages.json`) |
| Samsung app, `packages/tv` | `bun run tv:check` |
| Native Samsung app (`apps/tizen-native`), `packages/tv/test/fixtures` | `dotnet test apps/tizen-native/test/Pley.Tv.Core.Tests`, `dotnet build apps/tizen-native/src/Pley.Tv.Tizen` (and `bun run tv:check` for a fixture) |
| A NuGet package | `bun scripts/check-nuget-licenses.mjs` after a build (`--write` when the packages the app ships change) |
| LG app | In `apps/webos`, a workspace of its own: `cargo clippy --workspace --all-targets`, `cargo fmt --all`, `cargo test --workspace`; for a Rust dependency there, also `scripts/check-licenses.ps1`, `cargo deny check licenses` and `cargo xtask check --licenses-only` |
| Xbox app | In `apps/xbox`, a workspace of its own: `cargo clippy --workspace --all-targets`, `cargo fmt --all`, `cargo test --workspace`; `cargo xtask check` after `cargo xtask build` |
| `apps/webos/crates`, other than `app` and `webos` | The LG app's checks and the Xbox app's: both are built from these crates |
| Roku app | `bun install && bun run check` in `apps/roku` |
| Kodi add-on | `python -m unittest discover -s tests` in `apps/kodi` |
| Android app | `./gradlew testDebugUnitTest lintDebug` in `apps/android`; `pwsh ../../scripts/check-android.ps1` after `assembleStoreRelease` when libraries change |
| Apple app (`apps/apple`) | `swift test --package-path apps/apple/PleyKit`, and the `xcodebuild` builds in [docs/APPLE.md](docs/APPLE.md#building-and-testing) |
| Docker image | built and checked by CI (`.github/workflows/server.yml`) |

**Languages.** The server and every app (web and desktop, Samsung, LG,
Xbox, Android, Apple, Kodi and Roku) are in English, French, Spanish, German,
Polish, Turkish, Simplified and Traditional Chinese, Japanese and Korean
(`en`, `fr`, `es`, `de`, `pl`, `tr`, `zh-CN`, `zh-TW`, `ja`, `ko`; Apple's catalogs use
`zh-Hans` and `zh-Hant`). As the last step of a change, put every word people read in each
language: no text written into the code. Where each keeps its words:

| App | Words | How |
|---|---|---|
| Web and desktop | `apps/web/src/i18n/locales/<language>/<namespace>.json`, `apps/desktop/src/locales/<language>.json` | i18next: `t("key")`, `{{name}}` for values, `_one`/`_other` for counts, plus `_many` in French and Spanish and `_few` and `_many` in Polish; in `<Trans>`, tags named for what they mark, such as `<settings>`, since HTML's `<link>` reads as empty |
| Server | `apps/server/locales/<language>.json` | `i18n::t(language, "key")`; `t_with` for `{{name}}` values, `t_count` for counts |
| Samsung, web | `packages/tv/src/i18n/locales/<language>/<area>.json` | its own `t("key")` and `<Trans>`, in i18next's format |
| Samsung, native | `apps/tizen-native/src/Pley.Tv.Core/Locales/<language>/<area>.json` | `Strings.T`, `Strings.Count`, in i18next's format |
| LG and Xbox | `apps/webos/crates/i18n/locales/<language>/<area>.json` | `pley_i18n::t!("area.key")`, checked against the English catalogs as the code builds; `t!("key", name = value)` for `{{name}}`, `count = n` for counts (in i18next's format) |
| Android | `apps/android/**/src/main/res/values{,-fr,-es,-de,-pl,-tr,-zh-rCN,-zh-rTW,-ja,-ko}/strings_<area>.xml` | Android resources: `stringResource`, `pluralStringResource` (one and other, plus many in French and Spanish, few and many in Polish; only other in Chinese, Japanese and Korean); `UiText` for words made where nothing is drawn; the format functions' words from `formatWords` |
| Kodi | `apps/kodi/plugin.video.pley/resources/language/resource.language.{en_gb,fr_fr,es_es,de_de,pl_pl,tr_tr,zh_cn,zh_tw,ja_jp,ko_kr}/strings.po` | Kodi's .po files, read by the add-on itself (`i18n.py`): `kodi.text("name")` by the names in `kodi.TEXT`, `kodi.count("name", n)` for counts (`kodi.COUNTS`: four ids in a row, one, few, many and other); `%s` for values, `{name}` where languages order them differently; the windows' XML through `layout.WORDS` |
| Roku | `apps/roku/locales/<language>/<area>.json` | its own `t("area.key")` (`components/lib/I18n.brs`), in i18next's format; component XML sets no text, the code does |
| Apple | `apps/apple/{Pley,tvOS,TopShelf}/Localizable.xcstrings`, and `Localizable.xcstrings` in each PleyKit module with words | String Catalogs, the English the key: SwiftUI's literals (`Text("…")`, and `Text("…", bundle: .module)` in a module), `localized("…")` for words made in code, plural variations for counts (one and other, plus many in French and Spanish, few and many in Polish; only other in Chinese, Japanese and Korean); `python3 apps/apple/scripts/check-strings.py` checks them |

Write English first, then the other languages as a native speaker would
put them, in Pley's tone, and check that they fit where the TVs' fixed
layouts show them. Chinese, Japanese and Korean count every number the
same way: one `other` form in each app, the same words in Kodi's four count
ids. Japanese puts the counter in the words ("{{count}}話",
"アルバム{{count}}枚"), writes 。 and 「」 in sentences, and no space beside
"Pley". Korean puts the counter in the words ("영화 {{count}}편"), and
never a particle right after a `{{value}}`, whose last sound decides it
(은/는, 이/가, 을/를): it rewords instead ("로그인됨: {{name}}"). Polish counts in
four forms, as CLDR has them: one (1), few (2–4, 22–24…, but not 12–14), many
(0, 5–21, 25…) and other (a fraction); where English has `_one` and `_other`,
Polish has all four. German counts as English does, in `one` and `other`
(Kodi's four count ids: one, other, other, other). Turkish counts so too,
but keeps the noun singular after a number ("5 bölüm"), so its two forms are
often the same words; it never puts a suffix on a `{{value}}`, whose ending
it can't know ("Son eklenenler: {{library}}"). Dates and numbers go
through the language shown:
`currentLocale()` (`@/i18n`) on the web, `formatNumber`/`formatDate` in
`packages/tv`, `Strings.Culture` in the native app, `pley_i18n::number`
and `decimal` in the LG and Xbox apps, `shownLocale()` and `formatWords` on
Android, `ShownLanguage.locale` on Apple, `kodi.number`/`kodi.decimal`
and `words.py` in the Kodi add-on, `i18nNumber` and `Format.brs` on Roku,
never the browser's or the device's default. The checks above test that
every language has every key, with the same values in it.

Fix what fails, including tests a change breaks elsewhere. Don't weaken or
skip a test to make it pass; if a test is wrong, say why in the commit.
Something you can't run (no device, no Docker) is said plainly, not
claimed as checked.

## Rules that must hold

**Licensing** ([LICENSING.md](LICENSING.md)). Pley is under the GNU
AGPL, version 3 only (`AGPL-3.0-only`, the root [LICENSE](LICENSE)), with
an additional permission for app stores; only the Kodi add-on is
GPL-2.0-or-later. Contributions come under the same licenses and the
Contributor License Agreement ([CONTRIBUTING.md](CONTRIBUTING.md),
[CLA.md](CLA.md)).

- `LICENSE` holds the AGPL's text unchanged, below the app store
  permission. Never edit the AGPL's text; a permission goes above it.
- Add no dependency that is only available under a copyleft license (GPL,
  LGPL, AGPL and the like) to the server, the transcoder or any app other
  than the Kodi add-on. `scripts/check-licenses.ps1` and `deny.toml` enforce
  this for Rust, `scripts/check-nuget-licenses.mjs` for the native Samsung
  app's NuGet packages.
- The transcoder runs `ffmpeg` and `ffprobe` as programs. Never link
  FFmpeg's libraries into it: that would bind it to FFmpeg's GPL.
- The server never depends on the `pley-transcoder` crate; it talks to the
  transcoder over HTTP with the types in `packages/transcoder-api`.
- Never copy the Kodi add-on's code into another part of Pley.
- The Android app takes no FFmpeg, mpv or GPL library and no new native
  code (`scripts/check-android.ps1` has the allowed library groups). The
  Samsung app's build fails on a bundled package that
  `packages/tv/src/licenses.ts` doesn't name.
- The LG app takes no FFmpeg (the TV's pipeline plays) and links only the
  TV's C library: SDL2, EGL and GLES, luna-service2, GLib and LG's media
  libraries are the TV's own, opened at run time with `dlopen`, never
  linked or shipped. `cargo xtask check` enforces the libraries and the
  crates' licenses.
- The Xbox app takes no FFmpeg either: it reads files itself, and the
  console's own decoders play them.
- Don't add license texts or headers of your own; new transcoder files
  start with `// SPDX-License-Identifier: AGPL-3.0-only`, as the
  others do.

**Security** ([SECURITY.md](SECURITY.md)).

- Every API route checks who is asking: an `AuthUser`, and the access check
  for its area (administrators, Live TV's access, a library's).
- A route apps may use is listed in `APP_ROUTES` in
  `apps/server/src/auth/scopes.rs` with the scope it needs, and the count
  in `every_app_route_is_on_a_real_path` goes up with it. Administration
  goes only to Pley's own apps, with the `server` scope, on an
  administrator's account, never with a TV's code. It never reaches what
  holds the server's keys and passwords (its settings, network, transcoder,
  Radarr and Sonarr, backups, Live TV's sources), and no answer an app gets
  carries a secret; nor one's own name, password, PIN, two-step sign-in,
  devices or apps.
- Input from outside (requests, files, IPTV providers, metadata sources) is
  bounded and checked: sizes, paths, formats. Pictures are served only as
  JPEG, PNG, WebP or GIF, never SVG or HTML from Pley's address.
- No secrets, tokens or personal data in logs, code, tests or docs.

**The API's description** ([apps/server/openapi](apps/server/openapi)).
Every endpoint of Pley's own API is described in OpenAPI, in the commit that
adds or changes it. The Plex- and Jellyfin-compatible APIs aren't.

- A route goes in the API router of `apps/server/src/api/mod.rs` with
  `.route(`, and in the file of its area: who may call it, its parameters and
  body, every field and answer, and an example. The test
  `every_route_is_described` fails without that, and prints a draft to start
  from.
- A test gets each success answer of a new endpoint. Only answers that a test
  gets are compared with the description, so one that none gets may be wrong
  without anyone noticing.
- When the two differ, find out which is wrong. Don't loosen the description,
  or add to `SENT_ON_PURPOSE`, only to make a test pass.

**Themes** ([docs/THEMES.md](docs/THEMES.md)). Every theme must be
readable by everyone, balanced and considered down to its last detail. The
web app draws only in the theme's colors (white and black only on pictures
and video), and `palettes.test.ts` holds every theme to WCAG's contrast. A
new theme or a color change keeps it passing, and gets looked at over
pictures in a dark and a light theme. Each profile keeps its own theme on
each device. Every app that offers themes, TV apps included, draws the same
themes and accents from `packages/themes/themes.json`, which its tests hold
it to; one that doesn't says so in its doc.

**Every app.** A feature people see is expected on every app (web and
desktop, Android phone and TV, Samsung, LG, Xbox, Kodi, Roku), the same way,
unless the platform can't; the app's doc says what it can't do. The native
Samsung app ports the Android TV app to C#, its screens and its rules. A
rule it shares with `packages/tv` is pinned by a fixture in
`packages/tv/test/fixtures`, and changes in both, with it; where Android
differs, the native app follows Android and its test says so.

**The brand** is written Pley in everything people read. Ids, binaries,
paths, packages and protocol tokens stay lowercase `pley`.

**Shared docs are for readers.** Docs and comments say what is and why.
Notes to the maintainer (open questions, assumptions, to-dos, test logs,
untested-on-device lists, a particular person's devices, addresses or
providers) never go in a tracked file, and neither do question numbers.
They go in `docs/QUESTIONS.md` or `docs/*.local.md`, which git ignores.

**A screenshot or recording is shown to the user before it goes public.**
A screenshot or an animation recorded from a device (`metrics.mjs record`,
`record-android.mjs`) shows whatever was on its screen: profile names,
titles, artwork, a server's address. Show the user the finished picture and
wait for their yes before attaching it to a pull request, an issue or
anywhere else people can see.

## Writing

- **English** is American in everything people read: color, favorite,
  center, license, canceled, program, -ize. Names in code, the API and
  file formats keep the spelling of what they name (XMLTV's
  `<programme>`). `bun scripts/check-spelling.mjs` checks the docs and
  the apps' English words.
- **Code** reads like the code around it: its naming, structure, error
  handling and comment density. Comments explain why, in plain sentences.
- **Docs** are plain and in the present tense: what Pley does, for whom,
  and how. Update the doc a change affects in the same commit:
  - A change people can see (a setting, a button, what an app does or
    can't do) goes in the page of `docs/guide` that covers it. The guide is
    for people who use or run Pley, and is published at
    [pley.media/docs](https://pley.media/docs): steps first, the words as
    the app shows them, short sentences.
  - A new page of the guide also goes in `docs/guide/pages.json`, with its
    path, label and description, in the group it belongs to.
  - A change to the API goes in both the OpenAPI description
    (`apps/server/openapi`: each area's file has its routes, fields, answers
    and who may call them) and [docs/API.md](docs/API.md) (how it behaves
    and why). `bun scripts/openapi.mjs openapi.json` joins the files into
    the description the website's reference is made from.
  - How something works inside goes in the developer docs in `docs/`.
- **Changelogs**: a line under `## [Unreleased]` in each changed app's
  `CHANGELOG.md`, saying what changed as a user sees it. Keep it short and
  plain, one sentence where it can be: what people see or can now do, not
  how Pley does it, what it did before or why. Where a setting is and what
  it does are said once, in the server's line, not again in each app's
  ("When the server has video transcoding turned off, the Quality menu
  offers only Original."). Don't open each line with the app or the
  device ("On Android TV, …"): lines for one device alone follow the
  others in their section, under one line that names it ("On Android
  TV:"). Add to a line about the same thing rather than writing another.
- **Formatting**: `cargo fmt` (max width 120) for Rust; ESLint and the
  existing style for TypeScript. The repository doesn't use Prettier: don't
  run it.
- Line endings are LF, except `.ps1`, `.cmd` and `.bat` (CRLF), as
  `.gitattributes` says.

## Commits

- One logical change per commit, with what it needs (code, tests, docs,
  changelog).
- The subject starts with the area and says, briefly, what changed as a
  user sees it: `server: Live TV starts at the last keyframe`, `web: …`,
  `kodi, roku: …`, `docs: …`. The body is short and to the point: why, and
  anything a reviewer should know, not a retelling of the diff. No
  `Co-Authored-By` trailer and no "Generated with …" line.
- Never commit build output (`target/`, `dist/`), keys, `.env` files, local
  data, or files git ignores.

## Branches and pull requests

- A branch is `<kind>/<topic>`: the kind is `fix`, `feature`,
  `optimization`, `experiment` or `deployment`, and the topic is a few words
  in snake_case saying what it's for, as in `fix/server_address_input`.
  `release/` is the release workflow's.
- Never push a branch a tool named, such as `claude/…` or `worktree-…`:
  branch lists, pull requests and merge commits show the name, and it says
  what the change is for. A session or worktree that starts on one renames
  it with `git branch -m <kind>/<topic>` before it pushes.
- A pull request's title is written like a commit subject, and kept short:
  `android, samsung, lg: Enter an address opens the keyboard`. A change to
  every app says `apps:`.
- Its description is short and plain: why and what changed in a sentence
  or two, then what a reviewer should know, by app or area, then what was
  checked and what wasn't.
- A change people can see shows it, in a table under the description: a
  row per change, the screen before it and after it (N/A before something
  new), taken on the same screen through the same steps.
  [DEVELOPMENT.md](docs/DEVELOPMENT.md#screenshots-for-a-pull-request)
  says how for each app.
  - Each screenshot marks where to look with a red box and an arrow
    (`scripts/mark-screenshot.mjs`), and has a caption of a few words
    under it in `<sub>`.
  - A detail a few pixels wide (an edge, a border, a badge) is shown
    zoomed in, pixel for pixel, until it's plain without the caption.
  - Screenshots are attached with `gh pr create --attach`, never
    committed.
  - The description, pictures and all, is shown to whoever asked for the
    change before it's posted.
- Write it as a person would: no bold labels, no headings, no tables for
  a few lines (the screenshots' table aside), no review history, no
  "Generated with …" line. Don't repeat the diff or the docs; point to
  the doc.

## Labels

Every pull request and issue gets labels when it's opened (`gh pr create
--label`, `gh issue create --label`), and one that came without them is
labeled when it's picked up. `gh label list` has them all.

- One kind: `bug`, `enhancement`, `documentation` for a change to docs
  alone, or `release` for a release's pull request.
- Every area it touches: `area: playback`, `area: live tv`,
  `area: library`, `area: interface`, `area: integrations` (Plex sync,
  the compatibility APIs, Requests), `area: languages`, `area: accounts`,
  `area: remote` (the remote and casting), `area: install` (Docker,
  Unraid, Synology, Windows, services), `area: build and CI` (tests,
  builds, workflows, releasing).
- `security` as well for hardening, or a fix to something that could be
  abused.

The apps aren't labels: the title names them. Make a new label only when
no area fits, and say why in the pull request.

## Platform notes

- On Windows, run `cargo` from PowerShell: Git Bash's `link` can shadow
  MSVC's linker.
- When `mbx` is on `PATH` (mr boxington, a build cache for Rust:
  [DEVELOPMENT.md](docs/DEVELOPMENT.md#requirements)), build, check, lint
  and test Rust through it: `mbx clippy`, `mbx test`, `mbx nextest run` take
  Cargo's arguments. A worktree then takes the crates another one already
  compiled from mbx's store instead of compiling them again. `cargo fmt` stays
  `cargo`; without `mbx`, run the checks' `cargo` commands as they are.
- Build a checkout that isn't edited, for a review or to check a branch, with
  `CARGO_INCREMENTAL=0`: it takes half the disk space and builds as fast.
  Delete a worktree's `target` folder with it
  ([DEVELOPMENT.md](docs/DEVELOPMENT.md#disk-space)).
- Debug builds of the server read the web app from `apps/web/dist`, so
  `bun run build` shows up without recompiling the server.
