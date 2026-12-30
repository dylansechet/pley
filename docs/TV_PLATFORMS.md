# Pley for Samsung TV

This page is for working on the apps for Samsung TVs. To install and use
one, see [Pley on a Samsung TV](guide/apps/samsung.md).

There are two, and a TV can have both:

| | Web app | Native app |
|---|---|---|
| Runs on | 2018 sets and later (Tizen 4.0) | Tizen 9: 2025 sets, and older ones updated to it |
| In | `apps/tizen` and `packages/tv` | `apps/tizen-native` |
| Package in a release | `pley-samsung-web-<version>.wgt` | `pley-samsung-native-<version>.tpk` |
| Name on the TV | Pley | Pley (native) |

This page is about the web app, and what both share, up to
[The native Samsung app](#the-native-samsung-app).

The web app is for Samsung's Tizen TVs, in `apps/tizen`.
Everything that doesn't call into the TV is in `packages/tv` (TypeScript
and Preact): the API client, sign-in, focus, screens, the player's logic and
subtitles. `apps/tizen` adds the TV's player, remote keys, capability probe
and packaging. It follows the [Android TV app](ANDROID.md): the same
960×540 layout, D-pad focus, screens and player features. (Pley for LG TV
is a native app: [LG.md](LG.md).)

- **Package:** a Tizen web app (`.wgt`).
- **Player:** AVPlay, Samsung's player on the hardware video plane;
  `<video>` for files played as they are on sets before 2020, and where
  AVPlay won't seek in one.
- **Oldest TV:** 2018 (Tizen 4.0, Chromium 56); Samsung's store takes new
  media apps for 2021 (Tizen 6.0) and later.

The app is a web app that hands the file's address to the TV's own player,
with its hardware decoders, HDR and sound output. No video goes through a
JavaScript player.

Neither app is in a store: they are installed on a TV in developer mode.

- [Install](#install)
- [Using it](#using-it)
- [Building and testing](#building-and-testing)
- [Releases](#releases)
- [Known limits](#known-limits)
- [The native Samsung app](#the-native-samsung-app)

## Install

There is no store release: take the package from a Pley release and sign it
([Installing a release](#installing-a-release-of-the-web-app)), or build it
([Commands](#commands)), then install it on a TV in developer mode. The
[guide](guide/apps/samsung.md#install) has the steps one by one, for both
apps. In short:

1. **Certificate.** TVs from 2023 (Tizen 7.0) in developer mode, and the TV
   emulator, install only packages signed with a Samsung certificate
   ([install policy](https://developer.samsung.com/smarttv/develop/getting-started/using-sdk/tv-emulator/application-install-policy.html)).
   Make one in Samsung's Certificate Manager with a Samsung account; it
   lists the TVs' DUIDs. Older TVs take a Tizen author certificate.
2. [Developer mode](guide/apps/samsung.md#turn-on-developer-mode) on the TV,
   with your computer's address.
3. `sdb connect <TV address>`; `sdb devices` names the target.
4. With a Samsung certificate, run `tizen install-permit -t <target>` once.
5. `tizen install -n pley.wgt -t <target> -- apps/tizen/out`, or a
   release's package once signed
   ([Installing a release](#installing-a-release-of-the-web-app)).

The native Samsung app installs the same way, as a `.tpk`
([Setting up](#setting-up)).

Neither app checks for updates. Install a newer package over the old one,
signed with the same author certificate: the TV refuses another one's.

## Using it

Sign-in, server discovery (a sweep of the TV's subnet), "Who's watching?"
and its PINs, the screens, the player's keys and panels, and offline
behavior follow the Android TV app. A start goes straight into Home as
the profile the TV was left on when that profile has no PIN, and never
goes on as one with a PIN without it, with Always start as too: the TV
keeps the profile it was left on (`GET /api/auth/me`, with `has_pin`), and
until it has, asks "Who's watching?". What differs:

### Remote keys

- Next and Previous move between a film's chapters (Next plays a playlist's
  or collection's next title).
- In the player, OK with the controls hidden pauses, Down shows them on
  Subtitles, Left and Right seek 400 ms after the last press (a held key
  when let go), and the chapters are a side panel. The Android TV app and
  the native Samsung app show the controls on OK (Down: on Play/Pause),
  wait for OK before a seek, as YouTube's TV app does, and show the
  chapters as a row of cards over the scrubber.
- The media keys drive the music on Now Playing only; in the native
  Samsung app they drive it from any page.
- Samsung's `ChannelUp`, `ChannelDown`, `ChannelList` and `Guide` keys are
  registered.

### Versions

- A title with several versions plays, unless one is picked on its page,
  the version the profile last picked in a Version list (in any of Pley's
  apps), else the movie's default version: as it is when this TV plays it
  without conversion and it is no taller than the screen, else the copy of
  the same cut (its edition) that plays best here. So a 4K default on a
  1080p TV plays the 1080p copy of that cut, never another cut.
- Without either, the version that plays best here: one played as it is,
  then one no taller than the screen, then the tallest, the richest
  dynamic range, the highest bitrate.
- The Version lists mark the default "Default". A version picked there is
  kept for the profile; one a track was picked for is kept on that page
  only. Both Samsung apps share the rule
  (`packages/tv/test/fixtures/tracks.json`).
### Home

Both Samsung apps open Home on a hero, with no setting to turn it off. It
features what the web's banner and the Android app do: the newest movies and
shows not yet watched that have a backdrop, a library's at a time, then My
List's (the newest watched ones once everything has been), each with why it is
there ("New in Movies"), Play, Info and My List. It takes turns through them:
Right from its last button goes on to the next title, focus back on Play, and
it turns by itself every 9 s while no key is pressed, each press starting the
time over; with Reduce motion only Right turns it. With nothing to feature,
the hero is Continue Watching's first and stays.

### Audio and subtitles

- The server picks the audio track that this TV plays best in the
  profile's language, unless you pick one on the title's page or in the
  player. Picks are saved for the show or movie; subtitles picked alone are
  saved without the audio. In a file played as it is, the app switches to
  that track once AVPlay has opened the file (before that it lists none),
  unless AVPlay says it plays that one already.
- The TV's player lists a file's audio in the file's order, without the
  tracks it leaves out (DTS and TrueHD,
  [below](#what-a-samsung-tv-plays)): a track is found by its place among
  the rest, and by its language. TVs have names of their own for some
  languages (a 2019 set says "jp", and "fr" for Finnish; a 2024 Frame's
  native player says "der" for German), so the place counts where no track
  has the language's name.
- **Settings → Profile** sets the defaults (Audio language, Subtitles,
  Subtitle language).
- **Subtitle sync:** 0.1 s steps, up to 10 s either way, kept on the TV per
  profile and file (the latest 300).
- **Settings → Subtitles and display:** size, background, font and
  position (raised 5, 10 or 16 % of the height). A font is offered only if
  the TV has a face for it. They are for text subtitles: picture subtitles
  keep their own look.
- **Pley draws every subtitle itself:** AVPlay takes external files from
  local paths only. Picture subtitles (PGS, VobSub, DVB) are decoded from
  the server's `.mks` onto a canvas.
- **Find subtitles** searches OpenSubtitles in the profile's subtitle
  language (or another picked there). The TV has no file upload and no
  delete. The native app has no Find subtitles; it shows those found in
  another app.
- **Speed:** none. AVPlay's speeds are trick play, 2× and up, with no
  promise about sound.

### Quality

The menu, Original and Automatic follow [QUALITY.md](QUALITY.md#the-menu),
in the player's Quality panel and Settings → Playback → Quality. Automatic
is the default until a quality is picked on this TV (`pley.qualityPicked`).

The TV's player goes black between streams, so Automatic follows the
[rules for such players](QUALITY.md#players-that-go-black-between-streams),
in `packages/tv/src/player/autoquality.ts`. A transcode comes in one size
(the app doesn't say `hls.variants`).

- **Signals:** a wait is the engine buffering while playing (not a pause,
  seek or new session). Samsung has only waits and, for a stream, AVPlay's
  `CURRENT_BANDWIDTH`. The TV counts no dropped frames.
- **Decoding:** an original that fails falls back once to the server's
  quality.
- **Bitrate changed in place:** a new stream of the same quality (recovery,
  a track change) starts at the bitrate the last one reached. A `400` from
  an older transcoder makes the stream one whose bitrate can't change.
- **Memory:** 30 minutes per server on the TV
  (`pley.autoQuality.<server>`), used when the server doesn't answer.
- **Speed test:** 32 MiB read through XMLHttpRequest progress, stopped 2 s
  after the first byte (or 1 s without one), so it delays the start by
  about 3.5 s at most; not repeated within 10 minutes.

**Switching streams** (a quality picked, an audio track the engine can't
switch, burned-in picture subtitles, Automatic's step from the original;
`player/prepare.ts`): the new session starts beside the old one
(`keep_previous`). The app waits up to 20 s for its playlist and the
segment at start + 4 s (a `HEAD` request), then moves the engine there. The
screen is black meanwhile, and the loading ring waits 2.5 s. With no
transcode free for two (`503`), the old session ends first.

### Skip Intro and Skip Credits

Skip Intro or Skip Credits shows on its own for 8 seconds as the playhead
enters an intro or the credits (playing into them, seeking into them, or
starting inside them), paused or not, with focus, so OK skips. Then it
goes, and focus goes back to the video, where OK, the arrows and the other
keys do what they do with nothing on screen. Until a second before the
segment ends, Skip shows again with the controls, above the scrubber,
where Up reaches it. Up opens the controls on the scrubber and Down on
the row of buttons, during Skip's 8 seconds too; Info and Menu, which
open them without a direction, open them on Skip during its 8 seconds and
on the scrubber after. Skip going while it has focus over the controls
(pressed, or its segment over) leaves focus on the scrubber. Entering a
segment again, or another, starts a fresh 8 seconds; a seek within the
same one doesn't. Nothing is skipped by itself. Under Up Next's card Skip
Credits doesn't show; when the card goes with the playhead still in the
credits (Cancel, or a seek within them), Skip Credits gets its 8 seconds
from then. Both Samsung apps share the rule, pinned by
`packages/tv/test/fixtures/skip-shown.json`.

### Up Next

Up Next (the next episode, or the next title of a playlist or collection)
comes as credits that run to the end of the file begin: credits ending
within 15 s of the end, where only a studio's logo or black follows.
Seeking back into them doesn't bring it again. Its card, the next title's
name without a picture, counts down 10 s in Play now, as on Android TV:
"Play now (7)", with a sweep that fills the button smoothly from its left
edge ("Next in 7" and a step each second with Reduce motion). The button
keeps its width as the count shortens, so Cancel beside it stays where it
is. Then the next title plays; with Settings' Play the next episode by itself
off, it waits, and the button says "Play now" alone. Credits that something follows (an after-credits scene, the last minutes
of a show after music every episode shares) bring Skip Credits alone, and
Up Next comes at the end of the file, as it does for a file without
credits. `packages/tv/test/fixtures/markers.json` pins which credits bring
it, for the native app too.

### Live TV

Live TV works as in the [Android app](ANDROID.md#live-tv). The rail
shows it after Home when there are channels, or recordings to play
without them, remembered on the TV so it shows at launch. On this TV:

- **Categories:** Left from the channels opens them, with Search at their
  head (the TV's own keyboard). Back leaves search results for the category
  before.
- **Guide:** two and a half hours across. Left and Right go program by
  program, rewind and fast forward (or Previous and Next) move two hours,
  CH+ and CH− a screen of channels, and Back returns to now before it goes
  to the rail. A long OK or the menu key opens a program's details, with
  Watch and, beside it, the favorite as a star alone, filled for a
  favorite, as in the player's controls.
- **Tuning:** `POST …/watch` with this TV's id (`pley.installId`) and
  `keyed_urls`, so AVPlay can play the playlist without the token. The app
  waits for the playlist, then plays the server's live HLS from its live
  edge.
- **The player:** Up and Down, CH+ and CH−, Previous and Next change
  channel. The menu key (and CH LIST) opens the channel list beside the
  picture, which moves aside into the 520 px left of it.
- **Playback info:** Info, last in the player's controls, opens the panel
  a title's player has. This app plays Live TV through the server's HLS
  alone, never the provider's own stream (`stream.ts`), so a channel is a
  **Direct stream** (the server copies its video; "· Audio transcoding"
  after it when it converts the sound) or **Transcoding**, never
  Direct play, and the panel has no Why. Under Playback come the
  provider's video and sound with what the server makes of them
  ("HEVC 10-bit · 3840×2160 · 50 fps → H.264 1080p", "AC3 5.1 → AAC
  2.0", as a title's sound is written), the provider's bitrate as it is
  now with a transcode's after it, and the encoder; what isn't known is
  left out. Then This TV, as for
  a title: the player, what it decodes, dropped frames, the buffer, the
  channel's stalls and the time from tuning to its first picture.
  The plan (`GET /api/live/sessions/{id}/plan`) is asked as the panel
  opens and again 2.5 s after each answer; the panel says "Asking the
  server…" until the server knows the channel. It stays open over a
  change of channel and says the new channel's, and nothing more is asked
  once it closes or watching ends. A failure's card closes it.
- **The badge:** the controls say the way in a title's badge, its words
  and colors, left of Live, as on Android TV. The plan is asked once as
  each channel shows, for it (asking starts no transcode); a channel the
  server doesn't know by then has no badge until Playback info has asked,
  and none shows while a channel tunes.
- **Settings → Playback → Playback details** keeps the compact readout over a
  channel as over a title, while the controls, the channel list and
  Playback info are closed: the way, the panel's Video, Audio, Bitrate and
  Encoder lines, then what the TV's player decodes, drops and holds. The
  plan is asked again 2.5 s after each answer while it shows.
- **Leaving:** `DELETE /api/live/sessions/{id}` on Back, on each change of
  channel, and when the TV hides the app.
- **Failures:** a player failure is retried twice (after 1 s, then 3 s).
  The TV's player says nothing of a playlist gone (`410`), so a failure,
  or a stall of 5 s, asks the server why watching ended
  (`GET /api/live/sessions/{id}/plan`) and shows its words; a stall of 20 s
  is a failure.
- **Taken over:** the server's `live_taken_over` event for the channel
  playing stops the player at once, before its stream breaks off, so it
  isn't tuned again into a connection that is gone. The card says "Live TV
  stopped" with the server's words, and Watch again in place of Try again.
  The card stays when the app is hidden and shown again; nothing is tuned
  until Watch again.
- **Recordings:** Live TV's third view, beside Guide and Channels while
  there are recordings, lists what has been recorded in rows of wide
  tiles: Recently recorded (the newest 20), Shows (a tile a show, with
  its episodes and how many aren't watched, opening them newest first
  on a page that closes when the last is deleted)
  and Films. OK plays a recording, resuming where you stopped. Live TV
  opens on Guide or Channels, as kept; without channels, it shows the
  recordings alone. When the last recording goes while they show, the
  kept view takes their place. A connection a recording holds says so
  when every one is in use, and is never offered to be taken over.
  Recording, keeping and deleting are done in the web app.
  `packages/tv/test/fixtures/recordings.json` pins which recordings
  show, in which rows, where they start and which views Live TV has.

### Remote control

The TV obeys the remote on the profile's other devices that have one
([API.md](API.md#remote-control)) and shows no remote of its own. Its
players say what they obey when they start (`controls`) and that they play
on a TV (`device_kind: "tv"`); the server names the TV from its web engine
("Samsung TV"). They obey:

- **Movies and episodes:** play, pause, seek and skip, and next where
  something can come next (an episode, a playlist or collection). Next at
  the end does nothing, and says nothing on the TV; a video has no
  previous. The audio and subtitles, where the file has them (`audio`,
  `subtitles`), change as the player's own Audio and Subtitles change
  them, picks saved the same way: in place where the TV's player can, else
  with a new session (a stream's audio, picture subtitles burned in). The
  quality (`quality`, one of the ids the Quality menu offers for the file)
  changes as a pick in that menu does, kept for the next titles; a new
  session plays it where it asks for another stream.
- **Music:** play, pause, seek, skip, next and previous, as the buttons:
  previous more than 3 s into a track, or on the first, goes back to its
  start. Music playing behind the other screens obeys too.
- **Live TV:** next and previous, channel up and down in the order CH+
  and CH− go through, round the ends. It has no pause or seek. Stopped
  from another device or by an administrator (`session_stopped`), it
  shows **Live TV stopped** and says who and why, with Watch again, as for
  a connection taken over.

Only the player of the session named acts on a command, a seek stays
within the title, and a skip counts from where it is. Each change is
reported at once, so the remote sees it; another title, track or channel
tells the server with its own session, and a new session for an audio or
subtitle track reports as it begins. A play on a player already playing,
a pause on one already paused, or a track picked that is the one chosen,
says so again at once, so a remote a little behind settles; a track the
file doesn't have, or a quality its menu doesn't offer, does nothing.
Every report of a video says which audio and subtitles play
(`audio_index`, `subtitle_index`, `-1` for none) and which quality is
picked (`quality`: `auto`, `original`, `8m`…), so the remote ticks them;
music has none. The rule is pinned for both Samsung apps by
`packages/tv/test/fixtures/remote.json`, and the tracks and the quality by
`tracks.json` beside it.

A command never brings up the player's controls: whoever sent it is on
another device. What it changed shows for 2 s as the player's toast, top
right, as a media key's track change does: "Paused", "Playing", "+30 s"
or "−10 s" as far as a skip asked, "Jumped to 12:34" where a seek went,
and "Audio: …", "Subtitles: …", "Subtitles off" or "Quality: …" as the
menus name them. Next, a channel change and a command that changes
nothing show nothing new. Controls already up as the remote pauses hide
5 s after the last key, as while it plays, until a key on the TV makes
the pause the person's own; then they stay, as for any pause.

**Casts.** The TV is one of the devices the profile's remotes play things
on ([API.md](API.md#casting)) while its event stream is open: the stream
names it a receiver by its id (`pley.installId`), a TV taking titles and
playlists (`casts=item`) and channels while the rail shows Live TV
(`live`), and switching to the profile of a remote of another profile
that casts to it (`switch`), and opens again when Live TV comes or goes; the server names
it, as it does its players. What a remote sends plays as the TV's own
Play would, in place of what plays:

- a movie or an episode in the player, from the place sent, else where
  Play resumes, with the audio and subtitles sent (`-1`: none) for that
  play, in place of the saved ones, which stay for a track its file
  doesn't have; a show or a season its next episode. The quality is the
  TV's own;
- an album or an artist as the music's queue, in order or shuffled, with
  Now Playing; a track its album from it, at the place sent;
- a playlist as its page plays it: music as the queue, video in the
  player through the playlist (shuffled: from a random entry);
- a channel in the live player, channel up and down going through All
  channels.

"Playing from" and the remote's device ("another device" when it has no
name) shows over what starts for 4 s, as the app's toasts do; a show,
album or playlist with nothing to play says "Nothing to play". A cast for
another device, or one that comes while the app is hidden, signing in or
asking who's watching, does nothing, and of two sent close together the
later plays.

A remote on another profile of the household casts to the TV too: its
cast names that profile (`profile_id`) and brings a `switch_ticket`. The
TV ends what plays first, and waits up to 5 s, as Android TV does, for
its last reports (where it got to, `stopped`, the session's end) to go
out with the sign-in they belong to; what hasn't gone by then is
dropped, never sent as the new profile, whose watch history it isn't.
Then it switches to that profile with the switch-profile grant, the
ticket in place of a PIN, as "Who's watching?" switches: what was shown
for the profile before goes, the event stream starts over as the new
one, and the rail and Home are the new profile's. What was cast then
plays over its Home, once. A switch that fails (the ticket spent or
expired, the server out of reach) says "Couldn't switch to the remote's
profile" and plays nothing. A cast naming another profile without a
ticket does nothing. Every other cast heard while the switch is made is
dropped, whichever profile sent it: one for the profile the TV leaves
isn't the new one's, and another switch would undo the first. Once the
TV is the new profile, casts play as ever, that profile's own remote's
too, the later of two in place of the first. "Who's watching?" still
takes no casts: whoever stands at the TV is choosing, and a cast would
choose for them. The rules are in `packages/tv/test/fixtures/tracks.json`
too.

### Collections

A movie or show library's Recommended tab shows the rows administrators
chose for it, and Home those chosen for Home, where collections of the
same title in several libraries are one row ([API.md](API.md#rows)). A
row's See all opens the collection it shows (a row's title takes no
focus on the TV); a merged row opens its collections together, every
title in the row's order, with a chip for each library they come from,
which opens that library's collection. Play there plays the movies one
after another, or, with none, a show's next episode.

The Collections tab groups a library's collections under their categories,
Other among them, in the order administrators gave them: a row for each,
or a grid without a heading when only one group shows. The Category chip,
there when there is more than one category to choose, narrows it to one;
how a collection was made matters only to administrators, so the TV
doesn't filter by it. A collection's page shows its category beside
"Collection", unless it's Other. Managing categories and choosing the rows
of Home and Recommended are in the web and desktop apps. The grouping is
pinned by `packages/tv/test/fixtures/collections.json`, which the native
app runs too. A server from before categories answers
`GET /api/collection-categories` with `404`: its collections show as they
did, in one grid, and its rows' See all opens the library in the row's
order.

### Mixed libraries

A library of movies and shows together
([the guide](guide/libraries.md#mix-movies-and-tv-shows)) has an icon of its
own in the rail and on the Libraries page. Its tabs are those of any other,
the Library tab named Titles, and it counts titles, as its collections do.
A collection of both kinds plays its movies one after another; one of shows
alone, a show's next episode.

Making such a library is in the web, desktop and phone apps. A server from
before mixed libraries never says that a library is one, and nothing
changes. The icon and the words are pinned by
`packages/tv/test/fixtures/library.json`.

### Requests

Where the server takes requests ([API.md](API.md#requests)), the rail has
Discover after Home for a profile that may ask, else Your requests
(Requests, for administrators) for one with requests to see. Its number
is what has news since the profile last looked, and for administrators
also what waits for them, in red while some failed.

- **What the profile may do:** `GET /api/requests/summary` at start, on
  reconnecting, after a profile switch (the event stream starts over with
  the new profile's token then, so none of the last one's news comes) and
  1 s after a burst of request events, kept on the TV (`pley.requests`)
  so the rail has its entry before the server answers.
  A `404` (an older server) or `403` leaves requests out until the app
  reconnects. Sign-in asks for `requests approvals` only where the server
  lists them (`scopes_supported`); with a sign-in from before, Discover
  says "Sign in again to ask for movies and shows".
- **Live:** pages showing a title hear of its events 300 ms after the
  last; while the event stream is down the summary is asked every minute,
  and the pages when it moved. Rows already drawn change a title's badge
  from the requests the events name that the profile made or follows,
  each asked for once in a round: a movie ready is In library at once,
  but for a show whose request is wholly ready (it may still lack
  seasons nobody asked for) and for a request the profile no longer sees,
  the title's details (`GET /api/discover/{kind}/{tmdb_id}`) say, asked
  in the same round. What became ready to watch pops up once
  (`pley.requestNews.<server>.<profile>`), each batch of a show's
  seasons too, with the title's poster, Open and Close, for 10 s; it
  waits while a video plays (the last three).
  What came while the app wasn't listening (before it started, while the
  event stream was down) is found among the 20 newest unseen requests.
  Other news shows only as the number and in the lists.
- **Discover:** a hero for the first trending title, then Trending this
  week, Popular movies, Popular shows, Coming to cinemas and Popular
  anime, each loaded as it comes near the screen, then Your requests;
  at the top, the way to the requests with their number. It has no
  search field: Search finds TMDB's titles. Posters say In library,
  Partly in library, Requested or Declined. A title a library has
  whole opens the library's page, here and in Search, since its page
  would only offer Open. A list reads TMDB's pages
  until it has more than a screenful, 5 at most at a time, since an age
  limit can leave page after page empty: a row shows what they had, and
  a grid (See all, and Search's Discover row's) ends in Show more,
  which reads 5 more, or in Retry after a page failed. Back on the page,
  what failed is asked again.
- **A title's page:** backdrop, poster, facts, cast and seasons with their
  state, and one main action: Request, Request more seasons, Tell me too,
  Open (in a library), or why not (declined, with when it may be asked
  again; the limit, with when it frees up; no access). Requested and
  Following show the stage of the request beside them, with a download's
  progress. A show's seasons are ticked in a panel beside the page; those
  in a library or declined can't be.
- **Requests:** tabs (Needs attention first for administrators, then All,
  Pending, Approved, Available, Declined, Failed), administrators'
  filters (movies or shows, a person, a title's words) and cards with
  poster, seasons, stage, who asked and when. OK on a card opens what may
  be done:
  Withdraw, Stop following, Approve, Decline, Decline with a reason… (the
  TV's keyboard), Mark as added by hand, Delete, Try again, Request
  again. Approve is plain: the settings' profile and folder, the seasons
  asked.
- **Search:** the libraries' results come in a row per kind (Movies,
  Shows, Episodes…), in the order the server first lists each, so the row
  with the title typed leads those found by their summary; then Live TV
  and People. `packages/tv/test/fixtures/search-groups.json` pins that
  order for both Samsung apps. Under them, Discover for a profile that
  may ask: up to 20 movies and shows the libraries lack, read from at
  most 3 of TMDB's pages, asked beside the libraries so they never wait
  for it. A title opens its page, where it is requested. See all opens
  a grid titled Results for “…” with every title TMDB has for the words,
  each with its badge, and Back goes back to Search. When TMDB doesn't
  answer, the row says why ("TMDB isn't answering", "TMDB refused this
  server's key", "Requests aren't open to this account"), with Retry
  where it can help. TMDB gets the words cut to the server's 200
  characters. A movie's or show's page in a library shows its request's
  stage, and Request more seasons for a show missing some.
- **Answers:** a requests route's `503` with Pley's `{ code }` is an
  answer, never the server being away: "TMDB isn't answering" with
  Retry, "TMDB refused this server's key", "Requests are off". The app
  writes "in 3 days" and "yesterday" itself, as the TVs' engines have no
  `Intl.RelativeTimeFormat`. Settings → About says the app uses the TMDB
  API.

### Language

The app is in English, French, Spanish, German, Polish, Turkish, Chinese,
Japanese and Korean ([API.md](API.md#language)): the account's language, else the one
picked on this TV, else the TV's, else the server's, else English. Simplified and
Traditional Chinese are separate languages: a `zh-Hans` or plain `zh` tag
picks 简体中文, `zh-Hant` or a `zh-TW`, `zh-HK` or `zh-MO` tag picks 繁體中文.
`packages/tv/test/fixtures/language.json` pins that order for both Samsung
apps.

- **The globe:** Choose your server and typing an address have a small
  globe at the bottom right, on the forget hint's line; the sign-in code
  has it at the top right, on the logo's line. It names the language shown
  by its two letters ("FR"), or 简 or 繁 for Chinese; Down or Up reaches it, Left and Right don't. OK opens a side panel:
  Automatic, with what that is on this TV (its language, else the
  server's, else English), then English, Français, Español, Deutsch,
  Polski, Türkçe, 简体中文, 繁體中文, 日本語 and 한국어, the choice in force checked. A choice shows at once and is kept on the TV
  (`pley.deviceLanguage`); Automatic forgets it. Signed in, an account's
  own language comes first, and its Automatic is this choice.
- **The TV's language:** what Tizen's system information says
  (`tizen.systeminfo`, `LOCALE`), then the web engine's
  `navigator.languages`, which Tizen's runtime sets from the TV's menu
  language. A tag such as `fr-CA` counts as French; a Chinese tag picks
  Simplified or Traditional as above.
- **At a start** the app shows the language it showed last
  (`pley.language`), never another while it waits, which would flash. It
  changes, signed in, once the account has been heard
  (`GET /api/auth/me`), and on a TV in a language Pley doesn't have, once
  the server has said its own (`GET /api/server`, asked again when the
  events reconnect if it didn't answer). The account's own language counts
  as soon as it is heard.
- **A change** (another profile, signing out, Settings) draws the screens
  again in the new language at once, and asks for Home's and the
  libraries' rows again, as the server writes their titles.
- **Settings → Profile → Language:** Automatic, with what that is on
  this TV: the one picked with the globe, else its language, or the
  server's on a TV in a language Pley doesn't have; then English, Français,
  Español, Deutsch, Polski, Türkçe, 简体中文, 繁體中文, 日本語 and 한국어, each named in itself. A choice is the profile's on all its
  devices (`PUT /api/me/language`). A Pley from before languages keeps no
  account's language (its `GET /api/server` names none, and the route
  answers 404 or 405): there the row is this TV's, as the globe picks it,
  with Automatic the TV's own language; a choice shows at once and is kept
  on the TV (`pley.deviceLanguage`).
- **Requests** to the server carry `Accept-Language` with the language
  shown.
- **Dates and numbers** are written with `Intl` in the language shown,
  with the TV's region when the TV is in that language; English dates take
  their order from the TV's region, and dates and times follow Settings'
  Date format and Time format ([Dates and times](#dates-and-times)). The
  TVs' engines have no `Intl.PluralRules`: the plural forms of English,
  French, Spanish, German, Polish and Turkish are written in the app, as
  CLDR has them (Polish has four: `one`, `few`, `many` and `other`; German
  and Turkish count as English does); Chinese, Japanese and Korean have
  only `other`. Chinese, Japanese and Korean write a month as its number
  ("12月", "12월") in the Date formats that name it, as their catalogs'
  `format.date.monthNumber` says.
- **Capitals:** the app capitalizes a sentence's first letter, and puts a
  reason inside a sentence with a small one, by the rules of the language
  shown: Turkish's i is İ as a capital, and its I is ı as a small letter.
- **Full stops:** a message the app ends as a sentence (a server's error,
  a reason) ends in "。" after Chinese or Japanese writing and in "." after
  the rest, unless it already ends in a stop.
- **Letters:** the app packages Roboto's Latin and Latin Extended subsets,
  so Polish's ą, ę, ł, ś and ż and Turkish's ğ, ş and İ are drawn in
  Roboto like the rest; Chinese, Japanese and Korean are drawn in the TV's
  own fonts, the page's `lang` telling it which.
- **The words** are in `packages/tv/src/i18n/locales/<language>/<area>.json`,
  in the web app's format (`{{name}}`, `_one`, `_few`, `_many`, `_other`),
  all ten languages in the app's script. A key is typed from the English
  files, so a wrong one fails the type check; English stands in for a word
  missing elsewhere, and the tests check every language has every word.

### Dates and times

Settings → Profile has Date format and Time format right after Language,
apart from it: an English app on a German TV can write "5 Dec 2026" or
"05.12.2026" and keep a 24-hour clock. Both are kept on the TV
(`pley.settings`), not with the account, and every app of Pley offers them
the same way (the Kodi add-on follows Kodi's own Regional settings
instead, [KODI.md](KODI.md)).

- **The server's default:** an administrator can choose a Date format
  and a Time format for every device in the web app's Settings → Server,
  under General. The apps read them from `GET /api/server` (`date_format`,
  `time_format`) with the server language, keep them for the next start,
  and Automatic writes in them; a format picked on the device still wins.
  A server before them, or a format an app doesn't know, leaves Automatic
  as below.
- **Date format:** Automatic, then 5 Dec 2026, Dec 5, 2026, 05.12.2026,
  05/12/2026, 12/05/2026 and 2026-12-05, each choice written as today's
  date. Automatic writes a date as the language shown does, except
  English, whose order is the region's: the month first in the United
  States, Canada, the Philippines and the US territories, or when the TV
  names no region, and the day first everywhere else. The region is the
  TV's (`tizen.systeminfo`, `LOCALE`'s `country`), else that of its first
  language.
- **Time format:** Automatic (the TV's own 12- or 24-hour setting,
  `tizen.time.getTimeFormat()`), 24-hour ("21:05") or 12-hour
  ("9:05 PM"). Chinese, Japanese and Korean write the half of the day
  first, in their own words, as every app does ("下午9:05", "午後9:05",
  "오후 9:05": each catalog's `format.clock`); Japanese counts its hours
  from 0, as its clocks do ("午後0:30").
- **Where they show:** item pages' release dates, requests' days and
  times, Live TV's guide days and programs' times, and the player's
  clock. A date has four forms: with the year ("5 Dec 2026"), with the
  month's whole name ("5 December 2026"), without the year ("5 Dec") and
  with the weekday ("Sat 5 Dec", "Sat 05.12."). Month and weekday names
  are the language shown's, as a date says them (Polish "5 grudnia");
  Chinese and Japanese name a month by its number ("12月"). Japanese's
  Automatic writes the year first ("2026年12月5日", "12月5日(土)").
- **One rule for every app:** `packages/tv/test/fixtures/date-format.json`
  pins the choices, their order, what each writes and when Automatic
  takes the server's default; the Samsung app's rule is `packages/tv/src/i18n/dates.ts`, and every other app's tests
  read the same fixture.

### Appearance

The TV draws in one of Pley's nine themes, with one of six accents or the
theme's own ([THEMES.md](THEMES.md)), the light themes included.

- **Settings → Appearance** shows the theme and the accent, in rows with
  Lucide's palette and droplet; either row opens the picker, laid out as
  on every TV app and on one screen: the themes five to a row, each a
  small Pley in its colors over its name and caption, then the accents,
  Default first. The theme in use has the accent's border and a tick, the
  accent in use the accent's fill; Up and Down between the two land on
  them. OK picks, and every color changes at once.
- **Kept for each profile on this TV**, never on the server: by the
  server's address and the user's id (`pley.theme.<server>.<user id>`,
  `pley.accent.<server>.<user id>`), as user ids repeat from one server to
  the next. A profile's pages draw its pick, and a profile that has none
  here sees Midnight in its own accent; a switch of profile switches the
  theme as soon as the server says who is watching. A start as the profile
  the TV was left on draws its pick from the first frame. An id the TV
  doesn't know counts as none.
- **Outside a profile** (Choose your server, the sign-in code, "Who's
  watching?" and its PIN, and a start before the profile is known), the
  TV draws Midnight in its own accent whatever was picked; the profile's
  pick comes back with its pages, Back out of "Who's watching?" too.
  `packages/tv/test/fixtures/appearance.json` pins these rules for both
  Samsung apps.
- **The colors** come from `packages/themes/themes.json`, bundled into
  the app: `ui/themes.ts` gives each of the app's colors its token and
  writes them as one stylesheet, written again on a pick, so nothing is
  looked up while the remote moves. `test/ui/themes.test.ts` holds every
  theme under every accent to the file, and fails on a color in the
  stylesheets that isn't the theme's (black and white over pictures and
  video aside).
- **A profile's avatar** (the rail's, Settings', "Who's watching?") is its
  picture, or a circle in its own color with its initial, the same under
  every theme ([Profile colors](THEMES.md#profile-colors)).
  `ui/kit/avatar.tsx` draws each of them, and `test/ui/avatar.test.tsx`
  holds it to `packages/tv/test/fixtures/avatar.json`.
- **The players stay dark:** while a player is on top, the app takes the
  light theme's dark twin, with the same accent, toasts and dialogs over
  it too.
- **Backdrops:** Sunshine's rainbow runs down the open rail. The others
  (Twilight's sunset, Moonlight's moon, Nightshade's light) aren't drawn:
  the pages fade their pictures, and hide the rows sliding under the rail,
  with the page's own color, so a backdrop behind them would show only in
  pieces. The page is the theme's plain background.
- Sunshine's rounder corners and rounded type are the web's: the TV draws
  the same shapes and Roboto in every theme.

## Building and testing

### Commands

With Bun, from the repository root (`bun install` first). A `bunfig.toml`
in each package has Bun run the tools (TypeScript, Vitest).

```sh
bun run tv:check                     # type checks and tests: picture-subtitles, placeholder, packages/tv, the Samsung app
bun run tizen                        # apps/tizen/out/pley.wgt, signed
bun run tizen --unsigned             # apps/tizen/out/pley-unsigned.wgt, the release's package
bun run --cwd apps/tizen build       # only the app's dist/; --dev keeps it readable
```

- Tests run in Vitest with jsdom.
- **Packaging** needs the Tizen SDK 10.0 CLI
  ([download.tizen.org](https://download.tizen.org/sdk/Installer/tizen-sdk_10.0/);
  Tizen Studio is deprecated), found through `TIZEN_STUDIO` or `tizen` on
  the PATH, and a security profile named by `PLEY_TIZEN_PROFILE` (default
  `pley-dev`).
- **Icons:** `bun scripts/render-icons.mjs` draws Samsung's icons, square
  as the TV's menu draws its other apps. The native app's has the mark
  above the name, as the other apps' tiles there show theirs. One TV may
  have more than one of Pley's Samsung apps, so the web app's says WEB on
  blue under the mark. A profiling build of the native app (an app of its
  own, `app.pley.tizen.debug`, "Pley (debug)") has the native app's icon
  with a yellow DEBUG ribbon across its top right corner, set in from the
  corner so the apps bar's rounded corners leave the word whole.

### Testing without a TV

The **Samsung TV emulator 10.0**
(`download.tizen.org/sdk/extensions/tv_extensions`) has no 4K or DRM, and
it installs only Samsung-certificate packages. Its installer wants Intel
HAXM, which can't run beside Hyper-V; on Windows 11 with Hyper-V, unpack
its packages into the SDK by hand and it runs on WHPX.

### How it works

`packages/tv/src`:

| Path | What |
|---|---|
| `api/`, `net/`, `auth/` | HTTP API, event stream, server discovery, sign-in with a code, profiles and PINs, the server's proof before a token goes ([Telling servers apart](API.md#telling-servers-apart)) |
| `state.ts`, `platform.ts` | What the TV keeps (servers, sign-ins, settings, a per-install id, what requests are for the profile, the language shown last); what the app's shell provides |
| `i18n/` | The words in English, French, Spanish, German, Polish, Turkish, Chinese, Japanese and Korean, `t()` and `Trans`, plural forms, the language shown, dates and numbers in it |
| `requests.ts` | Requests' words and rules: badges, a title's one main action, the season picker, stages, what may be done to a request, the server's answers |
| `ui/focus.ts`, `ui/input.ts`, `ui/keys.ts` | Focus, remote keys, a pointer and its wheel |
| `ui/themes.ts`, `ui/theme.css` | The themes and accents from `packages/themes/themes.json`, as the app's colors; the styles that draw in them |
| `ui/shell/`, `ui/screens/`, `ui/kit/` | The rail, back stack and screens |
| `player/` | Playback: the play request, recovery, quality, Up Next, skip markers, seek previews, reports, music, the remote and casts |
| `live/` | Live TV: categories, the guide's pages, a channel on the TV's player |
| `subs/` | Subtitles drawn by the app |
| `caps/` | The server's direct-play rules, so Playback details can say why |

- The picture subtitle decoders are in `packages/picture-subtitles`, which
  the web app uses too: plain TypeScript without dependencies, compiled by
  the TV build for the TV's engine. The native Samsung app has them in C#.
- `apps/tizen` has `facts.ts` (what the TV says about itself), `caps.ts`
  (the capability report, with snapshot tests of real sets), `engine.ts`
  (AVPlay), `engine-select.ts` (`<video>` or AVPlay for each source, and
  the Player setting), `platform.ts`, `main.ts`, its manifest
  (`config.xml`) and `scripts/`.
- The server's side is in [API.md](API.md): the `tizen.json` OAuth client,
  [keyed addresses](API.md#keyed-urls) and CORS.

**Built for a 2018 TV:** one script and one stylesheet packaged with the
fonts; the first screen drawn from saved data before any network; compiled
for Chrome 56 with small polyfills; laid out at 960×540 and zoomed to the
TV's graphics plane. The TV's keyboard halves the window's height: the page
keeps its size, and moves up when the field typed in would be under the
keyboard (`ui/shell/fit.ts`). Only `transform` and `opacity` animate, rows and grids
draw only what is near the screen, and focus resting 400 ms on a title
prefetches what playing it needs. What scrolls out of view is cut off by a
box with `overflow: hidden`, never `clip-path`: on a 2019 set, rows under a
`clip-path` stayed on screen where the grid's `overflow: hidden` box cut
them off.

### What a Samsung TV plays

From Samsung's per-year
[specifications](https://developer.samsung.com/smarttv/develop/specifications/general-specifications.html)
and field reports:

| Year | Tizen | Chromium | Beyond H.264 and HEVC Main 10 | Notes |
|---|---|---|---|---|
| 2018 | 4.0 | 56 | VP9 Profile 0 and 2 | Dolby audio from files only: silent in MPEG-TS segments |
| 2019 | 5.0 | 63 | VP9; 8K HEVC on 8K sets | E-AC-3 from files only: silent in MPEG-TS segments, where AC-3 is heard |
| 2020 | 5.5 | 69 | AV1 | fMP4 in HLS |
| 2021 | 6.0 | 76 | AV1 | Codec queries, HTTP status in player errors; the store's floor |
| 2022 | 6.5 | 85 | AV1 | |
| 2023 | 7.0 | 94 | AV1 | OS upgrades start; developer mode needs a Samsung certificate |
| 2024 | 8.0 | 108 | AV1 | HLS version 10 |
| 2025 | 9.0 | 120 | AV1 | |
| 2026 | 10.0 | 130 | AV1 | "HDR10+ Advanced" on some sets |

- **Containers:** MKV, MP4, TS and older ones (AVI, MOV, ASF); HEVC only
  from MKV, MP4 and TS.
- **HDR:** HDR10 and HDR10+ on all UHD sets, HLG on HDR sets. **No Samsung
  TV shows Dolby Vision**: the server sends the HDR10 base layer or
  converts. `webapis.avinfo.isHdrTvSupport()` says whether the panel shows
  HDR.
- **Sound:** AAC, AC-3, E-AC-3 (5.1 decoded), Opus, AC-4, FLAC, MP3,
  Vorbis, PCM. **No DTS**, decoded or passed through. E-AC-3 with Atmos
  reaches a receiver when the TV's digital output passes Dolby; apps can
  read that setting (`tizen.tvaudiocontrol.getOutputMode()`) but not change
  it. Neither TrueHD nor DTS leaves an app: the TV's player lists a file's
  audio tracks without them (TrueHD on a 2025 S95F, both on a 2024 Frame),
  and the first other track in the language plays instead. Both apps switch
  to a track by its place in the player's list, once the player is ready
  (`packages/tv/test/fixtures/audio-tracks.json` pins it), and Info in the
  native app shows the one playing.
- **`<video>` and MSE** stop H.264 at 1080p; 4K and 8K need AVPlay.
- **AVPlay sends no request headers** but a cookie and a User-Agent, so
  the app plays from [keyed addresses](API.md#keyed-urls).
- **CORS is enforced** for packaged apps (requests from `file://`); the
  server answers CORS for those origins.

Pley's capability report (`apps/tizen/src/caps.ts`,
[version 2](API.md#version-2)) comes from the model year (from the Tizen
version), the panel (4K, 8K, HDR), codec queries on Tizen 6.0 and later,
and the sound output. AC-3 and E-AC-3 are passed through when the TV's
output is set to Dolby; TrueHD and DTS only when Settings → Audio asks
(Pass through Dolby TrueHD, Pass through DTS). The native app's report
(`TizenCaps` in its Core) takes a choice for each of six formats from its
Settings → Audio instead: Dolby Digital, Dolby Digital Plus, Dolby Atmos,
Dolby TrueHD, DTS, and DTS-HD and DTS:X. Auto follows the TV's output, On
passes the format through whatever the output says, and Off never does, so
the server converts it. Before 2020, AVPlay plays AC-3 and E-AC-3 from a file but is silent on
E-AC-3 in a stream's MPEG-TS segments, and says nothing of it. AC-3 is
heard there on a 2019 set and not known to be on a 2018 one: the report's
`hls.audio` says what a stream's audio can be (AC-3, AAC or MP3 on 2019
sets, AAC or MP3 on 2018 ones), and every stream is asked for with only
those (`streamingCaps`, `packages/tv/src/player/plan.ts`), so the server
converts the rest: on 2019 sets to AC-3 5.1, or AAC where the track has
two channels at most; on 2018 ones to AAC in stereo
(`hls.audio_channels`). Should a 2019 set be silent on AC-3 too, the app
can't tell, so Settings → Audio has "Surround sound in converted videos"
on these sets (`streamsAc3`): turned off, their streams are asked for as a
2018 set's are. A stream the server chose for a file the app expected to
play as it is is asked for again that way. (The native app needs Tizen 9,
so it never plays on these sets.)

AVPlay rules the engine keeps: no call at all while a seek runs, not even
for its time or its state (Samsung allows none until the seek's callback;
the session reads what the engine last knew, and the calls wait); no
seek to 0; stop and close before the next source; the picture placed in
1920×1080 coordinates; the screen saver off during playback. AVPlay, and
the native player too, can say one failure twice (its error, and the call
that failed): the apps act on a session's first only, so the fallbacks go
one step at a time. AVPlay's "not supported" errors don't say what failed,
and a 2019 set gives one now and then for a file that plays the next time:
the web app's first in an item gets the session again as it was, before
any audio is refused or the file converted. A stream that carries AC-3 and
fails again is then asked for without it (`suspectAc3`), in stereo AAC; a
file with AC-3 still plays as it is. A session the recovery or a
refused seek asks for tells the server why (`fallback_reason`,
`player_error`), which its log shows. For a seek, `player_error` says how
it failed (`SeekFailure` in `packages/tv/src/player/engine.ts`): AVPlay's
error for it (`SEEK_ERROR_…`), a seek AVPlay said it made, or never
answered, that plays on elsewhere (`SEEK_NOT_LANDED`, `SEEK_UNANSWERED`;
`SEEK_NOT_LANDED_NO_LENGTH` when `<video>` knew no length that held the
place), one still loading (`SEEK_STILL_LOADING`), `<video>` unable to open the
file there (`VIDEO_NOT_OPENED`), or no try, as the TV remembers that kind
of file refusing seeks (`SEEK_REMEMBERED`). When `<video>` fails a seek
AVPlay refused, both are named, AVPlay's first
(`SEEK_ERROR_…_THEN_VIDEO_NOT_OPENED`), and so is why `<video>` didn't
take the file (`…_THEN_NO_VIDEO_TRACK` for another audio track than the
file's own; `NO_VIDEO_SIZE`, `_HDR`, `_CODEC`, `_FORMAT`, `_AUDIO`,
`_SETTING`, and `_FAILED` when it couldn't open such a file earlier,
`NO_VIDEO` in `apps/tizen/src/engine-select.ts`). When the TV hides the app, the
session closes and reopens at the same place.

A TV can take the native app's player back as a film opens: a 2024 Frame
does so a few seconds after the app's window lets the video show through.
The film then goes on where it was, with a new player and the window left
as it is, once; taken again, or later on, it is an error like any other.

AVPlay can say it is ready before it plays, and a seek in a stream can
leave it paused (Tizen 5): the engine asks it to play before it says ready,
and again once a seek is made, and the session asks it to play when it
means to and finds it paused. A file's resume point is told to AVPlay
before it prepares (a `seekTo` between `open` and `prepareAsync`, Samsung's
way to set where a source starts): it then prepares at the keyframe before
the place, sooner than a seek once prepared gets it there, and what it
plays is judged as a seek's landing is. AVPlay says it is prepared before
it has buffered that place, and repeats the time it prepared at until it
plays: the engine isn't ready, and shows no first picture, until AVPlay
says its buffering is over or its time moves. Where it prepared at the beginning
all the same, or wouldn't be told, the seek is made once it is prepared;
when AVPlay took the place and then refuses that seek, the seek failed
only if the file plays from the beginning. A stream isn't told a place: it
seeks to it, as below. Nor is a file on a set before 2020, which seeks once
prepared: where the TV didn't read the file's size (below), Tizen 5's AVPlay
takes the place and plays from the beginning, while a seek made once prepared
is refused, which the app can act on. A file played as it is that AVPlay won't
seek in is seeked as a remux, a new session at the place; once AVPlay
refused seeks in a kind of file (container and video codec) on two items,
seeks in that kind skip AVPlay for 30 days
(`packages/tv/src/player/seekmemory.ts`): they go to `<video>` where it
takes the file, and straight to the remux only once `<video>` failed such
files at a seek on two items too (remembered apart for files above 1080p).
While AVPlay makes a seek in a
stream, the server making the place isn't a stall, for up to 30 s. A seek
shorter than 30 s failed only when AVPlay plays on from where it was:
it lands on a keyframe, which in a long-GOP file can be as far behind the
target as the skip is long. Tizen 5's AVPlay (sets before 2020) prepares a stream from
its first segment and doesn't answer a seek before it plays, so there a
stream started part-way plays first and seeks to the place once it does.
The session therefore asks the server for such a stream from its start
(`hlsFromFirstSegment`), unless picture subtitles are on, and the
transcoder's first process makes the segment AVPlay asks for first. The
seek then restarts it once at the place. Later sets seek to the place
before they play, as the stream the server started there.

Older sets read a file's size from the first answer to it, and find it
only in `Content-Length` or `Content-Range` written with those capitals
(so on Samsung's Tizen 5.0 TV emulator, and reported on Tizen 4.0 and
6.5). With both in lowercase, the file plays, but every seek in it fails
on both of the TV's players: AVPlay answers `InvalidStateError`, and
`<video>` says it made the seek and plays on where it was. `<audio>`
does the same in a FLAC file. So the server writes header names with
capitals (`apps/server/src/http.rs`), and a reverse proxy must keep them
([deploy/README.md](../deploy/README.md#apps-and-reverse-proxies)). What
a TV learned of seeks, in videos and in music, is forgotten when a
server answers with another version than the last time
(`forgetOlderServer`).

The app has two players (`apps/tizen/src/engine-select.ts`). On sets
before 2020, a file played as it is goes to `<video>`
(`packages/tv/src/player/video-engine.ts`), whose pipeline fetches it by
HTTP range and seeks in it from there, when it is H.264 or HEVC up to 1080p
in SDR, in MKV, MP4, TS or WebM, with the audio track the file starts with
in AAC, AC-3, E-AC-3, MP3, FLAC, Opus or PCM. AVPlay plays the rest:
streams and live channels, 4K and 8K, HDR and Dolby Vision, and another
audio track than the file's own. The two share the screen and the decoder,
so one is let go entirely before the other starts. A file `<video>` can't
open before its first picture goes on with AVPlay at the same place, and
that kind of file stays on AVPlay while the player is open; the session's
stall clock starts again with AVPlay. Later sets play such files on
AVPlay, as before. On any set, a seek AVPlay refuses in a file `<video>`
takes (and in HEVC up to 4K, in SDR, HDR10, HDR10+, HLG or Dolby Vision
with a base layer, every profile but 5) plays the same address on
`<video>` at the place before a remux, with the file's own audio, which a
remux on a set before 2020 may have to convert. No Samsung TV shows Dolby
Vision, so both players show such a file's base layer.
One `<video>` can't open goes to the remux. What each player refuses is
remembered apart; what a TV learned under rules since changed (before
`<video>` took HDR files, and before a seek was asked again once the file
plays, both December 2026) is forgotten once, as it would keep such
files' seeks off a player that may make them now. A file started part-way
has the place in its address too, as a media fragment (`#t=`): a pipeline
that honors it opens the file there, and is asked for no seek unless it then
plays from elsewhere. A start's seek isn't asked for while the element knows
no length that holds the place (Samsung's web engine cuts a seek to the
length it knows, 0 until the TV's player says it): it is asked once the
length does, or once the file plays. `<video>` takes
a seek as made when it lands within 5 s of the place, or nearer it than
where it was (a keyframe), or, for one shorter than 30 s, anywhere but
where it was; one still fetching over a slow network is left to the
session's stall clock. A seek isn't failed when the element says it made
it (`seeked`) and its time is elsewhere: a set before 2020 can answer a
seek asked before the file plays without making it, or before its time
shows the place. It is judged again once it played on for 2 s (a start's
seek, once the file plays), then asked once more, a start's with the
picture and the sound held back meanwhile, and only then failed. Each
asking is judged from where the file plays by then.
`<video>`'s frame counts aren't used: dropped frames would have the server
convert a file played as it is. Settings → Playback → Player set to AVPlay
only plays everything on AVPlay. An audio track picked while `<video>`
plays starts a new session on AVPlay: `<video>` can't be told which track
to play.

AVPlay waits for up to 10 s of video or 32 MB before it plays, and after every
seek and stall. Settings → Playback → Automatic buffer, off by default, has
it wait for 4 s, the least Samsung documents for `setBufferingParam`
(`apps/tizen/src/buffer.ts`); on 1 s, a 90 Mbps file stopped at once on
the Tizen 5.0 TV emulator. There, AVPlay loads as far ahead with either
once it plays, so the short buffer is a risk only soon after a start, a
seek or a stall. AVPlay takes the amount only between `open` and
`prepareAsync`, so what a stall teaches is for the next video: after two
within 5 minutes, videos wait for AVPlay's own amount again for 24 hours.
That is kept for each server address and connection (Wi-Fi or Ethernet,
from Samsung's Network API), files and streams apart, as a stream can wait
for the server to convert it. Turning the setting off forgets it. Live
channels always use 4 s, as they come as they air. `<video>` has no such
setting. The native app sets its own buffer
([below](#the-native-samsung-app)) and has no need of this one.

Music plays a file as it is through `<audio>`, which on Tizen 5 doesn't
move in a FLAC file whose size it didn't read (above): told a new
`currentTime`, it pauses and plays on where it was, or from 0. A seek in
a file therefore goes up to three steps (`climb` in
`packages/tv/src/player/music.ts`): it moves the element and takes the
seek as made when it lands within 3 s of the place (or played on past
it) within 1.5 s; else it loads the file again from the place (`#t=`)
and waits up to 2.5 s once it can play; else it ends the session and the
server converts the track's audio from the place, for that session only,
so the next track and the next seek ask for the file again. No step
waits more than 3 s, and a newer seek replaces one under way. Which step
worked is remembered for each kind of audio file (`flac`) for 30 days
(`storedAudioSeekMemory`), so later seeks in that kind skip the steps
that failed. A step that ran out of time while the file still loaded (a
slow network) teaches nothing, and the first seek in a kind since the
app started tries a plain move again: one that works forgets the kind. A
seek asked while a track starts, or before the file knows its length,
goes through the same steps. The console logs each step as `[music] seek
ladder`.

## Releases

The app is the `samsung` unit in [RELEASING.md](RELEASING.md); the native
app is `samsung-native` ([Installing a release](#installing-a-release)).
For a store release, keep the author certificate: every store update must be
signed with it.

The web app is released with the other units all the same, so its version
goes up with its changes. Community catalogs such as Apps2Samsung offer an
installed app an update only when the version in its `config.xml` is newer.

### Installing a release of the web app

Pley's releases have the web app's package, `pley-samsung-web-<version>.wgt`,
unsigned: TVs from 2023 take a package only when it is signed with a
certificate that lists the TV, which only its owner can make, and older
ones with their owner's author certificate ([Install](#install)). Signed
with yours, it installs as a package built here does:

```sh
tizen package -t wgt -s <profile> -- pley-samsung-web-<version>.wgt
tizen install -n pley-samsung-web-<version>.wgt -t <target> -- <its folder>
```

The release's build is `bun run tizen --unsigned`
(`apps/tizen/out/pley-unsigned.wgt`): `dist/` zipped, with nothing signed.
Community installers such as Apps2Samsung sign a package with the user's
certificate as they install it.

Store requirements (**Samsung Apps TV Seller Office**): a public seller
launches in the United States only; other countries need a partner
contract. Reviewers need a demo server. Mandatory: launch within 10 s (5 s
ideal), no screen saver during playback, subtitles in sync, a message when
the network drops, Back on the first screen asks before exiting, and the
Exit key always exits
([checklist](https://developer.samsung.com/smarttv/develop/development-checklist/mandatory-features.html)).

## Known limits

- No playback speed.
- No subtitle upload or delete.
- No audiobooks, in this app or the native one: the server gives them no
  audiobook library, nor their books on Home, in search or in history
  ([the apps that have them](guide/watch/music-and-audiobooks.md)).
- No videos from a USB drive in the web app; the native app has them
  ([Videos on a USB drive](#videos-on-a-usb-drive)).
- The native app has no Find subtitles and doesn't work with the TV's Voice
  Guide.

## The native Samsung app

Pley for Samsung TV, native, is the Samsung app rewritten in C# for Tizen
.NET, so its screens are drawn by the TV's own graphics engine (NUI) rather
than a web engine. It runs on Tizen 9 TVs, and is released beside the web
app, which older TVs need. It has the Android TV app's screens, and what the
web app has but for Find subtitles and Voice Guide
([Known limits](#known-limits)):

- **Signing in:** "Choose your server" (servers found on the network, an
  address typed on the TV's keyboard, forgetting a server), then a code and a
  QR code (the server proving itself before a token goes, [Telling servers
  apart](API.md#telling-servers-apart), and saying when the server requires
  two-step sign-in, which the approving phone sets up), and Who's watching?
  with PINs (opened with Switch profile, Back keeps the profile in use and
  goes back to the page).
- **Home:** the hero ([Home](#home)), the server's rows and the rail.
- **Item pages:** the hero and its buttons, seasons and episodes, Extras, Cast
  and More Like This, and the side panels.
- **Library pages:** the chips and panels, the filters by resolution and
  dynamic range among them, the grid with the A to Z jump, Recommended, and
  Collections grouped by category with the Category chip, as
  [Collections](#collections) describes; and the Libraries page.
- **Search:** the field and the TV's keyboard, results in rows in the order
  the server first lists each kind, each with all the server finds, up to 200,
  Live TV's channels in a row before People that play the one chosen, and
  recent searches.
- **Other pages:** people's (the photo, the name and a row per role); the
  rail's Collections, a collection's page with Play and Shuffle, and the
  merged page of a Home row of several libraries' collections; the watch
  history.
- **Playlists:** their covers, a playlist's page with moving and removing
  entries, Rename and Delete, Add to playlist, New playlist and saving a
  library's filters as a smart playlist.
- **Settings:** its categories and their rows, the side panels of choices, the
  web page's address and QR code, signing out, and Appearance's themes and
  accents ([Appearance](#appearance)); and Diagnostics (the TV's facts and
  what it tells the server it plays).
- **Live TV:** its page (the categories and their search, the guide and the
  channels' tiles, a program's details and favorites, and the recordings and a
  recorded show's page) and its live player (changing channel, number keys,
  what's on, the channel list on OK and the controls on OK held, Playback
  details, and why a channel doesn't play).
- **Music:** the artist and album pages (Play, Shuffle, the albums, the tracks
  by disc) and Now Playing (the scrubber, the controls and the queue), with
  the music playing on behind the other pages, driven by the remote's media
  keys from any of them, and pausing for a video. As on Android TV, it pauses
  while the app is hidden (a hidden app gives up the TV's player), and plays
  on from there when the app is back.
- **Discover and requests,** ported from Android TV ([Requests](#requests)):
  the rail's entry and its number, Discover's hero and rows, a title's page
  and Which seasons?, the requests and their actions, Discover's row in
  Search, Request more seasons on a show's page, what is ready to watch
  popping up, and TMDB's credit in Settings → About. Overview opens in a panel
  beside the page, where the TV's dialogs hold four lines.
- **The player:** the stream on the TV's own player, chosen with the TV's
  capabilities, seeking with Left and Right with previews of where to (as
  YouTube's TV app: it waits for OK, and a held key runs faster the longer
  it's held), OK showing the controls, the scrubber with its chapters (Up
  while a seek waits opens them as a row of cards to go to) and the control
  row, and the title for a few seconds as each item begins. It recovers by
  itself from stalls and a server out of reach, and offers Try again when it
  can't play.
- **Subtitles:** text ones in Settings' look (the CAPTIONS key turns them off
  and on), and picture ones (PGS, VobSub, DVB) decoded from the server's
  `.mks` and drawn as the web app draws them (a whole one read in parts by its
  Cues, `Player/PictureRanges.cs`: the pictures from 30 s before the film to 5
  minutes after it once its picture shows, the next as it plays on, those
  around a seek as it lands; one the server is still making, or without Cues,
  read whole), burned in by the server only when it can't make that file.
- **The player's side panels:** Subtitles with Sync and, for text subtitles,
  their look, Audio, Quality, and Info, where the server's speed sits beside
  the TV's network speed: the fastest second of the last ten, from the bytes
  the TV's network received, since Tizen's player doesn't say how fast it
  downloads. Chapters opens the chapters' cards. There is no playback speed:
  Tizen's rate changes the pitch or drops the sound on many TVs.
- **Skip Intro and Skip Credits,** on their own for 8 seconds, then with the
  controls over the scrubber, where Up reaches them, as on Android TV and as
  [Skip Intro and Skip Credits](#skip-intro-and-skip-credits) describes.
- **Up Next:** the next episode, or the next in a playlist or collection, at
  credits that run to the end of the file, else at its end, as
  [Up Next](#up-next) describes.

Back on its first screen asks "Exit Pley?".

Tizen's player prepares an HLS stream from its first segment and ignores
`EXT-X-START`, so a film resumed part-way had it fetch the film's start,
and the server make the stream there, before seeking to where it resumed.
A film resumed 10 s or more in is given its playlists by the app instead,
from the TV's loopback, its media playlist beginning at the segment the
film resumes in and naming every segment by the server's own address: the
player prepares there, a second or two before the resume point, with no
seek, and the video still comes straight from the server. Only the
server's own addresses are asked for through it, so another program on the
TV can't use it to reach another host. The app asks the
server for both playlists as soon as it has the stream, while the TV's
player is still being set up: the server takes a third of a second for
the first. The player then
counts from that segment, which the engine adds back to every position,
seek and duration; a seek before it starts a session there, as any new
stream starts, under its black cover.
The player's calls that hold their caller (making it and giving it its
source, its position, its prepare, a seek, its streams' details) are made
off the UI thread, one at a time, so the screen and its spinner keep
moving while a film opens; those bound to the window (its display, the
picture's region, starting it, letting it go) stay on it.
Tizen's player says neither when its first picture is out nor when it
waits for data, only where it is, so the engine reads its position again
and again and `Player/PlaybackWatch.cs` decides: waiting from its prepare
until the picture moves, after a seek until it moves on from where it
landed (a little off where it was sent), and when it stands still 1.5 s
while it should play; it puts the position on the film's timeline too.
The engine says it is prepared apart (`Opened`), for the audio chosen to
be switched to before it plays.
To a file of a kind it doesn't know (an old AVI with MPEG-4 video, a file
that is no video), Tizen's player answers a number outside its documented
errors: said as the file opens, the server converts the file, once, as for
one the player says it doesn't support (`EngineError.OfTizen`).

A channel starts as on Android: its `stream.ts` (the provider's MPEG-TS,
from its last keyframe) is read while the server says what the channel is
and what it makes of it, and plays when that is the channel as it is, or
with sound every Samsung TV decodes itself (AC3, E-AC3, MP2), which the
server converts for other players; otherwise, or when it fails, the
channel's HLS. A channel the server would convert plays from `stream.ts`
too when the TV decodes it as the provider sends it, and the server makes
no transcode of it: video that a decoder in the TV's report
takes at its bit depth (8 when the server doesn't say), size and frame
rate (the report a film's direct play goes by, `Player/TizenCaps.cs`), and
sound the TV decodes or passes to the receiver. Only what the TV's player
reads out of MPEG-TS counts (H.264, HEVC and MPEG-2 video; AAC, AC3,
E-AC3, MP2 and MP3 sound), so an AV1 channel stays with its HLS though the
TV plays AV1 files, and interlaced video stays with the server while its
Deinterlace setting is on. The rule is
`LiveRules.PlaysAsSent`, as Android's `playsAsSent`. The TV's
player can't send the `Authorization` header `stream.ts` needs, and the
server takes an app's token nowhere else, so the app reads it with its
token and hands it on to the player as it comes, on the TV's loopback
address under a random path that lasts one channel (`Net/StreamRelay.cs`).
Live channels start once 0.5 s is buffered, 1.5 s after a stall, as on
Android; films start once 0.5 s is buffered from a server at home and 1 s
from elsewhere, a film resumed part-way (its playlists trimmed) once 1.5 s
is, as its 4K remux ran dry within a second on less. Tizen's player waits
for its buffer after every seek too, not only after a stall, so films wait
for 0.5 s there, where Android waits 1.5 s or 2 s after a stall: a seek
took 2 s, now under one. A film asks the server for its stream before its player
screen is made, which takes the UI thread half a second the first time.

The live player's controls (OK held) have Info, the film player's button
by name and icon, last as there: after the channel list and the favorite,
as on Android TV. It opens Playback details in the film player's Info
panel, under the same title and headings. How it plays says the way in a
film's words (Direct play from `stream.ts`; from its HLS, Direct stream
when the server sends the video as it is, with "Audio transcoding" after
it when it converts the sound, else Transcoding), why it isn't Direct play
when the server's plan and the TV's report say, in a sentence
(**Interlaced video is made progressive.**, **This device doesn't play
HEVC 10-bit video.**, **This device doesn't play DTS audio.**), the
provider's video, audio and bitrate with what the server makes of them,
the encoder of a transcode and the TV's network speed. A channel has no
file or tracks to list, so its Video and Audio lines say what a film's
sections of those names do ("HEVC 10-bit · 3840×2160 · 50 fps → H.264
1080p", "EAC3 5.1 → AAC 2.0"). The video's bit depth is written only above
8, in its line and in the reason, and a transcode's size by a film's name
for it ("4K", "1080p").
This TV has a film's lines: what the TV's player says it decodes, the
channel's stalls and the time to its first picture. A line
whose value isn't known is left out, and Tizen's player doesn't say how
far it has loaded. While the panel shows, the plan is
asked again 2.5 s after each answer, for the provider's bitrate as it is
now; asking starts no transcode. A channel that stops closes the panel for
its card. The bar over the picture says the way too, in the film player's
badge beside Live, as on Android TV: from the plan the player asked for as
it tuned, with nothing more asked of the server, so a channel on HLS whose
plan isn't known has no badge until Playback details have asked for it.

**Settings → Playback details** keeps Android TV's compact readout over a
film or a channel, at the top left, while nothing else is over the picture:
the controls, a panel or the channel list, Up Next, and a film's title as it
begins. It says the way, then a film's video, what it is converted to, its
sound, subtitles and bitrate, or a channel's Video, Audio, Bitrate and
Encoder lines, then the TV's network speed. It is read once a second, and
the server is asked for the details only while it or the Info panel shows.

Someone taking over a channel's connection (the server's
`live_taken_over`) stops it at once, as on Android TV: the card says "Live
TV stopped" with the server's words, Watch again first and focused. The
card stays when the app is hidden and shown again; nothing is tuned until
Watch again. When every connection is in use, one a recording holds says
Recording, with who else watches it, and is never offered to be taken over.

Live TV's Recordings tab, there while the profile sees recordings, lists
them and plays them in the app's player, resuming where they were
stopped: Recently recorded, Shows and Films, each a row of wide tiles as
Home's rows are. A show opens its own page, its episodes in a row,
newest first; the page closes once the last of them is deleted. The tab
is never the view kept: Live TV opens on Guide or Channels, as left, and
goes back there when the last recording goes.
With recordings and no channels, Live TV is in the rail all the same and
opens on Recordings alone, asking for no channels or guide. Recording,
keeping and deleting are done in the web app. Which recordings show, in
which rows, and when Live TV shows are pinned by
`packages/tv/test/fixtures/recordings.json`, as in the other apps.

The remote on the profile's other devices is obeyed as by the web app
([Remote control](#remote-control)) and Android TV's players: the player,
the music behind the other pages and the live player say what they obey
(`controls`) and that they play on a TV (`device_kind: "tv"`, on the
`stream.ts` it reads too), act only on their own session, and report each
change at once; a film or music told to play or pause as it already is
says so again. The player changes the audio and subtitles as its Audio
and Subtitles panels do, and the quality (`quality`) as its Quality panel
does, the pick kept for the next titles as the panel's is: a quality that
plays something else starts a new session, which reports as it begins,
and Original from Automatic, or the quality picked already, reports at
once. Every report of it says which tracks play and which quality is
picked (`quality`, by id: `auto`, `original`, `8m`…). A file on a drive
has no Quality menu, and lists no `quality`. The
remote's next and previous on Live TV go through the
channels as channel up and down do. Live TV stopped from another device or
by an administrator (`session_stopped`) shows the same card, saying who
stopped it and, on a line of its own, their message, as on Android TV. The
rule is `Player/Remote.cs`, pinned by the same fixtures as the web app's.
As on Android TV, a command shows no controls: what it changed is a toast
for 2 s at the player's top right, as the CAPTIONS key's, in the Samsung
app's words ([Remote control](#remote-control)); one that changes nothing
says nothing, and the remote's pause keeps no controls up until a key on
the TV makes it the person's own.
Casts play as on the web app ([Remote control](#remote-control)), taken
while the rail's pages or a player show: what a remote sends takes the
place of the player showing once that one has let go of the TV's player,
with "Playing from …" at the player's top right, or over Now Playing as
the pages' toasts show, at their foot. A movie or an episode sent with
the tracks picked on the remote's page (`audio_index`, `subtitle_index`,
`-1` for none) plays with them, for that play only and without saving
them; a track its file doesn't have (another version's) leaves the choice
to the profile's, and the quality stays the TV's own. A channel opens the
live player on it, as Watch on that channel does, with channel up and
down going through All channels. A music playlist plays as the
music's queue, where the playlist page's own Play opens its first entry's
album, as Android TV's does. A cast from another profile's remote closes
the player, switches to that profile as the web app does (the player's
and the music's reports share one queue, which the switch waits up to
5 s for), and plays over the new profile's Home. The rules are
`Player/Cast.cs`.

| | |
|---|---|
| Folder | `apps/tizen-native` |
| Package | Tizen .NET app (`.tpk`, id `app.pley.tizen`), named "Pley (native)" on the TV |
| Screens | NUI, Samsung's C# toolkit on its DALi engine |
| Oldest TV | Tizen 9 |

### Language

The native app is in English, French, Spanish, German, Polish, Turkish, Chinese, Japanese and Korean, in the language
[API.md](API.md#language) describes: the account's, else the one picked on
this TV, else the TV's own when Pley has it, else the server's, else
English (`packages/tv/test/fixtures/language.json` pins the order for both
Samsung apps). Simplified and Traditional Chinese are separate languages:
`zh-Hans` or plain `zh` picks 简体中文, `zh-Hant` or a `zh-TW`, `zh-HK` or
`zh-MO` tag picks 繁體中文. The app ships Roboto with its Latin and Latin
Extended letters in one file a weight (`shared/res/fonts`, made by
`scripts/fonts.py`), so Polish's ą, ę, ł, ś and ż and Turkish's ğ, ı, İ and ş are
drawn in Roboto like the rest; Chinese, Japanese and Korean are drawn in the TV's own
fonts.

Choose your server and typing an address have a small globe at the bottom
right, the sign-in code at the top right on the logo's line, as the web
Samsung app has it (`ButtonKind.Small`: 32 tall, no fill until focused),
naming the language shown by its two letters ("FR"), or 简 or 繁 for Chinese; Down or Up reaches it. OK opens a side
panel: "Automatic (English)" (the TV's language where Pley has it, else
the server's, else English), then English, Français, Español, Deutsch,
Polski, Türkçe, 简体中文, 繁體中文, 日本語 and 한국어, the choice in force checked. A choice shows at once, the screen drawn again in
it with the globe focused and an address being typed kept, and is kept in
the TV's preferences (`pley.deviceLanguage`); Automatic forgets it. Signed
in, an account's own language comes first, and its Automatic is this
choice. The last language shown is kept on the TV, so the next start shows
it before the server answers, rather than the TV's for a moment; when the
account's or the server's turns out to be another, the app changes to it.
The pages are drawn again where they were, Settings on the row that had
focus; a film or a channel keeps its words until it closes. The server
list and the sign-in code are drawn again too, the code unchanged, while
Who's watching? and the moment after a code is approved keep theirs until
the next page, which the profile brings its own language to.

Settings → Profile → Language lists "Automatic (Français)" (the one picked
with the globe, else the TV's language, else the server's), then English,
Français, Español, Deutsch, Polski, Türkçe, 简体中文, 繁體中文, 日本語 and 한국어, each in itself. Choosing
one sends `PUT /api/me/language`, and the app shows it once the server has
it. A Pley from before languages keeps no account's language (its
`GET /api/server` names none, and the route answers 404 or 405): there the
row is this TV's, as the globe picks it, with Automatic the TV's own
language, and a choice shows at once and is kept in the TV's preferences
(`pley.deviceLanguage`), as the Android app has it. Requests carry
`Accept-Language` with the language shown, so what the
server writes itself (Home's rows) comes in it. Numbers follow the
language, in the TV's region format when the TV is in that language.
Words drawn in capitals (Home's banner label, Live TV's badges and the
guide's headings) and a message's first letter take the language shown's
capitals (`Strings.Capitals`), so Turkish's i is İ; codes, codecs,
addresses and file extensions are cased and compared without a culture,
as the app runs in the language shown's. A message made a sentence ends in
"。" after Chinese or Japanese writing and in "." after the rest.

Settings → Profile has Date format and Time format right after Language,
kept in the TV's preferences (`pley.settings`) rather than with the account.
Each opens a side panel of its choices, each written as today's date or the
time now: Automatic, 5 Dec 2026, Dec 5, 2026, 05.12.2026, 05/12/2026,
12/05/2026 and 2026-12-05; Automatic, 24-hour and 12-hour. Automatic takes
the server's Date format and Time format when an administrator set them
(`GET /api/server`'s `date_format` and `time_format`), and its example in the
panel is written in them; the app keeps them per server in the TV's
preferences (`pley.serverDateFormat`, `pley.serverTimeFormat`), so a start
before the server answers writes the same way. Where the server has none,
Automatic writes a date as the language shown does, except English, whose
order is the TV's region's (`SystemSettings.LocaleCountry`, else the region
of its language), and keeps the TV's own 12- or 24-hour clock
(`SystemSettings.LocaleTimeFormat24HourEnabled`, else the language's).
Chinese writes the month first in every form ("11月 4", "周六 11月 1"), as
item pages do; Turkish writes the weekday last ("1 Kas Cmt") and its 12-hour
mark first ("ÖS 9:05"), and Japanese the year first with its counters
("2026年11月1日", "11月1日(土)") and its 12-hour mark before the time
("午後9:05", noon "午後0:00"); Korean writes the year first ("2026년 11월 1일"), the
weekday after the day ("11월 1일 (토)"), the month as its number in the
formats that name it ("1 11월 2026") and its 12-hour mark first ("오후 9:05"),
as Android does. Korean's 오전 and 오후 are its catalog's `format.clock`,
since ICU gives .NET "AM" and "PM" for Korean on some systems; the other
languages' catalogs give the time alone, and their marks are .NET's. A
choice shows at once, the pages drawn again as for another language, and
so does a change to the server's formats or the TV's region
or clock. Item pages' release dates, requests' days and times, Live TV's
guide days and times and the player's clock follow them. The rule is Core's `DateFormats`, and its
tests read the fixture every app shares
([Dates and times](#dates-and-times)).

The words are in `src/Pley.Tv.Core/Locales/<language>/<area>.json`, a file
per area of the app, in the format of the server's and the web app's
catalogs (i18next's: nested keys, `{{name}}` for values, `_one`, `_few`,
`_many` and `_other` for counts), built into the Core library and read with
`Strings` (`Strings.T("signin.servers.title")`, `Strings.Count(key, n)`).
JSON rather than .NET's resx: the same files and format as the rest of
Pley, so the web app's words carry over as they are, plurals by CLDR's
rules, which resx has no form for (Chinese, Japanese and Korean have only `other`; Polish has
`one`, `few`, `many` and `other`), and no satellite assemblies to package.
A word a language lacks shows in English. The Core's tests hold every
language to English's keys, its own plural forms and the same values,
French, Spanish, German, Polish, Turkish, Japanese and Korean to their punctuation.

### Appearance

Settings → Appearance shows the theme and the accent this TV draws in
([THEMES.md](THEMES.md)); its Theme and Accent rows open the picker, with
focus on the theme or the accent shown. The nine themes come first, five
to a row, each a small Pley in its colors with its name and caption, then
Default (the theme's own) and the six accents, each with its swatch in the
theme shown. The pick shown has the accent's edge and a check. OK shows a
pick at once: every page is drawn again where it was, in the new colors,
the picker with focus on what was picked, and Settings under it back on
the row that opened it. The pages are made again rather than recolored:
NUI keeps each view's colors as it is made, and every view following the
theme would cost each of them as it draws. The pick is kept on the TV
for each profile (pley.theme.<server>.<id>, pley.accent.<server>.<id>
in its preferences) and never sent to the server: inside a profile, its
own shows, Midnight in its own accent where it picked none on this TV,
and switching profile switches to its pick at once. Outside a profile
(Choose your server, signing in, Who's watching? with its PIN and
approval) the app is in Midnight in its own accent, and the profile's
pick comes back with its pages. A start with the profile saved draws its
first page in its pick; one that doesn't know who is watching yet starts
in Midnight. An id the app doesn't know shows as Midnight, or the theme's
own accent.

The colors come from packages/themes/themes.json, built into the Core
library as it is (src/Pley.Tv.Core/Ui/Themes.cs); the app's colors by
what they are for (PleyPalette, which the screens read through
PleyColors) are each a token of it, or a token at a set strength for a
wash, made once per pick. ThemeTests holds every one to the file in
every theme under every accent. In a light theme the players, their
panels and what they draw over the video take the theme's dark twin's
colors, with the same accent. The logo on the sign-in screens is drawn in
the theme's colors: the app writes it as an SVG file with them into its
cache, one file per set of colors, as NUI draws a vector from a file.

The themes' backdrops (Twilight's sunset, Moonlight's moon, Nightshade's
light, Sunshine's bubbles and rainbow sidebar) aren't drawn: the pages are
the theme's plain page color. The pages fade their pictures into that
color with gradients drawn over them (NUI has no mask for a picture), so a
glow behind them would show its edges where a picture ends.

### How it is built

- It is a port of the Android TV app: its screens, its words and its rules
  (sign-in, servers, the API client, the rail, tiles). The web TV app
  (`packages/tv`) is itself a port of the Android one.
- `src/Pley.Tv.Core` is the logic without Tizen (.NET Standard 2.0). It
  runs on any computer, so its tests need no TV; they include the Android
  app's tests for the same rules.
- `src/Pley.Tv.Tizen` is the app: NUI screens on the Core, the TV's player,
  remote keys and keyboard, and packaging.
- The picture subtitle decoders (`src/Pley.Tv.Core/Subtitles/Pictures`)
  are `packages/picture-subtitles` in C#, with its tests. Each bitmap's
  RGBA bytes become a NUI texture (`PixelData`), shown by an image scaled
  from the subtitle plane to the screen.
- The Core's tests also run the fixtures in `packages/tv/test/fixtures`,
  inputs with the answers `packages/tv` gives, so the two Samsung apps
  answer the same questions the same way: `profiles.json` pins "Who's
  watching?", which profile is current and locked, what choosing one
  leads to, where each refusal of a PIN leaves the screen, and the first
  screen a start opens (with Always start as, the PIN pad of the profile
  the TV was left on when it has one); `rail.json` pins the rail's
  entries (up to six libraries, then Libraries; nothing left out for
  Live TV or Now Playing) and how far they scroll for the entry focus is
  on; `requests.json` pins where a Discover poster opens; `featured.json`
  pins which titles Home's hero features, and in what order; `language.json`
  pins which language shows, and that a server naming any language, even
  one the app doesn't have, keeps an account's; `markers.json` pins which
  credits bring Up Next; `skip-shown.json` pins when Skip shows (8 s on
  its own from entering a segment or from Up Next's card going, then only
  with the controls); `countdown-fill.json` pins how far the sweep across
  Up Next's Play now reaches between the countdown's seconds, and its
  steps with Reduce motion. Where the Android app is stricter (a
  token answer without `token_type`, a device code without `expires_in`),
  the native app follows it, and its test says which fixture case it
  answers differently.

### Setting up

On the computer:

1. The **.NET 8 SDK**. The build fetches Tizen .NET's own build tools
   (`Tizen.NET.Sdk`) from NuGet by itself.
2. The **Tizen SDK 10.0** ([Commands](#commands)), for its CLI (`tizen`,
   `sdb`) and Certificate Manager; `TIZEN_STUDIO` names its folder when
   it isn't on the PATH. In its Package Manager, under Extension SDK,
   install **Samsung Certificate Extension**.

For each TV:

1. [Developer mode](guide/apps/samsung.md#turn-on-developer-mode), with the
   computer's address.
2. **Its DUID**, which the certificate lists: `duid` in
   `http://<TV address>:8001/api/v2/`, or Certificate Manager reads it
   from a TV connected with `sdb connect <TV address>`.
3. **A certificate that lists it.** In Certificate Manager, `+`, Samsung,
   TV: an author certificate (keep its password, and reuse it for later
   profiles), then a distributor certificate with privilege Public and
   the DUIDs of every TV the package is for. The profile's name is
   `PLEY_TIZEN_PROFILE` when packaging. A TV added later takes a new
   profile with the same author certificate and a distributor certificate
   listing all the DUIDs, and a package signed again with it.
4. **Its permit,** once per TV and certificate:
   `tizen install-permit -t <target>`, with the target `sdb devices`
   names.

### Building and installing

```sh
dotnet test apps/tizen-native/test/Pley.Tv.Core.Tests   # the Core's tests
PLEY_TIZEN_PROFILE=<profile> bun run tizen-native        # apps/tizen-native/out/pley-tizen.tpk, signed
tizen install -n pley-tizen.tpk -t <target> -- apps/tizen-native/out
tizen run -p app.pley.tizen -t <target>
bun scripts/check-nuget-licenses.mjs                     # the licenses of the packages it ships with, and NOTICES.txt
```

`tizen run` brings the app to the front when it is running already; an
install ends it, so installing again starts it afresh. It is named
"Pley (native)" among the TV's apps.

### Installing a release

Pley's releases have the app's package, `pley-samsung-native-<version>.tpk`,
as the .NET SDK builds it: signed with Tizen's default certificate, which
no TV takes. Signed again with a certificate that lists the TV
([Setting up](#setting-up)), it installs as a package built here does,
with the Tizen SDK and no .NET SDK:

```sh
tizen package -t tpk -s <profile> -- pley-samsung-native-<version>.tpk
tizen install -n pley-samsung-native-<version>.tpk -t <target> -- <its folder>
```

The release's build is `bun run tizen-native --unsigned`
(`apps/tizen-native/out/pley-tizen-unsigned.tpk`). A .tpk is how Tizen
installs a .NET app; a .wgt holds a web app, as the web Samsung app's does.

### Profiling

A profiling build measures the app on a TV: what happens when (startup,
pages drawn, the player, Live TV's guide), each time the UI thread is held
for more than 66 ms and what came before it, pictures, memory every 5
seconds, and the frame rate, which also shows over the screen's top right.
It keeps its last marks in the app's data folder, so the marks before a
crash are sent at the next start. Its marks go as lines to a listener on a
computer the TV reaches:

```sh
node apps/tizen-native/scripts/metrics.mjs     # writes apps/tizen-native/out/metrics.log, prints its address
PLEY_TIZEN_METRICS=http://<computer>:7531 bun run tizen-native
```

While the listener runs, the same script drives the app from the computer.
The app asks it for something to do, and the listener holds the ask until
it has a command, so a command reaches the TV at once: a screenshot of its
window, saved in `apps/tizen-native/out` (the video's plane comes out
black), or the remote's keys, pressed 300 ms apart. `--tv` picks the TV
whose model name holds the text given.

```sh
node apps/tizen-native/scripts/metrics.mjs shot                 # prints the screenshot's path
node apps/tizen-native/scripts/metrics.mjs keys Left Down OK    # Up, Down, Left, Right, OK, Back, Menu
node apps/tizen-native/scripts/metrics.mjs --tv <model> shot
```

An animation takes the TV longer to capture than it lasts, so `record`
slows the animations that allow it (those whose code calls
`Profile.Slowed`: the rail, and Home's tiles, rows and hero) as many times
as it says, presses the keys given, and catches an area of the window, in
its pixels, as JPEGs one after another for as long as it says. The frames
are saved in `apps/tizen-native/out/rec-<time>-<model>`, each named with
when it was caught at the animation's own speed; at 20 times slower, a
frame comes every 3 ms of it for half the screen, every 6 for all of it.

```sh
node apps/tizen-native/scripts/metrics.mjs record 20 6000 0,0,960,1080 Right   # 20× slower, 6 s, the left half
```

While a video streams, it marks the network once a second, off the UI
thread: what each interface received, TCP's segments and retransmissions,
the Wi-Fi driver's signal and discards, the access point's signal, link
rate and band, the bytes waiting unread in the TV's sockets (many: the
player reads slowly; none: the network brings slowly) and the player's
buffering. `speed`, with the video paused, has the TV fetch the stream's
next segments itself, one at a time as the player does, then the last one
again (ready on the server, so the network alone), then four at once, and
marks how long each took to start and how fast it came.
`wifi` marks the access point the TV is joined to (by the end of its
BSSID, which tells a mesh network's nodes apart; not the network's name)
and those of the same network in the TV's last scan, with their signal,
band and rate; `wifi scan` scans first (the
profiling build alone has `network.set` for it), as Tizen lists a network
once in an ordinary scan, however many access points it has.
`trace on` keeps the trace going between videos, as a film opens and
closes, with the app's memory and how busy the TV's CPUs are, until
`trace off`. `buffer 1000` and `rebuffer 2000` have the next film wait
for that much video before it plays from where it resumed, and after a
stall or a seek (`buffer 0`, `rebuffer 0`: as the app has it); `trim off`
has the next film resumed part-way given its playlists whole, as before
the app trimmed them (`trim on` again). The trace
marks each seek's time until the picture moves again, the engine's status
as it changes and the player screen's spinner as it shows and goes.

```sh
node apps/tizen-native/scripts/metrics.mjs --tv <model> speed
node apps/tizen-native/scripts/metrics.mjs --tv <model> wifi
```

A build without `PLEY_TIZEN_METRICS` has none of this: the calls of
`Kit/Profile.cs`, the code behind them (the listener, screenshots, keys,
the watchdog and sampler) and Core's marks are left out when it is compiled.

### Videos on a USB drive

While a drive is plugged into the TV, the rail ends with **USB drive**,
after every other entry; the rail's entries scroll when they don't all
fit, the focused entry fourth from the top, as Android TV's do. The drive's page lists the drive's folders, then
the videos the TV's player opens (MKV, MP4,
M4V, MOV, TS, M2TS, MTS, WebM, AVI, MPG, MPEG), sorted as a person sorts names;
hidden files and what Windows and macOS leave on a drive aren't shown. A
folder opens over the one before, with ".." first to go back up. The
page's title is the drive's make and model as it reports them ("Kingston
DataTraveler 3.0"), or USB drive when it says nothing; the name given to
the drive isn't to be read, since an app may not open the device. At the
drive's top, the line under the title says "/" and how full the drive is;
in a folder, its path ("/Films/2019"). An empty folder says so in the
middle of the page, under a folder icon, and keeps focus there, so the
rail stays closed; Left opens it.

A video plays in Pley's player as it is, with no server
(`Local/LocalPlayerSource.cs`), so seeking, the panels and the subtitles'
look are the same; what only a server does isn't there:
converting, seek previews, the next episode. Android TV and Fire TV have
the same page ([ANDROID.md](ANDROID.md#videos-on-a-usb-drive)), with
Media3 reading the file, and without M2TS.

- **Tracks and chapters** come from the file's head: an MKV's Info, Tracks
  and Chapters (`MatroskaHead`), an MP4's movie box (`Mp4Head`). The audio
  it starts with is the default track the TV decodes, else the first it
  decodes (TrueHD and DTS don't play).
- **HDR** is read from the head (Matroska's Color and Dolby Vision
  configuration, MP4's `colr` and `dvcC`) and from the first HEVC frames
  (`HevcFrames`): HDR10's mastering display, HLG's transfer, HDR10+'s
  metadata and Dolby Vision's RPU, which many files' heads leave out.
  Dolby Vision plays as its HDR10 base layer, profile 7 too: there is no
  server to convert it.
- **Subtitles**: the `.srt` and `.vtt` files beside the video
  (`Film.en.forced.srt`; 2 MB at most, in the encodings the Android app
  reads, `LocalFolder.Decode`), and an MKV's own tracks, read block by
  block through its Cues (`MatroskaSubtitles`): text as WebVTT, pictures
  handed to the decoder as they are. A track still being read is asked for
  again after 1 s, then 2, then every 4 s, and at once after a seek. An
  MKV without Cues for them (FFmpeg writes them for video alone) shows
  only the files beside it.
- **Where it stopped** is kept on the TV; past 95 % it was watched.
- **The TV's player** opens the file at its path. Its buffering is left as
  the TV has it: read or set for a file, the player said Playing and stood
  at 0. A file whose picture never starts says so after 12 s.
- **Thumbnails can't be made on the TV**: frames taken out of a file decode
  in software (15 to 20 s each, 4K not at all), and the player's frame
  capture isn't on Samsung TVs (`multimedia.raw_video`).

### On the TV

- **60 frames a second** is the most an app's screens get, also on panels
  sold as 120 Hz, which reach 120 from HDMI sources. On a 2023 set with
  Tizen 9, DALi updates the screens 60 times a second even with its own
  limit lifted (`DALI_DISABLE_VSYNC_RENDER`,
  `NUIApplication.SetMaximumRenderFrameRate`), and Samsung's cloud gaming
  specification says 60 too. It draws nothing while nothing moves.
- **Packages the TV has itself** (`System.Text.Json` and the rest of .NET)
  are loaded from the TV, whatever version the app carries, so the app must
  ask for one no newer than the TV's: a newer one fails to load
  (`FileLoadException`).
- **NUI objects the app doesn't dispose are freed on the UI thread.** A
  view, animation, timer or picture that .NET collects goes into NUI's
  dispose queue, and the UI thread frees all those collected together just
  after, in no set order. A mistake there closes the app natively, with no
  .NET exception to catch, so the app keeps to three rules:
  - An animation or timer that runs is held until it ends
    (`Kit/Held.cs`, the player's timers): collected while it ran, the TV
    called into it later.
  - A callback NUI calls from native code (a frame callback) is held in a
    field for as long as NUI has it.
  - A view's `Dispose(DisposeTypes)` calls into another NUI object (stops
    an animation or a timer, hides or removes a child) only when the app
    disposes it, `type == DisposeTypes.Explicit`: from the queue, that
    object may have been freed first. `DisposeRulesTests` holds every
    override to this.

## References

- Samsung:
  [AVPlay guide](https://developer.samsung.com/smarttv/develop/guides/multimedia/media-playback/using-avplay.html),
  [AVPlay API](https://developer.samsung.com/smarttv/develop/api-references/samsung-product-api-references/avplay-api.html),
  [web engine](https://developer.samsung.com/smarttv/develop/specifications/web-engine-specifications.html),
  [CORS](https://github.com/Samsung/tizen-docs/blob/master/docs/application/web/guides/w3c/security/cors.md),
  [certificates](https://developer.samsung.com/smarttv/develop/getting-started/setting-up-sdk/creating-certificates.html),
  [TV device setup](https://developer.samsung.com/smarttv/develop/getting-started/using-sdk/tv-device.html),
  [Return and Exit](https://developer.samsung.com/smarttv/develop/guides/fundamentals/terminating-applications.html).
- Field reports:
  [jellyfin-tizen #222](https://github.com/jellyfin/jellyfin-tizen/issues/222),
  [CE Pro on HDR10+](https://www.cepro.com/news/samsung_amazon_hdr10/2495/),
  [BGR on Dolby Vision](https://www.bgr.com/2260222/why-samsung-tv-doesnt-support-dolby-vision/).
