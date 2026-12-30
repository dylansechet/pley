# Pley for Kodi

A Kodi add-on, `plugin.video.pley`, for Kodi 20 (Nexus) and newer on every
platform Kodi runs on: Windows, macOS, Linux, LibreELEC, CoreELEC and
Android TV boxes. It shows Pley's own screens, laid out like the
[Android TV app](ANDROID.md), and plays with Kodi's own player: files as
they are whenever Kodi can, the server's conversion otherwise. No add-on
repository carries it yet.

The add-on is GPL-2.0-or-later, as Kodi is, and talks to the server only
over HTTP ([LICENSING.md](../LICENSING.md)). It is in
`apps/kodi/plugin.video.pley`, its tests in `apps/kodi/tests`.

This page is for working on the add-on. To install and use it, see
[Pley in Kodi](guide/apps/kodi.md).

- [Install](#install)
- [Using it](#using-it)
- [Building and testing](#building-and-testing)
- [Releases](#releases)
- [Known limits](#known-limits)

## Install

Use the zip attached to a Kodi release (`plugin.video.pley-<version>.zip`),
or pack one yourself:

```sh
python apps/kodi/package.py        # dist/plugin.video.pley-<version>.zip
```

[Pley in Kodi](guide/apps/kodi.md#install) has the steps to install the
zip. Nothing checks for updates: install a newer zip the same way, over the
add-on.

## Using it

Two settings screens come up below. "Kodi's Settings" is Kodi's own; "the
add-on's settings" is the screen Settings opens in Pley's rail.

### Signing in

1. Open the add-on and choose a server. Servers on the local network answer
   a broadcast; you can also type an address (`192.168.1.5`,
   `nas.local:7539`, `https://pley.example.com`). An address typed without
   `https://` is `http`, on port 7539 unless it names another.
2. Kodi shows a code and a QR code. Enter the code on the server's `/link`
   page from a phone or computer that is signed in. A code that expires
   isn't replaced: sign in again for a new one.

- The add-on signs in only with a code, and gets a viewer's rights
  (`library play playlists profiles`), and `requests approvals` where the
  server lists them in `scopes_supported` (ask for movies and shows; decide
  on them, on an administrator's account). A sign-in from before is
  offered Sign in again where it would help ([Requests](#requests)).
- When the server requires two-step sign-in, the screen with the code says
  so under its notes. Someone who doesn't use it yet sets it up on the
  phone or computer where they approve the code.
- Kodi starts as the profile it was left on, straight into Home, when that
  profile has no PIN. In a household of more than one profile it asks
  "Who's watching?" each time it starts when that profile has one, and
  going on as it asks the PIN, as the other TVs do; a profile with a PIN
  shows a lock.
  A PIN is typed in Kodi's number dialog and never kept. A wrong one, or
  too many, asks again with the reason in the dialog's heading, the only
  line the dialog has; a PIN locked after too many wrong tries is said on
  the screen.
- The same server found at another address must be signed in to again,
  since anything on the network can answer the broadcast.
- Before its token goes to the server's address, the add-on has the server
  prove it is the one signed in to, at that address
  ([API.md](API.md#telling-servers-apart)): for the access token, a proof
  made within the half hour on the same network (Kodi's address changing,
  its waking from sleep, or a request there that got no answer asks for a
  new one); for the refresh token, a profile's PIN and signing out, one
  made then. What can't prove itself gets no token: Pley says another
  device answers at the server's address.
- Switch profile, Sign out and Choose a server are in the profile's menu
  (the rail's avatar) and in the add-on's settings.

### Screens

- **The rail:** the profile, Search, Home, Live TV (where the server has
  channels or recordings), the first five libraries, Playlists, Collections and
  Settings. With more libraries, Libraries takes Collections' place. Its
  entries keep fixed places, nine of them over Settings at the other TV
  apps' size, so beside Live TV it lists four libraries.
- **Home** opens on its rows, as on Android TV: focus on the first tile,
  and over the rows an info block about the tile focus rests on, with its
  backdrop. Back goes to the rail. In the add-on's settings, Screens → Home
  banner puts Android TV's banner over them: the newest movies and shows not
  yet watched that have a backdrop, a library's at a time, then My List's
  (the newest watched ones once everything has been), and in every third place
  one of the movie and show libraries' Top Rated not yet watched, the same
  ones all day (the first two places are always the newest). Over each
  title is why it is there ("New in Movies", "Top rated in Shows", "On
  your list"), and under it Play (or Resume), From start, Info and My List
  (Mark as watched for anything but a movie or a show). The banner turns
  to the next title every 9 seconds while Pley's window is on top with no
  dialog over it, each key starting the time over. Dashes at the top right,
  one per title, show which is on, its dash longer and filling with its
  time: Up from the buttons reaches them, Left and Right turn to the title
  before or after (round the ends), Select to the next, and Down goes
  back to Play. With nothing to feature, the banner is Continue Watching's
  first and stays. Home follows the setting as it is saved.
- **The profile's menu** has Discover and Your requests where the server
  takes requests; they open in Kodi's lists ([Requests](#requests)).
- **Pictures:** a tile shows its title's gradient with Pley's mark on it
  until its picture covers it; the caption under the tile names it. The
  glyph on the mark's front poster is the title's kind of library: a
  clapperboard for movies, a TV for shows, notes for music, play for the
  rest. Kodi doesn't tell the window whether a picture loads or won't
  come, so the mark is there while one loads too, where the other apps
  show the gradient alone.
- **The menu key** on a tile: mark watched, My List, add to a playlist,
  remove from Continue Watching, go to the show. In a playlist it also
  moves and removes entries.
- **A library's Library tab** sorts as on the other apps (Bitrate and
  Your rating too; shows have no Duration, music only Title, Date added,
  Your rating and Last played) and filters by what is watched, genre,
  year, resolution and dynamic range. Resolution and Dynamic range are in
  the Filter menu after Year where the library's titles differ in them,
  and the Filter chip says what is chosen ("4K · DV"): the chip
  row has no room for a chip each. Sorted by bitrate, the line under each
  poster is its bitrate and size ("42 Mbps · 23.4 GB"); sorted by bitrate
  or filtered by resolution or dynamic range, posters show "4K" and their
  dynamic range ("DV", "HDR+", "HDR", "HLG"). The tab a library was
  left on is kept; its sort and filters start afresh each time it opens.
- **A library's Collections tab** groups its collections by category, a
  row each, in the order administrators chose, Other included; with one
  group they are a grid, and with more than the window's ten rows one
  grid by title. The Category chip shows one category's. A collection's
  page says its category under its name, unless it is Other. In Kodi's
  lists each category is a folder. A server from before categories (its
  `GET /api/collection-categories` answers 404) shows them in one grid.
- **A [mixed library](guide/libraries.md#mix-movies-and-tv-shows)** has an icon of
  its own, counts titles, and calls its Library tab Titles.
- **Rows of collections:** a row's See all opens its collection. On Home,
  a row of collections of one title from several libraries opens them
  together, all their titles, with the libraries they come from under the
  name; in Kodi's lists, Home's row is that folder, with a folder for each
  library's own collection.
- **Managing collections** (categories, a collection's category, which are
  rows on Home and on Recommended, and their order) is on the web and the
  desktop app; the add-on shows the result.
- **Library order** is the profile's, saved for all its devices: Sort
  libraries in the profile's menu, or a library's menu key.
- **Search** asks the server for up to 200 titles, 200 people and 200
  Live TV channels, and shows a row for each kind holding all it found.
  Kodi's lists show every title and channel found.
- **Kodi's lists:** in the add-on's settings, Screens → Screens → "Kodi's
  lists, in this skin's views" shows the add-on as folders in the skin's
  own views. Skin widgets and favorites always get these folders.

### Audio and subtitles

Tracks follow the profile, not Kodi's language settings.

- The server picks the audio and subtitles: the profile's language, the
  choice saved for the show or movie, and what Kodi's audio settings pass
  through. Tracks you change in Kodi's player are saved for every device
  once they have held 2 seconds.
- The defaults are under Audio and subtitles, in the profile's menu and in
  the add-on's settings (Playback).
- In a file played as it is, Kodi draws the file's own subtitles itself,
  PGS, VobSub and DVB included.
- Beside a stream the server makes, text subtitles reach Kodi as WebVTT
  files. PGS reaches it as a `.sup` file, so the video keeps its picture
  and HDR. VobSub and DVB are burned into the stream by the server.
- Kodi's Subtitle offset counts the other way from Pley's other apps:
  +0.3 s shows subtitles earlier.
- **Find subtitles:** in the player, Subtitles → Download lists "pley". It
  searches in the profile's subtitle language (not Kodi's), and the one
  you pick is added on the server and saved as the profile's choice.

The add-on adds no controls to Kodi's player and changes none of Kodi's
settings. Use Kodi's own:

- **Speed:** Play speed in the player's settings (0.8× to 1.5×). Kodi
  offers it only with Kodi's Settings → Player → Videos → Sync playback to
  display on.
- **Audio offset:** the player's audio settings.
- **Subtitle look:** Kodi's Settings → Player → Language.

### Quality

In the add-on's settings, Playback → Quality offers
[the menu](QUALITY.md#the-menu): Original, Automatic (the default), 30 Mbps
4K down to 2 Mbps 480p. Kodi's player has no Pley quality menu, so you
choose before playing, and one setting serves every title: the server
converts a file above it and plays one below it as it is. The remote on
your other devices changes it while a title plays ([Remote
control](#remote-control)), and the title plays again where it was at the
new quality.

Of a title's versions, Kodi plays the one the server chooses for it
([Versions](API.md#versions)): the version that plays best on Kodi and
its screen, of the cut picked last in another app, else of the movie's
default. Kodi has no Version menu. A cast names an audio track only when
it is the same in every version, so it doesn't change the version.

Automatic follows the rules for
[players that go black between streams](QUALITY.md#players-that-go-black-between-streams).
Kodi's part (`autoquality.py`):

- It asks for one size only (no `hls.variants`): Kodi's HLS player keeps
  the first one it takes.
- Waits are `Player.Caching` or a position that doesn't move; delivery is
  JSON-RPC's `cachepercentage`. Kodi reports no dropped frames.
- A conversion's bitrate is lowered in place
  (`PUT /api/playback/{session}/bitrate`). If Kodi's player gives up on the
  original, the title plays again converted, once, from where it was.
- A step down shows as a Kodi notification. Each is kept 30 minutes per
  server in `remembered.json`, and sent to the server's network memory.
- Kodi reads a full buffer only as fast as it plays, so it rarely measures
  a way up; a stream that can't go higher raises where the next title
  starts instead.

### Skip and Up Next

While the video is on screen, Skip intro and Skip credits show as the
playhead enters a marker (playing or seeking into it, or starting inside
it), on their own and with the remote's focus for 8 seconds from when they
appear, then go and leave the remote to the video. A seek inside the
marker doesn't start the 8 seconds again; entering a marker again (seeking
out and back in, or the next one) does. While the OSD or a menu is open in
those 8 seconds, Skip waits behind it and shows again when it closes, for
what is left of them.

The other apps bring Skip back with their controls until a second before
the marker's end. Kodi's controls are the skin's OSD, which an add-on
can't add a button to, and a button over it would take the remote from
it, so on Kodi Skip stays away until the playhead enters a marker again.

An episode's credits that run to the end of the file (ending 15 seconds or
less before it) bring Up next instead: the next episode plays after a
10-second countdown unless canceled, which leaves Skip credits. Credits
that something follows (an after-credits scene, a show's last minutes)
keep Skip credits, and Up next comes when the file ends, as it does for an
episode without credits.

### Audiobooks

Audiobook libraries are in the rail with a book's icon, as in the
[Android app](ANDROID.md#libraries). The add-on asks for them with every
request (`X-Pley-Features: audiobooks`, the proxy's too, for Kodi's player
and artwork cache); an older server gives none.

- **A book library** has Recommended (Continue Listening, Recently Added)
  and Library, its books as square covers sorted by title, year or date
  added, with no filters and no collections. Home has Continue Listening,
  the books being heard, as squares; search finds books in a row of their
  own. A book's tile says who wrote it.
- **A book's page** says who wrote it under its title; its series ("Roads,
  book 2", else Audiobook), year, length and parts; how far the profile
  is in it, as a bar, the share heard, the time left and the part Play
  goes on from ("Up to Part 4"); and who reads it, at its foot. **Play**
  goes on where the profile is in the book on any device (the server's
  on-deck part, from where it stopped), asked of the server as it is
  pressed: Resume once started, Listen again once finished. From the
  start and Mark as finished are beside it. Under it are the parts, each
  with its length, how far it is heard, and a tick once heard to its end;
  one plays the book from it, where it was left. A book in one file lists
  its chapters instead, each from where it starts, and starts on the one
  the profile is in.
- **Playing:** a book plays in Kodi's music player, its parts as the music
  queue, so Previous and Next go from part to part. Kodi's music player
  starts a file at its beginning: once it plays, the service takes it to
  where it goes on, and a moment of the file's start can be heard first.
  Parts report their progress as tracks do, and one counts as heard in
  its last 30 seconds (or its last tenth, when that is shorter), as the
  server counts it. While Kodi plays the book, its page's Play pauses and
  plays it on, the part playing does the same, and a chapter is sought.
- **Kodi's lists** show a book library's books as folders, and a book's
  parts under Resume (or Play, or Listen again), which plays the book as
  its page's Play does. A part there goes on where it was left.
- **Casts and the remote:** a book sent to Kodi plays as its Play does, a
  part the book from it; the remote controls it as music.

### Live TV

Live TV works as in the [Android app](ANDROID.md#live-tv). On Kodi:

- **The page** (`livetv.py`): the categories (Recordings atop them, while
  there are some), then the focused category's channels (100 to a page)
  with what's on, then the focused channel's program.
- **A channel:** Select watches it. Menu has Watch, the favorite and
  Schedule; Info is Schedule, the channel's next six hours. Number keys
  typed together go to that channel.
- **Search channels** opens Kodi's keyboard.
- **Kodi's lists** show Live TV after Home's rows, 300 channels to a page,
  with a Recordings folder first while there are recordings.
- **Playing:** Kodi plays the provider's MPEG-TS passed through the server
  (`GET /api/live/channels/{id}/stream.ts`), not the server's HLS. Kodi
  deinterlaces it itself, surround reaches a receiver, the server converts
  nothing, and it starts at once. Kodi's own codec info shows what plays,
  in place of the other apps' Playback details.
- **Tuning:** the add-on first asks `POST …/watch` with this Kodi's
  `client_id`, then Kodi reads the stream for that session as
  `<client_id>-stream`, so changing channel never holds two connections,
  and the watch session stays while Kodi reads it: it is the one your
  other devices see and control ([Remote control](#remote-control)).
- **Leaving:** when Kodi stops reading a channel (you stop it, another
  channel or a title plays, Kodi exits), the service ends its session
  with `DELETE /api/live/sessions/{session}` at once, rather than the
  server waiting 45 s, so it doesn't hold a connection or stay on your
  remotes. A session the server ended (taken over, stopped from
  elsewhere) is left as it is.
- **No pause or seeking:** the stream has no length and no
  `Accept-Ranges`, so Kodi's controls offer only Previous, Stop and Next.
- **Channel up and down:** the channels around the one playing (100 each
  side) are Kodi's video queue, so the player's Next and Previous (the
  remote's skip keys, `.` and `,`) change channel. Up and Down don't.
- **Every connection in use (`409`):** Kodi's list says what each one
  plays and who watches it, "Recording" for one a recording holds
  ("Recording · 2 people" when its channel is watched too), and offers
  "Watch here instead" where the server allows it, never for a
  recording's. Where none may be taken over, a dialog says the same.
- **Taken over:** the server's `live_taken_over` event for the channel
  playing stops it at once and empties Kodi's queue of channels, so Kodi
  doesn't tune the next one. A dialog, "Live TV stopped", gives the
  server's words with OK and Watch again, which plays the channel as any
  channel plays. A stream that ends without that event within a second
  says "The server stopped this stream."
- **Stopped from another device** (`session_stopped` for the channel's
  session): it stops as when taken over, and the dialog says "Live TV was
  stopped from another device." or "Live TV was stopped by the server's
  administrator.", with their words on the next line.

### Recordings

Live TV's Recordings lists the programs recorded from the guide and plays
them, each from where it was stopped (from its start once watched).
Recording, keeping and deleting are done in the web app.

- **The page** (`recordings.py`): Recently recorded (the newest 20), Shows
  and Films, a row each of wide tiles, the rows with nothing in them left
  out. A tile has the recording's picture, its title, and under it the
  episode and its own title, or the day, the time and the channel; a bar
  shows how far it was watched, a tick that it was. A show's tile says how
  many episodes it has, its count badge those not watched yet, or the tick
  once all are.
- **Opening it:** Recordings atop Live TV's categories, while there are
  recordings (`has_recordings` in `GET /api/live`). Live TV opens on the
  category it was left on, never on Recordings. Without channels, Live TV is
  the Recordings page alone, and nothing of the guide or the channels is
  asked for.
- **A show** opens its episodes, newest first; one chosen plays.
- **Nothing recorded yet**, or a list that didn't load, is said on the
  page, the latter with Try again.
- **Kodi's lists:** the Recordings folder holds Recently recorded, Shows
  (a folder per show) and Films. An episode has its show, number and own
  title in its name, as the library's do. Each recording plays through the
  play route, Kodi offering to resume where it was stopped, and its menu
  marks it watched or not.
- **Changes** made elsewhere (`live_recordings_changed`) show at once on
  the page and in Kodi's lists, and the page asks for the list again back
  from a show's episodes. A show's page closes with its last recording,
  back to Recordings. With no recording left at all, the page (or a
  show's) gives way to Live TV's channels, on the category it was left on,
  or, without channels, says there are none. When the channels go and
  recordings stay, the Recordings page takes their place.

### Remote control

Your other devices control what Kodi plays (see
[API.md](API.md#remote-control)); Kodi itself shows no remote. The
service (`service.py`) acts on `player_command` for the session playing
here, by the shared remote-control rule, written in `remote.py` and
tested against every case of `packages/tv/test/fixtures/remote.json`:

- **What it says:** each play request and Live TV watch lists what Kodi
  obeys (`controls`), names it by the name it was given in Kodi's Settings →
  Services → General → Device name (at most 64 characters) and says it is a
  TV (`device_kind: tv`): Kodi is made for the TV, on a computer too, so
  remotes list it with the TVs. Until it is given a name, Kodi calls itself
  "Kodi" with the computer's host name after it, which isn't sent: the
  server names it from the add-on instead.
- **Movies and episodes:** play, pause, seek, skip, audio, subtitles and
  quality, and next when Kodi's queue has something after it. An episode
  always lists next: with nothing queued after it, Next plays the episode
  after it, as Up next does (and does nothing on a show's last).
- **Audio and subtitles:** a video lists `audio` and `subtitles` when its
  file has tracks of them, and both while its details are still loading
  (they come with the server's answer). A pick switches Kodi's player to
  that track, found by its place in Kodi's lists as a pick in Kodi's own
  menu is (`tracks.py`), and is saved for the show or movie the same way
  once it has held 2 seconds. Kodi switches only to what it lists: a
  converted stream carries only the audio the server put in, subtitles
  drawn onto the video stay, and picture subtitles Kodi wasn't given as a
  file can't be picked. Such a pick does nothing.
- **Quality:** the Quality setting is Kodi's Quality menu. A video lists
  `quality`, and the remote picks among what the menu offers for the file
  ([QUALITY.md](QUALITY.md#the-menu)). A pick changes the setting, as
  choosing it there does (Automatic picked again starts afresh), and the
  title plays again where it is at it, a new session that the remote
  sees as it starts. The quality picked already reports again; one the
  file isn't offered does nothing.
- **What plays:** every progress report of a video says the audio and
  subtitles Kodi plays, by the server's stream indexes (`audio_index`,
  `subtitle_index`, `-1` for none), so remotes tick them. A track the
  server doesn't know (captions Kodi found in the video, subtitles added
  from Kodi's dialog) is left out, and the server keeps the one it knew.
  It says the quality picked too (`quality`): the setting, or Original
  for a file that isn't offered it, which then plays as it is.
- **Music:** play, pause, seek, skip, next and previous. Previous starts the
  track again past 3 seconds in, or on the first track, else plays the one
  before.
- **Live TV:** next and previous change channel within Kodi's queue of
  channels, round its ends, when there is one; the stream can't pause or
  go back, so nothing else. Without a queue (a channel played again with
  Watch again), it obeys only Stop.
- Play while playing, pause while paused, or the audio, subtitles or
  quality that play already change nothing and report again, so a remote
  a little behind settles. A seek, a skip or another track is reported at
  once; another title, channel or quality reports with its own session.
- Kodi stopped or playing something else obeys nothing. A command it
  doesn't know, or a seek or skip without its place, does nothing.
- **What shows:** the add-on brings up nothing of Kodi's player for a
  command. What the remote did to a video shows for 2 seconds as a Kodi
  notification with the add-on's icon, without its sound: "Paused",
  "Playing", the skip asked for ("+30 s", "−10 s"), where a seek went
  ("Jumped to 12:34"), the audio or subtitles switched to, by the
  language and title Kodi's own Audio and Subtitles menus name them by
  ("Audio: French - Commentary", "Subtitles off"), and the quality picked
  as the Quality setting names it. A command that changes nothing shows nothing; next
  and channel up and down show what Kodi shows as it plays the title or
  channel, and music shows nothing. Kodi's own pause and seek bar are its
  skin's: most skins show the seek bar while paused and for a moment
  after a seek, whoever made it, and the add-on can't keep it away (a
  skin opens it again while its condition holds).

### Casting

Your other devices play things on Kodi (their Play on…, see
[API.md](API.md#casting)); Kodi itself casts to nothing. The service does
it (`casting.py`):

- **Taking casts:** its event stream makes Kodi a receiver, by the
  `client_id` its plays are made with, as a TV named as its plays are
  named. It takes titles and playlists always, and Live TV's channels
  where the account has Live TV as the stream opens, and says it switches
  to the profile of a remote of another profile that casts to it
  (`casts=…,switch`).
- **What plays:** what is sent plays as the add-on's own Play plays it,
  through the plugin's play routes, in place of what plays:
  - a movie or an episode from where it was sent, else where Play starts
    it (its resume point), with the audio and subtitles picked on the
    remote's page in place of the account's choice for that play, where
    the file it plays (the version picked last in another app, else its
    first) has them: the audio is asked for with
    the play request's `audio_index`, the subtitles shown as the account's
    choice would be, and neither is saved. A track of another version
    leaves the account's choice. Played again (another quality,
    Automatic), it keeps them;
  - a show or a season its next episode;
  - an album or an artist as Kodi's music queue, shuffled when asked, and
    a track its album from it;
  - a playlist what it holds: music as Kodi's music queue, titles as
    Kodi's video queue, played through;
  - a channel in Kodi's queue of channels, the lineup's channels around
    it, so channel up and down work as for a channel played from Live TV.
- **Where it came from:** "Playing from {device}" ("Playing from another
  device" when the remote's has no name) shows for 4 seconds as a Kodi
  notification with the add-on's icon, and "Nothing to play" when a show
  has no next episode or an album or a playlist is empty.
- **From another profile:** a remote on another profile of the household
  casts with its profile and a ticket, and Kodi switches to that profile
  first, with the switch-profile grant and the ticket in place of a PIN
  (the remote gave its own). What played ends as the profile it played
  as: the switch waits up to 5 seconds for its last report, its
  session's end and its live channel's to go, and what hasn't gone by
  then is dropped rather than sent as the new profile. Until the switch
  is done, any other cast heard is dropped, whichever profile it names;
  once switched, casts play as usual. The add-on then acts as the
  remote's profile:
  Pley's window goes to its Home, a listing of the add-on on screen shows
  again, and "Who's watching?" counts as answered until Kodi starts over.
  A switch that fails (the ticket spent or out of time, the server out of
  reach) says "Couldn't switch to the remote's profile" for 4 seconds,
  plays nothing and stops what played, which was ended for the cast.
- **Not taken:** a cast for another device, one naming another profile
  without a ticket, or one that comes while the add-on is signed out or
  while Pley's window asks "Who's watching?" as Kodi starts (a cast
  neither plays past its PINs nor switches profile while one is picked),
  does nothing. Of two casts close together, the later plays.

### Requests

Where the server takes requests (its summary, `GET /api/requests/summary`,
says `enabled`, and the account may ask), the add-on asks TMDB, through the
server, for movies and shows its libraries don't have, and the server's
Radarr and Sonarr fetch them once approved. The add-on's root lists
**Discover** and **Your requests** after Search; in Pley's look the
profile's menu opens them, in Kodi's lists (the window closes, Back from
their top goes back to Kodi, and the add-on opens Pley's look again).

- **Discover**: Trending this week, Popular movies, Popular shows, Coming
  to cinemas and Popular anime as folders, then Your requests. Each list
  shows at least 20 titles at once (TMDB's pages come short where titles
  are left out), with Next page, and sorts by the server's order, by name
  or by year. Words are looked for on TMDB from Search.
- **A title** shows its poster, backdrop, year, rating and overview, and
  its badge (In library, Partly in library, Requested, Declined) on the
  right and atop its plot. OK does its one main action: Request; Open for
  one in a library; Tell me too for one someone asked for; what its request
  says, or why it can't be asked for (declined until a date, the
  allowance used up, an age limit, an account that may not ask). The
  context menu has the rest: a show's Seasons, Open, Request more seasons,
  and what may be done to its request.
- **A show's seasons**: its main action atop, then each season with its
  state ("In library", "4 of 10 episodes in library", "Waiting for
  approval", "Airs Nov 4", "Declined"); OK on one that may be asked for
  opens the picker with it ticked, and on the others opens or says what
  they are.
- **Which seasons?** is Kodi's multiselect, of the seasons that may be
  asked for, each with its state: the missing ones are ticked, lowest
  first and as many as may be asked for, specials and seasons not out yet
  left unticked. Picking none says "Pick a season."; picking more than
  the allowance says what it allows.
- **Your requests**, newest first: each one's stage on the right ("Waiting
  for approval", "Downloading 42% · in 20 min", "Ready to watch"), then its
  seasons, what it says and when it was asked for. OK opens the title once
  a library has it, else offers what may be done: Withdraw (Remove for a
  declined one), Stop following, Request again. Opening the list marks its
  news seen; it is shown again every 10 seconds while something on it
  downloads.
- **Requests**, for an administrator's account (signed in with
  `approvals`), opens on Needs attention, oldest first, with filters atop
  (which requests, movies or shows, whose, a title's words). Yours, the
  last choice of which requests, lists the account's own and marks their
  news seen; the others leave it unseen. Each request offers Approve, Try
  again, Decline, Decline with a reason… (typed on Kodi's keyboard), Mark
  as added by hand and Delete (asked first). The entry carries what
  waits, new requests and news, red while one couldn't be sent.
- **Search** lists Discover after the libraries' results: TMDB's first
  titles the libraries don't have, then See all, which lists all TMDB
  has for the words ("Results for “dune”"), each title with its badge,
  with Next page. TMDB gets the words' first 200 characters, the most
  the server takes. It is looked for beside the libraries' search and
  shows once it comes, without holding them up. Kodi's lists wait 3
  seconds for it at most, as Kodi keeps the add-on's Python busy
  meanwhile; slower, the Discover entry opens it on Discover.
- **Search's Discover, otherwise**: with nothing in the libraries either,
  "Nothing found for “dune”"; when TMDB isn't answering, refuses the
  server's key or the account may not ask, what is wrong, with Try again
  where it may help. In Pley's look the row's title says what is wrong,
  and its one tile is Try again, or See all, whose page says what to do.
- **Library shows** have Request more seasons in their context menu while
  the profile may ask: the show's picker, or what stops it.
- **Notices**: "“Heat” is ready to watch." (with "Season 2 of “X” is ready
  to watch." for a show partly there) pops up with the poster as soon as
  it is, from the event stream; news that came while Kodi was off or the
  stream was down shows once as Kodi starts ("3 of your requests have
  news" for several). A request ready, or a season of it, is said once per
  server and account (`remembered.json` keeps the last 300), whatever else
  changes in the request; none shows over a playing video: the last three
  wait for it to stop. As on the other TV apps, decisions, new requests
  and failures show only in the lists and the entry's number. Unlike
  theirs, the notices have no Open: Kodi's notifications take no button,
  so the title opens from Your requests.
- **Off, or not open to the account**: no Discover, no Your requests
  (an account that may no longer ask keeps its own requests). A sign-in
  made before the server took requests shows only "Sign in again to ask
  for movies and shows" on Discover; an administrator's without
  `approvals`, "Sign in again to approve and decline here." atop the list.
  "TMDB isn't answering" offers Try again; a key TMDB refuses tells
  administrators where to fix it.

Discover's plots end with "Details and pictures from TMDB."; the add-on's
description, in its information in Kodi, ends with "This product uses the
TMDB API but is not endorsed or certified by TMDB."

### Language

The add-on is in English, French, Spanish, German, Polish, Turkish,
Simplified and Traditional Chinese, Japanese and Korean (`en`, `fr`, `es`, `de`,
`pl`, `tr`, `zh-CN`, `zh-TW`, `ja`, `ko`), in the language [API.md](API.md#language) describes: the account's own, else
the one chosen in the add-on's settings, else Kodi's where Pley has it, else
the server's, else English. `packages/tv/test/fixtures/language.json` pins
that order for the Samsung apps, and the add-on's tests hold it to the same
answers.

- **Kodi's language:** what Kodi says of its own
  (`xbmc.getLanguage(xbmc.ISO_639_1, True)`). For French, Spanish, German,
  Polish, Turkish, Japanese and Korean a region doesn't count: a Kodi in Canadian
  French is in French.
  For Chinese it does: a region of TW, HK or MO means Traditional Chinese,
  CN means Simplified, and a Kodi that names no region defaults to
  Simplified.
- **This device's choice:** Screens → Language in the add-on's settings:
  Automatic, English, Français, Español, Deutsch, Polski, Türkçe, 简体中文,
  繁體中文, 日本語 or 한국어, each named in itself. Kodi has no globe as the
  TVs' sign-in screens do; this setting stands for it, and its Automatic is
  Kodi's language, else the server's. Signed in, a profile's own language
  comes first.
- **Profile language:** in the profile's menu, and in the add-on's settings
  (Server, under Switch profile): "Automatic (Français)", with what that is
  here, then English, Français, Español, Deutsch, Polski, Türkçe, 简体中文,
  繁體中文, 日本語 and 한국어. A choice is the profile's on all its devices
  (`PUT /api/me/language`), and shows once the server has it. A Pley from
  before languages keeps no account's language (its `GET /api/server` names
  none, and that route answers 404 or 405): there Profile language is this
  device's choice, as the Language setting is, whose Automatic is Kodi's
  language; a choice shows at once and
  stays on this device, with no error. So does a choice a server answers
  with 404 or 405 though it names a language, until another server, or this
  one updated, is the one in use. A 403 (no permission) is said, as other
  refusals are.
- **When it changes:** the account's language is heard as the service's
  event stream opens (as Kodi starts, on another sign-in or profile, when
  the server is back), on signing in, and in the profile's menu; the
  server's at the same times and on the sign-in screen, so a Kodi in a
  language Pley doesn't have shows the server's. Signing out leaves this
  device's. The last ones heard are kept on the device
  (`remembered.json`), so Kodi starts in the language it showed last.
  Pley's window draws its page again in the new language, Kodi's lists
  refresh, and the service's notices follow.
- **Requests** to the server carry `Accept-Language` with the language
  shown, so what the server writes itself (Home's rows) comes in it.
- **Dates and times** follow Kodi's own Regional settings (Kodi's Settings
  → Interface → Regional), where Kodi's users already set them: the add-on
  has no Date format or Time format of its own, as the other apps do
  ([Dates and times](TV_PLATFORMS.md#dates-and-times) has the rule and
  the fixture every app's tests check). Kodi's settings always name a
  format, so the server's default formats, which the other apps' Automatic
  takes, don't apply here. Times (the Live TV guide's) take
  Kodi's time format in every language: 24-hour ("21:05") or 12-hour
  ("9:05 PM", with the AM and PM of Kodi's region). A region's Chinese,
  Japanese or Korean words go before the time, as every app writes them
  ("下午9:05", "午後9:05", "오후 9:05", Korean's with a space), and the
  add-on in Japanese counts the hours from 0 ("午後0:00" at noon). Dates always name
  the month: Kodi offers none of the numeric styles (05.12.2026,
  2026-12-05), since its short date format is numeric in every region.
  English takes its order from Kodi's long date format, day first ("5 Dec
  2026", "Wed 9 Dec") when it puts the day before the month, else month
  first ("Dec 5, 2026", "Wed, Dec 9"). The other languages write a date
  their own way: "5 mars 2024", "5 mar 2024", "5 marca 2024", "5. März
  2024", "5 Mar 2024" or "2024년 3월 5일" (a Chinese, Japanese or Korean
  date puts the year first, "2024年3月5日"; a Polish one names the month in the genitive, as Polish
  dates do).
- **Numbers** are written in the language shown: "12,345", "12 345"
  (French and Polish) or "12.345" (Spanish, German and Turkish), with
  Chinese, Japanese and Korean using the same commas and decimal point as English
  ("12,345", "7.4"), and Spanish and Polish grouping only from five digits ("1234").
  Turkish writes a percentage with the sign first ("%50"). Counts take each
  language's plural forms, as CLDR has them: English, German and Turkish
  one and other, French and Spanish one, many and other, Polish one, few,
  many and other, Chinese, Japanese and Korean only other (a Japanese or
  Korean count puts its counter after the number, whatever it is: "3本",
  "12話", "영화 3편").
- **Capitals:** words shown in capitals (the Home banner's label) follow
  the language shown: in Turkish, i's capital is the dotted İ ("YENİ"),
  where Python's `upper()` knows no language (`i18n.upper`). Ids, codes
  and keys are compared with `lower()` and `upper()`, which are the same
  in every language.
- **What Kodi draws itself** stays in Kodi's language: the add-on's
  settings screen, and Kodi's own dialogs' buttons. Track languages in the
  player's notices are named as Kodi's menus name them.
- **Fonts:** Pley's window draws with the skin's fonts, and Kodi draws a
  character only from the font a label names. Estuary's default fonts
  (Noto Sans) have no Chinese, Japanese or Korean characters, so in those
  languages the add-on needs Estuary's "Arial based" fonts (Kodi's Settings
  → Interface → Skin → Fonts): Kodi's own `arial.ttf`, which has hanzi,
  kana and kanji and every Hangul syllable, and which Kodi's own screens
  and lists need in those languages too.

### Appearance

Pley's nine themes and six accents ([THEMES.md](THEMES.md)) are on the
Appearance page, opened from the profile's menu (the rail's avatar) and
from the add-on's settings (Screens → Appearance), laid out as on the
other TVs: Theme and its hint, the themes five to a row, each a small Pley
in its colors (in the accent shown) with its name and caption; then Accent
and its hint, the accents as chips, Default (the theme's own) first, each
a swatch in the color it gives the theme shown. The theme in use is
outlined in the accent and checked, the accent in use filled. Focus starts
on the theme in use, and Up and Down between the themes and the accents
land on what is in use. A pick shows at once on every page of Pley's
window.

- **Kept for each profile on this Kodi**, in `remembered.json` by the
  server's id and the profile's; nothing goes to the server. A profile
  that picked none here is Midnight in its own accent. Outside a profile
  ("Who's watching?", a start that couldn't reach the server) Pley's
  window is Midnight in its own accent, and the sign-in window always is.
  The window opens in the pick shown last, so a start straight into a
  profile is in its pick from the first frame.
- **Backdrops:** Twilight's sunset, Moonlight's moon, Nightshade's light
  and Sunshine's bubbles are one picture under every page (the web's
  `--glow`), and Sunshine's rainbow is over the open rail.
- **Profile colors:** a profile's avatar, in the rail and on "Who's
  watching?", is its own color with its initial, the same in every theme
  ([THEMES.md](THEMES.md#profile-colors)).
- **What Kodi draws itself** keeps its skin's look: Kodi's lists, its
  player and its dialogs. Skip and Up next over the video are see-through
  black and white in every theme, as players stay dark.

## Building and testing

### How it works

- **The service** (`service.py`) starts with Kodi. It keeps the tokens in
  `addon_data/plugin.video.pley/tokens.json` and alone renews them, since
  each refresh token works once.
- **The proxy:** Pley takes a token only in the `Authorization` header, and
  Kodi's player and artwork cache know only addresses. So the service runs
  a proxy on `127.0.0.1` (`http://127.0.0.1:<port>/<secret>/api/…`) that
  adds the token. The secret keeps other programs out.
- **The plugin** (`default.py`) opens Pley's window, lists folders for
  Kodi's lists, and asks to play with what this Kodi plays
  (`resources/lib/pley/caps.py`): every container and codec, the formats
  its audio settings pass through, HDR10, HLG, and Dolby Vision where Kodi
  says the screen shows it (profiles 5 and 8; on CoreELEC 7 too, and
  Dolby Vision with HDR10+ beside it, which many Android devices' decoders
  show black). Kodi doesn't tell its decoders apart from its screen, so a
  box on a screen without Dolby Vision lists no profiles, and its details
  read "as Dolby Vision isn't shown here". It doesn't ask for master
  playlists: Kodi's HLS player reads no `CODECS`, and MPEG-TS segments
  carry no Dolby Vision configuration, so Dolby Vision plays as it is only
  from the file. A remux plays its HDR10 (or HDR10+) base layer; profile
  5, which has none, is converted instead.
- **Progress** goes to the server every 10 seconds while playing, every 30
  while paused, and on stop.
- **Events:** the service keeps `GET /api/events` open, as a receiver of
  casts ([Casting](#casting)), and refreshes what is on screen, never
  behind a playing video.
- **Requests** (`requests.py` holds the rules and words, `asking.py` the
  listings, `news.py` the service's part): the service reads the summary
  as Kodi starts, on another sign-in or profile, when the event stream
  opens again, right after the add-on did something to a request, a second
  after request events (once for a burst), and every 60 seconds while the
  stream is down or the summary, or the news it says there is, can't be
  read; a server without requests (404, or 403 from a build before apps
  could ask) is asked again only when the stream opens again.
  It keeps the summary in a window property for the plugin and Pley's
  window, so listings ask nothing more. TMDB's pictures
  (`/api/discover/images/…`) come through the proxy as library artwork
  does, at their drawn width.
- **Discovery:** a broadcast of `pley?` to UDP port 7539
  (`discovery.py`, answered by `apps/server/src/discovery.rs`).
- **The window:** one window (`window.py`) holds every screen.
  `apps/kodi/skin.py` writes its XML from `resources/lib/pley/layout.py`;
  run `python apps/kodi/skin.py` after changing the layout, or the tests
  fail. `bun scripts/render-kodi-skin.mjs` renders its pictures from the
  Android app's icons, and `bun scripts/render-icons.mjs` the add-on's icon
  and fanart.
- **The themes' colors** are `packages/themes/themes.json`'s, which
  `apps/kodi/skin.py` copies into the add-on (`resources/lib/pley/themes.json`).
  The window's XML reads each color from a Home property,
  `pley.color.<name>`, that `themes.py` fills: the tokens, and the few the
  Android TV app makes of them (fg at 85 %, bg at 80 % on pictures, the
  control edge…). Kodi reads a color's `$INFO` again as it draws, so a pick
  shows at once; words the add-on colors itself (`[COLOR]`) are drawn
  again as their page shows. The pictures are white and tinted, each part
  of a control in a color of its own a picture of its own. Kodi gives a
  button one picture, sized to its label: a pill or a chip with an icon is
  a cap holding the icon beside its label's button, and a pill's edge at
  rest is fg at half rather than the control color, as one tint colors its
  whole picture. `test_themes.py` holds every theme under every accent to
  the file, and the avatars to `packages/tv/test/fixtures/avatar.json`.
- **The words** are in `resources/language/resource.language.<code>/strings.po`
  (`en_gb`, `fr_fr`, `es_es`, `zh_cn`, `zh_tw`, `pl_pl`,
  `de_de`, `tr_tr`, `ja_jp`, `ko_kr`), in Kodi's layout,
  each by its id. Kodi's `getLocalizedString` would give them in Kodi's
  language only, so the add-on reads the files itself (`i18n.py`) in the
  language shown: `kodi.text("name")` by the names in `kodi.TEXT`,
  `kodi.count("name", n)` for a count, whose four ids in a row are its
  forms one, few, many and other (`kodi.COUNTS`). A language writes a form
  it doesn't have as it writes other: English, German and Turkish few and
  many, French and Spanish few, Chinese, Japanese and Korean all four. Values are `%s` and `%d`,
  or `{name}` where languages order them differently (dates). A word a
  language lacks shows in English. The windows' XML draws its words from
  Home window properties (`pley.word.<id>`, the ids in `layout.WORDS`)
  that the add-on fills in the language shown, since Kodi's `$ADDON[]`
  would be in Kodi's. Kodi's settings screen reads the same files, in
  Kodi's language.
- **Python 3.8:** Kodi 21 runs Python 3.8 on Windows, so the add-on uses
  nothing newer. CI checks.

### Tests

Unit tests need any Python 3.8 or newer and nothing installed (Kodi's
modules are stubbed in `tests/stubs`):

```sh
cd apps/kodi/tests
python -m unittest discover -s . -p "test_*.py"
```

`test_e2e.py` runs the add-on against a real server: sign-in, browsing,
direct play, a converted stream, progress, a cast, token renewal and
sign-out. It
needs the server and transcoder built
(`cargo build -p pley-server -p pley-transcoder`) and FFmpeg:

```sh
PLEY_BIN=target/debug/pley PLEY_FFMPEG_DIR=/usr/bin python -m unittest test_e2e
```

`test_books.py` covers audiobooks: the header, a book's page and its
words, where Play starts, the service's seek and when a part is heard,
Kodi's lists and casts. `test_asking.py` covers Discover, search's
Discover entry, the picker and the requests' lists and actions,
`test_news.py` the service's summary, refreshes and notices, and
`test_requests.py` the rules and words; none reaches TMDB. `test_language.py` holds every language to
English's words with the same values, French, Spanish, German, Polish,
Turkish and Japanese to their punctuation, Turkish to no suffix on a value, Korean to
no particle on a value, Chinese, Japanese and Korean to one plural form and Western numbers, each
count to its four forms, the language order to
`packages/tv/test/fixtures/language.json`, and checks the lookup, counts,
dates, capitals and Profile language. `test_dates.py` holds English's dates and
the times to `packages/tv/test/fixtures/date-format.json`, Kodi's long
date format standing for the region and its 12- or 24-hour clock for the
device's. CI runs all of them.

By hand, use a portable Kodi (`kodi.exe -p` on Windows) with the add-on
copied into `portable_data/addons`. With JSON-RPC on (Kodi's Settings → Services
→ Control → Allow remote control from applications on this system) you can
drive it over TCP port 9090: `Files.GetDirectory` on
`plugin://plugin.video.pley/…` lists screens and `Player.Open` plays. Kodi
redraws only what changed, so for screenshots put this in
`portable_data/userdata/advancedsettings.xml`:

```xml
<advancedsettings><gui><algorithmdirtyregions>0</algorithmdirtyregions></gui></advancedsettings>
```

## Releases

The add-on is the `kodi` unit in [RELEASING.md](RELEASING.md). A release
also writes its notes into `addon.xml`'s `<news>`, which Kodi shows as the
add-on's changelog.

## Known limits

- Not yet: finding subtitles before playing or in another language than the
  profile's; a title's Details, the library's letter bar and a
  person's page; downloads; playing a video playlist through (a title in
  one opens its page).
- Seeking shows no preview pictures: the seek bar is the skin's.
- Pley's Shuffle button is on artists and albums only, not on shows or
  playlists.
- Audiobooks have no Speed, nor the other apps' back 15 seconds and
  forward 30 seconds: Kodi's music player has no speed setting, and its
  own skip steps apply. Previous and Next go from part to part, not
  through the chapters of a book in one file, which its page lists; Kodi's
  player names the part, not the chapter.
- Picture subtitles picked in Kodi's player during a converted stream don't
  show; the profile's choice is burned in from the start.
- Discover and the requests open in Kodi's lists, not Pley's own screens.
  Approve takes what was asked: no choice of profile, folder or seasons.
  With no title page to stop on, a show partly in a library opens there,
  as one a library has whole does, with Request more seasons in its
  context menu; the other apps open its Discover page.
- Live TV has no guide grid: Kodi draws one only for PVR add-ons. Kodi's
  PVR IPTV Simple client isn't used either: it would mean another add-on to
  set up, and favorites and recents the server doesn't know.
