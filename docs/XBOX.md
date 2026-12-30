# Pley for Xbox

A native app for Xbox One and Xbox Series consoles, in `apps/xbox` (paths
below are relative to it). Its screens are those of the
[LG TV app](LG.md), which follow the [Android TV app](ANDROID.md): the same
960×540 layout, focus and player. It is written in Rust for the Universal
Windows Platform, draws everything itself with Direct3D 11, and reads each
video and song itself for the console's own decoders, which show HDR10 and
Dolby Vision. Over the network, the app talks only to the Pley server.

The app is in development and has no release yet, so this page is for people
who work on it. The guide lists
[the apps Pley has now](guide/apps.md#which-app-to-get).

[LG.md](LG.md) describes what both apps do: sign-in, languages, themes,
Live TV, requests, the remote and casts. This page describes what is
different on an Xbox.

- [Install](#install)
- [Using it](#using-it)
- [What an Xbox plays](#what-an-xbox-plays)
- [How it works](#how-it-works)
- [Data and logs](#data-and-logs)
- [Building and testing](#building-and-testing)
- [Publishing](#publishing)
- [Known limits](#known-limits)

## Install

A console in Developer Mode installs the package you build
([Tasks](#tasks)), `pley-xbox-<version>.msixbundle`. Once the app has
releases, they carry the same package. The Pley server it signs in to has to
be newer than 0.1.34, the last one that doesn't know the app. In Developer
Mode a console runs no games or apps from
the Store: Dev Home, its first page, has **Leave Dev Mode** to go back.

1. On the console, install **Xbox Dev Mode** from the Store and open it. It
   shows a code.
2. Register a developer account in Microsoft's
   [Partner Center](https://partner.microsoft.com/dashboard), and enter the
   code at
   [partner.microsoft.com/xboxconfig/devices](https://partner.microsoft.com/xboxconfig/devices).
3. Back in Xbox Dev Mode, choose **Switch and restart**. The console starts
   in Dev Home.
4. In Dev Home, open **Remote Access Settings**, turn on **Enable Xbox
   Device Portal**, and set a user name and password. Dev Home shows the
   portal's address.
5. Sign in to the console with a user, whom every installation needs.
6. Open the address in a browser on the same network. The portal's
   certificate is the console's own, so the browser warns first. Under
   **My games & apps**, choose **Add**, pick the package and start the
   installation. It needs nothing else beside it.
7. Pley is in Dev Home's list. Start it with A.

Installing a newer package replaces the app and keeps its data.

## Using it

### Controller

| Button | What it does |
|---|---|
| D-pad, left stick | Move focus. Held, it moves on by itself |
| A | Chooses. Held on a title, opens its actions |
| B | Closes what the page has open, then goes back; on a first page, opens the rail, then leaves the app |
| X | Plays or pauses |
| Y | Opens Search, as the open rail says beside it |
| Menu | A title's actions |
| View | Opens and closes the rail |
| Left and right trigger | A page up or down |
| Left and right bumper | A page left or right; in the guide, two hours back or on |

In a player:

| Button | What it does |
|---|---|
| D-pad or left stick, left and right | Choose where to go in the video, 10 seconds a press, faster the longer it is held |
| Triggers | Go back and on, as ◀◀ and ▶▶ do on a TV's remote |
| Left bumper | The start of the video or chapter, the previous song; on Live TV, a channel down |
| Right bumper | The next episode, or a movie's next chapter; the next song; on Live TV, a channel up |
| View | Shows and hides the controls; on Live TV, the channel list |

The time and the picture where the video would go show over the scrubber. A
goes there; without it, the video goes by itself 5 seconds after the last
press, or after a held button is let go. Until then B stays where it was,
and up opens the chapters at that spot. The triggers and bumpers don't wait
for A.

While Pley's own keyboard is open, X deletes and Y types a space. The globe
key opens the Xbox's keyboard, which writes every language.

A media remote and a USB keyboard work too: the arrows, Enter, Escape or
Backspace (Back; Backspace deletes while typing), the menu key, the space
bar and the media keys. The system's own media controls, in the Xbox guide,
show what plays and how far it is, with a track's or a book's cover.

### Where the interface is

The rail's icons and everything to read keep inside the part of the screen
that every TV shows. Backdrops and video fill the screen.

### Narrator

With the console's Narrator on, Pley reads what the LG TV app reads with
[Audio Guidance](LG.md#audio-guidance): a page's name as it opens, then what
gains focus, dialogs and toasts, errors among them. A new reading cuts off
the one before. Pley has no setting for it.

### Settings

They are the [LG TV app's](LG.md), with what the console adds or leaves out:

- **Audio delay**, in the player's Audio panel: up to 5 s either way in
  steps of 50 ms, for the title playing.
- **Match the refresh rate** (Settings → Playback): the TV goes to the
  video's own frame rate, or a multiple of it up to 60 Hz. Auto does so for
  videos of 10 minutes or longer, Always for every video. Whatever the
  setting, a console set to 120 Hz goes to 60 Hz for a video: it plays none
  at 120.
- **Dolby Vision** (Settings → Playback, with a TV that shows it): off, it
  plays as HDR10.
- **Pass through Dolby TrueHD** and **Pass through DTS** (Settings → Audio)
  are for a receiver that takes them from the console. A receiver plays
  them at normal speed only, so at another speed the server converts the
  sound, and at Normal the receiver gets it again; from a USB drive, such
  sound stays at Normal.
- **Home banner** (Settings → Subtitles and display) is on, with featured
  titles, or off, as it starts.
- **Language**: Automatic is the console's own language.

### Videos on a USB drive

While a USB drive with a file system the console reads is plugged in, the
rail ends with **USB drive**, and its page lists the drive's folders and
videos as [on LG](LG.md#videos-on-a-usb-drive): MKV, WebM, MP4, M4V, MOV,
TS, M2TS, MTS, AVI, MPG and MPEG. Hidden files aren't listed.

A video plays straight from the drive, without a server. Nothing converts
it, so it plays only when the console decodes its picture and its sound
([What an Xbox plays](#what-an-xbox-plays)); otherwise the player says so.
Its subtitles are an MKV's own and the SRT and VTT files beside it. Pley
keeps where each video stopped on the console and writes nothing to the
drive.

With several drives plugged in, the page shows the first that can be read,
and stays with it until it is pulled out. A drive the console formatted for
its games isn't one of them: apps can't see it.

### Leaving and coming back

4K and HDR need memory and a decoder that a console gives an app only when no
game runs, so starting Pley closes a game, and starting a game closes Pley.

Music plays on behind Pley's other pages. It pauses when you leave Pley for
the console's Home or another app, and goes on when you come back. Now
Playing dims after 2 minutes without a button, as on Android TV; other pages
are left to the console's own dimming.

If the console ended Pley while a video or channel played, a start within 4
hours opens it again where it was, on the same profile and never past a PIN.
Music waits in Now Playing, paused where it was.

## What an Xbox plays

The app reports what the console decodes and what the TV shows
([version 2](API.md#version-2), made in `crates/uwp/src/caps.rs`), and the
server converts the rest ([QUALITY.md](QUALITY.md)). Settings → Diagnostics
shows the report.

- **Files:** MKV, WebM, MP4, M4V, MOV, TS and M2TS, for music also MKA,
  MP3, M4A, AAC, FLAC, Ogg, Opus and WAV, and the server's HLS. The app
  reads them itself. The server repackages the others, AVI and MPEG (MPG)
  among them; from a USB drive, the app reads those too.
- **Video:** H.264 to 1080p. HEVC (Main and Main 10) to 4K from the Xbox
  One S on; the first Xbox One has no decoder for it but a slow one in
  software, and no HDR, so the server converts HEVC there. VP9 (Profiles 0
  and 2) to 4K on the Xbox One X, Series S and Series X. MPEG-2, MPEG-4,
  VC-1 and WMV3 to 1080p where the system has their decoders. Up to 60
  frames a second. No console decodes AV1.
- **HDR10** as it is, on a TV that shows it.
- **Dolby Vision** profiles 5, 7 and 8, on a console and a TV that show it.
  Profile 7 plays as 8.1, without the disc's enhancement layer. Without
  Dolby Vision, profiles 7 and 8 show as HDR10, and the server converts
  profile 5.
- **HDR10+** files show as HDR10: an Xbox has no HDR10+ output.
- **HLG** is converted: an Xbox has no HLG output.
- **Sound:** AAC, MP3, AC-3, E-AC-3, FLAC, ALAC and PCM, and Opus, Vorbis
  and MP2 where the system has their decoders. The console's own sound
  settings say how it goes to the TV or a receiver. TrueHD and DTS go only
  to a receiver that takes them, once Settings → Audio asks; otherwise the
  server converts them. It converts to AC-3 or AAC, never to E-AC-3, as
  FFmpeg's was reported to play without sound on an Xbox.
- **Subtitles:** the app draws them all, as on LG.

A change of quality or of audio track, or a speed that has the sound
converted, keeps the picture on screen, so Automatic goes both down and
back up ([QUALITY.md](QUALITY.md)). From the Xbox One X on, a new quality
opens beside the old one, and playback goes on into it without a break. On
the One and One S, which have little to spare beside one video, the last
picture stays, without sound, while the new stream loads; so it does on
every console while a receiver gets TrueHD or DTS. A change from SDR to HDR
is black for a moment, as the TV changes its mode. A file that drops over
1 % of its frames in 10 seconds, or 10 in a row, is converted instead.

**Playback details** add the mode the TV is in and whether the video changed
it, the HDR it is sent, whether the Xbox decodes the sound or a receiver
does, and how fast the player's downloads come in. The lines over the
picture say so too: the display's mode ends with what the TV is sent
(HDR10, Dolby Vision or SDR), the sound's line with who decodes it, and the
buffer's with the download speed. Windows doesn't say which decoder plays a
video, so they don't name it.

Songs follow each other without a gap in FLAC, ALAC, WAV, AAC and Opus. MP3
leaves a hundredth of a second between them, and any other format a short
pause.

## How it works

- **The window.** A `CoreWindow`, without XAML. Windows composes two layers
  on it: the video's surface, and over it the interface, transparent where
  the picture shows. The video never passes through the app's own drawing,
  so it keeps its resolution and its HDR (`crates/uwp/src/stage.rs`).
- **Drawing.** The shared renderer on Direct3D 11 (`crates/d3d`): the
  960×540 dp canvas, at the size of the console's surface. It draws only
  when something changes.
- **Playing.** `../webos/crates/demux` reads the file from the server with byte
  ranges and hands its samples to Windows' `MediaPlayer`, which decodes and
  shows them (`crates/uwp/src/engine`). One player opens every source, one
  after the other, and keeps the last picture until the next one's first; a
  second one plays beside it only for a change of quality.
  The console's own file readers don't tell the display about Dolby Vision,
  read Matroska slowly over a network, and don't say how much they hold.
  An AVI doesn't say when each of its pictures is shown, so the app works
  that out from the pictures.
- **The TV's mode.** The console shows a video in whatever mode its output
  has, so before one opens the app asks for a mode with the video's range
  (HDR10, Dolby Vision) and frame rate, at the size the TV has, and goes
  back after the last one (`crates/uwp/src/display.rs`).
- **Suspending.** The console suspends an app that is off the screen, and
  ends one that doesn't answer within 5 seconds. It holds the window's
  thread meanwhile, so another one answers, once the app has let go of what
  played and the server has heard where it stopped, or after 2 seconds
  (`crates/uwp/src/window.rs`). When the GPU is reset, the app makes
  its surface anew and draws on.
- **Narrator** (`crates/uwp/src/narrator.rs`). As the app draws its own
  interface, Narrator sees one element, the window's. Pley's words are
  raised on it as UI Automation notifications, only while a screen reader
  listens.
- **Store rules.** The app runs in an app container and calls only the
  functions Windows offers there. Rust's standard library calls a few
  others; `crates/app/src/shims.rs` makes those from allowed ones, and
  `cargo xtask check` reads the binary for any that is left.
- **A USB drive** (`crates/uwp/src/drives.rs`). Windows tells the app when a
  drive comes or goes. Until it has told of a change, the app also compares
  the drive letters every 3 seconds, as Microsoft doesn't promise that a
  console tells. Windows' own list of removable drives then says which it is,
  its name and how full it is. Files are opened with the functions Windows
  has for apps (`crates/uwp/src/files.rs`, the `FromApp` ones), since the
  ordinary ones are refused there, and the player reads a video in ranges as
  it does a server's. When the drive is pulled out, the video plays what was
  read ahead, up to 50 seconds; the player then says that it can't be read,
  without waiting for the drive as it does for a server.
- **Fonts** (`crates/uwp/src/fonts.rs`). The app brings its Latin typeface;
  other scripts are drawn with the console's own, found in its fonts folder
  or, where an app isn't shown that folder, through DirectWrite.
- **The network** and sign-in are [LG's](LG.md#how-it-works). The app says
  `pleyXbox/<version> (Xbox OS <build>; <model>)` as its User-Agent and
  signs in with a code as Pley for Xbox, which the server has to know: an
  older server says so.

| Folder | What |
|---|---|
| `crates/app` | The binary `pley-xbox`, and its list of screens |
| `crates/uwp` | The console: the window, the controller, the device, the player |
| `crates/d3d` | The renderer's Direct3D 11 side |
| `package` | The manifest, the pictures and the Store's identity |
| `xtask` | The build, its checks, the notices and the packages |

Everything else is in `../webos/crates` ([the list](LG.md#how-it-works)).

### The package

`package/AppxManifest.xml` asks for:

| Capability | Why |
|---|---|
| `internetClient` | A server reached over the internet |
| `privateNetworkClientServer` | A server on the same network, and finding it |
| `removableStorage` | The videos on a USB drive. Windows shows the app only files of the types the manifest names |
| `hevcPlayback` | 4K, HDR and 3.25 GB of memory. Restricted: the Store wants a reason |

The types are those the USB drive's page lists, and the subtitle files beside
them. Naming them also makes Windows offer Pley to open such a file from
another app: a video on the USB drive then plays, once it is known who is
watching, and a subtitle file only starts Pley.

It runs on consoles from system version 10.0.19041 and names the ten
languages of `../webos/crates/i18n/locales`. The pictures in
`package/pictures` are drawn by `bun scripts/render-icons.mjs` at the
repository's root, from Pley's mark.

## Data and logs

Windows gives the app two folders, which it deletes with the app.
`LocalState` holds the servers, sign-ins, settings and what the screens last
showed, as [on LG](LG.md#data-and-logs), and `LocalCache` the pictures. The
sign-ins are encrypted by Windows, for this console only
(`crates/uwp/src/seal.rs`). Where that fails they aren't written at all, and
last until the app closes.

**Settings → Sign out → Delete all local data** forgets them all.

The log is `LocalState\logs\pley.log`, without tokens, codes or keyed
addresses, as on LG. In Developer Mode, the Device Portal's File explorer
has it.

## Building and testing

`apps/xbox` is a Cargo workspace of its own (Rust 1.95 or newer). It builds
on Windows with the MSVC build tools and the Windows SDK. Run cargo there,
from PowerShell: `.cargo/config.toml` applies only there.

```powershell
cargo test --workspace
cargo clippy --workspace --all-targets
cargo fmt --all
cargo xtask install --debug -- --fixtures   # the app on this computer, with the fake server
```

The shared crates' tests run in `apps/webos`. Its simulator shows the
screens as an Xbox does with `--xbox` ([LG.md](LG.md#the-simulator)).

### On a computer

`cargo xtask install` registers the app from `out/computer`, without a
package or a certificate, once Developer Mode is on in Windows' settings.
Pley is then in the Start menu, and the keyboard or a controller works it.
`cargo xtask uninstall` takes it off with its data.

A `--debug` build takes the [simulator's options](LG.md#the-simulator) after
`--`. Its pictures (`--screenshot home.png`) go into `LocalState`. An app
container can't reach the computer it runs on, so `--fixtures` starts the
fake server inside the app; a real server has to be on another computer.
`--drive <folder>` takes a folder in `LocalState`, which the app may read,
for a USB drive.

### Tasks

| Task | What |
|---|---|
| `cargo xtask build` | The release binary, with this machine's folders replaced in the paths it records. Its symbols are beside it (`pley_xbox.pdb`) |
| `cargo xtask check` | Every crate has a license `deny.toml` allows. The manifest has the app's version and languages, asks for nothing more than the app uses, and has every picture in every size. The binary is marked as Store apps are, calls only functions the Store allows, holds no path of the build machine and weighs at most 24 MiB. `--licenses-only` does the first alone |
| `cargo xtask package` | `out/pley-xbox-<version>.msixbundle`, and the Store's upload once the app has its identity there |
| `cargo xtask install`, `uninstall` | The app on this computer |
| `cargo xtask licenses` | `out/NOTICES.txt`, which the app shows under Settings → About |
| `cargo xtask apis` | `xtask/apis.txt`: the functions the Store allows of the libraries the app calls, from the certification kit's list. `check` uses the kit's own list where it is installed, and this file elsewhere |

`package` signs the bundle with a certificate it makes, whose key it deletes
at once. `--certificate <file.pfx>` signs with another, its password in
`XBOX_CERTIFICATE_PASSWORD`. Its subject has to be the manifest's `Publisher`.

The [Windows App Certification Kit](https://learn.microsoft.com/windows/uwp/debug-test-perf/windows-app-certification-kit)
runs the Store's own first tests. It needs an administrator's prompt, and
tests the app that `cargo xtask install` registered:

```powershell
$app = Get-AppxPackage app.pley.xbox
& "${env:ProgramFiles(x86)}\Windows Kits\10\App Certification Kit\appcert.exe" test -packagefullname $app.PackageFullName -reportoutputpath report.xml
```

## Publishing

The app is the `xbox` unit in [RELEASING.md](RELEASING.md). Its version is
in `crates/app/Cargo.toml` and, with a fourth number that is always 0, in
`package/AppxManifest.xml`; `bun scripts/version.mjs set xbox <version>`
sets both.

`.github/workflows/xbox.yml` checks, tests and packs every change. It keeps
the packages (`xbox-package`) and the symbols (`xbox-symbols`), which turn a
crash's addresses into names. A release attaches the bundle, and the Store's
upload once there is one.

### The first submission

The first one is made by hand in Partner Center.

1. Reserve the name, and copy the three values of **Product identity** into
   `package/store.json`: `name` (Package/Identity/Name), `publisher`
   (Package/Identity/Publisher) and `publisherDisplayName`. From then on,
   `cargo xtask package` also makes `out/pley-xbox-<version>.msixupload`.
2. Release `xbox:1.0.0`: the Store takes no version below 1.0.0.
3. Upload the `.msixupload` under **Packages**, for the Xbox device family.
   It isn't signed: the Store signs what it hands out.
4. Fill in the rest. The pictures and the texts, in the app's languages,
   are in [deploy/stores](../deploy/stores/README.md#xbox):

| Page | What |
|---|---|
| Submission options | Why the app asks for `hevcPlayback`: it plays its users' own videos in 4K, HDR10 and Dolby Vision |
| Notes for certification | The address of a server that testers can reach, which stays up during certification, and how to sign in to it with a code; the notes are written but for the address and the account. The Store refuses an app whose testers can't get past sign-in ([policy](https://learn.microsoft.com/windows/apps/publish/store-policies) 10.3) |
| Description, in each language | Opens by saying that the app needs a Pley server of one's own (10.2.4), and ends with where the app's source code is, as the [license](../LICENSE)'s permission for app stores asks |
| Privacy policy | [PRIVACY.md](../PRIVACY.md)'s address (10.5.1) |
| Accessibility declarations | Say what the app does: it reads pages, focus and messages through Narrator. The Store's own claim of screen reader support is for an app that has gone through [Microsoft's checklist](https://learn.microsoft.com/windows/apps/design/accessibility/accessibility-checklist) on a console |
| Age ratings | The IARC questionnaire: the app plays what its user has, and offers nothing of its own (11.11) |
| Store listing | A screenshot, a poster and box art, better with four screenshots, the app tile icon and the super hero art. All are PNGs. With the listing's export and import, the ten languages go in as one CSV file |

### Later submissions

The Xbox workflow can prepare them. With the repository's variable
`XBOX_STORE_ID` (the product's Store ID) and the secrets
`XBOX_STORE_TENANT_ID`, `XBOX_STORE_SELLER_ID`, `XBOX_STORE_CLIENT_ID` and
`XBOX_STORE_CLIENT_SECRET`, from an app registration that Partner Center has
as a user, a release leaves the new package there as a draft, which a person
looks at and submits. Without the variable, that job is skipped.

A release's bundle is signed with the certificate in
`XBOX_CERTIFICATE_BASE64` and `XBOX_CERTIFICATE_PASSWORD`, or with one made
for it when there is none.

## Known limits

- **No game beside it:** the console closes one for the other.
- **No HDR10+ and no HLG output** on any Xbox.
- **TrueHD and DTS** only with a receiver that takes them; the console
  decodes neither.
- **An AVI with an old codec** (DivX 3, Motion JPEG, DV) doesn't play from a
  USB drive. Xvid, DivX from version 4 on, H.264 and MPEG-2 do. A DVD's
  subtitles in an MPEG file aren't shown.
- **A video on a USB drive is never converted**, and pictures and music on
  one aren't listed. A folder whose name ends in a dot can't be opened: the
  functions Windows has for apps drop the dot.
- **No channel numbers to press:** a controller has no digits.
- **No Continue Watching on the console's Home:** an app has only its icon
  there.
- **No subtitle upload or delete**, as on LG.

## References

- [Activating Developer Mode](https://learn.microsoft.com/windows/uwp/xbox-apps/devkit-activation),
  [Device Portal for Xbox](https://learn.microsoft.com/windows/uwp/debug-test-perf/device-portal-xbox)
- [Designing for Xbox and TV](https://learn.microsoft.com/windows/apps/design/devices/designing-for-tv),
  [controller and remote](https://learn.microsoft.com/windows/apps/design/input/gamepad-and-remote-interactions)
- [Capabilities](https://learn.microsoft.com/windows/uwp/packaging/app-capability-declarations),
  [Store Policies](https://learn.microsoft.com/windows/apps/publish/store-policies)
- [Access to files](https://learn.microsoft.com/windows/uwp/files/file-access-permissions),
  [what an Xbox leaves out](https://learn.microsoft.com/uwp/extension-sdks/uwp-limitations-on-xbox)
- [Microsoft Store Developer CLI](https://learn.microsoft.com/windows/apps/publish/msstore-dev-cli/overview)
