# Development

How Pley is built, tested and released, and how the server does its work.
[CONTRIBUTING.md](../CONTRIBUTING.md) says how to send a change.

## Architecture

<p align="center">
  <img src="images/architecture.svg" alt="Pley's architecture: Pley's apps, Home Assistant, Jellyfin clients, and tools built on Plex's API talk to the Pley server over HTTP; the server casts to Chromecast and AirPlay devices, and starts the transcoder and talks to it over HTTP and JSON; the transcoder runs FFmpeg, on the GPU where there is one; the server reads metadata sources, IPTV providers and HDHomeRun tuners, sends requests to Radarr and Sonarr, and scans your media folders, which the transcoder reads too." width="1000">
</p>

The transcoder is a separate program, the only one that runs FFmpeg, and the
server talks to it only over HTTP ([TRANSCODER.md](TRANSCODER.md)).

| Path | What |
|---|---|
| `apps/server` | The media server (crate `pley-server`, binary `pley`); `apps/server/openapi` describes its API as OpenAPI |
| `apps/transcoder` | The FFmpeg engine (crate and binary `pley-transcoder`) |
| `apps/web` | The web app (React, TypeScript, Vite, Tailwind), embedded into the server |
| `apps/desktop` | Pley for Windows, macOS and Linux (Tauri) |
| `apps/android` | Pley for Android phones, tablets and TVs (Kotlin, Compose, Media3) |
| `apps/apple` | Pley for iPhone, iPad, Mac and Apple TV (Swift, SwiftUI), in development |
| `apps/kodi` | Pley for Kodi, an add-on (Python, GPL-2.0-or-later) |
| `apps/roku` | Pley for Roku (BrightScript, SceneGraph) |
| `apps/tizen` | Pley for Samsung TV, a web app for Tizen |
| `apps/tizen-native` | Pley for Samsung TV, native (C#, Tizen .NET, NUI), built beside the web app |
| `apps/webos` | Pley for LG TV, a native webOS app (Rust, a Cargo workspace of its own) |
| `apps/xbox` | Pley for Xbox, a native UWP app (Rust, a Cargo workspace of its own that uses the LG app's crates), in development |
| `packages/tv` | The Samsung TV app's screens, player and API client (TypeScript, Preact) |
| `packages/placeholder` | The placeholder of a picture that hasn't come, as every app draws it: the title's gradient, and Pley's mark with a glyph for each kind of library |
| `packages/transcoder-api` | Protocol types shared by server and transcoder |
| `deploy/` | Docker, Unraid, Synology, systemd and launchd setups, the Windows installer, the Mac app, pley-ffmpeg, store listings |
| `docs/guide` | The user guide, published at [pley.media/docs](https://pley.media/docs); `pages.json` lists its pages |
| `docs/` | These docs, for developers and packagers |
| `scripts/` | Versions and releases (`version.mjs`, `release.mjs`), release builds, the license checks, the OpenAPI description (`openapi.mjs`), the apps' icons and store pictures (`render-icons.mjs`), the placeholder mark's pictures (`render-placeholder-marks.mjs`), marking a pull request's screenshots and animations (`mark-screenshot.mjs`, `mark-animation.mjs`), recording the Android app's animations (`record-android.mjs`) |

## How the server works

What people see is in the [user guide](guide/quick-start.md), and the API in
[API.md](API.md). This is what is behind it, for someone changing the server.

`pley` and `pley-transcoder` are single programs, with the web app inside the
first. The database is SQLite in WAL mode; listings are filtered and paged in
SQL, answers are compressed, and pictures are resized once and cached
([STORAGE.md](STORAGE.md)).

### Scans

One worker scans a library at a time (`apps/server/src/library/scanner.rs`).

- **What a scan looks at** (`scope.rs`). A change has only the folder it is in
  scanned again, a movie's, a show's, an artist's or an author's, or the files
  directly in the library folder. More than 256 paths changing at once, or a
  file that may have moved in from elsewhere, have the whole library scanned,
  as the periodic scan does. Seek previews, and the search for intros and
  credits, wait until the libraries' first scans are done.
- **Files renamed or moved** (`relink` in `scanner.rs`). A file keeps its row,
  and its title what people did with it: progress, watched, ratings, history,
  My List, playlists, collections and added subtitles.
- **Titles that come back** (`gone.rs`). A movie or an episode whose files all
  went leaves its progress, watched state, ratings and plays under its ids for
  180 days, out of sight. A title of the same library matched to the same ids
  gets them back.
- **Shows** (`shows.rs`). Folders of the same name in a library's several
  folders are one show, a season on each drive. The ids in their names
  (`{tvdb-123456}`) or in their `tvshow.nfo` files tell two shows of the same
  name apart.
- **Mixed libraries** (`mixed.rs`). Each video of a folder set to Automatic is
  told apart by where it is and by its name, before the scan compares it with
  the last one: an episode is in a show's folder, one with season folders or a
  `tvshow.nfo`, or has a season and an episode in its name. A year, a date or a
  number alone doesn't make one, as movies' names have them too.
- **Versions** (`merge.rs`). Movies of a library matched to the same TMDB
  title become one, each copy a version, whatever their files are called. Fix
  Match takes them apart again.
- **Drives** (`drives.rs`). What tells a drive that is away from files that
  were deleted is in [API.md](API.md#drives-in-a-library-folder). On Windows,
  outside Docker, a library folder left empty keeps its titles.

### Looking titles up

[Metadata and artwork](guide/libraries/metadata.md) has the sources and what
each needs. They are asked by `apps/server/src/metadata.rs` (TMDB) and
`apps/server/src/providers`.

- **A title no source finds** is looked up again a day later, then less and
  less often, up to once a month, and at once by Refresh. The scan of a whole
  library does this for 50 titles of a kind at most, those waiting longest
  first. A source that doesn't answer isn't taken to know nothing: the next
  scan asks it again.
- **A new episode** is looked up with its show by the scan that finds it, and
  again later, as above, when the source doesn't have it yet.
- **TheTVDB** is asked with Pley's key. Should it refuse that key, choosing
  TVmaze or adding a TMDB key brings shows' details back.
- **TVmaze** has specials in season 0, in the order they aired.
- **MusicBrainz** fills in only what the tags lack. It allows one request a
  second, so the first look-up of a big library takes a while.
- **fanart.tv** is asked only with a key, for artists MusicBrainz knows.
  Pictures in the artist's folder win. Saving a key looks up again the artists
  that lack a picture or a background.
- **Audnexus** can't search, so it is asked only for a book with an `asin`
  tag, as Libation and OpenAudible write it: in the Audible region of the
  server's country, then the United States'. While it doesn't answer, the book
  gets Open Library's details, and the next scan asks it again. Every other
  book is looked up on Open Library by its title and writer. Pley asks
  Audible itself nothing. A book whose files change is looked up again.

The sources ask to be named where their data is used.
[Credits](guide/reference/privacy.md#credits) in the guide does so in full, and
the web app in **Settings → Metadata**. A new source is named in both.

### NFO files

[Use NFO files](guide/libraries/metadata.md#use-nfo-files) has the files Pley
reads and what it takes from them. The rest is in
`apps/server/src/library/nfo.rs`:

- **Ids** come from `<uniqueid>`, from the older `<tmdbid>`, `<imdbid>`,
  `<tvdbid>` and `<id>`, or from a link to the title's page on TMDB, IMDb,
  TheTVDB or TVmaze, which may be all the file holds. A movie or a show with
  ids is looked up by them. They win over a match found by name and over an id
  in the names (`{tmdb-603}`), unless that match has one of them.
- **`<episodedetails>` beside a movie**, which some tools write for every
  video, is read as the movie's. Its ids are left out, as they would name an
  episode. A file of several episodes holds one `<episodedetails>` each.
- **Fields**, besides those the guide lists, are the original title and the
  sort title. The release date is `premiered`, `releasedate` or `aired`; the
  summary `plot`, else `outline`; the content rating `mpaa` or
  `certification`. Of several countries' ratings (`GB:15 / US:R`), the
  server's country's is taken, else the United States', else the first. A
  `season.nfo` gives its title and summary only. **Edit details…** says which
  fields come from the file.
- **`movie.nfo`** counts only in a folder that holds no other movie. Show
  folders of the same name are one show, whose `tvshow.nfo` is the one in the
  folder the show was first found in.
- **After Fix Match** chooses another title than the one the file's ids name,
  the file's fields and `<lockdata>` stop applying, until Fix Match is undone
  or the file names that title. A file without ids always applies.
- **A file that changes** is read again at the next scan, even when its video
  didn't change. When a file or a field goes, the field goes back to the
  source's value at the next refresh, or to the names'. When a movie's or a
  show's file goes, or stops giving ids, the title is matched by its names
  again. The item stays the same item, with its watch state and its place in
  My List. Turning the setting on or off scans every library.
- **Limits**: a file over 1 MiB, or a link that leads to anything but an NFO
  file, is skipped. Pley never fetches the pictures a file names, and never
  writes an NFO file.

### .strm files

[The guide](guide/reference/formats.md#play-videos-from-web-addresses-strm) has how to
use them, [API.md](API.md#strm-files) what apps get, and
[SECURITY.md](../SECURITY.md#strm-files) how they are kept from reaching what
they shouldn't. How one is read (`apps/server/src/strm.rs`):

- **Its name places it** as any video's does, `-trailer` and editions
  included. The artwork, subtitle files and NFO file beside it are its own,
  and several `.strm` files of one movie are its versions.
- **Its first line that isn't empty and doesn't start with `#`** is the
  target: an `http://` or `https://` address of a media file, or an absolute
  path to a video or audio file on the server (`/mnt/…`, or `C:\…` on
  Windows). A name and password in an address are sent as the address asks. An
  address needs to answer ranges for seeking.
- **Kodi's headers** after a `|` are sent with every request:
  `https://host/film.mkv|User-Agent=VLC%2F3.0&Referer=https%3A%2F%2Fhost%2F`.
  Pley takes `User-Agent`, `Referer`, `Origin`, `Cookie`, `Authorization`,
  `Accept` and `Accept-Language`, and leaves Kodi's other options out.
  When the address redirects to another host, that one doesn't get `Cookie`
  and `Authorization`.
- **What isn't read**: relative paths, paths to something other than a video
  or audio file, `file://`, other protocols (`rtsp`, `rtmp`, `smb`, `ftp`,
  `plugin://`), playlists (`.m3u8`), a file over 64 KiB, and Windows network
  or device paths (`\\nas\…`, `\\?\…`; a folder on a drive linked to the
  share with `mklink /D` works). Such a file is listed, and playing it says
  what is wrong with it.
- **Until Pley knows what the video is**, the title has no badges in listings
  and reads `STRM` where its format goes.
- **What reads a whole video isn't made for it**: seek previews, chapter
  pictures, a picture grabbed from the video, and intro and credits detection.
  Its chapters and the subtitle tracks in it work as a file's do.
- **An address that stops answering** leaves its title in the library, and
  playing it says so.

### The Plex import

[Moving from Plex](guide/moving-from-plex.md) has the steps, and
[API.md](API.md#moving-from-plex-admin) what is matched, brought and merged
(`apps/server/src/import`). It reads the server through Plex's own API, never
its database, and changes nothing on Plex.

- **Plex's folders under another path** are looked for by the end of Plex's
  path (`media/movies`, then `movies`): under `/`, `/mnt`, `/media`, `/srv`,
  `/Volumes`, home, the folders mounted into a container, and the folders
  directly inside these; on Windows under the drives and home. One is taken
  only when one of Plex's files is in it. One folder given says where the
  others are too: `/data/media/movies` at `/media/movies` puts
  `/data/media/tv` at `/media/tv` (`apps/server/src/folders.rs`).
- **The badges** *In Pley*, *Check this* (only some of a library's files are
  in a Pley library, or they are in more than one: it goes to the one with
  most) and *Not in Pley* aren't shown on a server with no libraries.
- **The order** gets people watching soon. What is found by its file comes
  over before Pley fetches any posters. Until then titles show Plex's names,
  years and summaries, and keep them where Pley's sources find nothing.
- **People.** The administrator's display name becomes the Plex account's when
  none is set. A picture comes where the profile has none; a Plex picture that
  is only an initial brings its color instead. A PIN can't be read from Plex,
  so a profile gets the one typed for it, once Plex accepts it.
- **Labels someone is never allowed** come after the libraries do, so a
  library stays hidden from such a profile until an import of it finishes, or
  an administrator shows it. A title not found on Plex gets no label from it.
- **What Kometa locked in Plex** counts as an edit and comes over. Its
  `Overlay` label stays behind, so that Kometa draws its overlays again on
  Pley's posters.
- **While it runs**, Home shows its steps, with **Stop the import**, and the
  browser tab's title how far it is. An import that was stopped, failed or was
  cut short leaves what came over. Its libraries still fetch their posters,
  and **Import again** picks up from there, after signing in to Plex again.
  Home offers the report for a week.

### Stopping

Pley stops cleanly on Ctrl+C, on `SIGTERM`, from the tray's Quit and, on
Windows, on `taskkill` without `/F`, when its console window is closed or when
the user signs out. Requests in progress get 5 seconds to finish. Then it
stops the transcoder and closes the database.

## Requirements

- Rust 1.95 or newer.
- Optionally, [mr boxington](https://github.com/jdx/mr-boxington) (`mbx`),
  a build cache for Rust: worktrees and checkouts share compiled crates,
  and `target` folders stay within a disk budget. Install it with
  `cargo install mbx --locked` and `mbx setup`; `mbx adopt --recursive
  <folder>` takes in the `target` folders already there. CI's Linux x86_64
  Rust job builds through it.
- [Bun](https://bun.sh) 1.4 or newer (`package.json` pins 1.4.4) to build the
  web app and the other JavaScript apps. Bun installs packages from
  `bun.lock` and runs their scripts and tools (each package's `bunfig.toml`
  says so).
- Node.js 22 or newer, for the Roku app's tools only.
- The .NET 8 SDK, for the native Samsung app only.
- For the LG app's TV build, Linux with the webOS toolchain, or Docker
  ([LG.md](LG.md#the-tv-build)); its tests and simulator need only Rust.
- For the Xbox app, Windows with the MSVC build tools and the Windows SDK
  ([XBOX.md](XBOX.md)).
- FFmpeg and ffprobe on `PATH` or configured, version 9 recommended (6.1
  or newer throttles transcodes). Prefer pley-ffmpeg, the FFmpeg Pley
  ships in the Docker image, on Windows and in the Mac app for Apple
  silicon: FFmpeg 9 with the hardware encoders and patches for Intel's and
  NVIDIA's GPUs and Macs, which
  [deploy/ffmpeg](../deploy/ffmpeg/README.md) builds.
  `scripts/pley-ffmpeg.ps1 -Platform windows -Destination <folder>` puts
  its Windows build in a folder, whose `bin` goes on `PATH`, and
  `-Platform macos` its macOS build (`deploy/ffmpeg/macos/build.sh` builds
  it on a Mac); its Linux build (`-Platform linux`) runs on Debian 13
  only. On macOS the transcoder runs the `ffmpeg` beside it first, then
  Homebrew's `ffmpeg-full`, then the one on `PATH`. Elsewhere, a build
  with NVENC, QSV, AMF or VAAPI and libplacebo: jellyfin-ffmpeg or the
  distribution's on Linux ([deploy/linux](../deploy/linux/README.md#ffmpeg)).

## Running from source

```powershell
bun install; bun run build                       # build the web app (embedded into the server)
cargo build                                      # build pley and pley-transcoder
.\target\debug\pley.exe --data-dir .\data        # http://localhost:7539
```

Then [make the account](guide/quick-start.md#2-make-your-account) at the
address the server prints. The setup code in it is new at each start until the
account exists. `--log` takes a filter as well as a level: `--log
info,pley=debug` has the server's own debug lines without its libraries'.

## Building and testing

| Command | What |
|---|---|
| `bun run dev` | The web app with hot reload on `http://localhost:5173`, proxying `/api` to the server on port 7539. Debug builds of the server read `apps/web/dist` from disk, so `bun run build` shows up without recompiling |
| `bun install --frozen-lockfile` | Installs exactly what `bun.lock` holds, as CI and the Docker build do |
| `cargo test --workspace` | The Rust tests, including end-to-end tests of both APIs; [`cargo nextest run --workspace`](https://nexte.st) runs them as CI does, every test program at once |
| `cargo test -p pley-server --test integration providers:: -- --ignored` | Also checks the real TVmaze, MusicBrainz and TheTVDB (with Pley's key, or `PLEY_TEST_TVDB_KEY` and, if needed, `PLEY_TEST_TVDB_PIN`) |
| `cargo clippy --workspace --all-targets`, `cargo fmt --all` | Lint and format the Rust code |
| `bun scripts/openapi.mjs --check` | Checks the API's OpenAPI description (`apps/server/openapi`) against the server's routes and scopes; `bun scripts/openapi.mjs openapi.json` writes it joined, and the server's tests hold real answers to it ([API.md](API.md)) |
| `bun scripts/check-spelling.mjs` | Checks that the docs and the apps' English words are in American English |
| `bun scripts/check-docs.mjs` | Checks the docs' links and headings, and that `docs/guide/pages.json` lists every page of the guide |
| `scripts/check-licenses.ps1` | Checks that no copyleft-only crate is in the server, the transcoder or the LG, Xbox and desktop apps ([LICENSING.md](../LICENSING.md)) |
| `bun run check` | The web app's and desktop app's type check, ESLint and tests (Vitest) |
| `bun run desktop` | Runs the desktop app (on Linux needs WebKitGTK, `libwebkit2gtk-4.1-dev`, and GStreamer's plugins to play: `gstreamer1.0-plugins-base`, `gstreamer1.0-plugins-good`, `gstreamer1.0-plugins-bad`, `gstreamer1.0-libav`, `gstreamer1.0-gl`); `bun run --cwd apps/desktop build` makes its installers |
| `bun run tv:check` | Type-checks and tests the Samsung app; `bun run tizen` packages it ([TV_PLATFORMS.md](TV_PLATFORMS.md)) |
| `dotnet test apps/tizen-native/test/Pley.Tv.Core.Tests` | Tests the native Samsung app's logic; `bun run tizen-native` packages it ([TV_PLATFORMS.md](TV_PLATFORMS.md#the-native-samsung-app)) |
| `cargo test --workspace` in `apps/webos` | Tests the LG app; `cargo clippy --workspace --all-targets` and `cargo fmt --all` there lint and format it, `cargo run -- --fixtures` starts its simulator, and `cargo xtask` builds and packs it for the TV ([LG.md](LG.md#building-and-testing)) |
| `cargo test --workspace` in `apps/xbox` | Tests the Xbox app; `cargo clippy --workspace --all-targets` and `cargo fmt --all` there lint and format it, and `cargo xtask` builds, checks and packs it ([XBOX.md](XBOX.md#building-and-testing)) |
| `bun install && bun run check` in `apps/roku` | Compiles, lints and tests the Roku app ([ROKU.md](ROKU.md)) |
| `python -m unittest discover -s tests` in `apps/kodi` | Tests the Kodi add-on ([KODI.md](KODI.md)) |
| `swift test --package-path apps/apple/PleyKit` | Tests the Apple apps' packages on a Mac; [APPLE.md](APPLE.md#building-and-testing) has the simulator tests and the apps' `xcodebuild` builds |
| `scripts/build.ps1` (or `build.sh`) | Builds the server's release archive locally; on a Mac, `build.sh --archive` makes PleyServer.app's disk image too |
| `scripts/build-spk.sh` | Builds a Synology package from a static Linux archive ([deploy/synology](../deploy/synology/README.md)) |
| `scripts/build-app.sh` | Builds PleyServer.app and its disk image from a macOS release folder, on a Mac ([deploy/macos](../deploy/macos/README.md)) |

Rust tests that open a database, start a server or run FFmpeg make their
temporary folders with `testing::tempdir()` (`common::tempdir()` in the
server's integration tests), not `tempfile::tempdir()`. On Windows those
files are still open when a test's `TempDir` is dropped, so its folder would
stay behind in the temporary folder; these are removed once the test's
thread ends. The LG app's tests do the same with
`pley_core::device::scratch_dir()`, which `FakeDevice::new` uses too.

The server's integration tests are one test program, `integration`
(`apps/server/tests/main.rs`), with each file of `apps/server/tests` a module
of it: a program of their own each would link the whole server again, about
120 MB of disk apiece. A new file goes in `tests/main.rs`'s list, which a
test checks. `cargo test -p pley-server --test integration live_tv::` runs the
tests whose names contain `live_tv::`, here one file's (`api::` also matches
`plex_api::`). `lifecycle.rs`, `logging.rs` and `shutdown.rs` are programs of
their own, as they change what their whole process shares: the servers that
`lifecycle.rs` starts keep Ctrl+C and SIGTERM from ending it.

A server these tests start (`common::start`) doesn't watch its library
folders. The file system may report files written just before a library was
added as changed, and Pley would scan it again ten seconds later, in the
middle of a test that takes as long on a busy machine. A test that needs a
scan asks for one.

`apps/server/clippy.toml` and `apps/transcoder/clippy.toml` name what the
server and the transcoder mustn't call themselves, and why: an HTTP client
with reqwest's defaults, no time limit and redirects followed anywhere
(`reqwest::get`, `reqwest::Client::new`), rather than one built with its
limits for what it fetches; an answer read whole however big
(`reqwest::Response`'s `bytes`, `text` and `json`; `util::read_body` reads
one to a limit); and a program the transcoder starts other than with
`util::command`, which makes it die with the transcoder. Clippy fails on
them in the programs' code, not in their tests; a place that must call one
says why in an `#[allow(clippy::disallowed_methods)]`.

The transcoder's tests that run FFmpeg need `ffmpeg` and `ffprobe` on
`PATH`, with libx264, libx265 and libass. Without one of them a test is
skipped, saying so, unless `PLEY_TEST_FFMPEG=1`: then it fails, as in CI,
which tests them with pley-ffmpeg ([RELEASING.md](RELEASING.md#ci)). What
only some builds or versions have is skipped either way: libx265 with
HDR10+ (Debian and Ubuntu build it without, pley-ffmpeg's Linux build
among them), and the `dovi_rpu` filter of FFmpeg 7.1 and later.

The code that reads what comes from outside (file and folder names, NFO
files, Matroska, MP4 and MPEG-TS, Dolby Vision and HDR10+ metadata) is also
tested on arbitrary input, in the tests whose names start with `any_`. Each
runs a few thousand inputs made from a fixed seed, valid ones changed and
random ones (`fuzz::check`, in `src/fuzz.rs` of the server and of the
transcoder), and fails on one that makes the code panic, run longer than
10 seconds or hold more memory than its bounds allow, showing that input.
`PLEY_FUZZ_CASES=<n>` runs `n` of them each, and `PLEY_FUZZ_SEED=<n>` others,
to look further: `PLEY_FUZZ_CASES=50000 cargo test -p pley-transcoder any_`.
An input that finds something becomes a test of its own beside the fix.

The Android app builds with the Android SDK and JDK 17 or newer (on Windows,
Android Studio's: `JAVA_HOME=C:\Program Files\Android\Android Studio\jbr`).
In `apps/android`:

```sh
./gradlew testDebugUnitTest lintDebug assembleDebug assembleStoreRelease   # as CI does
pwsh ../../scripts/check-android.ps1                                      # the release's libraries, native code and size
adb install app/build/outputs/apk/store/debug/app-store-debug.apk         # the debug app
```

Builds come in two flavors, `store` and `direct`; [ANDROID.md](ANDROID.md)
has the modules and the rest.

[GitHub Actions](../.github/workflows) runs these checks on every push and
pull request, each app's workflow only when that app (or what it is built
from) changes. The server's runs on Linux, macOS and Windows, with a build on
the oldest supported Rust, the license check and the Docker build
([RELEASING.md](RELEASING.md#ci)).

### Disk space

Tested, linted, built and edited a few times, the server's `target` folder
takes about 14 GB, most of it Cargo's state for incremental builds, and each
rebuild of the tests after an edit writes about 5 GB. Less is needed when:

- A checkout you build once, such as a worktree for a review, is built with
  `CARGO_INCREMENTAL=0`: it takes half the space, writes a third less and
  builds as fast. Where you edit, leave incremental builds on: without them a
  rebuild takes seven times the processor time.
- Rust is 1.100 or newer. From 1.92 to 1.99 it keeps the incremental state
  of each crate twice.
- A worktree's `target` folder goes when the worktree does, also one that
  `CARGO_TARGET_DIR` puts elsewhere: Cargo never deletes old files from it.
  Don't share one between worktrees, which would each compile Pley's crates
  over the other's. `mbx` deletes the folders of worktrees that are gone.

Dependencies are compiled without debug info, so a backtrace names their
functions but not the lines. To see those, set `debug` to
`"line-tables-only"` under `[profile.dev.package."*"]` in `Cargo.toml` for
as long as you need them.

### Casting to Google Cast without a device

Android's Google TV emulator is a Cast device: its system image (`google-tv`,
in Android Studio's device manager or `sdkmanager`) runs Google's own Cast
receiver once signed in to a Google account and updated from the Play Store.
The server can't find it by mDNS through the emulator's network, so a debug
build takes it from two environment variables:

```sh
adb forward tcp:8009 tcp:8009
adb forward tcp:8008 tcp:8008
PLEY_CAST_DEVICE=127.0.0.1:8009 PLEY_CAST_SERVER=http://10.0.2.2:7539 ./target/debug/pley
```

`PLEY_CAST_DEVICE` is where the server connects to the device, and
`PLEY_CAST_SERVER` where the device reaches the server (`10.0.2.2` is the
computer, from the emulator). With Google Cast and AirPlay devices
turned on (Settings → Network), home members' remotes then list "Cast
emulator". The server asks the device's setup API, which picks what it
streams, at the device's address on port 8008 (forwarded above), or at
`PLEY_CAST_SETUP`. Release builds ignore all three. `tests/cast_devices.rs` plays against
a fake device instead.

The README's picture (`docs/images/apps.webp`) shows the TV and phone apps
with a demo library of made-up titles
([scripts/store-library](../scripts/store-library/README.md)):
`bun scripts/store-library/devices.mjs <tv screenshot> <phone screenshot>`
draws it from a screenshot of each, with `ffmpeg` on `PATH`.

## Versions and releases

Each app (the server with its transcoder and web app, desktop, Android,
Samsung, LG, Xbox, Kodi and Roku) has its own version and `CHANGELOG.md`. A release
takes the apps whose versions went up, under one tag (`release-2026-11-02`):
the Prepare release workflow bumps them in a pull request, and merging it
builds and publishes them. Every app shows the commit it was built from
beside its version, as "0.0.1 (1a2b3c4d5)". [RELEASING.md](RELEASING.md) has
the details.

## Screenshots for a pull request

A pull request that changes what people see shows it: the same screen
before and after, through the same steps, before on the base branch and
after on the pull request's. Each app is captured its own way:

| App | Screenshot |
|---|---|
| Web and desktop | The browser's or the system's own |
| Android, phone and TV | `adb exec-out screencap -p > shot.png` |
| Native Samsung app | Its debug build takes them from the computer: `metrics.mjs shot` ([TV_PLATFORMS.md](TV_PLATFORMS.md), "Profiling"); a video's picture comes out black |
| Kodi | Kodi's own (the `screenshot` action); [KODI.md](KODI.md) has the setting that keeps the whole screen drawn |
| Roku | The developer page's Utilities → Screenshot, of a sideloaded app; a video's picture doesn't come out |
| LG | The simulator writes the frame as PNG: `cargo run -- --fixtures --keys "<keys>" --screenshot shot.png` in `apps/webos`, with `--screenshot-after <ms>` for a playing video ([LG.md](LG.md#the-simulator)); the simulator's player draws no picture, so a video's place stays empty |
| Xbox | `cargo xtask install --debug -- --fixtures --keys "<keys>" --screenshot shot.png` in `apps/xbox`, then start Pley: it writes the frame into its `LocalState` folder ([XBOX.md](XBOX.md#on-a-computer)); the LG simulator with `--xbox` draws the same screens |
| Samsung web app | A photo of the screen |

`scripts/mark-screenshot.mjs` marks where to look, in the screenshot's own
pixels, and writes a PNG; it takes a phone's JPEG too:

```sh
bun scripts/mark-screenshot.mjs before.png before-marked.png --box 176,40,550,370 --arrow 1000,560,740,410
bun scripts/mark-screenshot.mjs before.png corner.png --zoom 84,416,160,100 --box 88,454,20,60   # 5× there, pixel for pixel
```

A change that moves (an animation, a transition) is shown moving. The native
Samsung app's debug build records one frame by frame (`metrics.mjs record`,
[TV_PLATFORMS.md](TV_PLATFORMS.md), "Profiling"), and
`scripts/record-android.mjs` records the Android app, phone or TV, through
adb ([ANDROID.md](ANDROID.md#recording-an-animation));
`scripts/mark-animation.mjs` marks the frames as `mark-screenshot.mjs` marks
a screenshot and writes an animated PNG, slower than it was where the change
is too quick to see, which the caption says. GitHub takes pictures up to
10 MB: a smaller `--scale`, a longer `--step` or a quicker `--speed` makes one
smaller, which counts where the whole screen moves, as in a crossfade.

```sh
bun scripts/mark-animation.mjs apps/tizen-native/out/rec-<time>-<model> after.png --speed 0.2 --box 4,28,164,1024 --arrow 480,740,184,740
```

The pictures are attached to the pull request, never committed:
`gh pr create --attach ./after.png` (gh 2.102 or later) uploads each one and
points `![alt](./after.png)` in the description at it.

## Contributing

- Run the checks for what you changed ([Building and testing](#building-and-testing));
  CI runs them too.
- Commit messages start with the area they touch, as in the history:
  `transcoder: …`, `kodi, roku: …`, `docs: …`.
- Add a line under `## [Unreleased]` in the changed app's `CHANGELOG.md`
  ([RELEASING.md](RELEASING.md#releasing)).
- A change people can see updates the page of [docs/guide](guide/quick-start.md)
  that covers it. A new page goes in `docs/guide/pages.json`, with its label
  and description.
- A change to the API updates its description in `apps/server/openapi` and
  [API.md](API.md).
- Report security issues as [SECURITY.md](../SECURITY.md) describes, not in a
  public issue.
