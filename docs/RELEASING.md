# Versions, changelogs and releases

Each app (a "unit") has its own version and changelog. A release takes the
units whose versions went up since the last release, each at its own
version, under one tag named after the day it was prepared
(`release-2026-11-02`, then `release-2026-11-02.2` for a second that day),
and one GitHub release, named after that day and what it holds ("Pley
2026-11-02.2: Media Server, Android", by the [units](#units)' short
names), with each unit's notes. Each
unit's notes are folded under its name and version, so readers open only
their app's; a release of one unit shows them open. The first release is `release-2026-11-01`, for 0.1.1; the
versions before it have no tag, and the changelogs link them to the source
at their commit. [Updating](guide/install/updating.md) in the user guide has
what people do with a release.

## Releasing

1. As you work, write what changed under `## [Unreleased]` in the unit's
   `CHANGELOG.md` (Added, Changed, Fixed, Removed), or draft it from the
   commits with `bun scripts/release.mjs <unit> draft` and edit. The
   entries become the release's notes, so they are short and plain, one
   sentence where it can be: what people see or can now do, not how Pley
   does it, what it did before or why. A server setting's place and what
   it does are in the server's entry alone, not repeated in each app's.
   They read as a list: an entry doesn't open with the app or the device
   it is for ("On Android TV, …"). Entries for one device alone follow the
   others in their section, under one line that names it ("On Android
   TV:").
2. On GitHub: **Actions → Prepare release → Run workflow**, or
   `gh workflow run prepare-release.yml`. Leave **Units** blank for every
   unit with Unreleased entries, or name them, each with its own bump where
   it differs from the default: `server kodi:minor`. On the branch
   `release/next`, made from master, it bumps each unit and opens a pull
   request whose description is the release's notes.
3. Review the pull request and merge it. The merge starts the Release
   workflow, which publishes the release.

If master changes a unit in the release before you merge, run Prepare
release again: it remakes the branch from master. Bumping by hand works the
same way: `bun scripts/release.mjs <unit> patch --commit` for each unit on a
branch, then a pull request.

The Release workflow runs on pushes to master that change a unit's version,
and by hand (**Actions → Release → Run workflow**, or `gh workflow run
release.yml`). It releases the units waiting, those whose version isn't the
one they had at the last release tag. It refuses one whose CHANGELOG still
has entries under Unreleased, since those changes would ship without being in
its notes, and warns of commits to a unit after its version was set. It then
runs each unit's own workflow, whose release builds start beside its checks,
tags the commit, and publishes the GitHub release with each unit's notes,
`SHA256SUMS` and build provenance (`gh attestation verify <file> --repo
pley-media-server/pley`).

- **Keep the GitHub release a draft**, when run by hand, leaves the release
  for you to publish; the tag is made either way.
- A release with the server also pushes the Docker image, attested like the
  files (`oci://ghcr.io/pley-media-server/pley:<version>` for `<file>`), and
  the repository's "Latest" release is the newest with the server. The
  image is tagged once the web app's checks, the Rust jobs and the license
  check have passed.
- [Pley's Homebrew tap](https://github.com/pley-media-server/homebrew-tap)
  updates itself. Every hour, its Update workflow looks at the "Latest"
  release, checks the macOS archive's build provenance, tests it on a Mac
  and commits the new version. When `scripts/build.sh` changes what is in
  that archive, check that the tap's formula still fits.
- Publish tags and publishes nothing until every other job in the run has
  passed: a build that fails, or that GitHub cancels for want of a runner,
  holds back the whole release. **Re-run failed jobs** runs what didn't
  pass, then publishes, reusing the tag if an earlier attempt made it. If
  **What waits** refuses the release, fix master (move Unreleased entries
  left behind under the unit's new version, in a pull request) and run the
  workflow by hand.
- Prepare release commits in the name of whoever runs it. It opens the pull
  request itself only with **Settings → Actions → General → Allow GitHub
  Actions to create and approve pull requests**; without it, it pushes the
  branch and links to where you open the pull request. Checks don't run on a
  pull request it opens (GitHub's rule for its token); the units' workflows
  run on the merge. It labels the pull request `release`; one you open by
  hand needs the label from you.
- The Android release key comes from the secrets `ANDROID_KEYSTORE_BASE64`,
  `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`
  ([ANDROID.md](ANDROID.md#releases)). Without them, a release has Android's
  notes but no APK or bundle.
- Required reviewers on the `release` environment, if you set any, hold the
  Docker image until someone approves.

## Commands

```sh
bun scripts/version.mjs                  # every unit's version
bun scripts/version.mjs check [unit]     # manifests and CHANGELOG agree (CI runs it)
bun scripts/version.mjs set kodi 0.1.0   # sets one unit's manifests, nothing else

bun scripts/release.mjs                  # each unit: version, the release it waits for, commits since, entries waiting
bun scripts/release.mjs kodi draft       # adds the commits since kodi's version was set to Unreleased
bun scripts/release.mjs kodi patch --dry-run
bun scripts/release.mjs kodi patch --commit
bun scripts/release.mjs kodi notes 0.0.2 # a version's notes
bun scripts/release.mjs pending          # the release HEAD waits for: its tag, units, and what stops it
bun scripts/release.mjs check            # no unit below the version it had at the last release, the README's latest releases right (CI runs it)
bun scripts/release.mjs readme           # writes the README's latest releases from the CHANGELOGs
bun test ./scripts                       # the scripts' tests
```

`release.mjs <unit> <patch|minor|major|X.Y.Z>` sets the version in the
unit's manifests and moves its Unreleased entries under the new version,
dated today and linked to the release's tag: the one the units bumped before
it wait for, else the day's first free one. It puts the version, linked to
that release, among the pills of each unit's latest release at the top of
the [README](../README.md), which `check` holds to the CHANGELOGs and
`readme` writes again. For Kodi it also writes the notes into `addon.xml`'s `<news>`. The release's tag and the units waiting come from
the tags, so fetch them first (`git fetch --tags`).

- `--draft` first adds the commits since the unit's version was set, as
  `draft` does.
- `--since <ref>` drafts from another commit.
- `--date YYYY-MM-DD` sets another date.
- It refuses an empty Unreleased, a version not above the current one, a
  unit already waiting for its release, or manifests that disagree.

## Units

| Unit | What | Version in | Release files |
|---|---|---|---|
| `server` | The server, its transcoder and the web app it embeds | `apps/server/Cargo.toml`, `apps/transcoder/Cargo.toml`, `packages/transcoder-api/Cargo.toml`, `apps/web/package.json` | `pley-server-<version>-<os>-<arch>.zip`/`.tar.gz` (`linux-x86_64`, `linux-arm64`, `linux-x86_64-static`, `linux-arm64-static`, `windows-x86_64`, `macos-arm64`), the Windows installer `…-windows-x86_64-setup.exe`, the Mac app PleyServer `…-macos-arm64.dmg`, the Synology packages `…-synology-x86_64.spk` and `…-synology-arm64.spk`, the Docker image `ghcr.io/pley-media-server/pley:<version>`, `:<major>.<minor>` and `:latest` |
| `desktop` | The desktop app (Tauri) | `apps/desktop/package.json`, `src-tauri/tauri.conf.json`, `src-tauri/Cargo.toml` | `pley-desktop-<version>-<os>-<arch>` `.msi`, `-setup.exe`, `.dmg`, `.deb`, `.rpm`, `.AppImage` |
| `android` | Phones, tablets, Android TV, Fire TV | `apps/android/app/build.gradle.kts` (`appVersion`) | `pley-android-<version>.apk`, `pley-android-<version>-play.aab` |
| `samsung` | Samsung TVs, the web app (`apps/tizen`) | `apps/tizen/package.json`, `config.xml` | `pley-samsung-web-<version>.wgt`, unsigned, which its user signs with their own Samsung certificate ([TV_PLATFORMS.md](TV_PLATFORMS.md#installing-a-release-of-the-web-app)) |
| `samsung-native` | Samsung TVs, the native app (`apps/tizen-native`, Tizen .NET) | `apps/tizen-native/Directory.Build.props`, `src/Pley.Tv.Tizen/tizen-manifest.xml` | `pley-samsung-native-<version>.tpk`, with Tizen's default certificate, which its user signs again with their own Samsung one ([TV_PLATFORMS.md](TV_PLATFORMS.md#installing-a-release)) |
| `lg` | LG TVs (`apps/webos`, a native app) | `apps/webos/appinfo.json`, `apps/webos/crates/app/Cargo.toml` (`pley-lg`) | `pley-lg-<version>.ipk` |
| `xbox` | Xbox consoles (`apps/xbox`, a native UWP app), in development | `apps/xbox/crates/app/Cargo.toml` (`pley-xbox`), `apps/xbox/package/AppxManifest.xml` | `pley-xbox-<version>.msixbundle`, which a console in Developer Mode installs, and `pley-xbox-<version>.msixupload`, for the Microsoft Store, once the app has its identity there ([XBOX.md](XBOX.md)) |
| `kodi` | The Kodi add-on | `apps/kodi/plugin.video.pley/addon.xml` | `plugin.video.pley-<version>.zip` |
| `roku` | The Roku app | `apps/roku/manifest` (major, minor, build), `apps/roku/package.json` | `pley-roku-<version>.zip` |

- In a release's name the units are Media Server, Desktop, Android,
  Samsung (the native app; the web one is Samsung (web)), LG, Xbox, Kodi
  and Roku, in that order.
- The lock files record the versions too; `version.mjs set` updates them.
- The transcoder, the protocol crate and the web app carry the server's
  version: they ship only inside the server's release files. The server and
  transcoder check compatibility with the protocol's `api_version`.
- `packages/tv`, `packages/picture-subtitles` and
  `packages/placeholder` have no version: the apps that use them build
  them in. Neither do the LG and Xbox apps' other crates: they are built
  into each app's one binary.
- webOS takes three numbers for a version, with no suffix.
- An Xbox package's version has a fourth number, which the Microsoft Store
  keeps for itself: `AppxManifest.xml` says `1.2.3.0` for 1.2.3. The Store
  takes no package whose first number is 0, so the versions sent to it
  start at 1.0.0.
- Each unit's `CHANGELOG.md` is in its folder. A new unit's starts with a
  section for the version of its first builds, linked to their commit, and
  what the app does under Unreleased; its first bump puts it in a release.
- Builds show their commit beside the version, as "0.0.1 (1a2b3c4d5)"
  (`scripts/commit.mjs`, `PLEY_COMMIT`).

### Android's version code

`10,000,000 + major × 1,000,000 + minor × 10,000 + patch × 100`, so 0.0.1 is
10000100 and 1.2.3 is 11020300. Minor and patch stay below 100, and every
code is above 20003, which Google Play already has. The stores take each
code once: to upload the same version again, build it with `PLEY_BUILD`
(1 to 99), which is added to the code.

### Android Auto on Google Play

The store build is an Android Auto media app (`automotive_app_desc.xml`,
`<uses name="media"/>`). Before the first release that carries it, Android
Auto is added as a form factor in the Play Console and its terms accepted;
Google then reviews the app for cars as well as phones, and an update waits
for both. The sideloaded build's parked videos (`CAR_LAUNCHER`) are not in
the store build: Google takes video apps for cars from its partners only.

## CI

Each unit has a workflow named after it. It runs by hand, and on pushes to
master and pull requests that change its paths or its workflow file. Each
workflow's `on.paths` has the exact list.

| Workflow | Runs for changes in |
|---|---|
| Server | `apps/server`, `apps/transcoder`, `packages/transcoder-api`, `apps/web` and the packages it is built with, `deploy/{docker,ffmpeg,windows,systemd,launchd,macos}` (not their Markdown), `Cargo.*`, `.config/nextest.toml`, the root `package.json`, the build, installer, license, test watchdog, pley-ffmpeg and source scripts |
| Desktop | `apps/desktop`, the root `package.json` |
| Android | `apps/android`, `scripts/check-android.ps1` |
| Samsung TV | `apps/tizen`, `packages/tv` and the packages they are built with, the root `package.json` and `bun.lock`, `scripts/commit.mjs` |
| Samsung TV (native) | `apps/tizen-native`, `packages/tv/test/fixtures`, `scripts/check-nuget-licenses.mjs`, `scripts/commit.mjs` |
| LG TV | `apps/webos`, `deny.toml`, `rustfmt.toml`, the license and version scripts |
| Xbox | `apps/xbox`, what it uses of `apps/webos` and `packages`, `deny.toml`, `rustfmt.toml`, the license and version scripts |
| Kodi | `apps/kodi`, and the server's Rust code: its end-to-end test runs against a server built from the same commit (a pull request that changes the server alone runs only that test) |
| Roku | `apps/roku`, the root `package.json` (Bun's version) |
| Apple | `apps/apple` (not its Markdown) |
| FFmpeg | `deploy/ffmpeg` on master: publishes the Docker image's FFmpeg, and the Windows and macOS builds ([deploy/ffmpeg](../deploy/ffmpeg/README.md)) |
| Repository | `.github/workflows/`, the version and release scripts, `deploy/stores`, any `CHANGELOG.md`, `README.md`, a unit's version (the first file in its "Version in") |
| Release | A unit's version on master (the first file in its "Version in") |

Repository also fails a pull request whose merge would leave a unit's
version below the one it had at the last release tag (`release.mjs check`).
A branch carrying a unit's manifests and CHANGELOG from before that release
passes `version.mjs check`, since they agree with each other, yet would take
the release back. What waits for the next release, a higher version or
entries under Unreleased, passes.

Server's Rust jobs test the transcoder with pley-ffmpeg, the FFmpeg Pley
ships, where it has one: on Windows the build the archive and the installer
carry, on macOS the one the arm64 app and archive carry, and on Linux the
Docker image's, which runs on Debian 13 only, so the transcoder's tests run
there in a Debian 13 container, as the image runs them; the rest of the
tests run on the runner itself. `scripts/pley-ffmpeg.ps1` takes the build
the branch's recipe names; while that isn't published yet, master's, or on
master the one before. The jobs set
`PLEY_TEST_FFMPEG=1`, so the transcoder's tests that run FFmpeg fail rather
than skip when it, or an encoder or filter they need, is missing
([DEVELOPMENT.md](DEVELOPMENT.md#building-and-testing)).

Server's Rust jobs run the tests with [cargo-nextest](https://nexte.st)
(`.config/nextest.toml`), each test in a process of its own and the tests of
every test program at once; `cargo test` runs the programs one after
another. A test still running after 10 minutes fails. Two kinds run with
`cargo test` instead: on Linux the transcoder's, in their Debian 13
container, and the doc tests, which nextest doesn't run, on Linux x86_64.

On master, and in a release, Server runs all of its jobs. For a pull request
its first job, What changed, picks the ones the changed files need; one that
changes the workflow itself runs them all.

| Jobs | Run for a pull request that changes |
|---|---|
| Rust, on Linux and Windows and at its minimum version | Anything but the web app, the image's recipe, the packaging and the docs |
| Rust on macOS | A Rust file with code that only a Mac compiles, `Cargo.toml`, `Cargo.lock`, the script that gets its FFmpeg |
| The web app's checks and build | Anything but the Rust code, the image's recipe, the packaging and the docs |
| License boundary | `Cargo.toml`, `Cargo.lock`, `deny.toml`, the license script |
| Docker image | Anything the image is built from |
| Docker image for arm64 | What only the image's build reads (`deploy/docker`, `deploy/ffmpeg`, `.dockerignore`, `Cargo.lock`): the Rust jobs build its code on arm64 already |
| Windows installer, Synology package, Mac app, around stand-ins for the programs | What each is made from: its folder in `deploy`, its build script, the server's icons |
| Windows and macOS FFmpeg | `deploy/ffmpeg` |

GitHub runs few Mac jobs at once, so the Rust job on macOS is the longest to
wait for, and hardly ever the only one to fail: other pull requests leave it
to master, where a failure shows after the merge. Run the workflow by hand on
the branch to have it sooner.

A file that What changed doesn't know runs the web app's, the Rust and the
image's jobs: a new folder that one of them doesn't read goes in its list.
A pull request's image is compiled with fewer optimizations, which takes less
time; master's and a release's are built as they ship.

GitHub keeps 10 GB of caches for the repository, and drops the ones used
longest ago when they grow past it; a job whose cache is gone compiles every
dependency again. So only master writes the Rust caches, which pull requests
read, and what downloads about as fast as its cache would isn't cached. A
Rust cache's key has the workspace's `Cargo.toml` in it: a change to its
profiles compiles every dependency anew, once.

Server's Windows job runs its tests under `scripts/test-watchdog.ps1`. A
test that runs over 5 minutes is stuck: the watchdog prints its program's
threads' stacks when cdb (Debugging Tools for Windows) is there, keeps a
minidump of it with its program and symbols as the `stuck-test-windows`
artifact, and ends it, so the job fails at once and names the test
instead of waiting for its time limit.

Android's unit tests have 15 minutes for each module (`UNIT_TESTS_LIMIT`
in `apps/android/build-logic`), where the slowest takes a minute or two
and all of them together 4 to 20. A test that waits for ever fails its
module's test task at that limit, well inside the job's hour, so the job
fails and names the module, though not the test, instead of being canceled
at its own time limit.

The job runs Gradle under `scripts/gradle-watchdog.sh`, which takes a build
that prints nothing for 6 minutes to be stuck (one that works is silent for
4 at most). It prints the stacks of the threads that do the build's work,
so the log shows which test or part of the build it was and what it waited
for, keeps every thread's as the `stuck-gradle` artifact, and ends the
build. A test that waits forever while nothing else runs ends here, before
its module's limit.

Robolectric's Android runtimes, which those tests run on, are dependencies
in the app's version catalog: Gradle fetches them, with its retries, and
the Gradle cache CI keeps holds them from one run to the next. Robolectric
itself would download them from Maven Central during the tests, each run,
and a failed download failed them.

A CHANGELOG change alone runs only Repository. Prepare release and Audit
(known vulnerabilities in the lock files) run only by hand.

LG TV runs two jobs. One formats, lints and tests `apps/webos` on Linux
(clippy also with the TV's code, the `tv` feature) and checks its
licenses. The other builds the TV binary with the webOS toolchain, pinned
by address and SHA-256, then runs `cargo xtask check`, packs
the .ipk and reads it back; it keeps the package (`lg-ipk`) and the binary
before stripping (`lg-symbols`) as artifacts. A release adds the package
as `pley-lg-<version>.ipk` ([LG.md](LG.md#releases)).

Xbox checks its version, formats, lints and tests `apps/xbox`, checks its
licenses and builds its package ([XBOX.md](XBOX.md#publishing)).

Samsung TV checks its version, type-checks and tests the app and builds
it; a release adds its unsigned .wgt as `pley-samsung-web-<version>.wgt`
([TV_PLATFORMS.md](TV_PLATFORMS.md#installing-a-release-of-the-web-app)).

Samsung TV (native) checks its version, tests the app's logic, builds its
.tpk and checks the licenses of its NuGet packages and its `NOTICES.txt`; a
release adds that .tpk as `pley-samsung-native-<version>.tpk`
([TV_PLATFORMS.md](TV_PLATFORMS.md#installing-a-release)).
