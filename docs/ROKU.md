# Pley for Roku

A native SceneGraph app for Roku players and Roku TVs, in `apps/roku`
(paths below are relative to it). It is not in Roku's channel store: you
sideload it in developer mode, on Roku OS 15 or newer.
It talks only to the Pley server, so it works without internet: pictures
come from the server (Discover's from TMDB through it). Discover needs the
server to reach TMDB.

This page is for working on the app. To install and use it, see
[Pley on Roku](guide/apps/roku.md).

- [Install](#install)
- [Using it](#using-it)
- [Building and testing](#building-and-testing)
- [Releases](#releases)
- [Known limits](#known-limits)

## Install

[Turn on developer mode](guide/apps/roku.md#turn-on-developer-mode) on the
Roku first. Then use the zip attached to a Roku release
(`pley-roku-<version>.zip`), or `bun run package`, which writes
`out/pley-roku.zip`. Install it from a browser, as in
[the guide](guide/apps/roku.md#install).

`bunx bsc --deploy --host <address> --password <password>` packages and
installs in one go. The debug console (`nc <address> 8085`) shows what
the app prints and its errors.

A Roku holds one sideloaded app, so installing again replaces it. Nothing
checks for updates.

## Using it

The app finds Pley servers on the local network (or takes an address) and
signs in with a code shown on the TV, approved on the server's `/link` page
or by its QR code. When a code expires, the app asks for a new one, five
times in a row; after that it waits for OK on Get a new code. When the
server requires two-step sign-in, the sign-in screen says so: the phone
that approves the code sets it up for whoever hasn't yet.

At home, give the app the server's `http://` address. With an `https://` one
the Roku gets no live updates, takes no casts and obeys only Stop from
[the remote](#remote-control) ([Known limits](#known-limits)).

The app starts straight into Home as the profile it was left on when that
profile has no PIN. In a household of more than one profile, it
asks "Who's watching?" at start when that profile has a PIN, where going
on as it asks the PIN, as on the other TVs; with Always start as, the
start opens on that profile's PIN pad, and Cancel shows the other
profiles. A PIN, 4 to 8 digits, is typed on Roku's own PIN pad in a
dialog: a wrong one, or too many, asks again saying why in the danger
color; a PIN locked after too many wrong tries is said on the screen,
since Roku's pad can't be dimmed. A profile that needs its password is
signed in to with a code, choosing it in the browser.

### Home

The rail, at the left of Home and every page browsed from it, is the
Android TV app's: the profile's avatar, its picture or its initial on its
color as every app draws it ([Profile colors](THEMES.md#profile-colors);
OK switches profiles), its place kept until the server says who it is,
then Search, Home, Discover and the requests (where the server has them,
the number of what waits in them on Discover's icon), Live TV, the
libraries, Playlists, Collections (every library's collections, a row
each), Now playing while music plays, and Settings, each with its icon
(a library's by its kind). Settings is at the foot, whatever comes above
it, and every entry is in view: up to eleven 80 px tall, thirteen at 72
and fourteen at 64, past which those above Settings scroll. Collapsed, it
shows the icons alone, the current page's with an accent mark; Left at a
page's edge, or Back on Home, opens it over the page, their names beside
them (the profile's over Switch profile), as wide as the longest needs
up to 640 px, and Right or Back closes it, the focus back where it was.
An entry chosen there switches
pages, closing the pages opened over Home, as Android TV's rail does; Back
on Home's rail leaves the app. The pages start at Android TV's gutter,
right of the collapsed rail, as do the screens without it (signing in,
choosing a server, a server out of reach, Which seasons?, a page of
text), and libraries show seven posters a row, as its grid does. Now
Playing has the rail too, as on Android TV. A page's side panel (a
row's choices, a title's menus, a library's sort and filters) dims the
rail with the page under it. The players, signing in and text pages
have the screen to themselves.

Beside it, as on Android TV and the native Samsung app, a hero shows the
first of Continue Watching, else the newest title in the rows: its
backdrop, its title (a show's name over an episode's "S2 E5 · Title"),
year, length, content rating, stars and quality ("4K", "DV"), the time
left, its summary, then Resume (or Play), a pill, and From start, Info and
Mark as watched as round icons, named while focused. Resume has the focus
as Home first shows. The backdrop covers the screen, fading to the
background at the left and the bottom, as on Android TV. Down goes to the
server's rows: there an info block about the title focus rests on (0.4 s)
takes the hero's place, and the backdrop follows it; See all has none. Up
from the first row goes back to the hero; Back, to the hero over the first
row, as Android TV's rows go back to their top, then to the rail; Left, to
the rail.
Tiles are the Android TV app's: their pictures' corners round (Roku OS
16), focused they grow and take the accent's ring, against the picture.
The hero's summary, content rating and quality come with its details
(`GET /api/items/{id}`, which the API task reduces to what Home says), as
do the info block's. With nothing to show, Home says why: No libraries
yet, Scanning your libraries…, or Nothing here yet.

### Remote keys

| Key | Where | What it does |
|---|---|---|
| Play | A title | Plays a movie or an episode, from its place when it has one; opens anything else as OK does |
| Options (\*) | A title | Mark watched, My List, Add to playlist, Remove from Continue Watching, Go to show, Go to season |
| Options (\*) | Watch history | Removes it |
| Options (\*) | A playlist entry | Move (Up and Down carry it, OK puts it there, Back puts it back), Remove from playlist, Go to its title's page |
| Options (\*) | A request | What can be done with it (Approve, Decline, Withdraw…) |
| Options (\*) | A saved server | Forgets it, after asking |
| OK, Up, Left, Right | The player | The controls, on the scrubber (Left and Right seek from there) |
| Down | The player | The controls, on Play/Pause |
| Options (\*) | The player | The Subtitles panel |
| Rewind, Fast forward | The player | 30 s back or on |
| Replay | The player | Back 10 s |
| OK | Skip intro, Skip credits | Skips; fast forward and rewind move 10 s |
| Play | Now playing | Pauses or plays on |
| Rewind or Replay, Fast forward | Now playing | The track before, the next track |
| Options (\*) | Live TV | A program's details (a card's: what's on), Watch, Add to or remove from favorites |
| Play | Live TV's guide | Back to now, on what's on |
| Rewind, Fast forward | Live TV | A screen of categories in their list; in the guide, a page of channels |
| Play | Live TV's Recordings | Plays the recording |
| Options (\*) | The live player | Add to or remove from favorites |
| Replay | The live player | Playback details |
| Replay | Live TV, the live player's channel list | Search (Roku remotes have no search key for apps) |

### Dialogs

Dialogs are the Android TV app's (its `TvDialog`), drawn by the app
(`components/shared/DialogCard`) in Pley's type and the theme's colors,
not Roku's own dialogs, which draw in the Roku's font: a card in
surface-2, square as the side panels are, at most 1120 wide and centered
over the screen dimmed as under the side panels; the title, the message
muted under it, then the buttons at the right of a row, Cancel first and
the action last, as on Android TV. Where the action can't be undone
(Sign out, Forget a server, Delete a playlist, Withdraw, Remove or
Delete a request) its words are in the danger color and Cancel has the
focus; elsewhere the action has it. What the Options key offers (on a
title, a playlist entry, a play in the history, a request or a channel),
and Add to playlist's playlists, is a menu: its buttons in a column,
which scrolls when it is taller than the screen. Words are typed on
Roku's keyboard (DynamicKeyboard) and PINs on its PIN pad
(DynamicPinPad), each with its text box and voice entry, in the card
between the message and the buttons, the card as wide as the keyboard
needs: Down from the keyboard's last row goes to the buttons, on the
action, and Up back. Left and Right go along a row of buttons, Up and
Down along a column; Back closes the dialog as Cancel does. While one
shows, the focus stays in it, nothing behind it moves, and it goes back
to what opened it as the dialog closes. Over a player, and wherever it
holds the keyboard or the PIN pad, the card is in the player's colors.
Long text wraps, and a message is cut at a word after six lines; a
message from the server, which the app keeps to 200 characters, ends at
a word too, with an ellipsis.

### A title's page

A movie's, an episode's or a show's page is laid out as Android TV's: the
backdrop over the screen, the title (an episode's show, its "S1 E2 ·
Pilot" under it, as on Home), a line of facts with the content rating and
the quality in boxes, how long is left of a title begun ("40 min left"),
then its buttons in a row, Play (or Resume) a pill, then round icons
named while focused: Play from start,
Mark as watched, Audio and subtitles, My List, Trailer (where its extras
have one: it plays from its start) and More…. A title without a backdrop
shows its poster at the right. Audio and subtitles and More
open a panel at the right; Back closes it, and Down from the buttons goes
to the rows under them, which keep the room of a round button's name
under the buttons, so they stay put as the focus moves. In the rows, as
on Android TV, the row with the focus comes up under an info block at
the top: the title on one line, its line of facts and
two lines of the summary, or, on an episode, its name, its time and two
lines of its own summary. Under the summary, as on Android TV, a line
says who made it and who is in it ("Directed by Grace Hopper · Starring
Ada Lovelace, Alan Turing"; a show's "Created by"), unless Cast & crew is
the row under the buttons. A show's seasons are
followed by the episodes of one, as on Android TV: the next episode's
season as the page opens, then the season focus rests on (0.3 s), in
16:9 tiles captioned "5. Glasshouse" and the time left; OK on a season
goes down into its episodes, on the one to watch. Then come Extras and
Cast & crew, in Android TV's order: Cast & crew are circles with their
names and roles under them, as on Android TV, and so are the people
Search finds. A show's Episodes opens its seasons at the left, the one
shown checked, and its episodes at the right.

- **Audio and subtitles** (a movie or an episode with several files, or
  whose file has two audio tracks or more, or subtitles):
  - Version, for several files: one line each ("Director's Cut · 4K ·
    HEVC · DV P8.1 · TrueHD Atmos 7.1 · 62.0 GB"), the movie's default
    version tagged Default at its right, the one Play plays checked.
    Play plays the one chosen as it is (`file_id` in `POST
    /api/playback`), with the tracks the server picks, and the pick is
    saved (`PUT /api/items/{id}/version`), as on the other apps. Until a
    version is chosen on the page, the page shows, and Play here or on
    Home plays, the profile's preferred cut: the version it picked last
    on any device (`picked_file_id`), else the movie's default
    (`default_file_id`). That version plays when it plays as it is on
    this Roku and is no taller than the screen; otherwise the copy of the
    same edition that plays best here does, so a 4K default on a 1080p
    TV plays its 1080p copy, never another cut. Without a preference, the
    version that plays best here plays: one that plays as it is, then one
    the server sends as its HDR10 base layer, then one it converts to the
    screen's range; then one no taller than the screen, the tallest, the
    richest dynamic range and the highest bitrate. The rule is
    `components/lib/Versions.brs`, from what `components/lib/Caps.brs`
    says this Roku plays (asked once a page, for several versions), and
    `packages/tv/test/fixtures/tracks.json`'s `versions` pins it.
  - Audio, Automatic first, named by the language the profile's defaults
    pick ("Automatic (English)"), then the file's tracks ("French (AC3
    5.1)"); Subtitles, Off first, then the file's ("English – SDH (SRT)").
    A choice is saved at once for the show or movie (`PUT
    /api/items/{id}/streams`) and Play starts with it. The audio goes with
    it only when picked here, Automatic as none, as on the other TVs.
- **More**, what is used less, as on the other TVs: Rate (Your rating,
  once given: No rating, or 1 to 5 stars, kept for the profile on the
  server), an episode's Go to show (the show's page) and Go to season
  (its episodes), Media info, Details and Add to playlist. The Options
  key on an episode's tile goes to them alike.
- **Media info** (a movie or an episode with a file): each file, under its
  edition or "VERSION 2" when there are several, and every stream in
  full, in the other apps' words (codec, profile and level, size, frame
  rate, bit depth, HDR and Dolby Vision, color, channels, sample rate,
  language, title, flags), as text that Up and Down scroll.
- **Details**, Android TV's section of them: the whole summary, which the
  page cuts, then who created, directed and wrote it (four names a role,
  then "and 2 more"), the original title, when it came out, the studio (a
  show's network) and how many times the profile played it. It is in More
  when there is something the page doesn't say.

### Collections, people, artists and playlists

A collection's page has its backdrop, "Collection" with a TMDB or Smart
badge and its category (none for Other, which only says it has none),
its title, what it holds ("5 movies · Movies · By release date"; a smart
collection's filter in words), its summary, Play and Shuffle (two titles
or more), then its posters, which Down slides the page up to. Play plays
a collection of movies in its order, Up next bringing on each next, and
Shuffle in any order; a collection of shows plays the first show's next
episode, and Shuffle a random show's.

A Home row made of collections of one title in several libraries (its
`collection_ids` name more than one) opens them together
(`GET /api/collections/merged`): "Collection", the title, what they hold
and the libraries they come from ("3 movies · 2 shows · Movies · Kids"),
Play and Shuffle as above, a button for each library's own collection
("Movies only"; none when only one of them has titles the profile may
see), then all their posters.

A person's page has their photo, their name and what of theirs is in the
libraries ("3 movies · 2 shows in your libraries"), then a row for each
thing they did (Acting, Directing, Creating, Writing, Producing) of their
titles, newest first, each with its year and the part ("2019 · as Neo").

An artist's page has their picture, their name, albums, tracks and
genres, their summary, and Play and Shuffle, which hand every track of
theirs to the music player, album by album, and open Now playing (a button
of that name goes back to it while music plays); their albums are on the
right, newest first.

Playlists has New playlist at the right of its heading: what it is for
(Movies & TV or Music), then its name on the Roku's keyboard. The new
playlist opens, empty; Add to playlist, the Options key on a title, fills
it. A playlist's entries move with the Options key's Move.

### Libraries

A library has the tabs Recommended, Library and Collections (a music
library has no Collections), and opens on Recommended. The Library tab
shows the sort and filters it was left with, kept on the Roku for each
server, profile and library. The sort's chip shows its name and its
order's arrow ("Title" and the rising bars), and its panel marks the
current sort with that arrow; OK on it turns the order around. The app has
no audiobooks: the server gives it no audiobook libraries, nor their books
on Home, in search or in history
([the apps that have them](guide/watch/music-and-audiobooks.md)).

- **Library** is a grid of posters, 70 at a time as the focus comes near
  the next ones; places a jump passes over show empty frames until their
  titles come. Under a poster, its year, or how long is left of one begun,
  the hours' minutes short where the language writes them so ("Reste 1 h
  30", "Quedan 1 h 30", "剩余 1小时30分"): the whole words are wider than a
  poster.
- **A mixed library**, of movies and TV shows
  ([the guide](guide/libraries.md#mix-movies-and-tv-shows)), has the same
  tabs, with Library named Titles, and counts titles: "264 titles". Its
  icon in the rail is books on a shelf.
- **Pictures:** a title without one, or whose picture fails, shows Pley's
  mark in its frame, as the other apps do on their placeholder; the line
  under it names it. The glyph on the mark's front poster is the title's
  kind of library: a clapperboard for movies, a TV for shows, notes for
  music, play for the rest. There is no gradient behind it, only the
  tile's frame. Roku can tell a picture that failed from one that loads,
  so the mark never shows while one loads, nor on a frame still waiting
  for its title. A Live TV channel without its logo shows its name in the
  frame instead, and a person without a photo their initials in the
  circle.
- **Quality badges:** sorted by bitrate, or filtered by resolution or
  dynamic range, the posters say what sets their best file apart at their
  foot: "4K" (no other resolution), then "DV", "HDR+", "HDR" or "HLG".
  Sorted by bitrate, its bitrate and size take the year's place under the
  poster ("42 Mbps · 23.4 GB"). Otherwise, and in rows, collections,
  playlists and search, posters have no quality badges.
- **See all** ends each row of collections, on Home and on a library's
  Recommended tab, where the web's row title and See all go: it opens the
  row's collection, or the page of the collections of one title in several
  libraries (above). Roku's row titles can't take the focus, so See all
  stands for both. A music library's newest, which isn't a collection,
  ends with See all too: the library's Library tab, newest added first,
  nothing filtered, for that visit (the sort and filters kept stay as they
  were until changed there).
- **Collections** groups the library's collections under their categories
  (`GET /api/collection-categories`), in the categories' order, Other
  among them where the server puts it (a collection without a category
  comes under Other): a row each, named for its category, or a grid when
  only one group shows. Where there are two groups or more, Category at
  the right of the tabs chooses one of them in a panel (All categories,
  then each of the library's), for that visit. Without the list (`404`
  from a server older than categories), the collections' own categories
  stand in, so such a server's collections, which have none, are the
  grid as before. Managing categories, a collection's category and which
  collections are rows on Home and the Recommended tab are in the web
  and desktop apps; this app shows what they set.
- **A to Z:** sorted by title with more than 30 titles, "#" and A to Z
  stand in a column right of the grid, the letter of the title in focus
  marked and the letters no title starts with dimmed. Right from the
  grid's last column reaches it, Up and Down pick a letter, OK goes to its
  first title (or the next letter's) and Left goes back. The server has no
  index of letters: the app reads the listing's titles a thousand at a
  time and keeps only where each letter starts
  (`components/lib/Library.brs`).
- **Filter**, the chip after the sort's, opens a panel: Show (all titles,
  unwatched or watched), Genre and Year, then, in a library of movies or
  shows, Resolution (4K, 1080p, 720p, SD) and Dynamic range (Any HDR,
  HDR, which takes in Dolby Vision and HDR+, Dolby Vision, HDR+, HLG,
  SDR). Those two show once the server says the titles differ in them,
  offering the choices it lists, or while one is chosen; a title counts by
  its best file, a show by its best episode. The chip says what is kept ("Unwatched, 4K, Dolby Vision"),
  led by a check, and the count how many of the library's titles it keeps ("3 of 175 movies").
- **Save as…:** once filters are set, the Filter panel ends with Clear
  filters and Save as…, which saves them and the order as a smart playlist
  (`POST /api/playlists` with `library_id` and `smart_filter`, written as
  the other apps write it), named on the Roku's keyboard, and opens it.

### Search

Search is typed on the Roku's keyboard and asked once typing rests half a
second. What the libraries have comes in rows by kind, as on the other
apps: Movies, Shows, Seasons, Episodes, Artists, Albums and Tracks in the
order the server first lists them, so the row with the title typed comes
before titles found by their summary; then Live TV (cards: OK watches the
channel, and Up and Down in the player go through what was found) and
People, the closest matches first in each; then Discover for those who may
ask (below). Each row holds all that was found
of its kind, up to 200 (`limit=200`), and scrolls sideways.
Right from the keyboard's last column reaches them.

Before anything is typed it lists the recent searches: the last 10 whose
results were opened, newest first, kept on the Roku for each server and
profile. OK searches one again at once and moves it to the top; Clear
forgets them.

### Music

Music plays on while other screens show, and the rail has Now playing
while it does. An album's page lists its tracks under "Disc 1", "Disc 2"
when they are on several discs (the tracks' `parent_index`), each
numbered on its disc, the one playing marked in the accent as on Android
TV; the focus passes over the headings. An album or a
music playlist plays whole, from the track chosen, so Previous goes back
past it; its Shuffle starts on any track and plays the others after it in
a random order. As on the other TVs, an album's page also has Go to
artist, and Now playing while music plays.

Now playing shows the track, its cover and how far along it is, Shuffle,
Previous, Pause, Next and Stop, and Up next: the queue, numbered, the
track playing on a wash with its title in the accent and the audio lines
in place of its number, which stays in view unless the focus is on the
list; the row with the focus fills with the accent. OK on one plays it,
and the queue goes on from there. Up from the buttons goes to the
scrubber, where Left and Right move 10 s, as on Android TV. A long queue
is listed 250 tracks at a time, from 50 before the one playing, the next
part as playing nears the end of this one: each row is a node the Roku
draws, and a playlist holds up to 5,000. Shuffle plays the other tracks
after the one playing in a random order; Stop shuffling puts them back in
the album's or playlist's order, at the same track. Play pauses or goes
on; fast forward and rewind go to the next track or back.

### The player

As each item begins (the first, the next episode, a playlist's or a
collection's next), its title shows at the top for 4 s, a show's name over
the episode's "S1 E2 · Pilot", as on Android TV.

- **Skip intro and Skip credits** show as the playhead enters an intro or
  credits (playing or seeking into them, or starting inside them), on
  their own for 8 s, with the focus, so OK skips. Then they hide and the
  focus goes back to the video, so OK and the arrows bring up the controls
  as they would with nothing on screen. Until a second before the part
  ends, Skip comes back with the controls while the video plays, above the
  scrubber (which has the focus; Up reaches Skip), and hides with them;
  paused, the controls show without it. Entering a part again
  starts a fresh 8 s; a seek inside it doesn't. Nothing else happens by
  itself: Skip never skips on its own.
- **Up next** shows with its countdown as credits that run to the end of
  the file begin (ending 15 s or less before it), else at the end.
  Credits that something follows (an after-credits scene, a show's last
  minutes) bring Skip credits instead, so the countdown doesn't skip what
  comes after them. At the end, Up next waits, paused, as on the other
  apps, as it does after a Cancel or with Play the next episode by itself
  off: Play now (or Play) plays the next one, Cancel or Back leaves. With
  the setting on, the countdown runs there, again after a Cancel.
- **The server out of reach:** once something played, the player keeps its
  place and its queue and asks again every 2 s, saying "Reconnecting…",
  for 90 s, as long as the server keeps a session it doesn't hear from;
  then, or when the first playback can't start, it says it can't reach the
  server, with Try again. A refusal says why, with Try again where asking
  again may help (not for a title gone or out of reach of the profile).
- **Stalls:** a playhead that stands still 12 s while meant to play is
  looked at, as the other apps do: a file played as it is that has its
  data is converted once; a stream asks the server how fast it converts,
  and below real time says "The server can't keep up with this video"
  (Automatic goes lower by itself); otherwise the stream opens again where
  it was.
- **A stream that fails before anything played** is given to the Video
  node once more, as it is, before it counts as broken: the first stream
  after the app starts can fail at once with a reader error and play when
  given again (seen on a Roku Ultra, Roku OS 16). One that fails again is
  converted, or the player says it can't play it, as below.
- **Media that ends short** (moments after it started, a minute or more
  before the title's end, as a file resumed past what it holds) isn't the
  end: a file played as it is is converted, and a stream opened again;
  falling short again within the minute, the player says so.
- **Progress** goes to the server every 10 s while playing, every 30 s
  paused, and at once after a seek.
- **Playback details** (Info) are asked for again every 2 s while they show;
  only the figures that changed are drawn again. A conversion's name its
  encoder, its preset and where it runs ("NVIDIA NVENC (GPU)", "x264
  veryfast (CPU)") once the server says, as the web's do. Up and Down scroll them, as
  on Android TV, and they stay on the line at their top as rows come and go.

The controls are Pley's own, as the Android TV player's
(`components/shared/PlayerControls`); the Video node's are off
(`enableUI`). They draw in the Video node, as Roku's own do. At the top,
the title (a show's name over "S1 E2 · Pilot"), how it plays ("Direct
play", "Direct stream", "Transcoding") and the clock; at the bottom the
scrubber, the time played and the time left,
the chapters as gaps in it and "Intro" or "Credits" under the marker
playing, then a row of buttons: Chapters (for a file with two or more) at
the left, Previous, Play/Pause and Next in the middle (Previous and Next
for an episode, a queue or chapters), Subtitles, Audio (where the file has
tracks), Quality and Info at the right. The focused button fills with the
accent and says its name, but Previous, Play/Pause and Next, whose icons
say what they do.

- **Showing them:** OK, Up, Left or Right bring them up on the scrubber,
  Down on Play/Pause; the person's pause brings them up too. They hide 5 s
  after the last key while it plays, not while paused or while a seek
  waits. Back lets a seek waiting go, then hides them.
- **Seeking** (`components/lib/Seeker.brs`), timed as the Android TV
  player and YouTube's TV app do: Left and Right on the scrubber move where
  it goes, 10 s a press, adding up ("+30 s"); it goes there on OK, or by
  itself 5 s after the last press. Held (not let go within 0.4 s), the key
  scrubs, faster the longer it's held, and nothing seeks until it's let
  go. Fast forward and rewind jump 30 s, going 0.4 s after the last press,
  and bring up the controls to show where; Replay goes back 10 s with only
  a badge ("−10 s"). OK just after a seek confirms it and plays on.
- **Previous and Next:** Previous goes to the chapter's start (the one
  before within its first 3 s), Next to the next episode or entry, else the
  next chapter.
- **Seek previews** show over the scrubber while a seek waits: the
  server's previews of the file as a BIF file (`previews.bif`, which the
  session's key opens), fetched once into `cachefs:` (which doesn't count
  against the app's memory as `tmp:` does) by a task
  (`components/tasks/PreviewTask`), which cuts out each frame shown
  (`components/lib/Previews.brs`); with the chapter's name under it. While
  the server is still making them, the time shows alone.
- **The panels** each button opens slide in at the right, as on Android
  TV: Subtitles (every track, then Subtitle sync and Find subtitles…),
  Audio, Quality (each with what it means under it, Original with the
  file's resolution and bitrate), Chapters and Info (the playback's
  details). The choice made is checked; choosing closes the panel, and
  Back does too, the controls coming back on the button.
- **Waiting** shows a turning ring half a second in, "Reconnecting…" under
  it while the server is out of reach.

### Audio and subtitles

- Roku shows a subtitle track only with captions on, a Roku-wide setting.
  When Pley picks a track it turns captions on for that playback and
  restores them after.
- Subtitles look as the Roku's caption settings say (Settings →
  Accessibility → Captions style). The app never sets `captionStyle`,
  which would change them for the whole Roku.
- Text subtitles go to the Video node as WebVTT.
- **Multichannel audio** the Roku doesn't decode is converted by the
  server. The app tells it the most channels each codec decodes
  (`audio_decode_channels`, from `CanDecodeAudio` asked with `ChCnt`), and
  AAC in stereo only, as Roku's media spec lists it: a Roku Ultra plays
  5.1 AAC with no sound and no audio track, or closes the app. 5.1 AAC
  becomes E-AC-3 5.1 with a receiver that takes it, else stereo AAC, the
  video copied.
- **PGS subtitles** are drawn by the app over the video
  (`components/lib/Pictures.brs`), so the file plays as it is and HDR stays
  HDR. The app reports `hdmv_pgs_subtitle` in `subtitle_codecs` with
  `picture_subtitles_sideload`, and asks for no `subtitle_index` for them.
  The session's key opens the track's pictures:
  `/api/media/{key}/subtitles-{index}.json?at={ms}` lists each one's time,
  its place on the subtitle plane and its PNG beside it (named with the
  list's `at`). The server reads the pictures around `at` first: while the
  list isn't whole, the app asks again every 3 s from where the video is
  (at once after a seek), and keeps what it has. The subtitle plane goes
  over the picture as the web player puts it: a DVD-sized plane (576 lines
  or fewer) stretches over it, and an HD plane of another shape than the
  video (a film cropped to 1920×800) keeps its own, fitted to the screen.
  The file says only how its video is stored, so a video of 576 lines or
  fewer is taken to show as 16:9. A picture shows while the video plays,
  under the skip button and the player's controls and panels; paused, it
  goes. One that Up next's card would cover rises to end above the card
  while the card shows. The next picture loads in a second
  frame while one shows, and one that fails to load loads again 3 s later.
  The Video node tells its position every 0.2 s while pictures are drawn,
  else every second.
- The Subtitles and Audio panels list every track of the file, as the
  title's page does (Roku's own options list only text tracks, and a
  conversion's one audio): Subtitles (Off, then each, PGS too) and Audio
  (Automatic, then each). A pick there is saved for the show or movie, and
  the stream opens again where it was with it. The remote on the profile's
  other devices picks them the same way ([Remote control](#remote-control)).
  Options (\*) opens the Subtitles panel: the controls hold the focus, so
  Roku's own options don't slide in. Captions turned off in the Roku's
  settings turn the pictures off; turned on without a text track, they
  leave them be.
- A server that can't make the pictures has them burned in: the stream
  reopens where it was with `subtitle_index`, and caps without PGS in
  `subtitle_codecs` or `picture_subtitles_sideload` (to the server, a
  listed codec is the player's to show, never burned in), as for VobSub
  and DVB, which are always burned in. The app keeps burning them in until
  the player closes. That is an older server (`404` "unknown file", or
  "unknown playlist file" for a stream, as its keyed media knows no such
  name), a transcoder too old to copy the track (`503` "update it"), or a
  track that isn't PGS. Anything else (a disk asleep, the transcoder
  restarting or out of reach, the network) is asked again 3 s later:
  burning them in would need the same server.
- **Subtitle sync:** Left and Right move subtitles 0.1 s, up to 10 s either
  way. The server shifts text cues (`offset_ms`) and the stream reopens
  where it was; pictures drawn by the app move as the offset changes, and
  the stream plays on. The offset is kept per file per server (the latest
  50).
- **Find subtitles…** searches OpenSubtitles in the profile's subtitle
  language, or another that Language, above the results, picks
  (`components/lib/SubtitleSearch.brs`). OK on a result adds it on the
  server and shows it.
- The server picks the audio this Roku plays best in the profile's
  language. Any audio but the file's default makes the file a stream with
  its video copied.
- Tracks the Roku itself changes (its caption setting turned off, say)
  are saved for the show or movie as a pick in the panels is, so the next
  episode starts with the same tracks. Roku's audio tracks are matched to
  the file's only when their count and languages agree.

### Quality

The menu, Original and Automatic follow [QUALITY.md](QUALITY.md#the-menu);
the code is `components/lib/AutoQuality.brs`. On Roku:

- **Settings → Playback → Quality** is kept on the Roku. One chosen in the
  player's menu, or by the remote on another device, becomes the setting,
  and the title reopens at it.
- **Several sizes:** in an adaptive session the Video node moves between
  sizes itself. Other streams come in one size, so the app steps down.
- **Signals:** a wait is the Video node's `buffering` after at least 2 s of
  playing, and only when `bufferingStatus.isUnderrun` says it is for want
  of data. Network speed comes from the HLS segments' sizes and download
  times. Roku reports neither read-ahead nor dropped frames.
- Roku follows the rules for
  [players that go black between streams](QUALITY.md#players-that-go-black-between-streams):
  a conversion whose bitrate can change is lowered in place; the original,
  or a fixed-bitrate conversion, moves to a new session at least one
  quality lower after a wait of 2 s or more.
- **Memory:** each step down is kept 30 minutes per server and told to the
  server. When the server asks for a speed test, the app times 8 MiB of
  `GET /api/playback/speedtest`, giving up after about 3 s.

### Live TV

Live TV works as in the [Android app](ANDROID.md#live-tv). On Roku
(`components/screens/LiveTvScreen`, `LivePlayerScreen`,
`components/lib/Live.brs`):

- **Tabs:** Guide, Channels and, while there are recordings, Recordings,
  at the header's right as Android TV's; Up from Search, or from the
  cards, reaches them. Live TV opens on Guide or Channels, whichever was
  shown last, never on Recordings.
- **Paging:** channels come 50 at a time, and the guide only for those 50
  (`GET /api/live/guide?ids=`). A page of channels or a part of the guide
  that didn't load is asked for again once 10 s have passed, as the list
  moves (in the player, as the list moves or Up or Down is pressed); with
  nothing to show, the screen says why, with Try again.
- **Categories** run down the left under Search; Up and Down pass over
  the headings (Regions, More groups) in one move, as the list's own
  focus would otherwise not show past them. Rewind and fast forward
  move a screen at a time. The category, the tab and the last channel
  watched are kept per server and profile (registry section `liveViews`):
  the list opens at that channel, back from the player and after a
  restart.
- **Search** (the entry over the categories, or Replay) is typed on
  Roku's keyboard; Clear in it, or Back, goes back to the category shown
  before.
- **Guide:** Roku's TimeGrid, 50 channels by two hours at Android TV's
  scale (7.2 px a minute), each channel's cell Android TV's
  (`items/GuideChannel`): its logo on a plate, its number (a star for a
  favorite) over its name, the row with the focus filled. Its time bar
  is written as Android TV's: the day over the channels, each half hour's
  time in the app's clock ("11:30 AM", "11:30"), the day as the Date
  format writes it ("Fri, Oct 30", "Fri 30 Oct") where one begins, and
  the time now in a pill over the now line. The pill stays
  whole at the bar's ends (the guide opens with now at its left edge),
  and a time shows where it fits, clear of the pill and of the bar's
  end. The TimeGrid's own words there write the Roku's
  ("11:30 a.m.", its date), so they are clear. Play goes back to now with
  the focus on what's on. Rewind and fast forward are the TimeGrid's: a
  Roku pages its channels with them, whatever `ignoreTrickPlayKeys` says,
  so Android TV's two hours back and on aren't there. A program the focus
  reaches in the guide's last half hour brings it on, half an hour at a
  time, and the focus stays on its program as more of the guide loads. OK
  on what's on watches the channel; on a later program it shows its
  details, as Options (\*) does on any program (on a card, what's on),
  with Watch and the favorite.
- **Channels:** the other tab, as cards with what's on and what's next.
- **What's on moves on** each 15 s: the program above the guide, the
  cards in view and the player's banner and list show how far along it
  is. Once a program listed as on now has ended, the cards in view are
  asked for again, and in the player the channel playing
  (`GET /api/live/channels/{id}`), each at most once a minute. The guide's
  programs come six hours ahead, so the guide itself needs nothing new.
- **Back** goes up a step at a time: the guide back to now (when another
  time shows, or a program not on now has focus), a search back to the
  category before, the guide or the cards to the categories, then out of
  Live TV.
- **The player** tunes with `POST …/watch`, waits for the server's live HLS
  playlist (up to 50 s), then plays it with `Live = true`. Up and Down
  change channel, tuning 0.7 s after the last press. Left opens the
  channel list; Right or OK show the banner. Before its Live chip, the
  banner badges how the channel plays, as the player's controls badge a
  title's (`components/shared/MethodBadge`, in the same words and
  colors): only once the server has said, from the plan asked for once
  as the channel plays, and not while Up or Down lead to another.
  Options (\*) puts the channel
  in the favorites or takes it out, in the list the channel in focus,
  else the one playing, the banner showing its star. Leaving, or changing
  channel, sends `DELETE /api/live/sessions/{session}`.
- **Playback details** (Replay; the banner names the key, as the live
  player has no row of buttons for an Info button) show in the panel a
  title's player's Info opens, under the same title:
  Direct stream while the server copies the channel's video into its HLS
  stream ("Direct stream · Audio transcoding" when it converts the
  sound), else Transcoding; the provider's video and audio, and what the
  server makes of them (a transcode's size named as a file's is: "→ H.264
  4K", "→ H.264 1080p"); what the provider sends now, with the transcode's
  video bitrate; and the encoder, by the name people know ("NVIDIA
  NVENC"). They come from the session's plan
  (`GET /api/live/sessions/{session}/plan`), asked for again every 2 s
  while they show. Up and Down scroll them, Back or Replay closes them,
  and they close as the channel changes.
- **The channel list** opens on the category Up and Down go through, at
  the channel playing. Left in it lists the categories as Live TV does
  (OK on one lists its channels instead, Back goes back), and Replay
  searches every channel (Back leaves the search). A channel chosen from
  another category, or a search, makes Up and Down go through that one.
- **Failures:** a playlist the server doesn't give (a `503` while the
  provider sends nothing, or another failure of its), or a stream that
  breaks while its playlist is still there, tunes the channel again twice,
  after 1 s and then 3 s, before the notice says why; not when the server
  refused it (`409` every connection in use, `410`, `403`, `404`). Try
  again starts the count again. When the server doesn't answer at all,
  the app says it can't be reached, as on any screen.
- **Every connection in use (`409`):** the notice lists what each one
  plays and who watches it, "Recording" for one a recording holds
  ("Recording · 2 people" when its channel is watched too), and offers
  Watch here instead for those that may be taken over, never a
  recording's.
- **Taken over:** the server's `live_taken_over` event for the channel
  playing (the scene hands it to the player) stops it at once, before its
  stream breaks off. A stream that breaks asks its playlist again, and a
  `410` there stops it too. Either way the notice says "Live TV stopped"
  with the server's words, and Watch again in place of Try again. Taken
  while Up or Down changes channel, the change goes on, with no notice.
- **Radio:** a channel with no picture keeps its card with what's on.

#### Recordings

Live TV's Recordings tab, shown while there are recordings
(`has_recordings` in `GET /api/live`), lists them and plays them, resuming
where you stopped; recording, keeping and deleting are done in the web
app ([API.md](API.md#recordings)). On Roku
(`components/lib/Recordings.brs`, `components/screens/RecordingShowScreen`):

- **Rows**, as Home's, of wide tiles with the recording's picture:
  Recently recorded (the newest 20), Shows (one tile a show, with how many
  episodes and, in a badge, how many aren't watched, or the watched mark
  once all are) and Films. Under a title, an episode's number and
  subtitle, else its subtitle, else the day, the time and the channel. A
  row with nothing in it isn't drawn.
- **OK** (or Play) on a recording plays it, where it stopped unless it
  was watched; on a show, its page lists its episodes newest first, as a
  season's, and OK plays one; with its last recording deleted, the page
  closes, back to the rows. Neither opens the title's page. Up from the
  rows, and Back, go to the tabs.
- **Without channels**, Live TV is in the menu while there are recordings,
  and opens on them alone: no tabs, and nothing of the channels or the
  guide is asked for.
- **Up to date:** the list, and whether there are channels and
  recordings, are asked for again back from the player, and when the
  server says the recordings changed (`live_recordings_changed`) or one
  was watched (`user_state_changed`); whether there are channels, also when
  they change (`live_channels_changed`). The tab comes with the first
  recording and goes with the last; gone while it shows, the tab shown
  before it takes its place, with the focus on the categories. When the
  channels go and recordings stay, Live TV moves to the recordings alone;
  with neither, it says there are no channels.

### Remote control

The Roku obeys the remote on the profile's other devices that have one
([API.md](API.md#remote-control)), and plays what it casts here (Casts,
below); it shows no remote of its own and casts nothing. Its
players say what they obey when they start (`controls`), that they play
on a TV (`device_kind: "tv"`) and the name given to the Roku in its
settings (`device_name`, "Living room Roku"; a Roku nobody named goes by
its model, without the serial number Roku adds). Commands come on the
event stream, so like the other live updates they need an `http://`
server: from an `https://` one the players say they obey nothing, and
remotes offer only Stop. They obey:

- **Movies and episodes:** play, pause, seek and skip, and next where
  something can come next (an episode, a playlist's or collection's next
  entry). Next moves on without counting the title as watched; next with
  nothing after it does nothing; a video has no previous. The audio and
  subtitles, where the file has them (`audio`, `subtitles`), change as a
  pick in the player's panels changes them: saved for the show or movie, and the
  stream opened again where it was with them. The quality (`quality`), one
  of those the player's Quality menu offers for the file, changes as a
  pick there does: kept as the Roku's, and the title opened again where it
  was at it.
- **Music:** play, pause, seek, skip, next and previous, as Now playing's
  buttons and scrubber do, while other screens show too: previous more
  than 3 s into a track, or on the first, goes back to its start. Music
  stopped from another device or by an administrator stops, as a video
  does, saying who stopped it over Now playing, or over whichever screen
  is on top.
- **Live TV:** next and previous, channel up and down through the category
  Up and Down go through, round its ends. It has no pause or seek. Stopped
  from another device or by an administrator (`session_stopped`), it
  shows "Live TV stopped", saying who stopped it and, on a line of its
  own, their message, with Watch again, as for a connection taken over;
  a channel change on its way ends too.

Only the player of the session named acts on a command. A title or track
acts only while it plays or is paused: not while it starts, after it
stopped, or while it says what went wrong. Live TV changes channel while a
channel is still tuning too, as Up and Down do, but not after it stopped
or while it says what went wrong. A seek stays within the title and a
skip counts from where it is. Each change is reported at once, so the
remote sees it; another title, track or channel tells the server with its
own session, and the stream opened again for an audio or subtitle track,
or a quality, tells it as it plays. A play on a player already playing, a
pause on one already paused, or the audio, subtitles or quality playing
picked again, says so again at once, so a remote a little behind settles;
a track the file doesn't have, or a quality its menu doesn't offer, does
nothing. Every report of a video says which audio and subtitles play
(`audio_index`, `subtitle_index`, `-1` for none) and the Quality menu's
pick (`quality`: the setting, or Original for a file that doesn't offer
it, which then plays as it is), so the remote ticks them; music's say
none of these. A channel step that waits for the
next page of the category goes on only if the channel is still the one it
started from and none was picked meanwhile (from the list, or Watch
again), the same channel again too; tuning a channel again after its
stream broke off isn't a pick. A seek or skip while Up next counts down
puts Up next away, as Rewind does. The rule is
`components/lib/Remote.brs` (the step's, `components/lib/Live.brs`),
pinned by `packages/tv/test/fixtures/remote.json`, which the tests read
(the tracks and the quality by cases of their own).

A command never brings up the player's controls: the remote's pause
doesn't, where the person's own does, and a key of the person's after it
makes the pause theirs. What the remote did shows instead for 2 s in a
notice at the top right, as the Android TV player's toasts:
"Paused", "Playing", the skip asked for ("+30 s", "−10 s"), where a seek
went ("Jumped to 12:34"), and the audio, subtitles ("Subtitles off") or
quality picked, named as the player's menus name them
(`remoteNotice` and its neighbors in `components/lib/Remote.brs`). A
command that changes nothing shows nothing; next shows the title as it
begins, and Live TV's channel up and down the channel's card, as Up and
Down do. Music shows nothing of a command: Now playing is its controls.

**Casts.** While its event stream is open (an `http://` server, as for
the commands), the Roku is one of the devices the profile's remotes play
things on ([API.md](API.md#casting)): the stream names it a receiver by
the `client_id` its players send, a TV with the name its players give,
taking titles and playlists (`casts=item`) and channels while the server
has Live TV channels for the profile (`live`), and switching to the profile of a remote of another
profile that casts to it (`switch`), and opens again when the channels come or go. What a
remote sends plays as the Roku's own Play would, in place of what plays:

- a movie or an episode in the player, from the place sent, else where
  its page's Play starts it, with the audio and subtitles picked on the
  remote's page in place of the profile's choices for that play (asked
  for with the play request's `audio_index`, shown as the menu's pick, and
  not saved), where the file it plays (the version its page's Play
  would play) has them; a show or a season its next
  episode;
- an album or an artist as the music's queue, in order or shuffled, with
  Now playing; a track its album from it, from the place sent;
- a playlist as its page plays it: music as the queue, videos in the
  player one after the other, shuffled as its Shuffle does;
- a channel in the live player, Up and Down going through All channels.

A video or a channel playing gives way to it, as does music to a video.
"Playing from" and the remote's device ("another device" when it has no
name) shows for 4 s at the top, as the players' notices do (over the
video player, under the title it shows as an item begins); a show,
album, artist or playlist with nothing to play says "Nothing to play",
and what couldn't be fetched says why. A cast for another device, or one
that comes while the Roku is signed out, signing in or asking who's
watching, does nothing (a cast never gets past a profile's PIN), and of
two sent close together the later plays. The rules are
`components/lib/Cast.brs`; the scene (`components/MainScene.brs`)
fetches what a cast needs and plays it.

A remote on another profile of the household casts here too
([API.md](API.md#casting)): its cast names that profile (`profile_id`)
and carries a ticket (`switch_ticket`), and the Roku switches to the
remote's profile before it plays, with the switch-profile grant and the
ticket in place of a PIN (the remote gave its PIN, if it has one). What
plays stops first, and the switch waits for its last progress, its
stopped report and its session's end to reach the server as the profile
that watched it, within 5 s: what hasn't gone by then is dropped, never
sent as the remote's profile. Once switched, the Roku keeps the new
sign-in as a switch from "Who's watching?" does, starts again from Home
as that profile, and the cast plays over it, once. A switch the server
refuses (the ticket expired or was used: `ticket_spent`) or that fails
says "Couldn't switch to the remote's profile" for 4 s, and nothing
plays. A cast naming another profile without a ticket does nothing, and
any other cast that comes while the Roku switches is dropped; once
switched, casts play as ever, the new profile's own too. "Who's
watching?" still takes no casts: the person at the TV is choosing who
watches.

### Deep links

Pley plays what a Roku deep link names: a `contentId` and a `mediaType`,
given at launch or, while Pley runs, as an input event (the manifest's
`supports_input_launch=1`). Roku's deep-link tools and its external
control protocol send them; Roku's search doesn't, since Pley publishes
no search feed. `components/lib/DeepLink.brs` has the rules.

- The `contentId` is the title's id on the server the Roku is signed in
  to, as in `/api/items/{id}`, or a Live TV channel's for a live
  `mediaType`: a whole number from 1, nine digits at most.
- `movie`, `episode`, `shortFormVideo` and `tvSpecial` play the title
  as a cast of it does: a movie or an episode in the player where its
  Play starts it (at its place, with no Resume or Start over asked), an
  album or an artist as the music's queue. `series` and `season` play the
  show's next episode, as the show's Play does. `livefeed` and
  `sportsevent` tune the channel in the live player.
- A link waits for the sign-in and "Who's watching?" to be over and for
  the profile to be known, and plays once Pley is past them, or when Back
  leaves them; it never skips a profile's PIN. One that comes while a
  cast switches profiles waits for the switch, then plays in place of the
  cast, as the later of two casts does; a cast that comes after a link
  still waiting takes its place. A change of profile while the link's
  title is still asked for leaves it waiting, to play for the new
  profile.
- A link is for the server the Roku was on when it came. After a change
  of server it is dropped: the other server's titles have other ids. One
  that launches Pley before a server is chosen plays on the server then
  signed in to.
- While the server doesn't answer, the link waits: when its own request
  goes unanswered, the screen that says so shows, as for any screen's,
  and the link plays after "Try again", once the server answers. Over a
  video or a channel playing, it is dropped instead, and what plays goes
  on.
- Launched with a link, Pley fires Roku's `AppLaunchComplete` beacon when
  what the link names starts playing (for music, when Now playing shows),
  as Roku asks, not when Home shows under the player. A link that ends
  without playing (dropped, a title the server doesn't have, the player
  closed first) leaves the beacon to the first screen, as on any launch.
  The time spent on Choose your server, the sign-in and "Who's
  watching?" before it is left out of the launch's, between Roku's
  `AppDialogInitiate` and `AppDialogComplete`.
- A link without both, with an id that isn't one or with another
  `mediaType` leaves Pley where it is; one for a title the server doesn't
  have says so for 4 s, as a cast does.

To try one on a Roku in developer mode:

```sh
curl -d '' 'http://<address>:8060/launch/dev?contentId=<id>&mediaType=movie'
curl -d '' 'http://<address>:8060/input?contentId=<id>&mediaType=movie'
```

### Requests and Discover

Where an administrator has turned requests on, people ask for movies and
shows found on TMDB, administrators approve them, and Radarr and Sonarr
fetch them ([API.md](API.md#requests)). An administrator's Roku manages
them (a manager, below) once its sign-in allows `approvals`; one signed in
before is offered Sign in again. The rail shows what the profile may do;
its number counts what waits: a manager's pending and failed requests
(red while some failed) and their own news, anyone else's news.

- **Discover**, for those who may ask: a hero for the first trending title,
  drawn as Home's (its backdrop over the screen, its facts in a line, its
  main action a pill and Details a round button; once nothing of its kind is left to ask
  for, the limit's line in place of Request); when trending has nothing
  the profile may ask for, every row loads at once and the hero is the
  first title of the next one with any. Then rows of posters with their
  badges ("In library", "Partly in library", "Requested", "Declined"):
  Trending this week, Popular movies, Popular shows, Coming to cinemas,
  Popular anime, each loaded as it comes into view and ending with See
  all (a grid, a page at a time; after five pages in a row that leave
  it short of a screenful, as an age limit can, Look further asks for
  more, and after a page that failed, a tile says so, Select asking for
  it again); then Your requests, from the first one asked for. In the
  rows, an info block takes the place of the page over them, as on Home:
  the name of the title focus rests on, its facts as the hero's (year and
  kind, TMDB's rating, its badge) and two lines of its overview, and the
  backdrop becomes that title's, faint under the rows; a request has its
  name and its stage. The block shows as the rows take the focus, then
  follows once the focus has rested 0.4 s, so a held key draws nothing
  on its way; See all, a row still loading and a row's notice have no
  block. At the top,
  the way to the requests, with the number of what waits there: they are
  a page of their own reached from Discover, not an entry of the rail.
  TMDB is searched from Search. A poster opens the title's page, or,
  when a library the account can open has the title whole, the
  library's title, where it plays (a show partly there opens its page,
  where more seasons can be asked for).
- **A TMDB title's page:** backdrop and poster, year, runtime or seasons,
  certification, genres, rating, tagline and overview; one main action
  (Open, Request, Request more seasons, Tell me too) or the line that says
  why there is none (the limit and when it frees up, declined, not out
  yet); its request's stage and what can be done with it; rows of seasons,
  each saying how it stands, and the cast. A movie's Request asks first,
  saying what will happen; a show's opens **Which seasons?**, those left to
  ask for ticked, OK ticking or unticking one, then Request 3 seasons.
- **Your requests** (a manager's **Requests**): tabs by status, each
  with how many it holds (the statuses' counts come with a tab's list,
  and are asked for beside Needs attention's and Yours', which count
  only what they hold). A manager's open on Needs attention (pending,
  and failed ones the server won't retry, oldest first), Yours holds
  their own, and Filter keeps movies or shows, one person, or titles with
  some words (the Roku's keyboard). A card per request: poster, seasons,
  a stage pill (amber waiting for approval; blue approved, searching, or
  downloading with a bar and the time left; green in library; red
  declined or failed; gray gone), who asked and when, the reason or
  note. OK opens the title; the
  Options key (\*) offers Watch, Withdraw, Remove, Stop following or
  Request again, and to managers Approve, Try again, Decline, Decline with
  a reason… (the keyboard), Mark as added by hand and Delete; Withdraw,
  Remove and Delete ask first. Opening the account's own requests marks
  their news seen.
- **Search** shows up to 20 titles the libraries lack, read from at most
  3 of TMDB's pages, in a **Discover** row after the libraries' own, for
  those who may ask; OK opens a title's page (the library's title, as in
  Discover, for one a library has whole). When TMDB isn't answering,
  refuses the server's key or isn't open to the account, a tile says so,
  with Select to try again where that helps. TMDB is searched for the
  first 200 characters of the words. See all ends the row: a grid titled
  for the words ("Results for “dune”") of every title TMDB has for them,
  with its badge, a page at a time as See all's are; Back goes back to
  Search. A library title that was asked for shows its request's stage
  under the poster, and a show with seasons left to ask for ends its
  seasons with Request more seasons.
- **Ready to watch:** a requested title that arrives is told of in a
  card at the bottom right: its poster, "“The Last Lighthouse” is ready
  to watch." (a show's seasons once each batch is ready; "3 of your
  requests have news" for several that came while the app wasn't
  listening), Open and Close. It shows once the remote has rested for
  1.5 s and nothing else holds the focus: never over playing video, a
  sign-in, "Who's watching?", a dialog, a panel or a keyboard, nor on
  the requests, Which seasons? or Sort libraries; it waits for them. It
  takes the focus and gives it back when it closes: Close, Back, Up or
  Down, or 10 s untouched. Open opens the title (the requests, for
  several). A dialog over it leaves it waiting under the dialog.

Not offered: Approve's choices of profile, folder and seasons (on the web
and phones; Approve here approves what was asked), bulk approve and
decline, and the requests' settings (the web).

### Settings

Settings is in two panes, as the Android TV app's and the Roku's own: the
categories at the left, the focused one's rows at the right. Right or OK
on a category goes into its rows, Left or Back comes out again.

- **Profile:** the profile's picture or initial, its name and the
  server's address on top; then Switch profile, the audio and subtitle
  defaults, Language, Date format and Time format
  ([Language](#language)), Watch history, Sort
  libraries, Always start as, and Manage your account on the web, whose
  address (the server's, and `/account`) OK shows with what is managed
  there.
- **Playback:** Quality, and Play the next episode by itself (a switch;
  Up next counts down only while it is on).
- **Appearance:** Theme and Accent, each naming the one in use; OK on
  either opens the Appearance page on it ([Appearance](#appearance)).
- **Server:** the server's name and address, and Switch server.
- **Diagnostics:** the page that shows this Roku and what it tells the
  server it plays (`capsLines` in `components/lib/Caps.brs`), with the
  Roku's name under it.
- **About:** the app's version, Open-source licenses (Pley's license and
  the notices of what the package bundles), and TMDB's notice.
- **Sign out:** OK asks first.

Android TV's Audio and Subtitles & display are the Roku's own settings,
so the Roku has no such categories. Rows are as the Android TV app's: an
icon, the label and the current value under it, a chevron on a row that
opens something, the accent filling the focused one, its corners
slightly round; the category whose rows have the focus keeps a muted
fill, as it does while the rail is open over Settings. A row's choices
open in a side panel at the right, the current one checked. Each
category's rows are a list of their own, filled when what they show
changes, so moving between categories only shows another list.

Always start as, for a household of several profiles, names the profile
the app starts as, or Profile used last. As on the other TVs, the app
starts as the profile it was left on, but never past its PIN: without a
PIN it goes straight in either way, and with one Always start as opens
its PIN pad first, where Profile used last shows the profiles. Whether it
has one is kept in the registry section `household` each time `GET
/api/auth/me` answers, and forgotten when a sign-in or a switch changes
the profile; until the Roku knows, the start asks "Who's watching?". A
profile since gone from the household (deleted, or another account's,
signed in since) counts as Profile used last, as Settings then shows it.
It is kept on the Roku for each server.

### Appearance

Pley's nine themes and six accents ([THEMES.md](THEMES.md)), on a page
of Settings → Appearance laid out as on the other TVs, all on one screen:
Theme and its hint on one line; the themes, five to a row, each a card
with a small Pley in that theme's colors, its name and caption; Accent
and its hint; the accents in a row of chips, each a swatch in the color
it gives the theme in use and its name, Default (the theme's own) first.
The theme in use has its card's border in the accent and a check, the
accent in use its chip filled with the accent and a check for its
swatch. The focus, the tiles' ring, starts on the theme in use (on the
accent in use from the Accent row); Up and Down between the cards and
the chips land on the one in use. OK picks one, and it shows at once:
the page itself and the rail are drawn again in it, and the pages under
it are made again as they show again, as for a language
([Language](#language)). Back on Settings comes back to the row it was
opened from.

- **Kept for each profile on this TV**, in the registry section
  `appearance` by the server's address and the profile's id; nothing goes
  to the server. The pages inside a profile are in its pick (Midnight in
  its own accent for one that picked none here), at once on a switch.
  Outside a profile (choosing a server, signing in, "Who's watching?" and
  its PIN, the server gone at a start) the screens are Midnight in its
  own accent, and the profile's pick comes back as the app goes back
  inside it (`themeFor` and `themeOutside` in `components/lib/Themes.brs`).
  The registry also keeps the pick shown last, the profile's or Midnight,
  so a start straight into a profile is in its pick before the server has
  said who is signed in.
- **The colors** are `packages/themes/themes.json`'s, in
  `components/lib/ThemeTable.brs`, which `bun run themes` writes from it;
  `tests/themes.test.brs` holds every theme under every accent, and the
  players', to the file, and to the contrast the web's `palettes.test.ts`
  asks. The players (the video player and Live TV's) stay dark: in a
  light theme they draw in its dark twin's colors. So do the Roku's
  keyboards and PIN pad, and the dialogs that hold them, as the system
  keyboard does on Android TV: the Roku draws a black line between their
  keys, which only dark keys hide. Search's text box keeps the page's
  colors, as a search field does.
- **The themes' own colors, broadcast-safe artwork:** the app's screens
  draw each theme's exact colors, as the other apps do, so bslint's
  `color-cert` rule is off (`bslint.json`): it holds every color in the
  code to Roku's broadcast-safe range, where Roku's certification
  (requirement 6.4) asks it only of the store artwork and the splash
  screen. Those stay within it: the home screen's poster artwork and the
  splash screens are drawn through `scripts/broadcast-safe.mjs`, and
  `bun run check` fails on a pixel of theirs, or a `splash_color`, whose
  luma is darker than #161616's or lighter than #EBEBEB's
  (`scripts/broadcast-check.mjs`).
- **The logo** on the sign-in screens and the server-gone page, the
  Android TV app's mark and wordmark, is drawn in the theme's colors, a
  white picture per shape tinted (`components/shared/Logo`); the front
  poster's gradient is the front in `brand` under the front again in
  `brand-light`, fading out along the web's gradient.
- **Backdrops:** Twilight's sunset, Moonlight's moon, Nightshade's light
  and Sunshine's bubbles are one picture under every page, the web's
  `--glow` drawn at half the screen, and Sunshine's rainbow is over the
  open rail. A title's picture, and the fade from it to the page, cover
  the backdrop where they are, as the Roku can't mask a picture cheaply.
- **Sunshine is rounder**, as its web page is: the web's radii in Sunshine,
  doubled as every size here is, take the corners of tiles (their artwork,
  line and ring), the guide's logo plates, buttons, the player's controls
  and Skip intro from 8 px to 12, and those of chips, tabs, the cards here
  and the player's cards and toasts from 12 to 20. Its pictures are the
  others drawn rounder, under the same names in `images/ui/sunshine`;
  `themeShapes` in `components/lib/Themes.brs` picks the theme's, and each
  component sets them as it is made, the players too. Rows, menus, side
  panels and the rail keep their corners in every theme, and so do badges
  (the web's smallest radius, which Sunshine leaves) and the seek
  preview's frame, whose picture keeps square corners. The type stays
  Roboto: the web rounds it only where the device has a rounded type,
  which a Roku hasn't.
- **The Live TV guide** (Roku's TimeGrid) takes pictures, not colors: its
  boxes, focus and what has aired are drawn in every theme's colors by
  `bun run images` (`images/guide/`), and the tests check that every theme
  has its own. Its time bar and its overlay take `clear.9.png`, clear: a
  Roku draws the bar black and fades the grid's foot to black, which in a
  light theme left the times unreadable and a dark smudge under the rows.

### Language

The app is in English, French, Spanish, German (`de`), Polish (`pl`),
Turkish (`tr`), Simplified and Traditional Chinese (`zh-CN`, `zh-TW`),
Japanese (`ja`) and Korean (`ko`) ([API.md](API.md#language)), as the other TVs: the
account's language, else the one picked on this Roku, else the Roku's own
(`roDeviceInfo`'s `GetCurrentLocale`, where `fr_CA` counts as French and
`ja_JP` as Japanese and `ko_KR` as Korean), else the server's (`GET /api/server`), else
English.
`packages/tv/test/fixtures/language.json` pins that order, and the unit
tests run against it.

- **The globe:** Choose your server has a small globe at the bottom
  right, on the forget hint's line; the sign-in code has it at the top
  right, on the logo's line. It names the language shown by its two
  letters ("FR", "DE", "JA", "KO"), or 简 or 繁 for Chinese, filled with the accent
  only while it has the focus. Down reaches it on Choose your server and
  Up on the sign-in code; Left and Right never do. OK opens a panel:
  Automatic, with what that is on this Roku (its language, else the
  server's, else English), then English, Français, Español, Deutsch,
  Polski, Türkçe, 简体中文, 繁體中文, 日本語 and 한국어, the choice in force
  checked, nine in view (the list scrolls to the last two, which would reach
  past the screen's safe area). A choice shows at once and is kept on the Roku (registry
  section `language`); Automatic forgets it. Typing an address is a dialog with Roku's
  keyboard ([Dialogs](#dialogs)), which has no room for the globe.
- **At a start** the app shows the language it showed last, never another
  while it waits, which would flash. Signed in, it changes once the
  account has been heard (`GET /api/auth/me`); on a Roku in a language
  Pley doesn't have with none picked, once the server has said its own,
  asked again each time the event stream comes up.
- **A change** (another profile, signing out, Settings, the globe) draws
  the sign-in screens, "Who's watching?" and Settings again in place, the
  focus where it was. Any other screen is made again, the one on top at
  once and those under it as they show again, so Home's and the
  libraries' rows, whose titles the server writes, are asked for anew.
  The players play on, and their words come in the new language as they
  show them.
- **Settings → Language:** Automatic, with what that is on this Roku (the
  one picked with the globe, else its language, else the server's), then
  English, Français, Español, Deutsch, Polski, Türkçe, 简体中文, 繁體中文,
  日本語 and 한국어, each in itself. A choice is the account's, on all its devices
  (`PUT /api/me/language`), and shows once the server has it. A Pley from
  before languages keeps no account's language (its `GET /api/server`
  names none, and the route answers 404 or 405): there the row is this
  Roku's, as the globe picks it, with Automatic the Roku's own language,
  and a choice shows at once and is kept on the Roku. A server that
  answers 404 or 405 though it names a language is taken as one for as
  long as it is the server in use.
- **Settings → Date format and Time format**, right after Language, are
  this Roku's, kept in its registry (section `dates`). Date format offers
  Automatic, "5 Dec 2026", "Dec 5, 2026", "05.12.2026", "05/12/2026",
  "12/05/2026" and "2026-12-05", each choice named by today's date as it
  writes it; Automatic writes dates as the language shown does, except
  English, whose order follows the Roku's region (its account's
  country, else the region of its language): month first in the
  United States and the few regions that write it so, day first
  elsewhere. Time format offers Automatic (in English the Roku's clock,
  Settings → System → Time; 24 hours in the other languages, as most
  Rokus are set to 12), 24-hour and 12-hour, each with the
  time now. Automatic takes the server's default first, when an
  administrator set one in the server's Settings (`GET /api/server`'s
  `date_format` and `time_format`): the app writes with it, its
  Automatic choice shows it, and the registry keeps it under the
  server's address for a start before the server answers. It is asked
  again each time the event stream comes up, so an administrator's change
  reaches a Roku that stays on. A server's 24
  or 12 hours go for every language; a format picked on the Roku goes
  before the server's. A choice shows at once: every screen under
  Settings is made again as it shows, and the screen on top when the
  server's default changes. The rule, and the fixture the unit tests
  check it against, are in [TV_PLATFORMS.md](TV_PLATFORMS.md#dates-and-times).
- **Requests** to the server carry `Accept-Language` with the language
  shown. What the server writes in its own words, such as an error's
  message the app has none for, comes in English.
- **Dates, times and numbers** are written by the app in the language
  shown (`components/lib/I18n.brs`, `Format.brs`): "12,345", "12 345" or
  "12.345" ("12,345" in Chinese, Japanese and Korean; Spanish and Polish
  group from five digits, "1234", German and Turkish from four, "1.234");
  "Nov 4", "4 nov.", "4 lis", "4. Nov.", "4 Kas", "11月4日" or "11월 4일",
  unless another Date format is picked; times as the Time format says,
  Chinese's, Japanese's and Korean's 12-hour clock with its words before
  the time ("下午9:05", "午後9:05", "오후 9:05", Japanese's hours counted
  from 0: "午後0:30"). Turkish puts the percent sign before the number
  ("%42"). Counts take CLDR's plural forms: one and other in English,
  German and Turkish, one, many and other in French and Spanish, only
  other in Chinese, Japanese and Korean, and one, few, many and other in
  Polish ("1 film", "2 filmy", "5 filmów", "1,5 filmu").
- **Turkish's i:** its capitals are İ for i and I for ı, which UCase
  doesn't know: words the app writes in capitals (the Live chip, Live
  TV's list headings) take `i18nUpper`, which writes them the Turkish way
  while the app is in Turkish ("DİĞER GRUPLAR"). Languages sort the
  Turkish way too, Ç, Ğ, I, Ö, Ş and Ü each after the letter it looks
  like ("Hırvatça" before "Hintçe"), and Live TV's group search finds
  İ, I, i and ı as one letter ("türkiye" finds "TÜRKİYE"). Identifiers
  (codecs, containers, ids) are compared with LCase and UCase, which
  don't change with the language.
- **The words** are in `locales/<language>/<area>.json` (`en`, `fr`, `es`,
  `de`, `pl`, `tr`, `zh-CN`, `zh-TW`, `ja`, `ko`), in the other apps' format
  (i18next's: `{{name}}`, `_one`, `_few`, `_many`, `_other`; Chinese,
  Japanese and Korean write every count as `_other`), read with `ParseJson` an area at a time and looked
  up with the app's own `t()`: Roku's `tr()` follows the device's
  language only, so it can't show the account's. English stands in for a
  word missing elsewhere. The tests check that every language has every
  key, with the same values in it, that every key the code names is
  there, that every word is shown somewhere, that Turkish adds no
  suffix to a value (`{{name}}’de`) and Korean no particle
  (`{{name}}을`): its suffixes, and Korean's particles, follow the sounds
  of the word before them, which the words can't know.

## Building and testing

### How it works

| Path | What |
|---|---|
| `source/main.brs` | Starts the scene |
| `components/MainScene.*` | The screen stack, the HTTP agent for pictures, sign-in when the server ends it, what the user's remotes cast here, the theme shown, the dialog showing |
| `components/MusicPlayer.*` | The music queue on the scene's Audio node |
| `components/screens/` | One component per screen |
| `components/shared/` | Screen helpers (`Ui.brs`), the theme's colors (`Paint.brs`), title actions (`Titles.brs`), the dialogs (`DialogCard`), the language's globe and panel, the logo |
| `components/items/` | Tiles, rows, the player's skip button, the ready-to-watch card |
| `components/tasks/ApiTask` | The only code that talks to the server |
| `components/tasks/DiscoveryTask` | `pley?` to UDP port 7539 (`apps/server/src/discovery.rs`) |
| `components/tasks/EventsTask` | The server's event stream, on a socket |
| `components/lib/` | Plain BrightScript (no SceneGraph): the logic the unit tests cover |
| `tests/` | Unit tests of `components/lib` |
| `scripts/` | Test runner, smoke run, preview, bench, images |
| `locales/` | The words, in English, French, Spanish, German, Polish, Turkish, Chinese, Japanese and Korean (`<language>/<area>.json`) |
| `licenses/` | Notices for bundled third-party code (BrighterScript's `bslib.brs`) |

Rules the code keeps:

- All HTTP goes through `ApiTask`; the render thread never makes a request.
- The access token goes only in `Authorization: Bearer`, never in an
  address, including the Video node's and the pictures' HTTP agents.
- No token goes to the server's address before the server there proves it
  is the one signed in to, at that address
  ([API.md](API.md#telling-servers-apart)). The access token waits for a
  proof made on this network within the half hour, and the scene (its
  players, pictures and event stream) has the token only while one holds:
  `ApiTask` asks for the next proof before it lapses, and joining or
  leaving a network (Roku's link status) takes the token away until the
  server proves itself again. A request that gets no answer, or an event
  stream that fails when the server doesn't answer a request after it,
  takes the token away too until a new proof. A proof that fails is asked
  again every 30 seconds. A refresh, a profile switch with its PIN and
  a sign-out wait for a proof made then. What can't prove itself gets no
  token, and the app says that another device answers at the address
  and, for a server set up anew, to forget it under Switch server (* on
  it) and connect to it again, rather than to check that the server is
  on. Roku's transfers follow redirects, but a proof made at any other
  address than the one asked doesn't verify.
- Videos play from [keyed addresses](API.md#keyed-urls): Roku fetches a
  BIF file of seek previews without its HTTP agent's headers, so the
  previews come from the session's key, beside its media. So do the
  pictures of PGS subtitles and their list, fetched without the token.
- Refreshes run one at a time per server, and the new token pair is saved
  before use (a refresh token works once).
- A request goes with the tokens of the profile it was made for, or not
  at all: one waiting for a refresh or a proof, or refused while a profile
  switch was under way, is dropped once the switch has changed the
  profile, never sent with the new profile's pair.
- The User-Agent is `pleyRoku/<version> (Roku OS <version>; <model>)`; the
  server's `/link` page shows it.
- The event stream (`GET /api/events`) works with `http://` servers only:
  Roku's sockets have no TLS.
- Settings and views are kept in registry sections: `playback`,
  `subtitleSync`, `libraryViews`, `liveViews`, `household`, `startAs`,
  `requests`, `searches`, `language`, `appearance`, `dates`.
- **Colors** are the theme's, never written into a screen as such
  (`components/shared/Paint.brs`). The markup is written in Midnight's
  colors, which stand for their tokens: a screen made in another theme is
  recolored once as the scene makes it, and an item as a list makes it,
  so Midnight costs nothing. Code takes the theme's (`m.c.accent`), and
  colors from `components/lib` come in Midnight's for the screen to
  recolor (`uiThemed`). Black and white are only for what sits on a
  picture or a video. Pictures are white, tinted (`blendColor`). A theme
  picked makes the pages again rather than recoloring every node in
  place, as a language does.
- **Shapes:** the rounded boxes Sunshine rounds further (tiles, buttons,
  chips, cards, the player's controls) are the theme's: a component sets
  their pictures from `uiShapes()` (`Paint.brs`) once, as it is made,
  never on a key. Badges, rows, side panels and the rail name their
  pictures themselves, the same in every theme.
- Sign-in asks for `library play playlists profiles`, and `requests
  approvals` when the server's metadata lists them in `scopes_supported`
  (an older server refuses scopes it doesn't know). A sign-in from before
  requests learns it from the summary (`sign_in_again`), on Discover and
  the requests.
- **Requests' summary** (`GET /api/requests/summary`;
  `components/lib/Requests.brs`) decides whether the rail has Discover,
  the number on Discover's button and what the screens offer. It is asked
  with each profile, when the event stream connects, a second after
  request events (once for those that come together), after the person
  acts on a request, and each minute without the event stream. An older
  server's `404`, or a `403` from one built before apps could ask, turns
  requests off until the stream connects again or the app starts.
- **Request changes:** request events give every tile of their titles, on
  covered screens too, its new badge: the title's status for the profile
  (`GET /api/discover/{kind}/{tmdb_id}`, once a title for events that come
  together), never one request's. The screen on top that shows requests
  asks again; nothing reloads whole.
  Without the stream the requests, Discover's Your requests and a TMDB
  title's page showing a request ask each 30 s; while something
  downloads, title pages (TMDB's and the libraries'), the requests and
  Discover's Your requests ask each 10 s.
- **Notices** are kept per server and profile (registry section
  `requests`, the newest 40): what was told of each request once its
  card closed, so a title is told of once, on this Roku. The remote's
  rest comes from `TimeSinceLastKeypress` (whole seconds), looked at
  four times a second while a notice waits; a screen changing and a
  card closing count as presses.
- **Times** come as unix seconds, and the app writes them ("in 20 min",
  "3 days ago", "Nov 4", "9:05 PM") in the Roku's time zone and the
  language shown; TMDB's days
  ("2026-11-04") are written as they are.
- **Discover's pictures** come through the server at the size they are
  drawn (`w`), with the scene's HTTP agent like library artwork.
- Launch beacons: `AppLaunchComplete` once the first screen is usable;
  `AppDialogInitiate` and `AppDialogComplete` around a sign-in at launch,
  and, on a launch with a deep link, around every screen shown before
  Pley can be used (Choose your server, the sign-in and "Who's
  watching?", one dialog through all of them).

### Commands

In `apps/roku`, with Bun and Node 22 or newer. Bun runs the scripts, and
the tools (bsc, bslint) run on Node, since bslint's plugin loader needs
Node's `module.require`; so `apps/roku` has no `bunfig.toml`.

```powershell
bun install
bun run check     # bsc's compile check, bslint, the unit tests (CI runs this)
bun run smoke     # the whole app in brs-node, against a fake server
bun run bench     # the list work timed in brs-node
bun run preview   # the app in a browser, the keyboard as its remote
bun run images    # the nine-patch focus, watched-mark and globe images, the guide's in every theme
bun run themes    # components/lib/ThemeTable.brs from packages/themes/themes.json
```

- **Preview** serves the app on http://127.0.0.1:8086/. Arrows, Enter
  (OK), Esc or Backspace (Back), Space (play/pause), `[` and `]` (rewind,
  fast forward) and `*` (options) are the remote. It uses the smoke run's
  fake server, which approves the code itself; `--server
  http://<address>:7539` uses a real one; `--port` changes the port.
- **Unit tests** run `components/lib` and `tests/*.test.brs` in brs-node;
  each `sub test_…()` is a test.
- **Smoke run** starts a fake server (`scripts/fixture-server.mjs`; its
  requests and TMDB titles, all made up, in
  `scripts/fixture-requests.mjs`) and walks every screen, saving each in
  `out/smoke/`. It fails on a BrightScript error, a request without the
  User-Agent, an API request without `Accept-Language`, a token in an
  address, a token before the server proved
  itself (a refresh token without a proof made then), or a refresh token
  used twice. On the way it plays an episode whose PGS subtitles the app
  draws (their list asked for where it starts, then again until whole, and
  a picture loaded), then the same episode on a server without their
  pictures, which burns them in, and picks its subtitles from the
  player's menu; it jumps down a library with its A to Z,
  sorts it by bitrate and filters it by resolution, saves another's
  filters as a smart playlist, shows a library's collections by category
  and one category alone, plays a collection of movies and a smart one
  of shows, opens a Home row of two libraries' collections together and
  one library's from it, plays an artist's tracks, makes a playlist,
  plays a track from Now playing's Up next, shuffles the queue and puts
  its order back, plays a track from under an album's "Disc 2", opens
  the See all of Search's Discover row,
  asks for a movie and three seasons from Discover, approves a request,
  opens a title from its ready-to-watch card on Home (which waited while
  the requests showed), picks Twilight and Gold in Settings → Appearance
  (kept for the profile; the rest of the walk is in them), chooses Español
  in Settings → Language for the account (Home asked for again in it) and
  Automatic again, and checks
  that a server
  without requests is asked nothing but the summary, and that one without
  categories (`404`) shows a library's collections as a grid that opens
  them. In Live TV's Recordings it plays a recording where it stopped and
  a show's watched episode from its start, finds the tab gone with the
  last recording and back with the next, and on a server with
  recordings and no channels it opens Live TV on the recordings alone,
  asking nothing of the channels. The fake server also
  checks that a video's reports say which audio and subtitles play, and
  music's don't.
- **brs-node limits:** its own fonts, no video or audio (Skip intro, Up
  Next and its wait at the end, the title as an item begins, reconnecting,
  stalls, media that ends short, picture
  subtitles shown in time and the remote's commands, which a player obeys
  only once it plays, have only unit tests), sockets that connect but send
  nothing (the event stream, and the casts it brings, have only unit
  tests), one fetch at a time, the odd dropped key, and no measure of a
  Roku's speed. Its TimeGrid differs from a Roku's: it lays the duration
  over the width in view (a Roku over the screen's less the channels),
  draws the time bar under the grid's origin (a Roku above it) and lets
  rewind and fast forward through, so its pictures of the guide's time bar
  don't line up; a Roku's do.
- **Images:** `bun run images` runs `scripts/make_images.py` (Python
  standard library). The pictures of the Android TV look (`images/ui`:
  Lucide's icons from the Android app's set, rounded boxes as nine-patch
  pictures and Sunshine's rounder ones in `images/ui/sunshine`, the
  scrubber's parts, the player's scrim, the logo's shapes and the themes'
  backdrops from the web's `index.css`) come from
  `bun scripts/render-roku-images.mjs` at the repository root, through a
  headless Chrome or Edge, as the Kodi skin's do. The home screen icons and
  splash screens come from `bun scripts/render-icons.mjs` there too,
  within the broadcast-safe range ([Appearance](#appearance)).
- **Type:** Roboto, the Android app's static files (`fonts/`), in the
  Android TV app's sizes doubled (`components/shared/Type.brs`), which has
  every German, Polish and Turkish letter too (ğ, ı, İ, ş among them);
  Chinese in Noto Sans SC or TC, Japanese in Noto Sans JP and Korean in
  Noto Sans KR, which Roboto and the Roku's own font lack, each in its own
  region's forms of the characters, cut to the app's characters by
  `scripts/subset-roku-cjk.py` (run again when the Chinese, Japanese or
  Korean words change: the tests say when a font lacks a character). Noto
  Sans TC, JP and KR lack the 简 of 简体中文, which their cuts take from
  Noto Sans SC. A language's name in Chinese, Japanese or Korean, as in
  the language list, takes Noto in any language: Noto Sans KR for Hangul,
  which only it has, Noto Sans SC for Chinese and Japanese. Japanese draws
  the server's titles, names and channels in Noto Sans JP too, so its cut
  also has what Japanese text is written with: every kana (half-width
  katakana among them), the 2,965 kanji of JIS X 0208's first level and
  its symbols (all but ≒, which Noto Sans JP lacks), CJK punctuation and
  the full-width forms; a rarer kanji shows as an empty box. It also has
  what titles hold beyond ASCII and Latin-1, which English draws in
  Roboto: curly quotes and dashes, the Latin letters of Europe and Vietnam
  (Ł, ğ, ő, ș), Greek, Cyrillic, and signs such as € ™ №; those Noto Sans
  JP lacks are Roboto Medium's, scaled to its units. That cut takes about
  0.7 MB of the package, which Roku holds to 4 MB. Korean draws the
  server's titles, people, channels and profile names in Noto Sans KR
  too, so its cut also has every Hangul syllable and letter of KS X 1001
  (2,350 syllables, 51 letters), the set Korean is written in; a rare
  syllable outside the set shows as an empty box. It has the same
  characters beyond ASCII and Latin-1 as Japanese's, those Noto Sans KR
  lacks Roboto Medium's too, so a title with “”, –, Ł, ğ or Ж shows them
  in Korean as in English. That cut takes about 0.3 MB of the package. The Chinese cuts have only the app's own words,
  so a Chinese title, name or channel from the server shows empty boxes
  for the characters the app doesn't use itself: the whole Chinese sets
  don't fit in the package. Japanese and Korean have one weight each,
  Medium (`noto-jp-500.ttf`, `noto-kr-500.ttf`), for their regular, medium
  and bold text (`i18nFontFile`), and only the features a shaper applies
  to horizontal text: their titles have no bold, and their sizes still set
  them apart. The font check (`scripts/font-check.mjs`, run by the tests)
  asks each Chinese font, in its three weights, and the Japanese and
  Korean ones for every character of its language's words and the code's,
  the Japanese one for all of that Japanese text too, the Korean one for KS
  X 1001's Hangul, and both for every one of those other characters that
  Roboto draws. The scene
  gives every screen it makes Pley's type wherever the screen's markup
  still names a system font (`uiRestyle`, by size: the Roku doesn't say
  which are bold).
- **Tiles** (`components/items/Tile`) grow by their size, not a scale:
  scaled, Roku OS 16's Effect draws square corners again. Their items are
  24 px wider and 30 px taller than the picture, room the lists would
  otherwise cut the focused tile's ring at; the lists sit 24 px further
  left to match.
- **Lists** are `QuickList`, `QuickGrid` and `QuickRowList`
  (`components/shared/Quick*`), Roku's MarkupList, MarkupGrid and RowList
  that move the focus themselves: Roku's own glide to each item, which an
  app can't make shorter, made every press feel slow and left no highlight
  until it ended. They jump the focus at once (`jumpToItem`,
  `jumpToRowItem`), repeat a held key after 0.4 s and then every 0.09 s,
  and leave a key that moves nothing, and a RowList's Up and Down, to the
  list's own handling.

## Releases

The app is the `roku` unit in [RELEASING.md](RELEASING.md); its version is
the manifest's `major_version`, `minor_version` and `build_version`.

The manifest asks for SceneGraph 1.3, which Roku OS 15 and newer run and
Roku's certification asks for; `bsconfig.json` checks the code against
Roku OS 15 (`minFirmwareVersion`).

## Known limits

- No playback speed or audio delay: the Video node has neither.
- Shows have no Shuffle button; collections, playlists, artists and albums
  do.
- Live updates need an `http://` server; with `https://`, Home and the
  requests' summary refresh once a minute, the requests, Discover's Your
  requests and a title page with a request each 30 s. The remote on other
  devices reaches the Roku only through them; with `https://`, the Roku
  offers remotes only Stop and takes no casts, and a film or music
  stopped from another device stops at its next report (within 10 s while
  playing, 30 s while paused), a channel when its stream breaks off.
- Audio other than the file's default isn't played as it is.
- Text subtitles stay where the Roku draws them, under the player's
  controls while those show: moving them would change the caption style of
  the whole Roku. Picture subtitles, which Pley draws, go while paused.
- Live TV has no channel numbers to type: Roku remotes have no number keys.
- Live TV never plays as the provider sends it (Direct play): the Roku
  plays the server's HLS stream, not MPEG-TS.
- Not yet: an editable music queue.

