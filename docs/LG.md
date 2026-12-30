# Pley for LG TV

A native app for LG TVs with webOS 4.0 and later (sets from 2018 on), in
`apps/webos` (paths below are relative to it). It follows the
[Android TV app](ANDROID.md) screen for screen: the same 960×540 layout,
D-pad focus, screens and player features. It is written in Rust, draws
everything itself, and hands each video and song to the TV's own media
pipeline, with its hardware decoders, HDR, Dolby Vision and sound output.
LG's Content Store takes no native apps, so you install it in Developer
Mode or on a rooted TV. Over the network, the app talks only to the Pley
server.

This page is for working on the app. To install and use it, see
[Pley on an LG TV](guide/apps/lg.md). What is described here is the app as
it is in the repository: `CHANGELOG.md` lists under Unreleased what the
newest release doesn't have yet.

- [Install](#install)
- [Using it](#using-it)
- [How it works](#how-it-works)
- [What an LG TV plays](#what-an-lg-tv-plays)
- [Data and logs](#data-and-logs)
- [Building and testing](#building-and-testing)
- [Releases](#releases)
- [Known limits](#known-limits)

## Install

Use the package attached to an LG release (`pley-lg-<version>.ipk`), or
build one ([The TV build](#the-tv-build)). Its id is `app.pley.tv`, the
earlier LG web app's, so it installs over it. What the web app kept
(servers, sign-ins, settings) stays with the TV's web engine: choose the
server and sign in again.

### In Developer Mode

Any LG TV can install it this way.
[Turn on developer mode](guide/apps/lg.md#turn-on-developer-mode) on the TV
first. Then, with LG's CLI (`npm install -g @webos-tools/cli`, Node.js 20
or newer):

```sh
ares-setup-device --add tv -i "host=<TV address>" -i "port=9922" -i "username=prisoner"
ares-novacom --device tv --getkey      # asks for the passphrase
ares-install -d tv pley-lg-<version>.ipk
ares-launch -d tv app.pley.tv
```

[webOS Dev Manager](https://github.com/webosbrew/dev-manager-desktop)
installs the same package from a window. Installing again replaces the app
and keeps its data. When the Developer Mode session ends, the TV uninstalls
the app: [Keep Pley from expiring](guide/apps/lg.md#keep-pley-from-expiring)
says how long it lasts and how to extend it.

### On a rooted TV

A TV rooted with webosbrew's tools, with the Homebrew Channel, has no
session to renew. Install the same package over its SSH, as `root` on
port 22 (`ares-setup-device` with `-i "port=22" -i "username=root"`), or
with Dev Manager.

## Using it

Sign-in, server discovery (a broadcast, then a sweep of the TV's subnet),
the screens, the player's keys and panels, music and offline behavior
follow the Android TV app. The TV shows a code to type on the server's
`/link` page (or a QR code to it), and starts straight into Home as the
profile it was left on when that profile has no PIN (`GET /api/auth/me`,
with `has_pin`, kept from the last launch). In a household of more than
one profile, a start never goes on as a profile with a PIN without it: it
asks "Who's watching?", or opens on that profile's PIN pad with Always
start as, and asks "Who's watching?" too until the TV knows. Switch profile
(the rail's avatar, or Settings) opens it over the page: Back keeps the
profile in use and goes back to the page. What differs on LG:

### Remote and Magic Remote

| Key | What it does |
|---|---|
| Back | Closes what the page has open, then goes back. On a first page it opens the rail; in the rail (or on a first page without it) it leaves the app as LG's [Back-button guide](https://webostv.developer.lge.com/develop/guides/back-button) says. From webOS 6 it asks "Exit Pley?", as the Samsung app does: Exit (focused) ends playback, tells the server and closes the app; Cancel or Back stays. On webOS 4 and 5 the TV's Home shows, and Pley waits behind it where it was |
| Exit | Closes the app |
| OK held, or the menu key | A title's actions, in a side panel over the page as in the Android TV app (the app's side panels are square, where Android rounds their left corners): a choice closes it, focus goes back to the tile, then it runs. In the guide, a program's details |
| CH+, CH− | The next or previous channel in the Live TV player, as Next and Previous do there; a page of channels in the guide |
| Digits | A channel's number in Live TV; the address and PIN pads |
| Search, where a remote or keyboard has it | Opens Search, from a page with the rail |
| Red, green, yellow, blue | Nothing, as on the Android TV app |

- **The Magic Remote** works as a pointer: what it points at takes focus
  without the page moving, and a tile cut off at the edge comes into
  view; a click is OK; the wheel moves a row a notch. Pointing at the rail
  opens it, unless a panel is open. A click on the player's bar seeks
  there. The TV hides the pointer after a while; any key goes back to the
  remote's focus.
- **A held arrow** moves focus by itself once held 400 ms, then every
  45 ms on the app's own clock, as in the Samsung and Android TV apps:
  more evenly than the TV's repeats, which only say the key is still
  down, so a slow press, or one the TV repeats early, moves focus once.
  Rows, pages, lists and grids glide evenly under it, each move running
  into the next, and a tile grows and shrinks with focus at the same
  pace, as in the Samsung app; on Low-tier TVs the glide runs too, and a
  tile losing focus snaps. A row
  slides under one ring that stays still at its start, the tiles keeping
  their resting look, and near its end, where tiles stop coming to the
  start, focus steps across them. In a grid of posters (a library,
  Collections, playlists, a collection's page) one ring stays still on
  the focused line while the rows slide under it. The pictures of what
  goes by load once the key is let go. With Reduce motion everything
  steps. On Home and a show's page the words at the top follow a press at
  once and a held arrow where it lands, and so does Home's backdrop. A
  season shows its episodes after 150 ms; details that take a request come
  once focus has rested 400 ms.
- **A library opens** on Recommended the first time, then on the tab it
  was left on.
- **A held arrow stops at the end of a list**, where a press goes on, as
  in the Samsung app: a held Left stops at the start of a row, list or
  grid and only a press opens the rail; in a library's grid a held Up or
  Right stays in the grid (a press reaches the chips or the A–Z jump), as
  does a held Up at the top of the Collections tab and of Live TV's
  categories, guide and channel cards. Right at a row's end and Down on a
  grid's last row always stay.
- **In the player** the keys follow the Samsung app's, but for when Left
  and Right seek: on LG they seek once let go rather than on OK, as the
  TV's remote repeats a held key late and unevenly
  ([on Xbox](XBOX.md#controller) they wait for A, as on Android TV). With
  the controls hidden, OK and Up show them on the scrubber and Down on
  Play/Pause. Left and Right show them and step 10 s, and a held key
  scrubs faster the longer it is held (from 20×, doubling every 1.5 s, up
  to a whole video in 10 s), the scrubber gliding with every frame rather
  than jumping with each of the remote's repeats. Presses add up and seek
  once, 400 ms after the last is let go (OK seeks at once, and Back lets it
  go); a held key seeks where it got to as soon as it is let go. The
  Play/Pause key only plays or pauses. ◀◀ and ▶▶ (30 s) seek 400 ms
  after the last press. The control row has no Back 10 or Forward 10, as
  in the Android TV app: Left and Right seek. Up on the scrubber while a
  seek waits, or the Chapters button, opens the chapters as a row of
  cards over it: Left and Right go through them, OK goes to one, Down or
  Back closes them. As each item begins playing, its title shows at the
  top for 4 s, unless Playback details show there (Settings → Playback).
  Each stream's first picture fades in from black over 200 ms, at once
  with Reduce motion. The media keys act while a video starts, before
  its first picture, as in the Android TV app; while an error shows,
  Stop is the only one that acts.
- **Up Next's countdown** is in Play now, as in the Android TV app: the
  button reads "Play now (7)" and a sweep crosses it from the left over
  the 10 s, under the label and inside the button's shape, full as the
  next title starts. The sweep moves smoothly, a held arrow doesn't stop
  it, and a countdown that starts again takes it back at once. The button
  keeps the width it has at 10 as the count shortens. With Reduce motion
  it reads "Next in 7" and the sweep steps once a second.
- **Typing** uses the app's own keyboard and pads (a search, a server's
  address, a PIN); the TV's keyboard doesn't open.
- **On webOS 4**, Home opens as a ribbon over the app, which keeps
  running underneath.
- **The screen dims** after 2 minutes without a key, outside playback:
  the TV never blanks a native app that is showing.

### Audio Guidance

With the TV's Audio Guidance on (Settings → Accessibility), the app reads
in the TV's own voice (`com.webos.service.tts`): a page's name as it
opens, then what has focus (a button's label, a title and its second
line, a row with what supports it, a field with what it holds), a dialog
or the ready-to-watch notice as it opens, and toasts. Each control names
itself as it draws (`Ui::name`); a new reading cuts off the one before,
as the TV's menus do.

### Language

The app is in English, French, Spanish, German, Polish, Turkish, Chinese, Japanese and Korean, in the language
[API.md](API.md#language) describes, as the Samsung apps choose it: the
account's, else the one picked on this TV, else the TV's own when Pley has
it (the language of its menus, `localeInfo` in webOS's system settings;
fr-CA counts as French, ko-KR as Korean, a `zh-Hant`, `zh-HK` or `zh-MO` tag as Traditional
Chinese and `zh-Hans` or `zh` as Simplified, `ja-JP` as Japanese), else the server's
(`GET /api/server`), else English. `packages/tv/test/fixtures/language.json`
pins that order for the LG app's tests as for the Samsung apps'. Its words
are in `crates/i18n/locales/<language>/<area>.json` (`zh-CN` and `zh-TW`
for the two Chinese ones, `ja` for Japanese), in i18next's format, built into the app;
English stands in for a word a language lacks.

Choose your server and typing an address have a small globe at the bottom
right, on the forget hint's line; the sign-in code has it at the top
right, on the logo's line. It is 32 tall with no fill until focused, and
names the language shown by its two letters ("FR", "JA"), or one character for
Chinese ("简"); Down or Up reaches it, Left and Right never do. OK opens a
side panel: "Automatic (English)" (the TV's language where Pley has it,
else the server's, else English), then English, Français, Español,
Deutsch, Polski, Türkçe, 简体中文, 繁體中文, 日本語 and 한국어, the choice in force checked. A choice
shows at once, the screen drawn again in it with the globe focused (an
address being typed and the code are kept), and is kept on the TV
(`pley.deviceLanguage`); Automatic forgets it. Signed in, an account's own
language comes first, and its Automatic is this choice.

The language shown last is kept on the TV (`pley.language`), so a start
shows it from the first frame rather than the TV's for a moment; once the
account, or on a TV in a language Pley doesn't have the server, has been
heard and names another, the app changes to it. A change draws the pages
again where they were, Settings on the row that had focus, and asks for
Home's rows again, since the server writes their titles; a film or a
channel keeps its words until it closes. Diagnostics' lines follow at the
next check.

Settings → Profile → Language lists "Automatic (Français)" (the one picked
with the globe, else the TV's language, else the server's), then English,
Français, Español, Deutsch, Polski, Türkçe, 简体中文, 繁體中文, 日本語 and 한국어, each in itself. Choosing
one sends `PUT /api/me/language`, and the app shows it once the server
has it. A Pley from before languages keeps no account's language (its
`GET /api/server` names none, and the route answers 404 or 405): there the
row is this TV's, as the globe picks it, with Automatic the TV's own
language, and a choice shows at once and is kept on the TV, as the Android
and Samsung apps have it.

Requests carry `Accept-Language` with the language shown, so what the
server writes itself (Home's rows, its refusals) comes in it. Dates,
times, numbers and counts follow the language shown (`pley_i18n::number`
and `decimal`; counts by CLDR's plural forms, one and other in English,
German and Turkish, one, many and other in French and Spanish, only other in Chinese, Japanese and
Korean, one, few, many and other in Polish), dates and times of day as Date format and
Time format write them; Korean writes the half of the day before the time on a 12-hour clock
("오후 9:05"). Words the app puts in capitals, such as Live TV's
category headings, follow the language too: Turkish's i is İ in capitals
and its I is ı in small letters (`pley_i18n::upper`), and a search finds
İ and ı with a plain i.

Settings → Profile has Date format and Time format right after Language,
apart from it, each kept on the TV (`pley.settings`) and Automatic until
one is picked. Date format offers 5 Dec 2026, Dec 5, 2026, 05.12.2026,
05/12/2026, 12/05/2026 and 2026-12-05, each choice written as today's
date; its Automatic writes a date as the language shown does, except
English, whose order follows the region of the TV's menus' language
(`localeInfo`'s `en-GB` writes the day first, `en-US` or none the month
first). Time format offers 24-hour ("21:05") and 12-hour ("9:05 PM",
"下午9:05" in Chinese, "午後9:05" in Japanese, which counts its hours from 0); its
Automatic is the TV's own clock setting (`localeInfo.clock`, else its
region's custom). Where an administrator set a default date or time
format for the server, Automatic takes it instead, and its example shows
it: `GET /api/server` names them (`date_format`, `time_format`), asked at
each start, when the app shows again and when the server's events
reconnect, and the TV keeps the last answer per server
(`pley.formats.<server>`), so a start writes in them before the server
answers. A pick, or a new default, draws the pages again in it at once:
item pages' release dates, requests' days and times, Live TV's guide days
and programs' times, and the player's clock. The rule, in
`pley_i18n::date` and `time_of_day`, is the one every app shares
([TV_PLATFORMS.md](TV_PLATFORMS.md#dates-and-times)), and its tests read
`packages/tv/test/fixtures/date-format.json`.

### Appearance

Settings → Appearance picks the theme and accent, as Account → Appearance
does on the web ([THEMES.md](THEMES.md)). Its two rows, Theme
and Accent, say what is picked and open the page of choices on either:
"Theme" and its hint, the nine themes, five to a line, each a card with a
small Pley in its colors, its name and caption, then "Accent" and its hint
and the accents, Default (the theme's own) first, each a swatch of the color
it gives the theme shown. The theme picked has an accent edge and a check
at its preview's bottom right; the accent picked is filled with the accent.
Up and Down between the themes and the accents land on what is picked.
OK shows a choice at once, every color in the same frame. It is kept for
each profile on this TV, by server and profile (`themes` in its settings),
and nothing goes to the server: a profile that picked none here shows
Midnight in its own accent, and switching profile switches the theme at
once. The pages outside a profile (the servers, an address, the sign-in
code, "Who's watching?" and the PIN pad) are no profile's: they draw
Midnight in its own accent, and the profile's pick comes back as the app
goes into it again. A start with a saved sign-in knows its profile before
the first frame, so its pages draw that profile's pick from the first
frame. Delete all local data goes back to Midnight. The players, and what
shows over them, draw a light theme in its dark twin's colors.

The colors are built in from `packages/themes/themes.json`
(`crates/ui/src/palette.rs`), whose tests hold every theme under every
accent to the file. Each frame the shell shows the palette picked, and every
color the screens draw reads it from there (`pley_ui::theme`). The
backdrops (Twilight's sunset, Moonlight's moon, Nightshade's light,
Sunshine's bubbles, and Sunshine's rainbow down the open rail) are a few
vertex gradients under the page, drawn on Mid- and High-tier TVs; a
Low-tier TV draws the theme's plain page color. A title's picture fades
into the page color, so a backdrop shows around pictures, not through them.

### Home

Settings → Subtitles and display → **Home banner** says what is at the top
of Home:

- **What to watch next**, as it is until something else is picked: the
  first title of Continue Watching, with Resume, From start, Info and Mark
  as watched.
- **Featured titles**, the Android TV app's banner
  ([ANDROID.md](ANDROID.md)): six titles that take turns, each under a line
  that says why it is there. They are the newest movies and shows not
  watched yet, from each library in turn, then My List when those are too
  few, with a top rated title in every third place, the same ones all day.
  My List takes the place of Mark as watched. With nothing to feature, it
  shows what to watch next.
- **Off**: Home opens on its rows, focus on the first tile, and Back opens
  the rail.

A featured title stays 9 s from the last key. The next one's details and
backdrop are loaded before its turn; its picture cross-fades in while the
buttons stay where they are, with focus on Play. The dashes at the top
right show which is on and fill with its time: Up from the buttons goes to
them, Left and Right there turn the titles, OK goes to the next, and Down
goes back to Play. The titles stand still while focus is in the rows, under
a dialog or a tile's actions, on a dimmed screen and under another page.
With Reduce motion only the dashes turn them. The top rated titles are asked
of the libraries only while the banner features titles
(`crates/screens/home/src/banner.rs`).

### A title's page

What follows the buttons shows whole above the screen's bottom edge with
the page at rest: a show's season posters with their names and episode
counts, the episodes with their titles, or a movie's extras or cast with
their names. For that the room under the buttons closes up, by 28 dp at the most;
then the description gives up its third line; then the line of who made it
goes, before the description's second. Where Cast & Crew follows the
buttons, that line is left to it.

A show's page and its episodes':

- **Seasons with posters of their own** are a row of posters, each with its
  name and episode count; a season without one has the show's. When none
  has one they are tabs. Down from the buttons and Up from the episodes go
  to the season shown, which a thin ring and a bold name mark. Another shows
  once focus rests on it 150 ms, its episodes under the row. OK on a poster
  goes down into them, on the episode to watch, and OK held opens the
  season's actions; OK on a tab shows its season. A season's own page has no
  row of posters, so Down from its buttons goes to its episodes.
- **An episode's page** marks its own episode in its season's row, with the
  same ring and bold name, and OK on it plays it, as Play does. Another
  episode's page takes this one's place, so Back goes to the show, where
  the first was opened from.
- Over the episodes, the title and metadata at the top follow the episode in
  focus at once, and where a held key lands. On the seasons they are the
  show's, with no summary.
- The two seasons on each side of the one shown have their episodes loaded
  ahead, one at a time, the next season's first, so they show with the
  season. Nothing is loaded ahead while a key is held.
- **Seasons** are listed first season first; a show with more than 12 lists
  the newest first, Specials last. The page opens on the season of the next
  episode while the show is being watched (an episode started, or some
  watched and some not). A show not started, or watched to its end, opens
  on the first season listed, the newest of a long show, since the server's
  next episode is then only its first.

### Versions

A movie or an episode with several files plays, unless a version is picked
on its page, the profile's preferred cut: the version it picked last in a
Version list on any device, else the movie's default version (marked
Default in the list). That version plays when it plays as it is on this TV
and is no taller than the screen; otherwise the copy of the same edition
that plays best here does, so a 4K default on a 1080p TV plays its 1080p
copy, never another cut. Without a preference, the version that plays best
here plays. A version picked on the page is remembered for the profile.

### Audio and subtitles

- The server picks the audio track that this TV plays best in the
  profile's language, unless you pick one on the title's page or in the
  player. Picks are saved for the show or movie; subtitles picked alone
  are saved without the audio.
- **Settings → Profile** sets the defaults (Audio language, Subtitles,
  Subtitle language).
- **Sound for a receiver** needs no setting in Pley: the TV passes Dolby
  Digital, Dolby Digital Plus and Atmos on as its own sound settings say,
  and DTS where it says that it sends it. The server converts what the TV
  doesn't send. TrueHD goes out as it is with
  [Dolby Vision FEL and TrueHD](#dolby-vision-fel-and-truehd) on.
- **Pley draws every subtitle itself**, over the picture: text tracks come
  from the server as WebVTT, and picture subtitles (PGS, VobSub, DVB) are
  decoded from the server's `.mks` copy of the track, so the file still
  plays as it is. As in the Samsung app, every ask for a picture track
  says where the player is (`at`, 0 at the start too), and while the
  server is still reading the track out of its file it answers with the
  pictures around there. It is asked again 3 s after the ask, then twice
  as long each time up to 15 s, never sooner than 3 s after the answer; an
  answer over 4 MB, a copy of the whole track so far, is asked for again
  up to 24 s after it came. A seek asks at once from where it went and
  drops the answer on its way. No ask is for part of a file (`Range`).
- **Subtitle sync:** 0.1 s steps, up to 10 s either way, kept per file
  and profile on the TV (the latest 300).
- **Settings → Subtitles and display:** size, background, font and
  position (raised 5, 10 or 15 % of the height). A font is offered only
  if the TV has a face for it; text in other scripts uses the TV's own
  fonts. Picture subtitles keep their own position.
- **Find subtitles…** searches OpenSubtitles in the profile's subtitle
  language.
- **Speed:** 0.5× to 2×, with the sound, through the pipeline's play
  rate.
- **Info** says, under How it plays, the server's Speed and beside it
  the TV's network speed: the fastest second of the last 10 s of what the
  TV's network interfaces received (`/proc/net/dev`, read at most once a
  second while Info or the readout shows), as in the Samsung app, since
  LG's pipeline doesn't say how fast its own downloads go. The readout over
  the picture (Settings → Playback → Playback details) says it beside the
  buffer. A stalling video whose server keeps up has a network that can't
  carry it. Where the jail hides the file, neither says it.

### Dolby Vision FEL and TrueHD

**Settings → Playback → Dolby Vision FEL and TrueHD** is an experiment, off
by default. It lets the app play some films with a player of its own, fed
from the original MKV, for two things that the TV's player can't do:

- **Dolby Vision profile 7 with its full enhancement layer (FEL)**, as UHD
  Blu-rays have it. The TV's player shows such a film as profile 8.1,
  without that layer.
- **TrueHD, Atmos included, sent to a receiver as it is.** It needs a
  receiver on eARC that takes TrueHD, the TV's Digital Sound Output on
  Pass Through, and the TV's sound going to the receiver alone. With WOW
  Orchestra, which plays a soundbar and the TV's own speakers together, the
  TV passes nothing on as it is.

The setting shows only on a TV whose firmware has the parts: webOS 23 or
later on sets with LG's own processor for TrueHD; for FEL also a panel that
shows Dolby Vision and the newer of LG's two video decoders, which every such
set has on webOS 26, and the G4 and G5 on webOS 25. The TV isn't rooted or
changed for it. Settings → Diagnostics says which of the two it can do.

A film goes to that player only when it has one of the two and plays at
Original quality and normal speed. Another audio track or speed, or a
quality picked, takes it back to the TV's player. So does anything that goes
wrong, at the same place in the film. When only TrueHD can't go out, as when
the TV's sound is set to go elsewhere meanwhile, a film with FEL keeps it and
goes on with another of its surround tracks, such as AC-3. The next episode
goes by where the sound goes by then; when TrueHD didn't go out although the
TV says that it does, the episodes after it go without it until the TV says
something else or the player is left. TrueHD starts with a moment of
silence, as it does after a pause or a jump, until the TV confirms that it
passes the sound on. As that player runs inside the app, a fault in it can
close the app: after two in a row, Pley stops using it until the setting is
turned off and on again, or the app or the TV's firmware is updated.

### Quality

The menu, Original and Automatic follow [QUALITY.md](QUALITY.md#the-menu),
in the player's Quality panel and Settings → Playback → Quality.
Automatic is the default until a quality is picked on this TV.

LG's player goes black between streams, so Automatic follows the
[rules for such players](QUALITY.md#players-that-go-black-between-streams)
(`crates/player/src/autoquality.rs`). A transcode comes in one size (the
app doesn't send `hls.variants`).

- **Signals:** a wait is the pipeline buffering while playing (not a
  pause, seek or new session). Delivery and network speed come from how
  fast the pipeline's buffer fills. The pipeline counts no dropped frames.
- **Decoding:** an original that fails falls back once to the server's
  quality.
- **Bitrate changed in place:** a new stream of the same quality
  (recovery, a track change) starts at the bitrate the last one reached.
- **Memory:** 30 minutes per server on the TV, used when the server
  doesn't answer.
- **Speed test:** 32 MiB read for 2 s from its first byte; not repeated
  within 10 minutes.

**Switching streams** (a quality picked, an audio track the pipeline
can't switch, burned-in picture subtitles, Automatic's step from the
original; `crates/player/src/prepare.rs`): the new session starts beside
the old one (`keep_previous`). The app waits up to 20 s for its playlist
and the segment at start + 4 s (a `HEAD` request: the TV's pipeline
fetches the media itself), then moves the pipeline there. The screen is
black meanwhile. With no transcode free for two (`503`), the old session
ends first.

### Live TV

Live TV works as in the [Android app](ANDROID.md#live-tv): the rail shows
it after Home where `GET /api/live` says `available` or `has_recordings`,
and it comes and goes with `live_channels_changed` and
`live_recordings_changed`. On LG:

- **Tuning:** `POST …/watch` with this TV's id (`pley.installId`,
  `webos-<32 hex digits>`) and `keyed_urls`, so the pipeline can play the
  playlist without the token. As in the Samsung app, the channel's MPEG-TS
  (`stream.ts`) is read at once beside it, under the TV's id with
  `-stream` after it, while the server is asked what the channel is made
  into (`GET /api/live/sessions/{id}/plan`).
- **The channel's own stream:** a channel the server sends as it is, or
  whose only change is sound the TV decodes itself (AC-3, E-AC-3, MP2),
  plays from its `stream.ts`, from its first keyframe rather than after the
  first HLS segments. So does a channel the server would convert, when
  the TV plays what the provider sends, and the server makes no transcode
  for it: video in H.264, HEVC or MPEG-2 that a decoder of the
  [capability report](#what-an-lg-tv-plays) takes at its bit depth (8
  when the plan doesn't say), size and frame rate, and sound in AAC, AC-3,
  E-AC-3, MP2 or MP3 that the report decodes or passes through. Those are
  the formats LG lists for an MPEG-TS, and the report is the one files
  play by. Interlaced video stays with the server while its Deinterlace
  setting is on, as does every converted channel while the TV has no
  report yet (`crates/player/src/live/session.rs`).
- **Handing it on:** the pipeline can't send the token, so the app reads
  the stream with it and hands it on from the TV's loopback address
  (`http://127.0.0.1:<port>/relay/<128 random bits>/stream.ts`): only that
  one stream, to at most four players (a place taken only by a request
  that names it), closed when the channel changes or the player goes
  (`crates/player/src/live/relay.rs`). LG's pipeline
  takes no buffering setting from an app, so the stream starts as the TV
  buffers it (the Samsung app asks for 0.5 s, and 1.5 s after a stall).
- **The server's HLS** otherwise: the app waits for the playlist (up to
  45 s), then plays it from its live edge. So does a channel whose
  `stream.ts` fails or ends before it plays, or doesn't play within 10 s,
  at once; one that breaks off later does once the server has said
  watching didn't end there. Where the app can't listen on the loopback
  address, every channel plays its HLS.
- **A stream that stands still:** a provider's stream that starts its
  clock over, as the server connects to it again, can leave the TV's
  pipeline on the picture it had, with no error and no word that it
  buffers. While a `stream.ts` plays, the app looks once a second at
  where the pipeline last said it is (its `currentTime`, not the position
  the app runs on between reports; a pipeline that never says isn't
  judged). When it has stood still for 8 s, the stream coming for 5 of
  them and still coming, the app asks the session's plan, which keeps the
  watch session (a `410` stops with the server's words), then opens
  `stream.ts` again on the same session, from a new address of the relay:
  the server starts a new reader at its last keyframe, and the buffering
  ring shows until it plays. A stream that never played, or that stands
  still again within 2 minutes of being read again, plays its HLS
  instead. The stream comes while the relay reads more bytes of it, or
  waits on the pipeline to take them, so a provider gone quiet is waited
  for. A stall the pipeline says is its own (a failure after 20 s,
  below): the watch holds through it. These are the web app's rules
  (`crates/player/src/live/stuck.rs`).
- **The guide:** ◀◀ and ▶▶, Previous and Next, move it two hours back
  or on, a press at a time, as in the Android TV app. While the guide has
  focus these keys are its own even when music plays; elsewhere on the
  page they go to the music.
- **The player:** Up and Down, CH+ and CH−, Next and Previous change
  channel within the category; digits tune a number. OK, the menu or the
  guide key opens the channel list beside the picture, which moves aside
  to make room; holding OK shows the controls, as in the Android TV app:
  the channel list and the favorite at the left, and Info at the right
  end of their row, where the video player has it.
- **Playback details:** Info in the controls opens the video player's
  panel for the channel, over the controls, and it reads as a video's.
  Under How it plays, Playback says Direct play (the provider's
  `stream.ts`), Direct stream (the server's HLS with the video copied,
  and "Audio transcoding" beside it when the server converts the sound)
  or Transcoding. Why says what keeps a channel the server converts from
  Direct play, in a sentence: interlaced video, or the video or sound this
  TV doesn't play, the video's codec with its bit depth above 8 bits
  ("This TV doesn't play HEVC 12-bit video."); nothing for a codec the TV
  plays from a file that its pipeline doesn't read from MPEG-TS (VP9, AV1,
  Opus), as on Android. Video and Audio say what the provider sends and, after an arrow,
  what the server makes of it ("HEVC 4K → H.264 1080p", "EAC3 5.1 → AAC
  2.0"); Bitrate what the provider sends now, with a transcode's video
  bitrate; Encoder the transcode's; then the TV's network speed. The
  Video and Audio sections say the provider's codec, size, frame rate,
  bit depth and channels, as a video's say its file's, and This TV what
  the pipeline says of itself, with the channel's stalls (counted anew
  for another channel) and the time from tuning to its first picture. A
  channel has no file, subtitles or quality to list. The details come
  from the session's plan, asked again every 2.5 s while the panel shows;
  what it doesn't say is left out, and a channel on HLS whose plan hasn't
  come says "Asking the server…". The panel stays through a change of
  channel; Back goes to the controls, on Info
  (`crates/player/src/live/details.rs`). The bar says the way too, in the
  video player's badge beside Live, once it is known: from the plan the
  tune learned, or, for a channel on HLS whose tune didn't, the plan asked
  once as its picture starts; asking starts no transcode. With Settings →
  Playback → Playback details on, the video player's readout stays over the
  picture while nothing else shows over it: the way, the details' rows, and
  what the pipeline decodes and buffers.
- **Leaving:** `DELETE /api/live/sessions/{id}` on Back, on each change
  of channel, and when the TV hides the app.
- **Failures:** a player failure is retried twice (after 1 s, then 3 s).
  The pipeline says nothing of a playlist gone (`410`), so a failure, or a
  stall of 5 s, asks the server why watching ended
  (`GET /api/live/sessions/{id}/plan`) and shows its words (not a stall
  while the `stream.ts` plays, as on Android: it is asked once that
  breaks off or stands still); a stall of 20 s is a failure.
- **Taken over:** the server's `live_taken_over` event for the channel
  playing stops the player at once, before its stream breaks off, so it
  isn't tuned again into a connection that is gone. The card says "Live TV
  stopped" with the server's words, and Watch again in place of Try again.
  The card stays when the app is hidden and shown again; nothing is tuned
  until Watch again.

#### Recordings

Live TV's Recordings view, beside Guide and Channels, lists the recordings
and plays them, resuming where you stopped. Recording, keeping and
deleting are done in the web app.

- **The rows:** Recently recorded (the newest 20), Shows and Films, as
  wide tiles, a row with nothing in it left out. Only recordings that are
  done play. A show's tile has its newest recording's picture, how many
  episodes it has, and the count of those not watched; OK opens its
  episodes, newest first, on a page that closes once the last of them is
  deleted. The rules are the other apps' too, pinned by
  `packages/tv/test/fixtures/recordings.json` (`crates/core/src/recordings.rs`).
- **Playing:** OK plays a recording in the video player from where it was
  stopped, or from the start once watched; it never opens the title's
  page.
- **When it shows:** its tab is there while `GET /api/live` says
  `has_recordings`, though none may play yet. When the last recording goes
  while the view shows, the guide or the cards, as kept, take its place,
  with focus on them, or on their tab when it was on the Recordings tab.
- **Recordings without channels:** Live TV opens on the Recordings alone,
  and asks for no channels and no guide.
- **The view kept** is the guide or the cards: coming back to Live TV
  opens that one, never the Recordings.
- The view asks again on `live_recordings_changed`, and each time it shows
  again: after a recording played, or back from a show's episodes.

### Music

Music plays through the same pipeline and stops when you leave Now
Playing, by Back or another page in the rail; a page opened over it keeps
it playing, with Now Playing in the rail. In this the app differs from the
Android TV app, where music plays on behind every page. A song plays as it
is or, where the TV can't, as an audio-only stream. While music is paused
the app still reports every 30 s: the server forgets a player it hasn't
heard from in 90 s, and its keyed addresses with it. Music pauses when the
TV hides the app and, if it was playing, plays on from there when the app
is back. The remote's media keys work it from every page but a player's:
play, pause and Stop (which pauses), play/pause, next, previous, and ◀◀
and ▶▶ 10 s.

Now Playing has Shuffle, Previous, Play/Pause, Next and Repeat, which
goes from the queue to the track to off. As one track gives way to the
next, the cover stays until the next one fades in over it, and the title
and artist come in from the side the track is on in the queue. Each track
plays in a session of its own, a repeated one too, and the next is asked for
as the one before ends: LG's pipeline takes no second source, so there is no
gapless playback. A track that can't be played says so for 5 seconds, counting
down, then the next plays; Pause stops the count, and a queue none of
which plays stops once it has been through.

What plays is kept on the TV, the queue when it changes and the place in
it every 15 seconds and at each pause, seek and track, so music the TV
ended with the app waits in Now Playing, paused where it was, at the next
start; the remote's Play starts it from any page but a player's. It is
kept for the profile that played it: another profile never gets it, it
comes back only after "Who's watching?" and the PIN, signing out deletes
it, and music that was stopped isn't kept. Of a long queue, 500 tracks
around the one playing are.

### Audiobooks

As in the Android TV app ([ANDROID.md](ANDROID.md)), audiobook libraries
are in the rail with a book's icon, each with a Recommended tab (Continue
Listening, Recently Added) and a Library tab: its books as square covers
by title, year or date added, with no filters and no collections. Home has
Continue Listening, search a group of audiobooks, and history lists the
parts heard under their book. A book's actions open it, or take it out of
Continue Listening. The app asks the server for books with
`X-Pley-Features: audiobooks`, on every API request and its event stream
([API.md](API.md#libraries)); an older server gives it none.

A book's page has its series and place in it, who wrote and reads it, its
year, length and parts, and how far the profile is in it. Play goes on
where the profile is in the book on any device, as the server says when
it is pressed, and opens Now Playing; From the start and Mark as finished
are beside it. At the right are its parts or, for a book in one file, its
chapters: OK on one plays the book from it. The cover is smaller for a
book with a summary, so that two lines of it show at least.

A book plays as music does: it stops when you leave Now Playing, and waits
there if the TV ended the app. Its parts play in their order: it never
shuffles or repeats. In place of those, Now Playing has back 15 seconds
and forward 30 (the remote's ◀◀ and ▶▶ too), and Speed (1, 1.25, 1.5,
1.8, 2 and 0.8), which is the books' alone and kept on the TV; music
plays as recorded. In a part with chapters, Now Playing is named for the
chapter playing, and Previous and Next go by chapter, then by part;
Previous more than 3 seconds into a chapter goes back to its start. A
book that waits from before moves to where the profile is in it on the
server, when it has been heard elsewhere since.

### Remote control

The TV obeys the remote on the profile's other devices (the web app, the
Android phone app, the Apple apps; [API.md](API.md#remote-control)) and
shows no remote of its own. Its players say what they obey when they
start (`controls`) and that they play on a TV (`device_kind: "tv"`, on the
`stream.ts` it reads too); webOS gives the app no name of the set's own,
so the server names the TV from its `User-Agent`. They obey:

- **Movies and episodes:** play, pause, seek and skip, and next where
  something can come next (an episode, a playlist or collection). Next at
  the end does nothing, and says nothing on the TV; a video has no
  previous.
- **Audio and subtitles** of a movie or episode (`audio`, `subtitles`,
  declared where its file has tracks of that kind), picked as the
  player's own Audio and Subtitles panels pick them, and kept for the
  show or movie as those are: an audio track the TV's pipeline switches
  in place, else in a new session; text subtitles, and picture ones drawn
  from the server's `.mks`, at once; burned-in ones in a new session.
  Every progress report says which play (`audio_index`, and
  `subtitle_index`, -1 for none), so a pick played in place, or one that
  is playing already, is said at once; a new session says its tracks as
  it starts.
- **Quality** of a movie or episode (`quality`, declared by every video the
  server sends; one on a USB drive has no Quality menu), one of the ids
  its Quality menu offers for the file, picked as a pick in that menu is
  and kept for the next titles: a new session where it asks for another
  stream, which says the pick as it begins, else said at once. Every
  progress report says which quality the menu has picked (`quality`:
  `auto`, `original`, `8m`…); one the menu doesn't offer does nothing.
- **Music:** play, pause, seek, skip, next and previous, as the buttons:
  previous more than 3 s into a track, or on the first, goes back to its
  start, and in an audiobook next and previous go by chapter. Music has
  no tracks to pick, and its reports name none. Music playing behind the
  other pages obeys too; music that gave way to a video or a channel has
  no session, and obeys nothing until it plays again.
- **Live TV:** next and previous, channel up and down through the
  category the player was opened from, round its ends, as CH+ and CH− go.
  A channel obeys from the moment the server answers its watch, as on
  Android, not only once it plays. It has no pause or seek. Stopped from
  another device or by an administrator (`session_stopped`), it shows
  **Live TV stopped** with who stopped it and, on a line of its own,
  their message, with Watch again, as for a connection taken over.

Only the player of the session named acts on a command, a seek stays
within the title, and a skip counts from where it is. Each change is
reported at once, so the remote sees it; another title, track or channel
tells the server with its own session. A play on a player already
playing, or a pause on one already paused, says so again at once, so a
remote a little behind settles. The rule is `crates/player/src/remote.rs`,
pinned by the TV apps' shared fixture `packages/tv/test/fixtures/remote.json`
(and a video's tracks and quality, which the fixture doesn't have, by its
own tests).

A command never brings up the video player's controls, as on Android TV:
the person watching didn't press anything. What it changed shows for 2 s
as the player's toast at the top right: "Paused", "Playing", "+30 s" or
"−10 s" for a skip (the seconds asked for), "Jumped to 12:34" for a seek,
"Audio: …", "Subtitles: …" or "Subtitles off", and "Quality: …", each
named as the player's menu names it. The next title shows its banner as
it begins, as it does by itself, and a command that changes nothing says
nothing. Controls the person brought up stay as they were, hiding 5 s
after their last key even when the remote pauses; a key on the TV after
the remote's pause shows them as it does, and from then on the pause
keeps them, as any pause does, until something plays it again. Music and
Live TV show nothing new for a command: Now Playing is the music's
controls already, and Live TV's channel up and down show the channel
tuning, as the keys do, never its controls or what's on.

**Casts.** The TV is one of the devices the profile's remotes play things
on ([API.md](API.md#casting)) while its event stream is open, so while
the app shows and is signed in. The stream names it a receiver by its
install id (the `client_id` its plays send), a TV (`device_kind=tv`)
taking titles and playlists (`casts=item`) and, where the profile has Live
TV, channels (`live`), and switching to the profile of a remote of another
profile that casts to it (`switch`). Until the server first says whether it has, the TV
takes channels too, and the stream opens again when Live TV comes or goes.
It sends no name, so the server names it from its `User-Agent`, as it
does its players. What a remote sends plays as the TV's own Play would,
in place of what plays, over whatever page shows (a player showing gives
way to it):

- a movie or an episode in the player, from the place sent, else where
  Play resumes, with the audio and subtitles picked on the remote's page
  (`audio_index`, `subtitle_index`, -1 for none) for that play, in place of
  the saved ones, which stay for a track its file doesn't have; the
  quality is the TV's own. A show or a season its next episode, where
  Play resumes it;
- an album or an artist as the music's queue, in order or shuffled from a
  random track, with Now Playing; a track its album from it, at the place
  sent;
- a book from where the profile is in it, in its order; a part its book
  from it;
- a playlist: music as the music's queue (the playlist page's own Play
  opens the entry's album instead, as Android TV's does), video in the
  player through the playlist (shuffled: from a random entry);
- a channel in the live player, channel up and down going through All
  channels.

"Playing from" and the remote's device ("another device" when the server
couldn't name it) shows at the top right for 4 s, as the app's other
notices do, over the player too, and the dimmed screen wakes. A show,
album or playlist with nothing to play says "Nothing to play", and what
can't be fetched says why, as Play does. A cast for another device, or
one that comes while the app is hidden, signing in or asking who's
watching, does nothing, so a remote never gets past a profile's PIN; of
two sent close together, the later plays. The rules are
`crates/shell/src/cast.rs`.

A remote on another profile of the household casts to the TV too (the
server lists it to the household's remotes with the profile it is on).
Its cast carries the remote's profile (`profile_id`) and a ticket
(`switch_ticket`): the TV switches to that profile first. What plays ends,
and its last reports (where it stopped, and the end of its session) go out
as the profile it played as, within 5 s: what hasn't gone out by then is
dropped, never sent as the new profile. Then the TV switches, with the
switch-profile grant and the ticket in place of a PIN, as a switch on
"Who's watching?" does: Home shows as the new profile and the event stream
opens again as its. Then the cast plays as above, once: it waits in the
app, not on the stream. Any other cast heard until the switch is done is
dropped; after it, casts play as above, the new profile's own too. A
switch the server refuses (the ticket expired, was spent or isn't this
TV's) says so and plays nothing; a cast from another
profile without a ticket is ignored. Hidden as the switch ends, the TV
switches all the same, as the server has, but plays nothing. "Who's
watching?" still ignores casts, as in the other TV apps: there the person
at the TV picks.

### Mixed libraries

A library of movies and TV shows together
([the guide](guide/libraries.md#mix-movies-and-tv-shows)) has an icon of its
own wherever libraries show, and counts titles. Its Library tab is called
Titles, with the sorts of the library's own `kind`. A title's tile, page,
menu and Play go by what the title is, never by its library. Play and
Shuffle on a collection play its movies; one without a movie plays a
show's next episode.

### Collections

A library's Collections tab groups its collections under their
categories, in the order administrators chose, Other among them: a row
for each category, or one grid without a heading when only one group
shows. Its Category chip, shown when there are categories to choose
between, opens a side panel as the Library tab's chips do; how a
collection was made is left to the web. A collection's page names its
category beside "Collection", unless it is Other. A row of Home or of a
library's Recommended tab is a collection: its See all opens the
collection's page, and a Home row of same-titled collections from
several libraries opens them together, with a button for each library's
own. Managing categories, a collection's category and which collections
are rows, and in what order, is on the web ([API.md](API.md#categories)).

### Requests

Where the server takes requests, they work as in the Samsung app
([TV_PLATFORMS.md](TV_PLATFORMS.md#requests)): Discover after Home in the
rail for a profile that may ask, else Your requests (Requests for
administrators), with its number; a title's page with its one main
action and the season picker; Your requests with each request's stage
and what may be done to it; an "On TMDB" row in Search; and a library
title's request on its page, with Request more seasons. What is ready to
watch pops up once, over the pages, never over a video. The words and
rules are `crates/core/src/requests`, the pages `crates/screens/requests`.

Sign-in asks for `requests` and `approvals` only where the server lists
them (`scopes_supported`): a server that doesn't know a scope refuses the
whole sign-in. A TV signed in before is asked to sign in again to ask
for titles.

### Videos on a USB drive

As in the Samsung app
([TV_PLATFORMS.md](TV_PLATFORMS.md#videos-on-a-usb-drive)), while a drive
the app can read is plugged into the TV, the rail ends with **USB drive**.
Its page lists the drive's folders, then the videos the TV's player opens
(MKV, MP4, M4V, MOV, TS, M2TS, MTS, AVI, MPEG; LG's pipeline lists no
WebM), sorted as a person sorts names; hidden files, what Windows and macOS
leave on a drive, and other files aren't shown. A folder opens over the one
before, with ".." first to go back up. The page's title is the drive's make
and model as the disk reports them under `/sys/block/<disk>/device`
("Kingston DataTraveler 3.0"), or USB drive when it says nothing or the
jail hides it; the line under the title is the folder's path
("/Films/2019"), at the drive's top "/" and how full the drive is. A video
started before says where it resumes, with a bar of how far through it is.
A page with nothing to list (an empty folder, no drive, a folder that
can't be read) says why in the middle, under a folder, USB or alert icon,
below ".." in a folder under the drive's top, which keeps focus. Where
not even ".." shows (no drive, or the drive's top), the message keeps
focus, unmarked, so the rail closes; Left opens it.
Nothing leaves the rail to make room for the drive's entry: with more
entries than its nine places, those between the avatar and Settings
scroll, keeping the focused entry fourth from the top as on Android TV.
The Magic Remote moves them only as far as brings a cut-off entry in
whole, as it does a tile.

webOS mounts a drive at `/tmp/usb/<disk>/<partition>`, and the letters
change with what is plugged in, so the app looks for the first drive in
its own mount table (`/proc/self/mountinfo`) and follows drives as they
come and go (`crates/webos/src/drives.rs`). The app runs in LG's jail: a
drive the TV mounted that the jail doesn't show to the app gets no entry
in the rail. A link on the drive is followed only while it leads somewhere
on the drive; one leading off it isn't listed, played or read.

A video plays in Pley's player as it is, with no server
(`crates/local`), so seeking, the panels and the subtitles' look are
the same; what only a server does isn't there:
converting, Quality and Automatic, seek previews (the TV can't make
them), the next episode, and Find subtitles.

- **Tracks, chapters and HDR** come from the file itself, as on Samsung:
  an MKV's head, an MP4's movie box, and the first HEVC frames. The audio
  it starts with is the default track the TV decodes, else the first it
  decodes; never TrueHD, DTS where the table below says. A switch of audio
  track never reloads the file.
- **What the screen shows** follows LG's rules, and Playback details says
  it as the server does for a file played as it is. Dolby Vision shows as
  Dolby Vision where the TV takes it from the file's container (MP4 and TS
  always, MKV from webOS 25); otherwise the TV shows its HDR10 base layer
  (profile 7 too, since nothing converts it), and a profile 5 file, which
  has none, shows with wrong colors. LG shows no HDR10+: such a file
  shows as HDR10.
- **Subtitles**: the `.srt` and `.vtt` files beside the video (UTF-16 or
  UTF-32 by its byte-order mark, as Windows saves "Unicode" text, UTF-16
  without one by its NUL bytes, else UTF-8, else Windows' Western code
  page, Windows-1252), and an MKV's own tracks read through its Cues, text
  as WebVTT and pictures handed to the app's decoders as they are; a track
  still being read is asked for again after 1 s, then 2, then every 4 s,
  and at once after a seek.
- **Where it stopped** is kept on the TV, by the file's path on the drive
  and its size, so a drive mounted under another letter still resumes;
  past 95 % it was watched. Delete all local data forgets it too.
- **The TV's pipeline** opens the file at its `file://` address. A file
  whose picture never starts says so after 12 s, a file the TV refuses
  says that there is no server to convert it, and a file that can no
  longer be read says "This video can't be read. The drive may have been
  pulled out.", with Try again, as in the Android app.
- **The log** never names a drive's folders or files: everything after
  `/tmp/usb/<disk>/<partition>/` up to the extension is left out.

## How it works

- **One binary for every webOS from 4.0.** It is 32-bit ARMv7 code tuned
  for the Cortex-A9, which every TV's CPU runs, with the floating-point
  unit on and webOS's soft-float calling convention. It is built against
  the toolchain's glibc 2.12, so it loads on every firmware, and links
  only the TV's C library (glibc's libraries and `libgcc_s`). SDL2, EGL
  and GLES, Wayland, luna-service2, GLib and LG's media libraries are the
  TV's own: the app opens them at run time with `dlopen`, so one missing
  on some firmware can't stop it before it starts, and the package ships
  none of them.
- **Drawing.** A window from the TV's SDL2 on its 1920×1080 interface
  plane, with a GLES 2 context. The app lays out the Android TV app's
  960×540 dp canvas and draws it ×2 with its own renderer, pictures
  decoded off the main thread and text shaped by the app itself (Roboto
  in the package, in Latin and Latin Extended files that between them
  hold every letter of the Latin-script languages, Polish's and Turkish's included; the
  TV's fonts in `/usr/share/fonts` for other scripts, Droid Sans Fallback or LG's own for
  Chinese and Korean). It draws only
  when something changes, and the first frame comes from the saved Home
  before any network.
- **The picture.** The TV's pipeline draws the video on its own plane
  under the interface, which is transparent where the picture shows. On
  webOS 5 and later the app exports a window for it and names it in the
  load; on webOS 4 it tries the ways the TV may bind the picture to the
  app, in order, and remembers the one that works for the firmware's
  build (`video-plane.json` in the data folder).
- **Playing.** By address, through uMediaServer
  (`luna://com.webos.media`), the pipeline the web app's `<video>` used;
  LG documents it only for webOS OSE. The app calls it from a registration
  of its own, with a name of the form LG's media clients take
  (`com.webos.media.client.pley<process id>`), or anonymously where the
  hub refuses that name; the log says which. Each pipeline loaded is
  marked foreground (`notifyForeground`), as the TV's native players do.
  The pipeline takes only an address, no request headers, so the app
  plays from [keyed addresses](API.md#keyed-urls), and a live channel's `stream.ts`
  from the app's own relay on the loopback address. The start position
  goes in the load (`option.transmission.playTime.start`), since a seek
  after loading buffers from the beginning first; a live channel gets
  none and starts at its live edge. After a seek the pipeline can go on
  saying where it was (`currentTime`) for seconds, after its `seekDone`
  too: until it says somewhere else, or for 8 s, the app leaves those
  reports out, so neither the time nor Skip Intro goes back there. A
  report that could also be the seek landing on a keyframe up to 10 s
  short of its target is taken. An HLS stream declares the most it needs
  (`adaptiveStreaming`): H.264 (and a transcode) Full HD when it fits
  1920×1088 and 4K otherwise, at its frame rate's class (24, 25, 30, 50,
  60); HEVC, VP9 and AV1 4K at 60, or 8K. The TV's codec table caps each,
  because from webOS 25 the pipeline reserves its decoder for what is
  declared, and refuses an H.264 stream declared at 4K 60.
- **Playing with the app's own player** (`crates/webos/src/starfish`), for
  [Dolby Vision FEL and TrueHD](#dolby-vision-fel-and-truehd). LG's
  `libplayerAPIs` runs the same media pipeline inside the app, which feeds it
  one picture or sound at a time.
  - *The file.* `crates/demux`, which the Xbox app shares, reads the MKV
    from the server by byte ranges, ahead of what plays. The pipeline gets
    1.6 s ahead; the rest waits in the app, so a jump forgets it at once.
  - *FEL.* `crates/fel` makes the film's two layers into HEVC of two layers
    (SHVC), a form LG's decoder takes: neither layer's picture is decoded or
    encoded again. The decoder is told so, and the parser before it, which
    would cut each picture in two, is gone round (`layers.rs`).
  - *TrueHD.* `crates/stream` packs it as IEC 61937 carries it over eARC, to
    the byte as FFmpeg does. It goes into LG's audio sink in a pipeline of the
    app's own, on the clock of the one that shows the picture (`earc.rs`).
    TrueHD taken for PCM is a loud noise, so nothing but silence goes out
    until the TV says that it passes the sound on as it is.
  - *The pipeline.* LG's library makes it with GStreamer's
    `gst_pipeline_new`, which the loader looks for in the program first. The
    app exports that function (`crates/app/build.rs`), makes the pipeline and
    keeps hold of it (`catch.rs`). GStreamer and LG's libraries are the TV's
    own, opened with `dlopen` as all the others are.
- **The TV's services** (settings, configuration, Home, the screen saver)
  go through luna-service2 on a thread of the app's own, with one
  anonymous registration (LG's SDL holds the app's id), every call bounded
  by a timeout; the media pipeline has its own, on a thread of its own. The
  main thread never waits on luna, the network or the disk.
- **Coming and going.** When the TV hides the app, a video stops where it
  was and, when the app shows, comes back there paused, with the controls
  showing, as in the Samsung app; music pauses and plays
  on when the app shows, if it was playing; the server's event stream
  stops until the app is back. If the TV ends the hidden app, the next
  start within 4 hours opens the video over Home the same way, or tunes
  the channel that played: never past "Who's watching?" or a PIN, nor on
  another profile or server (`crates/shell/src/left.rs`). When the TV takes a
  paused video's decoder back (as when its screen saver comes on), play
  or a seek reloads it where it was.
- **The network.** The app's own HTTP/1.1 client, with TLS through rustls
  and its own root certificates (a TV's own are as old as its firmware),
  and connections kept alive. It follows no redirect by itself, so the
  bearer token goes only to the server's own origin, hop by hop. It says
  `pleyLG/<version> (webOS <n>; <model>)` as its User-Agent, which the
  server shows for its sign-in ([API.md](API.md#apps-oauth-21)).
- **Telling the server apart.** Before a token goes to the server's
  address, the server proves there that it is the one the TV signed in
  to, with the key of the sign-in that its token answers carry
  ([API.md](API.md#telling-servers-apart)). An access token waits for a
  proof made on this network within the half hour; a refresh token, a
  profile's PIN and a sign-out wait for one made then. The app showing
  again, the TV's connection changing (a link, its address or gateway, or
  the Wi-Fi network, as the connection manager tells them) and a request
  that gets no answer each ask for a new proof. What can't prove itself is
  the server out of reach: the TV says "Another device answers there."
  and sends it nothing, and signing out then forgets the sign-in on the TV
  only (the server's Account → Apps ends it there). A sign-in from a server
  without proofs is checked from its next refresh, when it gets its key.
- **Signing in** uses a code (OAuth's device grant) with the client
  `https://pley-media-server.github.io/pley/oauth/webos.json`, built into
  the server, asking for `library`, `play`, `playlists` and `profiles`,
  and `requests` and `approvals` where the server lists them (those the
  server offers).
- **The package** is `app.pley.tv_<version>_arm.ipk`, with
  `"type": "native"` in `appinfo.json`. `requiredPermissions` and
  `requiredACG` there list the system services the app uses:
  `systemconfig.query`, `settings.query`, `arc.query` and
  `network.query`, and `tts.operation` for Audio Guidance's voice.

The code, by crate:

| Folder | What |
|---|---|
| `crates/base` | Geometry, colors, input, the display list: what the crates share |
| `crates/text` | Fonts, shaping, right-to-left text, line breaking, glyphs |
| `crates/gfx` | The GLES 2 renderer, its atlas, icons, the picture cache, screenshots |
| `crates/platform` | The window, GL and input as the app sees them; the simulator's window |
| `crates/core` | The server's API, HTTP, sign-in, discovery, events, saved data, formatting |
| `crates/ui`, `crates/kit` | Focus, keys, the pointer, animation and the theme; the controls built on them |
| `crates/subs` | WebVTT, subtitle timing and style; the PGS, VobSub and DVB decoders |
| `crates/local` | Videos on a USB drive: folders, MKV and MP4 heads, subtitle files and tracks, resume points, and the player's server for a file |
| `crates/player` | Playback: the controller, Automatic, recovery, Up Next, music, Live TV sessions |
| `crates/demux`, `crates/fetch` | Files read into pictures and sounds, and the network they come from, for the app's own player and the Xbox app's |
| `crates/fel`, `crates/stream` | Dolby Vision's two layers made into one stream for LG's decoder; TrueHD packed for a receiver |
| `crates/webos` | The TV: SDL2, luna-service2, its facts, the capability report, the uMediaServer engine, the app's own player, the data folder, the log |
| `crates/shell` | Routes, the back stack, the rail, the app's state, what a remote casts |
| `crates/screens/*` | The screens: onboarding, Home, browsing, a title, search, music, settings, Live TV, the player |
| `crates/screens/storage` | The USB drive's page: a folder's folders and videos |
| `crates/host`, `crates/app` | The frame loop and the command line; the binary `pley` (package `pley-lg`) |
| `crates/fixtures` | A fake Pley server for the simulator and the tests, and a sample USB drive |
| `xtask` | `cargo xtask`: the TV build, its checks, the notices and the package |

## What an LG TV plays

From LG's specifications, the TVs' own reports and what other players
found on real sets:

| Year | webOS | Notes |
|---|---|---|
| 2018 | 4.0 | DTS decoded; VP9 Profile 0 up to 1080p; HLS with TS segments |
| 2019 | 4.5 | Same |
| 2020 | 5 | AV1 and VP9 at the panel's size; fMP4 in HLS; the picture goes in an exported window; no DTS |
| 2021 | 6 | |
| 2022 | 22 | |
| 2023 | 23 | DTS on some models; LG's HLS player sends surround as stereo |
| 2024 | 24 | Same |
| 2025 | 25 | Dolby Vision from MKV; stereo bug fixed; decoders reserved for what a stream declares; no DTS |
| 2026 | 26 | Stereo bug again |

Some 2022 and later sets get newer webOS versions (webOS Re:New), so the
app goes by the running version, never the model year. The TV calls its
releases 4 to 11 (7 is webOS 22, 11 is webOS 26).

- **Containers:** MKV, MP4 (and M4V, MOV), TS, AVI and MPEG, all from an
  address; for music also MP3, M4A, AAC, FLAC, Ogg, WAV and MKA.
- **Video:** H.264 to 1080p at 60 and, on 4K sets, to 2160p (at 60 on
  webOS 4.0, 30 later). HEVC Main and Main 10 to the panel's size (8K on
  8K sets) at 60. VP9 (Profiles 0 and 2) and AV1 to the panel's size from
  webOS 5. MPEG-2, and MPEG-4 Part 2 at 1080p.
- **HDR:** HDR10 and HLG where the TV says it shows HDR
  (`tv.model.supportHDR`). Dolby Vision profiles 5 and 8 where it says it
  shows Dolby Vision (`tv.config.supportDolbyHDRContents`); profile 7
  is converted to 8.1 in a remux, unless
  [the app plays it itself](#dolby-vision-fel-and-truehd). Before webOS 25 only from MP4 and TS, so a
  Dolby Vision MKV is requested as a remux (`crates/player/src/plan.rs`).
  A Dolby Vision stream asks for fMP4 segments, from webOS 5: in them the
  init names Dolby Vision, where LG's HLS player shows a stream of TS
  segments as HDR10.
  **No LG TV shows HDR10+.**
- **Sound:** AAC, AC-3, E-AC-3, MP3, MP2, FLAC, Vorbis, Opus and PCM. AC-3
  and E-AC-3 (Atmos included) pass through over ARC, eARC or optical when
  the digital output isn't PCM; apps can read these settings but not
  change them. TrueHD isn't known to reach a receiver through the TV's
  player, so it never goes there; the
  [app's own](#dolby-vision-fel-and-truehd) sends it. **DTS:** decoded on
  2018–2019 sets, passed through on some 2023–2024 sets whose receiver
  takes it, and wherever the TV lists it in what it sends over eARC
  (`getARCState`'s `earcCapability`), otherwise none.
- **Surround in LG's HLS player:** on webOS 23, 24 and 26 it reaches a
  receiver as stereo. Files played as they are aren't affected.
- **Streams:** HLS from a master playlist, in one size per stream: the
  pipeline may go black moving between sizes, as between streams.
- **Subtitles:** the app draws them all, so the TV gets none.

Pley's capability report (`crates/webos/src/caps.rs`,
[version 2](API.md#version-2)) comes from:

- the webOS version, read from the TV's platform version
  (`tv.nyx.platformVersion`, else `/var/run/nyx/os_info.json`);
- the TV's configuration (`com.webos.service.config`): the panel, OLED,
  HDR, Dolby Vision, Atmos, memory, and the receiver's formats
  (`tv.model.edidType`);
- the sound settings (`com.webos.settingsservice`) and the ARC state
  (`com.webos.service.arccontroller`);
- the panel's resolution, from LG's SDL.

For the same facts it is, byte for byte, the report of the earlier web
app, whose snapshots are its tests. The report rates the TV too: low for
webOS 4 and sets with less than 1.5 GB of memory, high from webOS 22, mid
otherwise; the app keeps 64, 128 or 192 MB of pictures on the GPU to
match. Settings → Diagnostics → Open diagnostics shows the report's lines,
with the pipeline's own codec table
(`/etc/umediaserver/device_codec_capability_config.json`) when the TV
lets the app read it.

Settings → Diagnostics → **Show frame rate** puts a small box at the top
right, over everything: every half second while something moves, how many
frames a second were drawn, how long the longest took and how many were
late (over a sixtieth of a second, or shown after a refresh was missed).
It is green with none late, amber with a few and red with more, and the log
says the same with the page's name (`crates/host/src/frame_rate.rs`). It
is off by default, and measures nothing then.

## Data and logs

**Data.** No folder is writable on every TV, so the app takes the first
of these it can use:

| Folder | Where |
|---|---|
| `/media/developer/app.pley.tv-data` | Developer Mode |
| `/media/internal/.app.pley.tv-data` | A rooted TV's Homebrew Channel |
| `/media/developer/temp/app.pley.tv-data` | Some older sets |
| `/tmp/app.pley.tv/data` | Anywhere, but a restart empties it: the app then says it can't keep the sign-in |

Never the app's own folder, which every install replaces. The folder is
the app's alone (0700, files 0600), and each file is written whole (a
temporary file, flushed, then renamed over the old one). It holds `store/`
(the servers, sign-ins, this TV's id, settings, subtitle sync, Automatic's
memory, Live TV's view, the household's profiles, library views, recent
searches, where each video on a USB drive stopped, what played when the TV
hid the app, until it shows again), `snapshots/` (what
screens last showed, per server and profile, within 25 MB),
`cache/pictures/` (half the free space, at most 128 MiB, none below
8 MiB) and `video-plane.json`.

Signing out ends the sign-in on the server, or only on the TV while the
server can't prove itself there (the server's Account → Apps ends it
then), and forgets that server's tokens and saved answers. **Settings →
Sign out → Delete all local data** forgets every server, sign-in,
setting and saved picture, as if the app were just installed.

**Logs** go to `/tmp/app.pley.tv/pley.log`, rotated at 1 MiB into
`pley.log.1`, and a restart of the TV empties them. Everything the app
and the TV's libraries print goes through one writer, which stamps each
line with the time since start and takes out tokens, codes, keyed
addresses, the relay's path and a drive's folder and file names. The
files are 0640, readable by the app's group.

**Starting.** On the way to the window, LG's SDL (2.0.14, webOS 7 and
later) waits without a limit for three answers from the TV's services: the
application manager's about the app (`getAppInfo`, inside `SDL_Init`), the
panel's size in inches (`getConfigs`, `tv.model.moduleInchType`) and the
panel's resolution. SDL makes its calls through function pointers it exports
(`HELPER_HLunaServiceCall`, `HELPER_HLunaServiceMessage`), so the app fills
them before `SDL_Init` and puts its own functions in between
(`crates/webos/src/sdl/luna.rs`). SDL's calls are made in order on a thread
of the app's. Until the window is open, SDL hears at once that a call was
made, since until the TV first answers a program libhelpers spins for up to
10 seconds in each call, and a call that can't be made is answered as turned
down; each call and the status of each answer go to the log, never what an
answer carries. Once the window is open, SDL waits for each call to be made,
as it would without the app.

- SDL reads only the lifecycle version from `getAppInfo`, which says how it
  registers the app (`registerApp` for 2). webOS 11 turns the call down for
  an app from Developer Mode, after which SDL registers the app the older
  way and the application manager refuses it; on a newly set up 2026 set no
  answer came at all for the TV's first minutes, and the app stayed on its
  launch picture. So when SDL asks about the app itself, it gets the answer
  from the app's own `appinfo.json`.
- The panel's resolution goes to the TV with the app's own reply in SDL's
  place: if the TV hasn't answered in 3 seconds, SDL is told the call was
  turned down, which is what webOS 11 answers today. An answer that comes
  later still gives the capability report the panel's resolution.
- The panel's size ends SDL's wait only on a successful answer, and SDL only
  works out the screen's DPI from it, which the app doesn't use: it is left
  out.

Should anything else hold the window back where these calls are bounded, a
guard
(`crates/webos/src/startup.rs`) writes to the log after 15 seconds a line for
each thread (the system call it is in and, read off its stack, the
libraries' code it waits in) and ends the app, and the TV goes back to Home.

## Building and testing

### Commands

`apps/webos` is a Cargo workspace of its own (edition 2024, Rust 1.95 or
newer). Run cargo there: `.cargo/config.toml` applies only there, and on
Windows run it from PowerShell.

```powershell
cargo run -- --fixtures                  # the simulator, signed in to the fake server
cargo test --workspace                   # every crate's tests (CI runs them)
cargo clippy --workspace --all-targets   # lint, as CI does with -D warnings
cargo clippy -p pley-lg --no-default-features --features tv --all-targets   # the TV's code
cargo fmt --all
cargo xtask check --licenses-only        # the TV binary's crates against deny.toml
```

- Tests run headless: the capability report against the web app's
  snapshots, the engine against scripted uMediaServer messages, the
  player against `crates/fixtures`, focus and the controls against their
  display lists.
- **Icons:** `bun scripts/render-icons.mjs` at the repository root draws
  `assets/icon.png` (80 px), `assets/largeIcon.png` (130 px) and the
  1920×1080 launch picture, `assets/splash.png`.

### The simulator

`cargo run` opens the app in a window on Windows, macOS or Linux: the
same screens and code as on the TV, with a player that shows no picture
but keeps time, seeks, changes speed, waits and ends as the TV's does.

| Option | What |
|---|---|
| `--server <url>` | Use this Pley server |
| `--fixtures` | Start the fake server (`crates/fixtures`) and sign in to it with a code, as a TV does |
| `--data <dir>` | Keep the app's data here (by default `pley-lg-sim` in the temporary folder, or a new folder each run with `--fixtures`); the log is `logs/pley.log` in it |
| `--drive <dir>` | A folder of the computer's stands in for a USB drive plugged into the TV; `--drive fixtures` makes a sample drive in the data folder (`crates/fixtures`: films that are heads only, with tracks, chapters, HDR10+, Dolby Vision profile 7, a subtitle file, a folder and what a drive holds that is never listed) |
| `--size <w>x<h>` | The window's size (1280x720; `1920x1080` for the TV's) |
| `--route <route>` | Open a page: `home`, `item:12`, `library:3`, `search:<query>`, `settings:about`, `appearance`, `storage` (the drive's top) or `storage:<folder>`… |
| `--keys "<script>"` | Keys to press once the first page shows: `up down left right ok back menu info play pause playpause stop ff rew next prev chup chdown red green yellow blue`, an Xbox controller's `pageup pagedown pageleft pageright rail search`, digits, `hold:<key>:<ms>` (held, repeating as the remote does), `wait:<ms>`, `text:<chars>`, `point:<x>,<y>` (dp), `click`, and `drive:out` and `drive:in` (the drive pulled out and plugged in again) |
| `--screenshot <file>` | After the keys (and a `wait:` at their end), once the frames go quiet, write the frame as PNG and leave |
| `--screenshot-after <ms>` | Take the screenshot this long after the keys instead: a playing video never goes quiet, and otherwise the shot comes 15 s after the last key |
| `--locale <tag>` | The language of the TV's menus (`en-US` by default): `fr-FR`, `es-MX`, `de-DE`, `pl-PL`, `tr-TR`, `zh-CN`, `zh-TW`, `ja-JP`, `ko-KR`… |
| `--tier low\|mid\|high` | Act as a TV of that tier |
| `--reduced-motion` | As Settings' Reduce motion |
| `--stats` | Print the time to the first frame and the frame times on leaving |
| `--verbose` | Log debug lines too |

Keys: arrows, Enter (OK), Escape or Backspace (Back), M or F1 (menu), I
(info), F2–F5 (color keys), Space (play/pause), `,` and `.` (rewind,
fast forward), Page Up and Page Down (CH+, CH−), digits; the mouse is the
Magic Remote.

The fake server listens on 127.0.0.1: a demo household with profiles
(Sam's PIN is 1234), libraries of films, shows, music and audiobooks,
pictures it draws itself, Live TV with a guide, the code sign-in approved
at once (and the proofs that tell the server apart, keyed the same on
every run), playback of the Android app's test media, subtitles, seek
previews and the event stream, with the remote's commands and its casts
to the TV, from another profile with the ticket its switch-profile grant
takes.

### The TV build

The TV binary is `armv7-unknown-linux-gnueabi`, linked by the webOS
toolchain ([openlgtv/buildroot-nc4](https://github.com/openlgtv/buildroot-nc4):
GCC, with a glibc 2.12 older than any TV's as its sysroot), which runs
only on Linux. `.github/workflows/lg.yml` pins its release by address and
SHA-256.

- **With Docker** (any system): `pwsh scripts/build-tv.ps1` builds,
  checks, packs and verifies `out/app.pley.tv_<version>_arm.ipk` in an
  Ubuntu image with Rust and the pinned toolchain, running the same tasks
  as CI. `-Shell` opens a shell in it instead; `-Rebuild` makes the image
  again (a newer Rust). Docker volumes keep cargo's downloads and the
  build between runs.
- **On Linux:** unpack the toolchain, run its `relocate-sdk.sh`, put its
  `bin` on `PATH`, and `rustup target add armv7-unknown-linux-gnueabi`.
  Then the tasks below.

| Task | What |
|---|---|
| `cargo xtask build [--locked]` | The release binary, `target/armv7-unknown-linux-gnueabi/release/pley`, keeping its symbols, with this machine's folders replaced in the paths it records |
| `cargo xtask check` | Every crate the binary is built from has a license `deny.toml` allows; the binary is soft-float ARMv7 for the TVs' loader, needs only glibc's libraries and `libgcc_s`, no glibc version above webOS 4.0's (2.24), takes glibc's maths functions rather than slower copies, holds no path of the build machine, and weighs at most 16 MiB stripped. `--licenses-only` skips the binary, so it runs anywhere |
| `cargo xtask notices` | `out/NOTICES.txt`: the licenses of the crates in the binary, the typeface, the icons and Rust's standard library |
| `cargo xtask ipk` | Builds (unless `--no-build`) and packs the package, with a stripped copy of the binary; the same inputs give the same bytes |
| `cargo xtask ipk-verify [<file>]` | Reads a package back and checks what the TV relies on |

The package is an `ar` archive (`debian-binary`, `control.tar.gz`,
`data.tar.gz`) holding `usr/palm/applications/app.pley.tv/` (`pley`,
`appinfo.json`, the icons and launch picture, `assets/fonts`,
`assets/licenses`, `LICENSE.txt`, `LICENSING.md`, `NOTICES.txt`) and
`usr/palm/packages/app.pley.tv/packageinfo.json`.

## Releases

The app is the `lg` unit in [RELEASING.md](RELEASING.md), released under
the release's `release-<date>` tag. Its version is in `appinfo.json`
(three numbers, as webOS requires) and in the `pley-lg` crate
(`crates/app/Cargo.toml`, and `Cargo.lock`); `bun scripts/version.mjs set
lg <version>` sets them all.
The Release workflow runs `lg.yml` with `release: true` and attaches the
package as `pley-lg-<version>.ipk`.

Every CI run keeps the package (`lg-ipk`) and the binary before
stripping (`lg-symbols`), which turns a crash's addresses into names:
keep a release's.

## Known limits

- **No store.** LG's Content Store takes only web apps. An app installed
  in Developer Mode lasts as long as its session, renewed at least every
  1,000 hours.
- **No update check:** the app doesn't look for a newer version, and the TV
  doesn't update it.
- **Black between streams.** A quality picked, an audio track the pipeline
  can't switch, or burned-in subtitles start a new stream, and the
  pipeline can't hold the last picture meanwhile.
- **No dropped-frame count:** Automatic goes by waits and the buffer
  alone.
- **No audio delay:** the pipeline plays the sound itself and offers apps
  no delay to set.
- **No HDR10+** on any LG TV; DTS only where the table above says.
- **Surround over HLS** reaches a receiver as stereo on webOS 23, 24 and
  26.
- **No folder that survives a restart** on some older sets: there the
  sign-in lasts until the TV restarts.
- **No subtitle upload or delete:** the TV has no files to send, so
  subtitles are searched for and downloaded only.

## References

- LG:
  [Developer Mode app](https://webostv.developer.lge.com/develop/getting-started/developer-mode-app),
  [CLI guide](https://webostv.developer.lge.com/develop/tools/cli-dev-guide),
  [appinfo.json](https://webostv.developer.lge.com/develop/references/appinfo-json),
  [streaming protocols](https://webostv.developer.lge.com/develop/specifications/streaming-protocol-drm),
  [video and audio formats](https://webostv.developer.lge.com/develop/specifications/video-audio-250),
  [resuming media](https://webostv.developer.lge.com/develop/guides/resuming-media-with-mediaoption),
  [Back button](https://webostv.developer.lge.com/develop/guides/back-button),
  [uMediaServer for webOS OSE](https://www.webosose.org/docs/reference/ls2-api/com-webos-media/).
- webosbrew:
  [native toolchain](https://github.com/webosbrew/native-toolchain),
  [webOS Dev Manager](https://github.com/webosbrew/dev-manager-desktop),
  [Homebrew Channel](https://github.com/webosbrew/webos-homebrew-channel).
- LG forum threads:
  [multichannel audio in HLS](https://forum.webostv.developer.lge.com/t/stereo-only-for-dolby-vision-video-with-multi-channel-audio-in-hls-streams/23069),
  [Developer Mode sessions](https://forum.webostv.developer.lge.com/t/whats-the-way-to-extend-dev-time-with-webos-cli/28033).
- Field reports:
  [jellyfin #16092](https://github.com/jellyfin/jellyfin/issues/16092)
  (Dolby Vision from MKV),
  [HDTVTest on DTS](https://www.hdtvtest.co.uk/news/lg-quitely-drops-support-for-dts-sound-on-its-2025-t-vs).
