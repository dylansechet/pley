# Pley for Android

One app, `com.formandelement.pley`, for phones, tablets, Android TV, Google
TV and Fire TV (Fire OS 7 and later), on Android 8 or later. It is native
Kotlin and Jetpack Compose, playing with Media3: `MainActivity` on phones
and tablets, `TvActivity` on TVs. Pley's other TV apps ([Kodi](KODI.md),
[Roku](ROKU.md), [Samsung](TV_PLATFORMS.md), [LG](LG.md),
[Xbox](XBOX.md)) follow its TV screens. No store carries it yet, so you
sideload it.

This page is for working on the app. To install and use it, see
[Pley on an Android phone or tablet](guide/apps/android.md) or
[Pley on Android TV, Google TV and Fire TV](guide/apps/android-tv.md).

- [Install](#install)
- [Using it](#using-it)
- [Building and testing](#building-and-testing)
- [Releases](#releases)
- [Known limits](#known-limits)

## Install

Use the APK attached to an Android release (`pley-android-<version>.apk`),
or a debug build ([Commands](#commands)).

- **From a computer:** `adb install -r <file>.apk`. For a TV, run
  `adb connect <ip>:5555` first. On a Fire TV, turn on ADB debugging in the
  developer options before that.
- **On the device itself,** without a computer: the guide has the steps for
  [phones and tablets](guide/apps/android.md#install) and for
  [TVs and Fire TV](guide/apps/android-tv.md#install).

The app doesn't check for updates: install a newer APK over it.

Uninstall a debug build once before installing a release over it: they are
signed with different keys. Installing over the earlier web view app (0.1)
keeps its saved servers and asks you to sign in again.

## Using it

### Signing in

Phones sign in on the server's own page in the browser; TVs, and phones
without a browser, show a code and a QR code to approve at the server's
`/link` page, on a phone or computer. When the server requires two-step
sign-in, the sign-in screen says so, and whoever hasn't set it up yet does
it on that page as they sign in (for a code, on the device that approves
it).

Plain http is for the home network only. The app signs in and sends its
tokens over `http` only to a private address (`Transport` in `:core:auth`),
a Tailscale address included. A server reached over the internet needs an
`https` address, with a certificate Android trusts.

Before its token goes to the server's address, the app has the server
prove it is the one signed in to, at that address
([API.md](API.md#telling-servers-apart)): for the access token, a proof
made within the half hour on the same networks (joining or leaving the
default network, or any Wi-Fi or Ethernet, asks for a new one, and so does
a request there that got no answer); for the refresh token and a profile's
PIN, one made then. What can't prove itself gets no token: the app shows
what it saved and says "Another device answers there."

### Profiles

A TV starts as the profile it was left on, straight into Home, when that
profile has no PIN. In a household of more than one profile it asks "Who's
watching?" as it starts when that profile has a PIN, or while the TV
doesn't know whether it has one. Phones open on the profile used last, and
a sign-in on the profile picked while approving it. Switch profile opens
"Who's watching?" at any time. Back from there keeps the profile in use
and goes back to the page. A profile with a PIN shows a lock and asks
it on a number pad: a wrong one clears the dots, too many say how long to
wait, and a PIN locked after 100 wrong ones in a row stops the pad. Going
on as the profile a TV was left on asks its PIN at a start. A
profile that can see more and has no PIN takes its password: a phone signs
in again in the browser, and a TV shows a code to approve on a phone,
where its owner picks it.

A start never goes past a PIN, nor does what Android restores after it
ended the app, a page, a video or a channel: whoever is then chosen starts
on Home. With Always start as, it opens "Who's watching?" on the PIN pad of
the profile the TV was left on, and Back shows the other profiles. Whether
that profile has a PIN is its `has_pin` from `GET /api/auth/me`, saved with
the session, so the start reads it from the device; until the TV has heard
it for that profile, the start asks "Who's watching?".

### Language

Pley is in English, French, Spanish, German, Polish, Turkish, Simplified
Chinese, Traditional Chinese, Japanese and Korean. The app shows the language of the account, else this device's
(one picked with the globe, below, else the first of the device's
languages that Pley has), else the server language, else English
([API.md](API.md#language)): `language` of `GET /api/auth/me` and of
`GET /api/server`, which the app asks while signed in. Without an account
(no server chosen, or signed out of the one chosen), it shows this
device's. A code Pley doesn't have counts as none, and a region doesn't
count but in Chinese (`fr-CA` is French, `pl-PL` and `pl_PL` Polish,
`de-AT` German, `tr-TR` Turkish, `ja-JP` Japanese, `ko-KR` Korean).
Chinese is the one pair a tag's region or script chooses: `zh-CN`,
`zh-Hans` and plain `zh` are Simplified, `zh-TW`, `zh-Hant`, `zh-HK` and
`zh-MO` Traditional.

The screens shown before signing in have a globe, labeled with the
language shown by its mark ("FR", or "简"/"繁" for the two Chineses) and
heard as "Choose a language". On phones it is at the top left of the
sign-in screen (choosing a server, or typing its address) and of the code
screen, in line with their text; "Continue in browser" has an arrow out of a box, so
the globe only means the language. On TVs it is a small button at the
bottom right of "Choose your server", on the forget hint's line, and at
the top right of the code screen, on the logo's line: Down from the
buttons, or Up from Change server, reaches it, and Left or Right never
does. It opens **Automatic (English)** (the device's language where Pley
has it, else English), then English, Français, Español, Deutsch,
Polski, Türkçe, 简体中文, 繁體中文, 日本語 and 한국어, each named in itself,
the current choice checked: in a sheet on phones, in a side panel on TVs,
as Settings' choices open. A pick shows at once and is this device's
language, kept on the device and read before the first screen; Automatic
forgets it. Signed in, an account's own language comes first, and its
Automatic means this one.

Settings has a **Language** row, on phones at the top and on TVs under
Profile: **Automatic**, naming what that is on this device ("Automatic
(Français)": this device's language, or the server's on a device in a
language Pley doesn't have), then English, Français, Español, Deutsch,
Polski, Türkçe, 简体中文, 繁體中文, 日本語 and 한국어, each named in itself. A choice is the account's, on every
device it signs in on (`PUT /api/me/language`); it shows at once, and is
put back, with a word, if the server refuses. A Pley from before languages
keeps no account's language (its `GET /api/server` names none, and the route
answers 404 or 405): there the row is this device's, as the globe picks it, and
a choice shows and stays on this device. A language picked in the
system's settings is too. On phones the hint under the row says so:
what Pley is in on this device, and that keeping it for the account
needs a newer Pley on the server. A server that answers a choice 404 or
405 is taken for one such, though it names a language, until another
server is in use or the app starts again, so the row stays this
device's when Settings opens again.

The app remembers the language it showed last and starts in it, before
the server has answered; signed in, it waits for the account's language
before it turns to the device's, and on a device in a language Pley
doesn't have, for the server's, so no other language shows for a
moment. A Pley from before languages has no account's language to wait
for, and one an account saved means nothing there. Android 13 and later keep it as the app's own language, which
the system's settings list (Apps → Pley → Language); the app sets it
again as it hears the account's and the server's. A language picked
there is chosen as the app's own picker would choose it, and its System
default is that picker's Automatic: signed in, the Language row's, for
the account (refused by the server, the language the app goes by comes
back); without an account, the globe's, for this device. Below 13 the
app keeps it itself, and remakes its screens when it changes. A player open then
plays on: on Android 13 and later its words change where they are, below
the next time it opens.

Settings has a **Date format** and a **Time format**, beside Language:
on phones in their own group under it, on TVs under Profile right after
it. Date format offers Automatic, then 5 Dec 2026, Dec 5, 2026,
05.12.2026, 05/12/2026, 12/05/2026 and 2026-12-05, each written with
today's date; Time format offers Automatic, 24-hour and 12-hour, each with
the time now. Both are kept on the device, not for the account, and a pick
shows at once wherever a date or a time is written: item pages, Live TV's
guide and times, requests, the TV player's clock, the remote and the
dashboard. Automatic writes a date as the language shown does, except
English, whose order is the device's region's (the country of its first
language): month first in the United States and the few regions that
write it so, day first everywhere else. Automatic's clock is the device's
12- or 24-hour setting, followed as it changes. When an administrator set
the server's own Date format or Time format (`GET /api/server`'s
`date_format` and `time_format`), Automatic writes with that instead, and
its choice shows it; the app keeps the last the server said, for a start
offline, and another server's are its own. [TV_PLATFORMS.md](TV_PLATFORMS.md#dates-and-times)
has the rule every app shares, which
`packages/tv/test/fixtures/date-format.json` holds each app to.

Numbers follow the language shown, in the device's region when the device is
in that language (a zh-TW device keeps its numbers). The app's requests to
its server say the language shown (`Accept-Language`), in which the server
writes the titles of Home's and the libraries' rows; they are asked for
again when it changes.

An open page follows a change at once: its words, and the runtimes, times
left, "3 hours ago", episode numbers and track languages it writes. Tiles
already listed in a library, a collection or search results follow when
they load again. The names of audio and subtitle languages are the
language shown's own ("Anglais", "Inglés"), sorted as it sorts them. A
quality the server converts to keeps its name in every language ("8 Mbps
1080p"), as on the web. Playback details write their numbers as the
language shown does ("23,976 i/s" in French); Diagnostics writes frame
rates as the decoder gives them, the same in every language.

### Appearance

Pley's nine themes and six accents ([THEMES.md](THEMES.md)) are in
Settings: on phones the Appearance group's Theme row, which says the
theme and accent shown ("Midday · Miami"); on TVs the Appearance section
after Subtitles and display, whose Theme and Accent rows each say what is
shown. Each opens Appearance: the themes, each a small preview of Pley in
its colors with its name and caption, then the accents, Default (the
theme's own) first, each a swatch in the color it would give the page. A
phone shows two themes to a row held upright and three on a wider screen.
A TV shows them five to a row, the whole page on one screen as on every
Pley TV app, with each section's hint beside its name; focus starts on
the theme in use, or on the accent in use from the Accent row, and Up and
Down between the themes and the accents land on what is in use. The theme
in use is outlined and checked, and the accent in use filled. A pick
shows at once on every screen open, the players' too.

The pick is kept for each profile on this phone or TV, in the app's own
preferences, by its server and user id (one device can sign in to several
servers, where ids repeat); nothing goes to the server. A profile with no
pick on the device, or one this app doesn't know, shows Midnight in its
own accent. Outside a profile (choosing a server, signing in, "Who's
watching?" and its PIN), the app is Midnight in its own accent whatever
was picked, and the profile's pick comes back once the app is inside it
again; switching profile shows the new profile's pick at once. So that a
start inside a profile is in its pick from the first frame, the device
also keeps the palette to start in: the signed-in profile's pick while
the app is inside it, Midnight once it is outside one or signed out.

Colors come only from `packages/themes/themes.json`, which
`PleyPaletteTest` holds every theme and accent to. In a light theme the
players and Live TV's player, and all they draw over the picture, take
the theme's dark twin in the same accent. The logo is in the theme's
colors. Twilight's sunset, Moonlight's moon, Nightshade's light and
Sunshine's bubbles are one small picture the window's background
stretches, so neither scrolling nor focus draws them again, and the TV's
open rail has Sunshine's rainbow; a phone's tab rail and bar don't. On a
light theme a TV's backdrops are fainter, as the web's are. The system
draws the window before the app starts in Midnight's color, so a light
theme comes in after it.

### Phones and tablets

- **Pictures**, here and on TVs: a title without one, or whose picture
  doesn't load, shows its title's gradient (every app's) with Pley's mark
  on it, a glyph cut out of its front poster for the title's kind of
  library (a clapperboard for movies, a TV for shows, notes for music,
  a book for audiobooks, play for the rest); while a picture loads, the
  gradient alone. A tile's name is in its caption, not on its picture. The mark shows only
  where the title's name is by its picture (a caption, the line beside
  it): backdrops, people, Live TV's programs and a playlist's mosaic
  keep the gradient alone. The gradient and the mark are
  `packages/placeholder`'s, which unit tests hold the app's copies to.
- **The tabs** are a bar under the page on a phone held upright, with
  their names, and a rail beside it on a phone on its side, a tablet or
  a car's screen: icons alone, centered on its height and read out by
  name, the chosen one in the accent on a faint fill with an accent bar
  on its edge, as the web's sidebar marks it. A narrow car screen has
  the bar, its icons alone.
- **The player** shows its controls, the title with them, for 3 s as
  playback starts and as each later item begins (the next episode, a
  queue's next), where TVs show the title alone at the top; a tap shows
  them again.

### TVs and Fire TV

- Select opens, holding Select or Menu (☰) opens a title's actions in a
  panel over the page, which stays as it was, and Back goes back: to the
  page the rail opened as it was left, focus included.
- **Typing** (Search, a playlist's name, a request, a server's address):
  Select on a field opens the TV's keyboard, Gboard or Amazon's, whose
  Done or Search acts on the words; Back closes it, keeping them, with
  focus on the field. Amazon's keyboard shows the words in a box of its
  own, which follows each key.
- **The rail** lists, between the profile's avatar and Settings, Search,
  Home, Discover (or the requests), Live TV, the first six libraries in
  the server's order, **Libraries** when there are more (it lists them
  all), Playlists, Collections when there is no **Libraries**, Now Playing
  and the USB drive, each where it applies. Nothing makes way for
  another: entries are 40 dp tall on a 44 dp pitch, nine fit, and more
  scroll between the avatar and Settings, which stay put. Going down,
  focus moves until it is the fourth entry shown, then stays there while
  the entries move under it a whole entry a press, until the last ones
  show and focus goes on to the last; going up is the same backwards. An
  entry shows in the same place whichever way focus came, as in the app's
  lists, and none is ever cut in half. The closed rail shows the page's
  entry where focus on it would, so opening the rail moves nothing.
- **The player**: OK with the controls hidden shows them on the scrubber,
  as Up does (Down shows them on Play/Pause), and OK there plays and
  pauses. It seeks as YouTube's TV app does: Left and Right show the
  controls and move where it goes, 10 s a press (held, faster the longer
  it's held), and it goes there on OK, or by itself 5 s after the last
  key; Back lets it go. Fast forward and rewind (30 s) go without OK,
  400 ms after the last press. OK on the
  scrubber within two seconds of a seek plays on from there; later, it
  pauses. Play/Pause, the button or the remote's key, plays and pauses,
  and a seek waiting still goes. Up while a seek waits shows the chapters
  as a row of cards over the scrubber, on the one it was going to; the
  Chapters button shows them on the one playing. Left and Right go
  through them, OK goes to one, Down or Back closes them, and so does a
  media key's seek (Previous, Next, fast forward or rewind).
- A direction key held for 400 ms, about when the system's own repeats
  begin, moves focus by itself, every 45 ms (about 22 a second), on the
  app's own clock: the system's repeats come unevenly, so the app drops
  them. A press that lasts a little longer than most, as a remote's can,
  still moves focus once. A held Left or Right slides a row on at that
  pace, a tile every 45 ms, under a ring that stays still at the row's
  left edge, the tiles keeping their resting look; when the key comes up,
  focus lands on the tile under the ring (or the next one the way the row
  was going) and the row settles there. Near a row's end, where tiles no
  longer reach that edge, focus steps across them instead. A held Up or
  Down glides a page of rows (Home, an item page, search) or a grid on a
  row at each step, each glide a little longer than the step, so the page
  never stops; in a grid the tiles keep their resting look under one ring
  that stays still where focus is going, until the key comes up. A press
  moves a row, a page or a grid over 150 ms, eased out, and so does Up
  from the rows of Home or an item page, or from a collection's grid, to
  its top. A tile's focus look comes in over 150 ms, eased out, and goes
  over 120 ms, eased in, with the native Samsung app's curves; where a
  held key's slide or glide stops, the still ring goes at once and the
  tile's look comes in that way. Elsewhere under a held key a tile's focus
  look changes evenly from one tile to the next, and backdrops and info
  blocks wait until the key comes up; after a press they follow focus
  at once, and only what costs a request (a title's details, for the
  block's summary and badges) waits for focus to rest 400 ms. With Reduce motion a held key
  steps focus a tile or a row at a time and nothing slides.
  Search's recent searches move only when the next chip would pass the
  gutter or the safe area's edge, and then glide as a row does.
- Home's hero features mostly what the web's banner does: the newest
  movies and shows not yet watched that have a backdrop, a library's at a
  time, then My List's (the newest watched ones once everything has
  been). Every third title is one of the libraries' Top Rated not yet
  watched, the same ones all day and others the next; the first two are
  always the newest, so the title Home opens on never changes as the top
  rated ones come in. On a phone's banner too. It takes
  turns through them: it turns by itself every 9 s while no key is
  pressed, each press starting the time over, and Right from its last
  button (My List) stays there. Dashes at the
  top right, one per title, show which is on, its dash longer and
  filling with its time. Up from the buttons reaches them: they take
  focus as one button, Left and Right turn to the title before or after
  (round the ends), Select goes on, and Down comes back to Play; a turn
  made there, or by itself while focus is there, leaves focus on them.
  With Reduce motion the hero never turns by itself, and the dashes
  still turn it. With nothing to feature, the hero is
  Continue Watching's first and stays. On a phone the same titles are a
  banner under a clear top bar, swiped between and turning by themselves
  (not while touched, scrolled away, or with Reduce motion).
- On a TV the hero is off unless Settings → Subtitles and display →
  Home banner turns it on. Without it, Home opens on its rows, focus on
  the first tile, the backdrop and the info block following focus as they
  do in the rows, and Back goes to the rail. Nothing is featured, so
  neither the featured titles' details nor the libraries' Top Rated rows
  are asked for. A phone always shows its banner.
- A held key never leaves its list, as on a TV's home screen: it stops
  on a row's first or last tile, on a page's first or last row, and at a
  grid's edges, wherever the list is (Home, a show's page, search, a
  library, collections, playlists, Live TV, Settings). The rail, a
  page's hero, the A to Z jump and the chips or tabs above a grid take a
  press of their own, once the key has come up or at the edge. In a
  grid, Up and Down keep the column, held too. Coming back to a
  grid (Back from a title or its actions, Right from the rail, Down from
  the chips) lands on the tile focus left.
- On a show's page, Up from the episodes and Down from the buttons go to
  the tab of the season shown; another season shows once focus rests on
  its tab, 150 ms. The two seasons on each side of the one shown have
  their episodes asked for ahead, the next ones first, so a season shows
  with them. Seasons with posters of their own are a row of posters in
  the tabs' place: resting on one shows its episodes under the row, and
  Select goes down into them, on the episode to watch. An episode opens
  its own page, whose season row starts on it and marks it, with a thin
  ring and its title in bold, while focus is elsewhere; there, Select on
  the same episode plays it and another episode's page takes the page's
  place, so Back is where the first was opened from: the show, on the
  season and the episode it was opened from. A title's page
  whose details are held in memory (seen before, or asked for ahead)
  draws itself whole in its first frame, and one that isn't shows its
  outline only after 150 ms. A show with more than 12
  seasons lists them newest first, Specials last (the phone's season
  picker too), and the tabs or posters open with the season shown in
  sight, wherever it is along them. The season shown first is the next
  episode's while the show is being watched (an episode started, or some
  watched and some not); a show not started, or watched to its end,
  opens on the first season listed, the newest of a long show, since
  the server's next episode is then only its first.
- What follows a title's buttons shows whole above the screen's bottom
  edge with the page at rest: a show's season posters with their names
  and episode counts, the episodes with their titles, or the first row
  with its names. For that the room under the buttons closes up, by 28
  dp at the most; then the description gives up its third line; then
  the line of who made it goes, before the description's second.
- Pictures wait while a key is held: the tiles a row slides past or a
  page glides past ask for none, unless the memory cache has them, and
  no backdrop is fetched ahead; where the key comes up, the tiles on
  screen and just past it load, with the backdrops around the focused
  tile. Every page's rows ask for the pictures ahead of them, a screen
  and a half, and stop asking for those the row has moved past.
- **Fire TV** runs the same APK and TV screens. The app spots it by the
  `amazon.hardware.fire_tv` feature and follows Amazon's player guidelines
  (asynchronous decoder queueing, surround from Fire OS's audio setting,
  Alexa's play and pause). Fire OS 16 asks for the nearby-devices
  permission before the app searches the network. An Appstore app's
  tile is the 16:9 icon in its listing
  (`deploy/stores/tv-banner-1280x720.png`, the mark and name); a
  sideloaded app's is drawn from the app's icon, squeezed into a square in
  the middle of a gray tile, whatever its shape or banner.
- **Watch Next** (Android TV and Google TV): the home screen's row shows
  the profile's Continue Watching, ten at most.
- **Music** plays on behind the app's pages and under the screensaver,
  and pauses when Home or another app takes the screen, or the last Back
  leaves the app: Android TV's guidelines let audio go on in the
  background only with media controls on the home screen, and Google
  TV's has none. Back from Home or another app, it plays on from where
  it was, as on Samsung TVs, unless it was played or paused from
  elsewhere meanwhile or a Watch Next program brought the app back.
  Music that was paused stays paused.
- **Videos and channels** end as Home, another app or standby takes the
  screen. Back from there a video starts again where it was, paused if it
  was, and a channel is tuned again, also after Android has ended the app,
  though never past a PIN.
- **Dolby Vision and HDR** go by the display mode each video plays in: the
  one in use, or the one of its size the TV switches to for the frame rate
  (the device's match-content setting, or Settings → Playback; not for
  items under 10 minutes, nor once switching has timed out twice on that
  display). The app judges this before asking the server, so the server is
  told Dolby Vision only for a video the screen will show it in. A format
  turned off in the system's settings isn't used; Android says so only in
  a mode that lists it, so the app remembers it for each display. Dolby
  Vision the screen doesn't show plays as its HDR10, HLG or SDR base layer
  (a download of profile 5, which has none, on its Dolby Vision decoder),
  and the player's details say why ("HDR10 (Dolby Vision base layer, as
  this screen doesn't show Dolby Vision)"). Their Decoded line names what
  the decoder makes: HEVC and HDR10 for a base layer. A stream the server
  repackages keeps its Dolby Vision in MPEG-TS segments, which can't say
  so: its playlist does ([API.md](API.md#dolby-vision-remuxes)), and
  Media3 reads that for the track but not for the samples it hands the
  decoder. The player names those samples as their track, so they go to
  the Dolby Vision decoder as a file played as it is does. Media3's
  MPEG-TS reader also leaves each frame's Dolby Vision metadata out of
  its sample (the RPU, a NAL unit of its own after the frame's slices),
  and the decoder then shows the base layer alone, HDR10: the player
  ends each sample after the RPU, as a file's samples end.

### Remote control

The phone is a remote for the profile's other devices, and sends them
what to play (Play on…), the household's other profiles' devices too,
which switch to the phone's profile first; phones and TVs alike obey a
remote and play what one sends them. A TV shows no remote and has no
Play on….

On the phone, while another of the profile's devices is on, playing or
not, Home's top bar has the remote's button, beside the profile's
avatar, in the accent while one of them plays (TalkBack says "Remote, 2
devices playing" or "Remote, 1 device ready to play"); the other tabs
reach the remote through the bar below while the phone controls a
device. The devices are the receivers (`GET /api/remote/devices`, the
apps that take casts) merged with the sessions (`GET /api/sessions`) by
`device_id`, both read again on `sessions_changed`, `session_stopped`
and each time the event stream connects; a session whose device takes no
casts (a Jellyfin or Plex app) is listed too, and a device with several
sessions shows its newest. The phone's own sessions are left out (its
players say which they play), and so is its own receiver. The phone asks
for the household's too (`?household=1`): for a home member, the
receivers include the other profiles' devices that switch to the
caster's profile, each with the profile it is on (`profile`); what those
play stays their profile's, so they are listed as on it, not playing.
It asks for the devices on the server's network too (`&nearby=1`):
Google Cast and AirPlay devices the server plays on itself, each with
its `protocol`, which their row says (**Google Cast**, **AirPlay**)
while they play nothing.

The button opens the remote, a sheet of **Your devices**: a row for
each, those that play first, then the profile's own, then the other
profiles', each by name (**Unknown device** when the server can't name
it; two of the same name are numbered), with an icon for its kind (TV,
phone, tablet, computer, browser, other), and what it plays (an episode
as "Show — S1 · E2 — Title", a channel as its number and name) with a
thin bar of how far, or **Ready to play**; another profile's device says
whose it is, **On Sam's profile**. Choosing one that
plays shows its controls in the list's place; Back, or the arrow by its
name, goes back to the list. A device ready to play is only listed: it
has nothing to control. With one device only, playing, its controls show
at once.

While the phone controls what a device plays, a bar above the tabs, over
the mini player when music plays here too, says **Playing on** the device
(**Paused on** while it is paused) and what plays there, and opens that device's controls. The phone
controls it once it sends it a command from the remote, or with Play on…:
the bar then says **Starting on** the device until what it sent plays
there (not what played there before), and turns into **Playing on** in
place, with no toast and no sheet coming up over it; what others play on
their own shows no bar. The bar keeps to that device
through a title ending into the next one, and lets go once the device
has played nothing for 5 s (stopped, or at the end). A cast that hasn't
started playing within 30 s isn't waited for, so what plays there later
isn't taken for the phone's.

A device's controls, top to bottom:

- the poster or the channel's logo, and what plays: an episode's show,
  season and number over its title, a track over its artist, a channel's
  number and name over Live TV, a movie over its year;
- how far it is, estimated each second while it plays from the last report,
  its age and the time since, by the phone's clock: a slider when its player
  seeks, a bar otherwise. On Live TV, the program on, a thin bar of how far
  it is by the phone's clock, from when it started to when it ends (the
  channel's `now_start` and `now_stop`), its times as Settings' Time format
  writes them ("20:00 – 21:00"), and **Next:** the program after it; no seek
  bar;
- **Skip Intro** or **Skip Credits** at the end of the poster's row while
  what plays is in an intro or the credits of its file (the session's
  `markers`), from the start until a second before the end, where its
  player seeks: a seek to where the player's own button lands, just before
  the intro ends or at the credits' end. The title gives way to it;
- the transport, one centered row: previous, back 30 s, play or pause,
  forward 30 s and next, each where its player declares it. Next shows
  where its player declares it or what plays has a next by nature (an
  episode, a track), dimmed when the player didn't declare it; a movie
  whose player declares none has no next. Where only one of previous and
  next shows, the other's place is kept, so play stays in the middle. On
  Live TV, play or pause only where its player declares pause,
  then a channel rocker: one rounded pill holding channel down, the word
  **CHANNEL** and channel up, each dimmed when the player can't change
  channel that way;
- on the left, **Audio**, **Subtitles** and **Quality** as icons, each
  where its player declares it and has a choice: more than one audio
  track, any subtitles, the qualities its Quality menu offers for the file
  (the session's `qualities`). A long press says which is which; each
  opens a menu, showing as selected while it is open, of the tracks
  labeled as the phone's own player labels them, or of the qualities, the
  one playing ticked (no quality is until its player says which);
  Subtitles starts with **Off**. Then the device's volume, a slider read
  out as a percentage, where its player declares `volume` and has said
  the level (a Google Cast device's, `volume` 0 to 100); the level let go
  of goes as `volume`. On the right, **Stop**, which asks first
  (**Stop playing on** the device?, Stop or Cancel).

What a command asks shows at once, with nothing said while it waits:
the place a seek or a skip goes (a skip goes from there), playing or
paused, the track or quality picked. A next or previous dims the title
and the transport until what comes next shows. A command waits up to 5 s
for the list to show it acted (a new state, a new title, a report from
where it was sent, the track or quality picked); without one the
controls say the device **didn't answer**, until the device reports
again, and show what it plays. A next or previous with nothing there
changes nothing, and isn't a failure. A next, or a track or quality its
player plays as a new session, ends one session before the next one's
is listed: until then, for up to those 5 s, what played stays on the bar
and in the sheet, and the device stays listed even if it takes no casts.
Refusals are said plainly: the device isn't playing any more, can't do
that, or too many commands at once.

The players obey the remote on the profile's other devices
([API.md](API.md#remote-control)), on phones and TVs alike, and say what
they obey when they start (`controls`), with the device's name from
Android's settings (else its model) as remotes show it, and whether it
is a TV, a tablet or a phone (`device_kind`: a TV in the TV interface,
else a tablet when the screen is at least 600 dp at its narrowest). They
obey:

- **Movies and episodes:** play, pause, seek and skip, and next where
  something can come next (an episode, a playlist or collection). Next at
  the end does nothing, and says nothing on the device; a video has no
  previous. Audio and subtitles, where the file has them, change as the
  player's own track menu changes them, and are remembered the same way:
  another track in the file as it plays switches at once, one a stream
  doesn't carry, or picture subtitles to burn in, starts a new session
  where it is. The quality changes as a pick in the player's Quality menu
  does, and is kept as its pick the same way. A pick of what plays
  already is said again at once.
- **Music:** play, pause, seek, skip, next and previous, as the buttons:
  previous more than 3 s into a track goes back to its start.
- **Live TV:** next and previous, channel up and down in the order the
  player goes through. It has no pause or seek. Stopped from another
  device or by an administrator, it shows **Live TV stopped** and says who
  and why, as for a connection taken over.

Only the player of the session named acts on a command, a seek stays
within the title, and a skip counts from where it is. Each change is
reported at once, so the remote sees it, and a play or pause that changes
nothing is reported too, so a remote a little behind settles. A video's
reports say the audio and subtitles it plays (`audio_index` and
`subtitle_index`, `-1` for none), and its Quality menu's pick (`quality`:
`auto`, `original`, `8m`…); a track that needs a new session is said by
that session as it starts, not by the one it replaces, and a quality is
said at once and again as its session starts. While a
player has a session, the event stream stays open in the background too,
so music playing with the screen off still hears the remote; it closes
once playback ends, once music has been paused for 90 s (the server's
window for a session it hasn't heard from), or on signing out. The
phone's video player, its screen left, obeys nothing until it shows
again: its engine is stopped, and a next episode would play with no
screen. What the server's events change meanwhile is fetched again
on coming back, not in the background.

A command never brings up a video player's controls: whoever sent it is
on another device. What it changed shows as the player's toast instead,
for 2 s on a TV, top right, and as long as the phone's toasts: "Paused",
"Playing", "+30 s" or "−10 s" as far as a skip asked, "Jumped to 12:34"
where a seek went, and "Audio: …", "Subtitles: …", "Subtitles off" or
"Quality: …" as the menus name them. A command that changes nothing says
nothing, and the next episode shows its title as it begins. The remote's
pause is the remote's until anyone plays again: it doesn't bring up the
controls as another pause does on the phone, and controls already up
hide as they do while it plays. A key or a touch on the device makes the
pause the person's own, and the controls then stay.

#### Play on…

On the phone, what a page plays goes to another of the profile's devices
that takes it ([API.md](API.md#casting)): a receiver whose `casts` names
`item` for titles, music and playlists, or `live` for a channel; a Google
Cast or AirPlay device takes a movie, an episode or, where it lists
`live`, a channel alone. **Play on…**
shows only while one does:

- beside Play on a movie's, an episode's, a show's and a season's page,
  a square button as tall as Play: a title being watched starts there
  where its Resume would (`start_ms`), with the audio and subtitles picked
  on the page (`audio_index` when a track is picked, else the device plays
  its best of the language as Play does; `subtitle_index`, `-1` for none,
  when the file has subtitles), and a show or a season plays its next
  episode;
- beside Play and Shuffle on an album's and an artist's page;
- under Play on a playlist's page, where the row beside it is full;
- as **Watch on…** under Watch in a program's details in Live TV, and
  in the live player's bar;
- in an item's actions (a long press on its tile or row, a track's too),
  after the ways to play it here.

It opens a chooser of those devices as the remote lists them: an icon for
the kind, the name, and what each plays now or **Ready to play** (**On
Sam's profile** for another profile's). An album, an artist or a
playlist has a Shuffle switch, which makes it **Shuffle on…** and sends
`shuffle`. Picking a device sends `POST /api/remote/devices/{id}/cast`;
once it is on its way the chooser closes, and the remote's bar says
**Starting on** the device, then **Playing on** once what it was sent
plays there; it opens the device's controls. Music playing on the phone
pauses once the device took the cast, as for a video, so it doesn't play
in two places; its Play takes it up here again. The live player closes as
its channel goes to the device, and the bar follows it the same way. A refusal is said under the
devices, and another can be picked: the device **isn't on any more**
(`404`), **can't play that** (`409`), **Too many at once** (`429`), and
for a Google Cast or AirPlay device, it **can't reach this server**
(`409 cast_unreachable`) or **didn't play it** (`409 cast_failed`), and
for a channel there, it **can't play the channel: all Live TV
connections are in use** (`409 connections_full`), else the server's
own words.

The server answers a cast to a Google Cast or AirPlay device once the
device plays, stopping one that hasn't after 3 minutes: the device's row
shows a spinner meanwhile (read out as **Starting on** the device), the
other rows wait, and the phone waits up to 4 minutes for that answer,
which can come a few seconds after the server stopped it, and for a
pairing's, where its other calls give up after 10 seconds without one.
The cast is the activity's, not the chooser's: closing the chooser
meanwhile, or the phone turning, folding or switching to dark mode,
doesn't call it off. One cast goes at a time in a window, as on the web:
the chooser opened again meanwhile shows the spinner on that device and
its rows wait (the live player, a window of its own, keeps its own). Once
the device took it the remote's bar follows it, and the chooser it was
sent from closes, not one opened since. What else it comes to shows in
the chooser open then, as in the one that sent it: a refusal under its
devices, the pad. With no chooser open it is a toast: a refusal in the
same words, and for an AirPlay device that asks for its code then, which
isn't asked to show one as there is no pad to type it on, that it
**wants pairing first: choose it in Play on… again**. The live player
shows those toasts over its picture.

An AirPlay device the server hasn't paired with answers the cast `409
pairing_needed`. The chooser asks it to show a code (`POST
/api/remote/devices/{id}/pairing` with no `pin`) and shows the pad in the
list's place: **Pair with** the device by its name, **Type the code** the
device **shows** (by its name, as a Mac takes AirPlay too), and that
everyone in the home can then play on it. Where the
server says how many digits the code has (`digits`, 4 on an Apple TV), the
pad shows that many dots and sends it at the last one; a TV can be set to
use a password instead, so with no `digits` it waits for OK, taking 4
digits at most, as the server does. The code goes as `pin`, and once
paired the cast goes again. A wrong code shakes the dots and says so
(`403 wrong_pin`); a device that takes no other try yet (`429`) says so
on the pad too. **No code showing? Show it again** asks the device for
a new one, and a refusal of that is said on the pad. Any other refusal of
the code goes back to the list and is said there. An answer that comes
after Back closed the pad doesn't open it again.

A device of another profile of the household plays as the phone's
profile: the cast names that device's profile (`profile_id`), and the
device switches to the phone's before it plays. When the phone's profile
has a PIN (`has_pin` of `GET /api/auth/me`, or the server answering
`403 pin_needed`, for a PIN set since), the chooser shows **Enter your
PIN** in the list's place, the PIN pad of "Who's watching?" with the
device's icon and what it is for ("Den TV switches from Sam's profile to
yours"), and sends the cast again with `pin`. A wrong PIN shakes the dots
and says **Wrong PIN. Try again.**; after too many, the server's words
say how long to wait (`429`); a locked PIN stops the pad, and **Back to
the devices** leads back to the list, as Back and the arrow by the
device's name do. Any other refusal goes back to the list and is said
there.

#### Taking casts

Phones, tablets and TVs play what the profile's remotes send them
([API.md](API.md#casting)). While the app is in front and signed in, its
event stream names the device as a receiver: its install id (the
`client_id` its players send), its name and kind as its play requests
give them, and what it plays, titles always and Live TV's channels while
Live TV is open to the profile (the stream waits up to 2 s for Live TV's
summary as it opens, so it doesn't open twice), and that it switches to
the profile of a remote on another profile of the household (`switch`,
as in `casts=item,live,switch`). In the background, where
a player keeps the stream open, it names none: going there and back opens
the stream again, and nothing cast plays while the app is hidden.

A `cast` for this device's receiver, heard while the stream names it,
plays as the app's own Play on that page would: a movie or an episode in
the player, from `start_ms` when given, else where Play resumes, with the
audio and subtitles cast (`audio_index`, `subtitle_index`, `-1` for none)
in place of the profile's saved choices for that play, not saved, a track
the file it plays doesn't have leaving the choice to them; a show or a
season its next episode; a track, an album or an artist in the
music player, shuffled with `shuffle`, else a track from `start_ms` when
given; a playlist from its first entry
(a random one with `shuffle`), video as a queue in the player and music
in the music player; a channel in the live player, tuned as Watch on that
channel would, on a phone or a TV, Fire TV included. What plays makes way,
as for Play there: music pauses for a video or a channel, and a player
window open closes for music; one player window shows at a time, video
or Live TV. A cast for another device does nothing, and so does one that
comes while "Who's watching?" shows, its PIN pad too, on a phone or a
TV: whoever is at the device is choosing, and a cast would choose for
them.

A cast from a remote on another profile of the household names that
profile (`profile_id`) and carries a `switch_ticket`. The device first
ends what plays, video, music or Live TV, and waits up to 5 s for its
last reports (`stopped` where it was, the session's end) and Live TV's
leave to go out: they carry the sign-in's tokens as they are sent, so
after the switch they would land on the caster's profile. What hasn't
gone out by then is dropped, never sent as the caster's profile, a
channel's leave from a window that closes later too. Then it
switches to that profile, as "Who's watching?" switches (the
switch-profile grant with `ticket` in place of a PIN): what shows, its
caches and the event stream follow the new profile, and then it plays
the cast once. Every other cast heard from the start of the switch until
it is done is dropped, whichever profile it is from; once switched,
casts play as usual, those of the profile switched to included. A switch
that fails (the ticket spent or expired, the server out of reach) plays
nothing, and says **Couldn't switch to the remote's profile** where
**Playing from** would show on the shell: a toast on a phone, the top
right on a TV. A cast that names another profile without a ticket is
ignored.

As it starts, it says where it came from, **Playing from** the remote's
device (**Playing from another device** when the server can't name it),
for about 4 s: the video players in their toast, the live players at the
top, the phone's shell in a toast while music plays, and a TV's shell at
the top right as it opens Now Playing for music.

### Libraries

A library's Library tab sorts and filters its grid as the web app does:
watched or not, genre, year and, in movie and show libraries, resolution
(4K, 1080p, 720p, SD) and dynamic range (Any HDR, HDR, which takes in
Dolby Vision and HDR+, Dolby Vision, HDR+, HLG, SDR), the choices the
server lists where the library's titles differ in them. A title counts by
its best file, a show by its best episode.

- **Phones**: each filter is a chip over the grid that opens its sheet.
- **TVs**: Genre and Year are chips and rows of the Filter panel;
  Resolution and Dynamic range are rows of the Filter panel after Year,
  with a chip ("4K", "Dolby Vision") while one is chosen. Chips that don't
  all fit scroll with focus.
- Clear filters clears them all, Save as… keeps them in the smart playlist
  (`resolution=4k&dynamicRange=hdr`), and a library opens as it was left,
  filters included; a stored value the server wouldn't take is dropped.
  A library never opened on the device starts on its Library tab on a
  phone, as on the web, and on Recommended on a TV.
- Posters carry their quality badges ("4K", "DV", "HDR") only while the
  grid is sorted by bitrate or filtered by resolution or dynamic range;
  sorted by bitrate, each also shows its bitrate and size. Recommended
  rows, collections, playlists, search and Home show none.

A movie or show library's Recommended tab shows the rows administrators
chose for it, and Home those chosen for Home, where collections of the same
title in several libraries are one row. A row's title on a phone, and its
See all, open the collection it shows; a merged row opens its collections
together, every title in the row's order, with the libraries they come
from, each opening its own collection
([API.md](API.md#collections)).

The Collections tab groups a library's collections under their categories,
in the order administrators gave them, Other among them as the server
sends it, without headings when only one group shows. The Category chip,
there when there is more than one category to choose, narrows it to one;
how a collection was made matters only to administrators, so the apps
don't filter by it. On a TV, collections of several categories are a row
for each; of one, a grid. A collection's page shows its category, unless
that is Other, which only says it has none. Managing categories and
choosing the rows of Home and Recommended are in the web and desktop
apps.

A Pley from before categories has none to give
(`GET /api/collection-categories` answers 404): the tab shows every
collection in one grid, as it did, and Recommended the server's own
rows, with no row of collections after them.

A [mixed library](guide/libraries.md#mix-movies-and-tv-shows) has an icon of its own,
its Library tab is called Titles, and it counts titles ("12 titles") where
the others count movies or shows, its collections too. A title's tile,
menu, page and Play are those of what it is, a movie or a show.

Audiobook libraries are listed with the others, with a book icon; the
app asks the server for them (`X-Pley-Features: audiobooks`, with every
request), and an older server gives it none
([API.md](API.md#libraries)). As on the web, a book library has
Recommended (Continue Listening, Recently Added) and Library tabs, its
books as square covers by title, year or date added, with no filters
and no collections. Home has Continue Listening, the books being heard,
as square covers; search finds books in a group of their own; history
lists the parts heard under their book.

A book's page (BookView.tsx) has its cover, its series and place in it,
who wrote and reads it, its year, length and parts, and how far the
profile is in it (a bar, the share heard, the time left, and the part it
goes on from). **Play** goes on where the profile is in the book on any
device (the server's on-deck part, from where it stopped; **Resume**
once started, **Listen again** once finished), or plays and pauses the
book while it is in the player; **From the start** and **Mark as
finished** are beside it. Under it are the parts, each with its length,
a bar of how far it is heard and a check once heard to its end, or, for a
book in one file, its chapters, each from where it starts; the one
playing is marked, and picking one plays the book from it. A TV opens Now
Playing as the book plays.

Books play in the app's music, as tracks do, at the books' own speed. Now
Playing (phone, TV and the notification) has back 15 seconds and forward
30 seconds in place of Shuffle and Repeat, and Speed (0.8, 1, 1.25, 1.5,
1.8 and 2 times): a list on the phone, each Select the next speed on a
TV; the car's button, and the notification's where it shows, goes
through 1, 1.25 and 1.5 times only. The speed is kept on the device for
every book, the car included. Previous and
Next go from chapter to chapter in a file with chapters, then from part
to part, and Now Playing and the bar of what plays are named for the
chapter playing, the book under it. A book's
parts play once, in their order: it never shuffles or repeats, whatever
asks (a car's own controls, the Assistant), and Repeat set for the music
before it ends as the book starts, as it does when the music stops.

Now Playing moves from one track (or chapter) to the next, on phones and
TVs alike: the cover stays until the next one has come and fades in over
it, as does the faint copy behind the page, and the title and artist give
way to the next track's, coming in from the side it is on in the queue.
With reduced motion they change in place.

### Search

Search asks the server for up to 200 titles, 200 people and 200 Live TV
channels (`GET /api/search?limit=200`), the most it gives, and shows every
one: a row per group on phones and TVs, each scrolling sideways, with no
See all. The groups of titles (Movies, Shows, Seasons, Episodes, Artists,
Albums, Tracks, Books) come in the order the server first lists each kind,
which puts the titles whose name was typed before those found by the
words of their summary; Live TV and People follow them. TMDB's Discover
row comes after them ([Requests](#requests)).

### Up Next

Skip Intro and Skip Credits are offered while an intro or the credits
play, until a second before they end; nothing is skipped by itself. Skip
shows by itself for 8 seconds from when it appears (the playhead playing
or seeking into the segment, or the title starting in it), then fades
out, so it doesn't sit over the whole intro; after that it shows only
with the player's controls, where it sits with them, and hides with them.
Entering a segment again, or the next one, starts a fresh 8 seconds;
seeking inside the same one doesn't. On TVs Skip has focus while it shows
by itself, so OK skips; when it goes, focus goes back to the video, and
OK, the arrows and the rest do what they do with nothing on screen. In
those 8 seconds, the keys that open the controls without a place of their
own (Menu, Info) open them on Skip, and the controls closing give Skip its
focus back; after them, the controls open on the scrubber, Up reaches
Skip, and Skip goes as they close. Under Up Next's card Skip Credits
doesn't show; after Cancel, its 8 seconds run from then. Up Next, what
plays next with a 10 s countdown (none with Play the next episode by
itself off), comes as credits that run to the end of their file begin,
and otherwise at the end of the file. Credits run to the end when they end
at most 15 s before it, by the file's length as the server lists it, else
as the player has it; with no length known, they don't. Credits that
something follows, an after-credits scene or a show's last minutes, offer
only Skip Credits, so the countdown never skips what comes after them. An
episode goes on to the next one, and a title played from a playlist or a
collection to the next title there, the same on phones and TVs. The card
holds the next title's name and episode, without a picture, so it covers
little of the credits; its countdown is in Play now, "Play now (7)" with a
sweep filling the button smoothly, in steps of a second with reduced
motion, the same on phones and TVs.

### Versions

Of a movie's or an episode's several versions, the one picked in the
item page's Version list (the Tracks panel or Details on TVs) plays, and
is remembered for the profile (`PUT /api/items/{id}/version`): the page,
and Play from Home or anywhere else, start with it next time. A movie's
default version, which an administrator chooses, is marked in the list.

Without a pick on the page, a downloaded version plays first. Otherwise
the version picked before, else the default, plays when it plays as it is
on the device and is no taller than its screen; when it doesn't, the
version of the same edition ("Final Cut") that plays best here does, so a
4K default on a 1080p TV plays the 1080p copy of the same cut, never
another cut. Without either, the version that plays best here plays.

### Audio and subtitles

Unless you pick a track, the server picks the audio in the profile's
language and the best format this device plays. Tracks you pick in the
player are remembered for the show or movie; changing only the subtitles
leaves the audio unpinned.

| Setting | Where | What it does |
|---|---|---|
| Audio language, Subtitles, Subtitle language | Me (phones), Settings (TVs) | The profile's defaults |
| Sync | The subtitle menu | 0.1 s steps, up to 10 s either way, kept per file on the device |
| Subtitle style | Settings, or the player's subtitle menu while text subtitles show | Size, background, font, and position (bottom, or raised 5, 10 or 15 %) |
| Find subtitles… | End of the subtitle menu, while streaming | Searches online in the profile's subtitle language |
| Speed | Phones: player settings. TVs: a button at the player's left | 0.5× to 2×, pitch kept, this title only |
| Audio delay | Above the audio tracks (Left and Right on TVs) | Up to 5 s either way in 50 ms steps, this title only |

A chosen font overrides the system's caption style. The style is for text
subtitles only: picture subtitles (PGS, VobSub, DVB) keep their own look,
so the player doesn't offer it for them, nor with subtitles off.

Media3 changes the speed of decoded sound only, and a tunneled output
times the picture against the sound itself. So while the speed isn't
Normal, sound that goes to a receiver as it is (AC3, E-AC3, TrueHD, DTS)
is decoded on the device instead, and tunneled playback stops; an audio
delay stops tunneled playback too. Decoding the sound reloads the title
where it is, a short pause, and so does going back to Normal, where the
sound goes to the receiver as it is again; tunneled playback comes back
with Normal and no delay. A decoder counts only where it takes the sound
as it is (its channels and rate). When nothing on the device decodes that
sound, a stream asks the server again with the device's decoders only,
made ready beside the one playing: the server converts the sound and
copies the video. A download has no server to ask, and stays at Normal,
as does a stream the server can't convert (its transcoder away, or every
transcode taken); the speed menu says why, and the title plays on.

### Quality

The menu, Original and Automatic work as in
[QUALITY.md](QUALITY.md#the-menu). On Android:

- The choice is kept per device and network kind: Settings → Quality on
  Wi-Fi and Quality on mobile data on phones, Quality on TVs.
- Automatic asks the server's network memory while preparing; without an
  answer it uses its own, which a restart clears.
- Dropped frames at the original switch to the server's quality.
- A file cut short, whose index or the place it goes to is past its end,
  plays as the server's stream of what it holds.
- With [several sizes](QUALITY.md#several-sizes-adaptive-bitrate), Media3
  moves between them, never above the screen's size.
- A new stream is prepared beside the playing one (`keep_previous`), so
  the last picture stays until it starts.
- Downloads play as they are.

### Live TV

This is how every Pley app shows Live TV; the [Kodi](KODI.md#live-tv),
[Roku](ROKU.md#live-tv), [Samsung](TV_PLATFORMS.md#live-tv),
[LG](LG.md#live-tv), [Xbox](XBOX.md) and [Apple](APPLE.md) docs list only
what differs. It appears only where
`GET /api/live` says `available` (a source with channels this profile may
watch) or `has_recordings` (recordings this profile sees), administrators
included: in the web app's sidebar, the phone's Libraries tab, after Home
in the TV's rail. It comes and goes as sources are added or removed
(`live_channels_changed`) and as recordings are made or deleted
(`live_recordings_changed`). Sources, the lineup and connections are set
up in the web app's Settings → Live TV ([API.md](API.md#live-tv)). Its
views are Guide and Channels, and [Recordings](#recordings) while there
are some.

- **Categories:** Favorites, Recently watched, All channels, then the
  regions in alphabetical order, each opening to its groups ("UK| Sport"),
  then More groups in the provider's order. The category, the view (guide
  or cards) and the last channel are kept per server and profile.
- **Search** looks across every channel by name, number or what's on, and
  offers the groups whose names match. The app's own search has a Live TV
  row too, which moves as the other rows do.
- **Paging:** channels come 100 at a time (`GET /api/live/browse`), and the
  guide asks only for the rows in view, six hours at a time, so a lineup of
  50,000 channels opens at once.
- **Live only:** no pause, rewind or seeking; play, pause, rewind and fast
  forward do nothing in the player, and the remote offers only next and
  previous ([Remote control](#remote-control)).
- **Changing channel:** channel up and down stay in the category the player
  was opened from, wrapping round its ends. A typed number tunes that
  channel among all channels.
- **One connection per device:** the player tunes with this device's client
  id, so the server ends the channel watched before.
- **Every connection in use (`409`):** the player lists each connection's
  channel and who holds it, with **Watch here instead** where the server
  allows it (`can_take_over`).
- **A connection taken from you:** the server's `live_taken_over` event
  for the channel stops the player at once, and it shows **Live TV
  stopped** with the server's words (docs/API.md, "Taken over") and
  **Watch again**; a `410` from the stream says the same. It doesn't tune
  again by itself.

On Android the player reads the channel's MPEG-TS (`stream.ts`) as it
asks for the channel (`POST …/watch`), the server tuning for whichever
comes first, then asks for the session's `plan`: a channel the server sends
as it is plays that MPEG-TS from its first keyframe, and so does any
channel the device plays as the provider sends it
([API.md](API.md#live-tv)), of which the server makes no transcode:
H.264, HEVC or MPEG-2 video that one of the device's decoders
takes at its bit depth, size and frame rate (8 bits when the plan gives
none), with AAC, AC3, E-AC3 or MP3 sound the device decodes or sends to
its receiver as it is (Diagnostics lists both), which is what Media3 reads
from MPEG-TS and Android has decoders for. Interlaced video stays with
the server while its Deinterlace setting is on, and so does MP2 sound, which the app doesn't look for a decoder of. Before the
device's decoders are known, only a channel sent as it is plays so.
Anything else plays the server's HLS, and so does a channel whose
`stream.ts` fails.
Taking over a connection, it reads `stream.ts` only once
the watch has answered, as only the watch takes the connection. Leaving
the player ends the session, unless it goes into picture in picture
(below). A page of channels that didn't load is asked for again once
10 s have passed, as the list moves. When the player fails,
the channel is tuned again twice, after 1 s and then 3 s, before the player
says why; not when the server refused it (every connection in use, the
channel stopped, gone or not allowed). Try again starts the count again.
A provider's stream can start its clock over, as the server connects to it
again after the stream ended or dropped, and Media3 then neither plays the
MPEG-TS on nor fails. So the player looks at a channel it plays from
`stream.ts` once a second: when its position stands still and nothing more
is buffered for 8 s, while the stream came for 5 of them and still comes,
it asks for the session's `plan` (which keeps the session, and whose `410`
says why the channel stopped) and reads `stream.ts` again, which the
server starts at its last keyframe. A channel that never played, or that
stands still again within 2 minutes of being read again, plays the
server's HLS instead. A provider that sends nothing isn't read again: the
player waits for it.

The live player says how the channel plays as the video player does:
**Direct play** from `stream.ts`, **Direct stream** for HLS with its video
copied (**Direct stream · Audio transcoding** when the server converts
its sound), or **Transcoding**, in the same badge, after the channel's
name on phones and beside **Live** on TVs. It has the video player's
**Playback details** too, opened the same way: the badge on phones (an
info button beside channel down and up on a car's screen, which has no
badge), in the video player's sheet; **Info**, last in the controls, on
TVs, in its side panel, which Up and Down scroll. They say how the
channel plays and, for a channel on HLS, why it isn't played as sent
(**Interlaced video is made progressive.**, **This device doesn't play
HEVC 10-bit video.**, **This device doesn't play EAC3 audio.**; nothing
when the device decodes a codec that Media3 doesn't read from MPEG-TS, or
when `stream.ts` failed). Then the provider's video ("HEVC 10-bit ·
3840×2160 · 50 fps", with "interlaced"), sound ("EAC3 5.1") and bitrate as
it is now, each with what the server makes of it when it converts it ("→
H.264 1080p", "→ AAC 2.0", the transcode's video bitrate), a transcode's
encoder, and this device's side as for a video: the decoder, the
picture, dropped frames, where the sound goes. The video's bit depth is
said only above 8, in its row and in the reason, and a transcode's size
is written as a video's ("4K", "1080p", "SD"), from its lines. A row whose
value isn't known is left out. The badge comes from the plan the player
asked for as it tuned, or asks for it once when a channel went to HLS
without one. While the details show, the player asks for the session's
`plan` again every 2.5 s, and for the next channel's when the channel
changes; closed, it asks nothing. A channel on HLS whose plan the server
doesn't give has no badge, and its details, where a button opens them,
show waiting.

**Settings → Playback → Playback details** (under Me on a phone) keeps the
video player's readout over a channel as over a video, at the top left
while the channel plays and the controls are hidden: how it plays, then
the rows of its details, and on TVs this TV's lines too (the decoder, the
display, dropped frames, the buffer). It steps aside for the controls, the
channel list and the details themselves, and picture in picture shows the
picture alone. It asks for the `plan` as the details do while it shows,
and shows what the badge knows until the server answers.

Live TV has no pause, so another app's sound, a call's included, quiets
the channel instead: its sound comes back once the other app is done, or,
after music or a video, which take the sound for good, with the next
channel tuned.

On phones and tablets the live player goes into picture in picture as
the video player does: by itself when you leave it while a channel plays
or tunes (Android 12 and later; Home on older versions), or with the
picture in picture button in its bar. The small window shows the picture
alone (the channel's logo while it tunes or for a radio channel, why it
doesn't play when it fails) with Channel down and Channel up as its
buttons, and keeps the session. Closing it ends the session and the
player. The screen turning off lets the session go too, and the channel
is tuned again in the small window once the screen is back on.

On TVs, OK in the player opens the channel list, as Menu and Guide do;
holding OK shows the controls (the channel list, the favorite's star and
Info, for Playback details) over
what's on, which says how the channel plays beside Live. Up and Down,
Channel up and down, and Previous and Next change
channel. In the guide, Left and Right go program by program, back
through a program that began before the guide a screen at a time, and a
half hour at a time on a channel without a guide; rewind and fast forward
(or Previous and Next) move it two hours, and the time now shows in a pill
over the now line. Holding OK, Menu or Info on a program or a channel's
tile opens its details, with Watch and, beside it, the favorite as a star
alone, filled for a favorite, as in the player's controls (screen readers
say Add to or Remove from favorites). Back goes up a step at a time: the
guide back to now, a search back to the category before, the guide or the tiles to the
categories, then the rail. A held Left stops at the start of the guide or of the
tiles, and a held Up at the top: a press of its own goes on to the
categories or the tabs, in the guide not within 0.5 s of Left moving.

#### Recordings

Live TV's Recordings view, beside Guide and Channels while `GET /api/live`
says `has_recordings`, lists the recordings (`GET /api/live/recordings`)
and plays them, resuming where you stopped. Recording, keeping and
deleting are done in the web app ([API.md](API.md#recordings)).

- **The rows:** Recently recorded (the newest 20), Shows and Films, wide
  tiles as Home's rows are, a row with nothing in it left out. Only
  recordings that are done play. One with neither an episode number nor a
  subtitle says its channel, its day and the time it aired, which tells
  a day's airings of one program apart. A show's tile has its newest
  recording's picture, how many episodes it has, and the count of those
  not watched; it opens a page of its episodes, newest first, which
  closes, back to Recordings, once the show has none left. Each says its
  channel, its day (with the time, by the same rule) and how long it is,
  or is left. On TVs a tile too narrow for that shortens the channel's
  name rather than cut the day or the time. The rules are every app's,
  pinned by `packages/tv/test/fixtures/recordings.json`
  (`LiveRecordings` in `:core:screens`).
- **Playing:** a recording plays in the video player from where it was
  stopped, or from the start once watched; it never opens the title's
  page. What would open that page (a recording playing on the
  administrator's dashboard) opens Live TV on Recordings instead, as the
  server marks it (`live_recording`), and Back goes to where it was opened.
- **Recordings without channels:** Live TV opens on Recordings alone, with
  no Guide or Channels tab, and asks for no channels and no guide. Should
  channels come while it is open, their tabs do too, and Recordings stays
  the one shown. Should the channels go, Recordings takes their place, with
  focus in its rows on TVs.
- **The view kept** is the guide or the cards: coming back to Live TV
  opens that one, never Recordings. Only the page Android brings back
  after ending the app is on Recordings again, when it was.
- **The last recording gone** while Recordings shows, its tab goes and the
  view kept takes its place, with focus in it on TVs, or on its tab when
  it has nothing to focus. Without channels either, it says that there are
  none.
- The list is asked for again on `live_recordings_changed`, and when one of
  its recordings is watched elsewhere (`user_state_changed`).

### Requests

Where the server takes requests ([API.md](API.md#requests)), people ask
for movies and shows found on TMDB and administrators decide; Radarr and
Sonarr fetch what is approved. A poster in Discover, its grids or
Search's Discover row opens the title's page, except that a title a
library this account can open has whole opens its library page, where
it plays; a show partly there opens its title's page, for Request more
seasons. On phones and tablets:

- **Ways in**: Search before typing (Discover), Search's Discover row
  after the libraries' results, and Me's rows: Discover, and Your requests
  (Requests for administrators) with its number, which Me's tab carries
  too, in red while a request couldn't be sent. An account that may not
  ask and has no requests sees none of it.
- **Search's Discover row**, after the libraries' results, shows TMDB's
  titles that no library has, or why TMDB can't be searched (not
  answering, its key refused, no access), with Retry where trying again
  may help. See all opens every title TMDB finds for the words, with its
  badge, in a grid under "Results for “dune”", read page by page; Back
  goes back to Search. Words past the server's 200 characters are cut to
  them.
- **Discover**: a hero for the first trending title with its main action
  (when trending has nothing the profile may ask for, every row is read
  at once and the hero is the first title of the next one with any);
  rows (Trending this week, Popular movies, Popular shows, Coming to
  cinemas, Popular anime), each read as it comes into view and page by
  page; the person's requests. It has no search of its own.
- **A title's page** has the one main action (Request, Requested,
  Following, Tell me too, Open, Request more seasons, or why not), the
  requests for it with their stage, each season's state, and the cast.
  Request on a show opens "Which seasons?", the missing seasons ticked up
  to what the account may still ask for.
- **Requests**: views with their counts (Needs attention, oldest first,
  for administrators), movies or shows, and for administrators a person,
  their own and a title. Cards show the stage, the download's progress,
  why one was declined, and Watch once it's ready. Approve… picks the
  quality profile, folder and seasons; Decline takes an optional reason;
  Withdraw, Remove and Delete ask first. Pull to read the list again.
- **A library title** from a request shows its stage under its actions,
  and a show partly there offers Request more seasons.
- **News** (ready to watch, approved, declined; for administrators, new
  requests and ones that couldn't be sent) shows as a toast with Open
  while the app is open, never over the player; what came while it was
  closed is told at the next start.

On Android TV and Fire TV, as on the Samsung, LG and Xbox apps:

- **Way in**: the rail's entry after Home, Discover where the profile may
  ask, else Your requests (Requests for administrators), with the number
  that waits there beside its icon, in red while a request couldn't be
  sent.
- **Discover**: the hero's main action and Details; TMDB's rows, each read
  as focus comes near, whose See all opens the whole list in a grid that
  reads five pages at most at a time and then offers Show more, as an age
  limit can leave page after page empty; the profile's requests, and the
  way to them at the top with their number. Back from the rows goes to
  the hero.
- **A title's page**: the one main action, Requested and Following
  focusable as every TV button is; Which seasons? is a side panel, opened
  from Request more seasons or a season's poster at that season.
- **Requests**: tabs with their numbers, the administrators' filters
  (movies or shows, Asked by, a title's words) and a card per request. OK
  on a card opens a side panel: Open where a library has it, the server's
  actions in its order, and Details. Withdraw, Remove and Delete ask first
  in the panel; Decline with a reason… takes the words on the TV's
  keyboard. Approve is plain: the server's settings choose the quality
  profile and folder.
- **Search's Discover row**, after the libraries' results: up to 20 of
  TMDB's titles that no library has, with See all; with nothing in the
  libraries, the line saying so above it. When TMDB can't be searched,
  the row says why, with Retry where trying again may help.
- **A library title** from a request shows its stage under its facts,
  with the download's progress, and a show with seasons left to ask for
  offers Request more seasons beside its play button.
- **News**: only what became ready to watch pops up, at the bottom right
  with the title's poster, Open and Close, once the remote has rested for
  1.5 s and nothing else holds focus (the open rail, a panel, a dialog,
  the keyboard, cards being sorted or moved); never over the player or on
  the requests, and coming back from the player counts as a press. It
  takes focus and gives it back, and goes by itself after 10 s untouched.
  The rest shows as the rail's number and in the lists.

On either, an app signed in before requests offers Sign in again on
Discover (a TV shows a new code to link), which asks for the `requests`
and `approvals` scopes the server now lists, and Settings → About credits
TMDB, as its terms ask. The summary follows the event stream; without
it, the app reads the summary every minute in the foreground and an open
list every 30 s. Download progress sends no events: a list, a title's
page, a library title or Discover's requests showing a download are read
again every 10 s while they show.

### Managing the server

On phones and tablets, an administrator manages the server's libraries,
accounts and invitations, and sees its dashboard, as Settings in the web
app does: Me → **Manage server** lists those parts, in the web's order,
and each does what its web page does. The server's settings, its network,
the transcoder and Live TV's sources hold its keys and passwords, and stay
in the web app: the server doesn't let apps read or change them. Requests'
settings and Live TV's channels and tuners are managed there too, and the
page says where they are. Moving from Plex, which signs in to Plex,
forgetting AirPlay pairings and troubleshooting, whose log can name
anything, are done in the web app as well. The app asks
for the `server` scope as it signs in, where the server offers it
([API.md](API.md#scopes)), and the administrator gives it by ticking
"Manage the server" on the sign-in page. An administrator whose phone
doesn't have it (signed in before then, or with the box left unticked)
sees Manage server offer to sign in again in the browser, and anyone else
sees nothing of it. A sign-in with a code from another device never
allows it, so on a phone with no browser that opens the server's page
Manage server says that one is needed instead of offering a sign-in that
can't give it, and offers it once a browser is installed. Nor does a
phone that a cast switched to an administrator's profile, whoever signed
it in: the caster gave their PIN on their own phone, and the server gives
such a phone none of their rights over others. Manage server is back once
the administrator switches to their profile on the phone itself, which
takes their PIN, or signs in to it again. TVs don't manage the server:
they sign in with a code, and the server never gives the scope to a code.

- **Dashboard**: what plays, where, and what plays it (a Pley app, an app
  through the Plex or Jellyfin API, Google Cast or AirPlay), whether it
  plays, is paused or is buffering, its time moving on while it plays, and
  its transcode; stopping a stream, with a message for its screen where
  the player shows one (Pley's own apps); the server's and the machine's
  CPU and memory over the last minutes; recently played, by everyone, with
  removing a play; the transcoder's jobs; scans, intro detection and seek
  previews under way; the server, its storage and the database's health,
  and cleaning up.
- **Libraries**: the libraries in everyone's order, dragged to reorder,
  scanned one or all with their progress; a library's page with its kind,
  name and folders, picked on the server or typed, and for a film or mixed
  library Make collections from TMDB, which asks before turning them off;
  then scanning, a full rescan and deleting it. Mixed is one of a new
  library's types, and a switch that makes a movie or TV library a mixed
  one, for good once saved; choosing it warns that detection and metadata
  matching may suffer. Each folder of a mixed library has its type under
  it: Automatic, Movies or TV Shows. A Pley from before mixed libraries
  isn't asked for one.
- **Users** and **Invitations**: the accounts and profiles; an account's
  page with what an administrator changes on the web (name, password,
  disabled, household, requests, libraries, age limit, label exceptions,
  PIN, two-step sign-in, devices, apps and deleting); making accounts and
  profiles; invitation links, made, copied, shared and deleted. Making an
  administrator, taking the role away, and everything of another
  administrator's account stay in the web app, as the server requires:
  another administrator's page shows the account, its devices and apps,
  with a line saying their role, sign-in, devices and account change in
  the web app, and offers nothing to change. Otherwise a phone's token
  could take an administrator's place in the web app, or lock the others
  out. An administrator's page has no age limit or label exceptions, which
  don't apply to one. An age limit is set as on the web: by a country's
  rating, by age, or (for an account) by birthday, and titles with some
  labels are always or never shown.
  Without a TMDB key on the server, the page says that unrated movies are
  hidden; the key itself is added in the web app. The administrator's own
  name, password, PIN, two-step sign-in, devices and apps stay in Account
  in the web app, as the server requires.

A value is sent as it is chosen, as the phone's own Settings save theirs;
what is made or set together (a library, an account, an invitation) has
one button. What can't be undone, or takes something from an account at
once, asks first, where the web stages it until Save: deleting, signing
out, disabling an account and removing a PIN. The server's refusals show
in its own words, and the page then shows what the server has; a new
password or PIN the server refuses stays in its dialog to be changed.
Lists that change (what plays, scans, the machine's load) are read again
every few seconds while they show, and
a list is read again as it shows after a page above it. When the
dashboard can't read them, it says from what time its numbers are and
why, until the server answers again.

Once the server no longer lets the phone manage it (the role taken away
in the web app, the scope gone, or another profile switched to), a page
says so in place of what it read, with a way back to Me, and reads
nothing more; Me then says what would let the phone manage it again.
Nothing of managing the server is kept on the phone: a page reads the
server when it opens, the libraries' list that every screen browses is
saved without their folders, and a password or PIN typed is never kept
in the app's saved state.

### Offline and downloads

The app needs no internet. On a phone whose Wi-Fi has no internet, traffic
to the home server still goes over the Wi-Fi (`LocalRoute`).

- **Server out of reach:** screens show what was saved, under "Pley is
  offline" (with Downloads on phones and tablets), and recover on their
  own. A home address gets 3 s to connect.
- **Playback that loses the server** plays what it has, then retries for
  90 s.
- **Downloads** (phones and tablets): Download is among the actions
  under Play, beside Playlist (its ring fills as it comes, and its label
  says how far or what it waits for), beside each episode and on a
  season; they are listed under Me → Downloads. A download is the
  original file (of several versions, the sharpest up to 1080p the device
  plays as it is) with its text subtitles. A file the device can't play,
  or any file when Settings → Downloads → Quality picks a smaller size,
  is converted by the server first
  ([API.md](API.md#downloads)). Downloads wait for Wi-Fi or Ethernet
  unless Settings → Downloads allows mobile data. Progress made offline is
  sent when the server is back.

### Android Auto

On a phone connected to a car with Android Auto, Pley is a music app on
the car's screen, plays Live TV's channels there as radio, and plays
videos there while the car is parked.

**Music and audiobooks**, while driving or parked. The car's screen has
up to five tabs, each with a white icon the car tints, and shows only
those with something in them: no Artists without music in the libraries,
no Playlists without a music playlist, no Books without a book, no Recent
with nothing played, added or being heard, no Live TV (below) without
channels. A tab whose contents the server can't say now (out of reach) is
shown all the same. Cars show four tabs at most: with all five,
Playlists goes first in the artists' tab, which is then named Music,
as a row with its icon at an icon's size.

- **Recent**: as grids of covers (a book, and an album of a single track,
  are tiles too), the books being heard (Continue listening, three at
  most), then the albums played last (Recently played, twelve at most),
  then those added last to each music library (Recently added, twelve of
  each library at most, or Recently added in each library's name when
  there are several), an album played not listed again as added. When a
  track was heard after the books' last part, the albums played come
  before the books, as the album or book waiting in Now Playing is
  chosen (below).
- **Artists**: by name, with how many albums each has (with several music
  libraries, the libraries first), and a picture cut to a circle with
  transparent corners, as the phone shows artists: the artist's own when
  the server has one (an `artist.jpg` or `folder.jpg` in their folder),
  else the cover of their newest album, looked for only as the car shows
  the row (so a list of hundreds asks the server for nothing more until
  it is scrolled), else their placeholder, round too. It stays a list,
  read for a name. An artist's page is
  one grid: Shuffle first, a tile of the artist's placeholder color with
  the shuffle glyph, saying how many tracks it plays when the server has
  counted each album's, then their albums, newest first, each with its
  year (elsewhere an album says its artist), an album of a single track a
  tile too; an album lists its tracks
  numbered, as its page on the phone does, with their lengths, under each
  disc's heading when it has several. Now Playing and the queue name a
  track by its title alone.
- **Playlists**: the profile's music playlists, each with a mosaic of
  its first four entries' covers (the first again in the empty quarters
  when it has two or three), else its first entry's cover, else its
  title's placeholder.
- **Books**: as a grid of covers, the books being heard (Continue
  listening, the one heard last first), those added last to each
  audiobook library, then every book by title. Each says its authors
  and how long is left of one being heard (under Continue listening, how
  long is left alone), and a bar under its cover of how far the profile
  is in it (a book heard to its end shows as such; one not started says
  nothing, rather than be marked as not played).

Recent and Books follow what plays: 2 seconds after a new album or
playlist starts, or a book pauses or goes on to its next part, a car
showing either reads it again.

A list goes to Android Auto in one parcel, which Media3 cuts where it
passes 256 KiB, and the rows after the cut aren't shown. So each row is
sent with only what the car reads (its id, two lines, picture, flags
and Android's hints, not Media3's media type or a second copy of its
title), and a picture's address is a few short segments
(`i/12/poster/1700000000` for `/api/items/12/images/poster?v=1700000000`).
The root gives the hints most lists take, a grid for what opens (albums,
playlists) and a list for what plays (tracks, channels), and only the
few lists that differ say so themselves: the Artists tab and each
library's artists (lists), Live TV's tab (its groups as category rows),
Recent, Playlists and Books (what plays in them as tiles too), and
search's artists and albums, each row a list of its own hint; a hint on
each of hundreds of rows is sent with every list. 500 album tracks of
long titles fit, and 500 channels of names and programs as long as
most; 500 artists don't, each row's picture leaving room for some 430
to 450, nor do 500 books of long titles, how far each is heard taking
room too (some 320).

Android Auto keeps each picture it has read by its address, so every
address changes with what it shows: the server's pictures and channel
logos carry their version, an artist's the count of their albums (an
album added is a newer cover), and a placeholder the version of its
drawing, one higher whenever it is drawn otherwise. A channel's logo on
its plate has an address of its own (`p/12/0a1b2c3d`, as short as the
logo's, as a list of 500 channels is near the cut), whose letter
changes whenever the plate is drawn otherwise, and so does an artist's
picture in its circle (`o/40/poster/1700000000` for their own,
`n/40/3` for their newest album's cover, where the square ones were
`i/…` and `a/…`). A placeholder's
address of another drawing isn't drawn.

An album or playlist opens to its tracks, wherever it is listed: a car
plays what can be played rather than open it, so only one of a single
track plays as it is picked (one whose tracks the server hasn't counted,
as Recently played's, opens).

A book plays as it is picked, where the profile is in it on any device:
the part it listened to last part way, from where it stopped, else the
first part it hasn't heard to its end (a book heard to its end starts
over). Its parts are Now Playing's queue, under the book's title, and
Previous and Next go from part to part; in a part with chapters (an
`.m4b`'s, read from its file), from chapter to chapter, Previous going
back to the start of the chapter after its first 3 seconds, and Now
Playing is named for the chapter playing. In place of Shuffle and Repeat,
a book has back 15 seconds, forward 30 seconds, and Speed, which goes
from 1 to 1.25 to 1.5 times and back to 1, few enough to reach in a press
or two while driving, and shows the speed it plays at, written in Pley's
own picture (a speed picked on the phone outside these goes on to the
next above it, else to 1). The speed is the books' alone (music always
plays as recorded) and is kept on the phone for the next drive. Where
the profile is in each part goes to the server as for a track, so the
web app's Continue Listening and its book pages follow, and the other
way round.

A server that doesn't give books (an older one) leaves the Books tab out.

Search finds artists, albums, tracks and books, each kind under its
heading, the kind of the server's closest match first (six of it, four
of each other kind, so the results are a screen or two), then up to five
channels: those found within a second and a half, so a slow IPTV
provider doesn't hold back the music's results. A result is read without
the page it is on: an album says its artist and year ("Harbour Lights ·
2023"), a track its artist and album. Each
search the car sends is asked of the server by itself, so one overtaken
by the next letter typed still gets its answer, and the results of the
last three are kept for a minute, so one asked again (a letter taken
back) shows at once. A list or search the server hasn't
sent within 8 seconds shows as the server out of reach, as cars are to
show what they ask for within 10 seconds. A list the phone has seen
before (an artist's albums, an album's or a playlist's tracks, the
playlists, Recently added, Live TV's channels) shows as it was saved
unless the server answers within 0.3 seconds (2.5 seconds for one
never seen). When the server's answer comes in after it and differs
from what the car shows (other rows, or rows named, described or
pictured otherwise), Android Auto is told to read the list again, and
gets the server's at once; an answer the same as what was shown, or
none within 30 seconds, changes nothing. Picking a track plays on through
its album or playlist; a track found by search plays on through its
album. Now Playing shows the whole queue, which the car can pick from,
under the name of the album or book it is all of, else of the playlist
or the artist it was picked as in the car or by the Assistant (a queue
of several albums played from the phone has none),
a Shuffle button and a Repeat button, which repeats the queue, then the
track playing, then nothing; a dot under each says it is on, and each
is as bright off as on, so it doesn't look as if it can't be pressed (the
phone's media controls have both, as do Now Playing on the phone and on
a TV). A queue that repeats plays again from its start once it ends, in
the order it has, and Next on its last track and Previous on its first go
round; a track that repeats plays again by itself, and Next and Previous
still move, stopping at the queue's ends as they do without Repeat (on
the phone as in the car). Repeat stays as another album plays, until the
music stops or a book plays.

A track is one entry of the car's Now Playing from the moment it is the
queue's: its title, artist, cover and length as the library has them,
while the server is asked for it, while it loads and while it plays, so
skipping shows the next track once and not three times over. The covers
of what plays and of the tracks either side are kept, so a track comes
with its cover, and the tracks of an album change nothing but the title.
A track that can't play says why on the car's screen (the server out of
reach, the session ended by the server, a file it can't play), and Play
tries it again. One the server can't play, while the music plays on,
counts down 5 seconds there, on the phone and on the TV, and the next
track plays by itself, as a driver can't look for Next; Pause stops it.
It doesn't when the server is out of reach (the next track would fail
the same way), at the queue's end, or once every track of the queue has
failed in a row.

Tracks play one into the next without a gap or a wait to load, in the
car as on the phone and the TV. Music reads up to 3 minutes ahead of
where it plays, within 16 MiB (8 MiB on a device short of memory),
where a video reads less than a minute: it plays on through a tunnel,
and little is fetched for music skipped on mobile data. 30 seconds before a track ends, the one
that plays by itself after it (the next, the first again when the queue
repeats, the same one when the track does) is asked of the server beside
it (`keep_previous`, and `ahead`, so the server doesn't list it as
playing yet) and waits after it in the player, which goes on to it as
the track ends: it says it plays, and the session of the track that
ended then ends, as at any end. Shuffle and Repeat ask again for the
track that now comes next; Next, Previous and a pick from the queue let
it go. The server forgets a session it doesn't hear from, so the one
asked ahead is let go too after half a minute paused or a seek a minute
or more from the end, and asked again once the music plays near the end. When the server refuses it (no
conversion free beside the track playing), the next track is asked for
as the one playing ends, after a short wait; when the server is out of
reach for a moment, it is asked again 10 seconds later. One the player can't read
fails once the track before has played, as any track does. A server
older than `ahead` lists the track asked ahead as playing from when it
is asked, so its dashboard shows two of the phone's sessions for the
last half minute of each track.

"Hey Google, play … on Pley" plays the music playlist named so (by the
name the Assistant heard, or said with a word for a playlist, as in "my
Night Drive playlist", in English, French, Spanish, German, Polish, Turkish, Japanese and Korean), else the closest
artist (shuffled), album, track or book (where the profile is in it).
Asked for as an artist, an album or a song ("play the album Night Drive
by …"), as the Assistant tells apps, it plays the closest of that kind,
by the artist named first, before a playlist or a channel of that name;
with none of that kind, the other music found, never a channel. "Play music
on Pley" plays on what
was playing, else the album added last. A request that finds nothing
says so on the car's screen for a moment ("Pley found no music for …"),
and what was playing plays on. The Assistant asks for what it heard to be
ready before it speaks, then for it to play: Pley makes it ready without
a sound, and starts it once, when asked to play.

Music picks up where it was after Android has ended the app (one paused
a while, say): the queue, the place in it, its Shuffle (Shuffle off then
plays it in its own order again) and what repeats are kept on the
device with the profile's saved things, for that profile alone and
until it signs out or the music is stopped. Music that plays on after a
switch of profile is kept for neither: the profile that played it keeps
what it had, and the other is never shown it; music started after the
switch is kept for the profile signed in. As a car connects, what
played last waits in its Now Playing, paused where it was (the music, or
the radio's channel when that played last), so the car has something to
play, and its Play plays it, pressed or sent by a car set to start media
by itself; Pley never starts the sound itself. A book waits at once
where the phone left it, also on a weak network, then moves to where
the profile is in it on any device once the server says (within 10
seconds), unless it has played or moved meanwhile. With nothing kept (the
music was stopped, or none has played on this phone), whichever the
profile heard last on any device waits instead: the book it is part way
through, where it is in it, or the album it played last, from the track
played; else the album added last, rather than Android Auto's prompt to open
the app. Play on a headset, on the car's steering wheel over Bluetooth
or in the phone's media controls brings the music back the same way
once the app has left memory; the radio is the car's, so its channel
waits for Android Auto. Stop from the
car or the Assistant ("Hey Google, stop") pauses, so the queue is there
for the next drive; music stopped from its notification is forgotten. A
long queue keeps the 500 tracks around the one that played. Signed
out, the car says to open Pley on the phone and sign in when it is safe,
with a button that opens it. The car reads the covers from the app, as the server's
pictures need the profile's token: the app grants Android Auto, the
Google app and the phone's own media controls reading them and nothing
else. The covers it reads are kept on the phone, for each profile apart
and until it signs out, so a list seen before shows them without asking
the server again, and a cover asked for by the car and the media
controls at once is fetched once. Music without
a picture has the one the app shows, its title's gradient with Pley's
mark, made lighter and the mark brighter so it reads on the car's gray
lists: drawn on the phone from the title's hue alone, so no title goes
into the address the car is given. In place of the mark, an album's
shows a disc, an artist's a person (in their circle), a playlist's a
list and a book's a book, so a grid of them reads at a glance. A
picture the server can't give is a placeholder too, with the mark, as
its address doesn't say what it shows (an artist's, in their circle,
shows the person): a track without a cover of its own is given its
album's, which the album may not have either. Only Android Auto and the Google app,
each checked by the certificate Google signs it with and as the app that
asks, besides the system's own media controls, may browse Pley's music or
pick what plays; a media button (a headset's, the steering wheel's, or
one another app sends) only plays, pauses and skips.

**Live TV**, while driving or parked, to a profile Live TV is open to:
its tab lists the favorites, then the channels watched lately (eight at
most), each under its heading, then the provider's groups (or All
channels, without groups) as category rows, each with the tab's TV icon
(a tab of more than 350 rows has its groups without, so that all of them
fit the list a car is sent); a list holds 500 channels at most, as cars don't page, read
from the server a page of 100 at a time: the first, then the others
four at once. Groups
are named as the phone's Live TV lists them, a group of a region as
"UK · Sport". A channel is named by its name alone, without the
provider's region ("Sky Sports 1", not "UK| Sky Sports 1") or the tags
providers write after it in superscript or small capitals ("ᴴᴰ",
"ᶠᴴᴰ", "ᴿᴬᵂ"; a plain "HD" stays, and nothing changes case), and the
region goes under it with what is on ("UK · Football", or "UK" with
nothing on). The region isn't said in a group of that region, nor in a
list whose channels all share it (the favorites and the channels
watched lately count as one list); two channels that would then read
the same (a provider's HD and RAW feeds) keep the names the provider
gave them. Favorites, channels watched lately, groups, search and Now
Playing name channels so, the rule kept in the app's shared model
(`LiveNames.channelLines`); the phone's and the TV's Live TV lists
show the names the provider gives. A
channel shows its logo, fitted at three quarters of a square plate with
rounded corners, as the phone fits it in its well: the plate is light
under a dark logo and dark under a light one, from the logo's mean
luminance, each pixel weighed by its opacity. A channel without a logo,
or whose logo can't be had, shows a placeholder, so the rows line up.
Picked, it plays its sound alone,
as radio, watched through the server as the phone's Live TV player
watches it; Next and Previous change channel through the list it was
picked from, which Now Playing names over its channels (a channel found
by search or by voice plays alone, unnamed), and Now Playing shows it
live, with no position to seek to.
Search finds channels by name and by what is on; "Hey Google, play …
on Pley" plays a channel named exactly (with its region and tags or
without them),
else the music found, else the closest channel. The music pauses while the radio plays, and music played
again (from the car or the phone) stops the radio. Pause lets the
channel's connection go, as does another app's sound taking over or the
phone leaving the car; Play tunes it again. The channel played last is
kept on the device until music plays again: it is what waits, not tuned,
when a car next connects, and Play tunes it. The app reads the channel's
stream as the server sends it, picture and all, and plays only its
sound.

**Videos**, while parked, on phones with Android 15 or later where the
car allows video apps (Google brings them to Android Auto with Android 17
phones, car by car). Pley opens on the car's screen as on a tablet, and
movies, episodes and Live TV play there, not on the phone. On the car's
screen the player keeps the screen's orientation, has no picture in
picture, and its volume and brightness drags are off (the car has its
own). It draws a third larger there, as Google's car app quality
criteria ask: buttons of 64 dp at least and no text under 24 sp, its
sheets, menus, dialogs and messages too (body text and labels at 24 sp,
and titles a step larger each: a list's titles 27 sp, a section's 30, Now
Playing's 34 and a page's 38), and the controls over the video keep
24 dp from each other and from the screen's edges. Play sits between
10 seconds back and 10 seconds forward, midway between the top row and
the seek bar (and smaller on a screen too short for it, one split in
two), the seek bar is taller, its track and knob as thick as music's
scrubber's there, and the
bottom row keeps Subtitles, Audio, Fit and Next episode (Quality is in
Settings, chapters show on the seek bar, and there is no Lock), with
their icons alone where the names don't fit the width (a narrow screen,
longer words): a car's row doesn't scroll. Every
page of the app is car-sized the same way, its dialogs too. The rail
shows icons alone, centered on its height, as Android Auto's own does
(all five tabs fit the smallest screen), and so does the bar under a
narrow portrait page, where five names of 24 sp don't fit;
tiles' captions and badges are
24 sp, a title taking two lines rather than being cut; the home page's
banner is no taller than the room above the bar of what plays; and an
artist's, album's or playlist's cover stands beside its title, as an
item's poster does, so Play is in view; in a short window (a small or
split car screen, a phone on its side) an artist's or album's cover is
smaller and what it is isn't said, so Play and Shuffle stay side by side
above the bar of what plays. Music's Now Playing and the bar
of what plays are car-sized too, their controls 24 dp apart as the
player's are (Play no larger than the others on a narrow portrait
screen); Now Playing puts the cover beside the
title, over the scrubber and the controls, as in any short, wide window
(a phone on its side too). These layouts hold on every screen Android Auto
gives parked apps, as Google's Desktop Head Unit configurations test
them: a small landscape screen (800 × 480), the wide strip of a wide
screen (1920 × 484) and a portrait one (1042 × 1080), denser screens,
what a car's tall screen gives the app (1042 × 991 at
185 dpi, and half that height when the car splits its screen), a wide,
low screen across the dashboard (1920 × 720), a full HD one, and tall
and narrow portrait ones (1080 × 1920, 480 × 800). Tests draw the video
and Live TV players, music's Now Playing and its bar, an album's page
and the tabs on each of them, and an item's page and a dialog on six,
and check their controls' sizes and room. Now Playing's cover is as large
as the title, the scrubber and the controls under it leave room for,
with air between it and the title. Moving about is eased, on phones as
on a car's screen: a tab fades out and the next one in, Now Playing
comes up from the bar of what plays and goes back down to it, and that
bar rises from the bottom edge as music starts (all in place with
reduced motion). Whether a screen is a car's comes from
Android Auto (`CarConnection`, as Google tells parked apps to check):
another screen the phone drives, such as a monitor, keeps the phone's
sizes. A window opened there as the app starts, before Android Auto has
answered, is car-sized until it does; one moved to the phone's screen as
the car goes is the phone's again, a player turned to landscape. The
store build, which a car's screen never opens, doesn't ask Android Auto:
its windows keep the phone's sizes on every screen. A
debuggable build counts the displays the developer options simulate as
cars' too, so these layouts can be tried on an emulator, where Android
Auto itself doesn't run. As the car moves off, Android Auto covers the
window: the video pauses at once and its media session goes, so neither
the car's buttons nor the steering wheel's can play it while driving; a
channel is let go. It stays so while the car covers it, even shown again
behind the cover after another of the car's apps. Parked again, Play
carries on (a channel plays again by itself).

Google Play takes video apps for Android Auto only from its early access
partners, so only the sideloaded build (`direct`) lists Pley among the
car's parked apps; the store build has music only. Android Auto shows a
sideloaded app once its developer settings allow unknown sources
([In the car with Android Auto](guide/apps/android.md#in-the-car-with-android-auto)).

### Videos on a USB drive

On Android TV, Google TV and Fire TV, while a USB drive is plugged in, the
rail has **USB drive** after Now Playing, as in the native Samsung app;
no other entry makes way for it ([the rail](#tvs-and-fire-tv) scrolls).
The drive's page
lists the drive's folders, then its videos (MKV, MP4, M4V, MOV, TS, WebM,
AVI, MPEG), each sorted as a person sorts names ("Part 2" before "Part
10"); hidden files and what Windows and macOS leave on a drive aren't
shown. The page's title is the drive's make and model as it reports them
("Kingston DataTraveler 3.0") when the app can read them, else the
system's name for it ("SanDisk USB drive"), else "USB drive"; under it,
the folder's path ("/Films/2019"), at the drive's top "/" and how full the
drive is. A folder opens over the one before, with ".." first to go back
up. A video's line gives its kind, or where it resumes with a bar of how
far through it is, and its size. No drive, an empty folder and one that
can't be read say so centered on the page under an icon, as in the native
Samsung app; with nothing to focus (no ".." line) focus waits on that
message, showing nothing, so the rail closes over the page and Left opens
it. A video plays in Pley's player as it is, with no server, also while
the server is out of reach, the way a download plays: seeking, the
panels and the subtitles' look are the same. The page is in the rail,
which shows once the TV is signed in to a server.

- **The drive** is the first mounted volume of `StorageManager`'s that
  isn't the device's own, removable ones first (some TV builds don't mark a
  USB drive removable), at the folder Android 11 and later give, else
  `/storage/<id>`; with none listed, a readable volume folder under
  `/storage`. The app follows the media broadcasts and, from Android 11,
  `StorageManager`'s callback, and looks again as the app or the page
  opens, for builds that send neither. Its make and model come from the
  disk `/proc/self/mounts` says it is mounted from, in `/sys`, as the
  native Samsung app reads them; most TVs keep both from apps, and the
  volume's own description stands in.
- **Leave to read it** is asked for as the page opens: `READ_MEDIA_VIDEO`
  from Android 13, `READ_EXTERNAL_STORAGE` before (Android 10 reads the
  drive as earlier versions do: `requestLegacyExternalStorage`). Refused,
  the page says so, with **Open settings**. A build for Google Play
  declares `READ_MEDIA_VIDEO` in the Play Console as the app's core use
  (playing the videos on the device); an APK installed by hand needs no
  declaration.
- **Tracks and chapters** are Media3's, as it reads the file: the audio it
  starts with is the one Media3 picks, the file's default where the device
  plays it. The file's own subtitles show as the player draws them.
- **Subtitle files beside it**, `.srt` and `.vtt` named after the video and
  then a language, "forced" and SDH in any order (`Film.en.forced.srt`;
  `Film 2.srt` is Film 2's), show through the app's own subtitles, and
  Sync moves them; it doesn't move the file's own tracks. Their text is
  UTF-16 or UTF-32 when it starts with that byte-order mark (Windows'
  "Unicode"), UTF-16 without one when its NUL bytes say so, else UTF-8,
  else Windows' Western code page (Windows-1252), as on LG TVs.
  From Android 11 the system decides which of a drive's files an app may
  read: a subtitle file it keeps from Pley isn't offered.
- **Where it stopped** is kept on the device, by the file's path; past 95 %
  it was watched, and it starts over next time.
- **Dolby Vision** profile 7 plays as its HDR10 base layer on the HEVC
  decoder, as there is no server to convert it; other profiles play as a
  server's stream of them does.
- **What doesn't play** says so: a file that only a conversion would play
  ("a file on a drive has no server to convert it"), a picture that doesn't
  start in 12 s, and a file that can't be read again or that stands still
  12 s once its picture has shown (the drive pulled out), as on LG TVs.

What only a server does isn't there: converting, the quality menu, seek
previews, Find subtitles…, saving track choices and the next episode.

## Building and testing

### Modules

Everything is in `apps/android`, sources in `src/main/kotlin`. Each module
sees only what it builds on.

| Module | What it holds | Builds on |
|---|---|---|
| `:app` | `PleyApplication`, `AppGraph`, the two launchers, Watch Next, the web view clean-up | everything |
| `:core:common` | Address rules, discovery, local network access, device profile, trace names, the language shown (`AppLanguage`), words made outside the interface (`UiText`), the format functions' words (`formatWords`) | model |
| `:core:model` | The server's requests and answers, events, the capability report (plain Kotlin) | nothing |
| `:core:auth` | Sign-in: the browser page, the TV's code, tokens | common |
| `:core:network` | OkHttp clients, `PleyApi`, server events | common, model, auth |
| `:core:data` | Repositories, snapshots, servers, session, settings | network, auth, model |
| `:core:caps` | What the device plays: decoders, Dolby Vision, HDR, display modes, passthrough | common, model, Media3 |
| `:core:player` | The Media3 engine, playback sessions, subtitles, music | caps, data, network |
| `:core:downloads` | The download queue, its service, offline progress | data |
| `:core:designsystem` | Colors, icons, image loading, tiles (Compose foundation only) | common, model |
| `:core:screens` | One ViewModel per screen, shared by phone and TV; routes (`PleyKey`), `Navigator` | data, player, caps, auth |
| `:core:testing` | Fakes, JSON fixtures from [API.md](API.md), test rules | the contracts |
| `:ui:phone` | The phone and tablet interface (Material 3) | screens, designsystem, player |
| `:ui:tv` | The TV interface (tv-material, the rail, D-pad rules, the TV player) | screens, designsystem, player |
| `:testing:fixtures` | `FixtureServer`, a fake Pley server on 127.0.0.1 | model |
| `:benchmark` | Macrobenchmarks and the Baseline and Startup Profile generators | `:app` |

Rules the build keeps:

- `:ui:tv` never sees Material 3 or `:ui:phone`: their `MaterialTheme`s
  would mix.
- Screen modules meet only through `PleyKey` routes and the `Navigator`.
- Shared build setup is in `build-logic` (convention plugins) and
  `gradle/libs.versions.toml`.
- No native code, so the app runs on Fire TV's 32-bit userspace.
- The only exported components are the two launchers,
  `SignInRedirectActivity`, `MusicService` and `WatchNextImageProvider`
  (`CutoverTest` checks).

### Words

Each module keeps the words people read in
`src/main/res/values/strings_<area>.xml`, with the same file in
`values-fr/`, `values-es/`, `values-zh-rCN/`, `values-zh-rTW/`,
`values-pl/`, `values-de/`, `values-tr/`, `values-ja/` and `values-ko/`; a count is a
`<plurals>` (English, German and Turkish one and other, French and
Spanish one, many and other, Chinese, Japanese and Korean only `other`, Polish
one, few, many and other). Lint
fails on a word, or a count's form, missing in one of them
(`MissingTranslation`, `MissingQuantity`, set in `build-logic`).
Capitals the code makes of words (a badge or heading in upper case, an
error's first letter) follow the language shown, so Turkish writes "i" as
"İ"; codes, codecs and file extensions are cased without a language.
A sentence the code ends (an error alone) takes the language's full
stop: "。" in Japanese and Chinese, "." in the others.

Words made where nothing is drawn (a ViewModel, an error, the player's
messages) are a `UiText` (`:core:common`): a resource and its arguments,
a count's plural, or text as it is (the server's, a name). The interface
puts them into words (`asString()` in Compose, `resolve` elsewhere), in
the language shown, so they follow a change of language. An error's words
are `errorText(error)`: the app's own (`UserFacing.text`) or the server's
sentence. An activity or a service is made in the language shown
(`AppLanguage.wrap` in `attachBaseContext`).

`:core:model`'s format functions (durations and time left, relative
times, episode numbers, counts, sizes and bitrates, a stream's details,
track languages) take a `FormatWords` last, English when given none:
`formatWords()` in Compose, `formatWords(resources)` with a screen's or a
service's resources, `AppLanguage.formatWords()` where a ViewModel builds
its state. A ViewModel that keeps what they write combines
`AppLanguage.shown`, so it builds its state again when the language
changes.

Dates and times of day are a `DateTimeWriter`'s (`:core:model`'s
`DateFormats.kt`, the shared rule): `dateTimes()` in Compose,
`DateTimes.writer()` (`:core:common`) where nothing is drawn. Each date is
written in one of four forms: `Full` ("5 Dec 2026"), `Long` ("5 December
2026"), `Short` ("5 Dec") or `Weekday` ("Sat 5 Dec"). A ViewModel that
keeps dates combines `DateTimes.formats` too.

### Commands

In `apps/android`, with JDK 17 or newer (on Windows, Android Studio's):

```powershell
$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"
.\gradlew.bat testDebugUnitTest lintDebug assembleDebug assembleStoreRelease   # as CI does
pwsh ..\..\scripts\check-android.ps1   # the release's libraries, native code and size
.\gradlew.bat :app:generateBaselineProfile   # by hand, on API 33 or later; commit the result
```

- Two flavors: `store` (Google Play and the Amazon Appstore) and
  `direct` (the APK to sideload, which adds Android Auto's parked videos).
  Neither checks for updates.
- Debug APKs: `app/build/outputs/apk/{store,direct}/debug/`.
- Unit tests run on Robolectric's Android 16 (SDK 36, robolectric.properties)
  and, where a test asks for it, 8.1 (SDK 27). Gradle fetches those runtimes
  (`robolectric-android-all-*` in the version catalog) and the tests never
  download them. A Robolectric update moves their versions too; a test on
  another SDK needs its runtime added to the catalog and to
  `build-logic`'s `Robolectric.kt`, or it fails with "no artifact for".
- `-Ppley.composeReports=true` writes Compose compiler reports to each
  module's `build/compose/`.
- Baseline and Startup Profiles live in
  `app/src/main/generated/baselineProfiles`. A sideloaded install uses them
  only after the device's overnight compile; to apply them at once, run
  `adb shell cmd package compile -m speed-profile -f com.formandelement.pley`.

### Emulators

| Name | Image | For |
|---|---|---|
| `pley_test` | API 36 phone (`google_apis`) | The phone interface, UI tests |
| `pley-tv-34` | `system-images;android-34;google-tv;x86` on `tv_1080p` | D-pad and focus tests, profiles |
| an API 37 phone | Android 17 | The local network permission |
| (optional) | `system-images;android-36;google-tv;x86_64` | Fire OS 16's level |
| (optional) | `system-images;android-28;android-tv;x86`, 1 GB | Fire OS 7's level; can't play video |

```powershell
sdkmanager "system-images;android-34;google-tv;x86"
avdmanager create avd -n pley-tv-34 -k "system-images;android-34;google-tv;x86" -d tv_1080p
emulator -avd pley-tv-34 -gpu host
```

Emulators can't show HDR, Dolby Vision, display-mode switching,
passthrough or real decoder limits: check those on devices.

### A server to test against

Never test against a Pley server people use: signing in creates grants and
playing writes progress. Unit and UI tests use `FixtureServer`. For a real
server, start a disposable one:

```powershell
$data = Join-Path $env:TEMP "pley-android-test"
pley --data-dir $data reset-password admin <password> --admin
pley --data-dir $data --bind 127.0.0.1:7712 --no-discovery --no-tray
adb reverse tcp:7712 tcp:7712
```

The app then opens `http://127.0.0.1:7712` (an emulator also reaches the
computer at `http://10.0.2.2:7712`). Delete the folder afterwards.

### Performance

Measure on devices (a mid-range phone, a 1 GB Fire TV stick, a Chromecast
with Google TV HD), never on emulators. `TvStartupBenchmark` starts the TV
app cold ten times against the demo server built into benchmark builds, and
records the time to the first frame and to Home fully drawn, with a
Perfetto trace of each. `TvScrollBenchmark` and `PhoneScrollBenchmark`
record the frames (FrameTimingMetric: each frame's time on the main thread
and how late it was shown) while the app scrolls, five times each: on a TV,
Right held along Home's rows and Down held through a library's grid; on a
phone, Home's page and a row flung, and a library's grid. Each run starts
the app cold and goes to where it scrolls before measuring, and each
benchmark runs only on its kind of device. The demo server has no Live TV,
so the guide has no benchmark. Run them with adb on one device; a connected
Gradle task installs the app on every attached device.

```powershell
.\gradlew.bat :app:assembleStoreBenchmarkRelease :benchmark:assembleBenchmarkRelease
adb -s <device> install -r app\build\outputs\apk\store\benchmarkRelease\app-store-benchmarkRelease.apk
adb -s <device> install -r benchmark\build\outputs\apk\benchmarkRelease\benchmark-benchmarkRelease.apk
adb -s <device> shell am instrument -w -e class app.pley.android.benchmark.TvStartupBenchmark `
  app.pley.android.benchmark/androidx.test.runner.AndroidJUnitRunner
# The same with TvScrollBenchmark on a TV, PhoneScrollBenchmark on a phone.
```

On an emulator, add `-e androidx.benchmark.suppressErrors EMULATOR`. Traces
are in `/storage/emulated/0/Android/media/app.pley.android.benchmark` (on
Android 10 and earlier, `.../Android/data/app.pley.android.benchmark/cache`),
and the run's output names each.

On a device that already has Pley, signed with another key, build both with
`-Ppley.applicationIdSuffix=.bench`: the benchmarked app installs beside it
as `com.formandelement.pley.bench`, and the benchmarks (which clear the
app's data between runs) touch only that one. The benchmarks take the
suffix too (`app.pley.android.benchmark.bench`, in the commands and the
traces' folder above), so copies built with different suffixes, and with
different keys, install side by side. Each copy runs its own demo server
on port 7740 when it can, and on any free port when another copy holds
that one; signed in to such a port, a copy finds nothing there once it
restarts and shows only what it had saved. Stop the other copies
(`adb shell am force-stop <id>`) before signing one in or measuring it:
one cached in the background keeps the port, and where Android freezes
cached apps (Android 12 and later), answers nothing on it.

Any build, release ones too, counts its frames while "Show frame rate" is
on: Settings → Diagnostics on a TV, Diagnostics on a phone, kept on the
device. For one run, the launch intent's `frames` extra turns it on (or
off), also when the app is already open:

```powershell
adb -s <device> shell am start -n com.formandelement.pley/app.pley.android.TvActivity --ez frames true
adb -s <device> logcat -s PleyFrames
```

Each half second something moves, the window shown (its frame metrics,
read on a thread of its own) gives a line, `fps=58 longest=21.4
missed=2 screen=Home`: frames drawn a second, the longest frame in
milliseconds from its vsync to its drawing done, and how many missed
their deadline (the deadline Android 12 and later give, else the
display's refresh, which also counts as late a frame that took longer
than a refresh but still showed in time, its drawing overlapping the
next one's). The screen is the route shown in the TV's or phone's
shell, else the activity (`TvPlayerActivity`). A box shows the same, on
a TV at the top right above the safe area, on a phone at the top center
under the status bar: green with none late, amber with a few, red with a
frame in four or more. Dialogs and popups are windows of their own and
aren't counted. At rest nothing is drawn, so nothing is told. Off, none
of it runs.

A key held for a measure has to repeat as a remote's does: the TV app
takes a key that sends no repeats for half a second past the system's
first as up. `adb shell input keyevent --duration` sends none, and the
`input` of many TVs (a Google TV Streamer's, on Android 14) has no such
option at all: there `--duration 200 22` presses key 200, which the app
takes as Select, and then 22. Quick presses in a loop on the device
(`for i in 1 2 3; do input keyevent 22; sleep 0.15; done`) are single
presses; for a hold, use the benchmarks' journeys. The benchmarks'
journeys hold keys with the system's repeats (`Steps.hold`), injected
without UI Automator's accessibility connection, as a remote's come:
while an accessibility client is connected, Compose describes every
change of the screen to it.

A key held through a TV grid or along a row brings in a row of tiles
every 45 ms, and a frame has 16.7 ms. What keeps it smooth:

- Rows are made ahead of the screen between frames (each list's cache
  window). A held step that finds its row not made yet waits up to two
  frames for it, the glide under way spread over the wait so the grid
  goes on moving, rather than make it in the frame: once behind, steps
  that made their own rows left the frames no time to get ahead again.
  The key coming up ends the wait, and the step with it, and a press
  right after goes from where focus is.
  Each held glide stays a step and a quarter long, so focus never runs
  further ahead of the grid than the rows on the screen.
- A tile is few nodes, and costs little to make: its caption is one node
  drawing its two lines with the platform's paint, and its picture draws
  in its own box. While a key holds pictures back, their requests are set
  aside off the main thread, and go on there when the key comes up.
- A held Up or Down on a page of rows moves focus to the next row's
  tile itself (the one nearest across, or the tile that row comes back
  to), and stays at the page's ends and below a hero. Compose's own
  focus search lays the focused row out again at every step, and the
  whole page at its ends, to look for more beyond them.
- A tile is drawn in its rounded shape, not clipped to it (a clip is a
  pass of its own for a TV's GPU, for each tile), on a layer of its own
  that scrolling moves rather than draws again, and its placeholder's
  gradient is one draw of one small picture shared by every title; Pley's
  mark on it is three paths, parsed once for each glyph.

On an emulator, frame times (the benchmarks', the counter's or
`dumpsys gfxinfo`'s) say little about drawing: the emulator's GPU takes
about the same time a frame whatever is drawn, so its late frames are the
GPU's, not the main thread's. A change that draws less shows in HWUI's
overdraw view (`adb shell setprop debug.hwui.overdraw show`, then
restart the app) instead. What an emulator does show is compilation: the
first flings after a start run far slower, with many more janky frames,
when the app isn't compiled from its profile.

The Baseline and Startup Profiles come from `BaselineProfileGenerator`'s
journeys against the demo server: a cold start (the Startup Profile, which
puts what starting runs first in the dex), then, for the Baseline Profile
only, on a TV, with the
D-pad, signing in, Who's watching?, Home (a tile's actions, the rows), a
show's page (its episodes, OK held on one, its rows, the cast, a person),
search, a library's grid, Collections and a collection, Playlists and a
playlist, Settings (a choice's panel, the Libraries page), the rail and the
player; on a phone, by touch, Home, a show's page and its cast, the player,
a library's grid, search, a playlist and Me's Settings. Each journey runs
on its own kind of device and is skipped on the other, so generate with a
TV and a phone (or their emulators, API 33 or later) attached. Each step
waits for the screen it leads to, and a journey that goes astray fails
there, saying where. The phone signs in through the browser, or with a
code where it has none: on a new device with a browser, open it once
first, past its welcome pages. Besides, `:core:designsystem` and `:ui:tv`
each name in their own `src/main/baseline-prof.txt` the packages every
list a held key scrolls goes through (tiles and their artwork, the TV
kit, the library grid), compiled ahead whatever the journeys reach.

### Recording an animation

A pull request that changes an animation shows it moving
([DEVELOPMENT.md](DEVELOPMENT.md), "Screenshots for a pull request").
`scripts/record-android.mjs` records the app as it is installed, any
build, with adb and FFmpeg: it sets the device's animator duration scale
to slow its animations as many times as it says (Compose follows the scale
at once), presses the keys given 300 ms apart, records the screen with
`screenrecord` for as long as it says, and puts the scale back. The frames,
cut to an area of the recording in its pixels, are saved in
`apps/android/build/rec-<time>-<model>`, each named with when it was shown
at the animation's own speed, for `scripts/mark-animation.mjs`.
The recording is the display's size, or its override size where
`adb shell wm size` shows one (a 4K TV's interface is usually 1920×1080);
the script says the size, and refuses an area that isn't inside it.
`screenrecord` gives a frame each time the screen changes, up to 60 a
second, but some devices give five or so a second while an animation plays
slowly; slowing it more gives more frames of it.

```sh
bun scripts/record-android.mjs 20 6000 0,0,960,1080 Right                         # 20× slower, 6 s, the left half
bun scripts/record-android.mjs 40 4000 0,0,1920,1080 Down OK --serial <device>    # adb's serial, where more than one is attached
```

## Releases

Versions, version codes and the release steps are in
[RELEASING.md](RELEASING.md) (the `android` unit). Store pictures and
listings are in [deploy/stores](../deploy/stores/README.md).

Release builds are minified, and signed with the key these environment
variables name (unsigned without them):

| Variable | |
|---|---|
| `PLEY_KEYSTORE` | The keystore file |
| `PLEY_KEYSTORE_PASSWORD` | Its password |
| `PLEY_KEY_ALIAS` | The key's alias |
| `PLEY_KEY_PASSWORD` | The key's password, when not the keystore's |

```powershell
$env:PLEY_KEYSTORE = "$HOME\keys\pley-release.keystore"   # and the others
.\gradlew.bat :app:assembleDirectRelease :app:bundleStoreRelease
```

This writes `app/build/outputs/apk/direct/release/app-direct-release.apk`
(to sideload) and `app/build/outputs/bundle/storeRelease/app-store-release.aab`
(for the stores). The Release workflow builds both with the key from the
repository's secrets: `ANDROID_KEYSTORE_BASE64` (the keystore,
base64-encoded), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and, when
it differs, `ANDROID_KEY_PASSWORD`.

Make the key once and keep it safe: every update must be signed with it.
With Play App Signing it is Google Play's upload key, which Play can reset
if it is lost.

```sh
keytool -genkeypair -v -keystore pley-release.keystore -alias pley \
  -keyalg RSA -keysize 4096 -validity 10000
base64 -w0 pley-release.keystore   # the ANDROID_KEYSTORE_BASE64 secret
```

## Known limits

- Downloads are on phones and tablets only; TVs stream everything.
- Managing the server is on phones and tablets only, and leaves the
  server's settings, network, transcoder, requests and Live TV to the web
  app.
- No Watch Next row on phones or Fire TV.
- Android Auto's videos are in the sideloaded build only. Its Artists tab
  lists the first 500 artists of a library by name and its Books tab the
  first 500 books by title, of which the car shows those that fit the
  256 KiB of a list (some 430 artists and 320 books of long names; search
  finds the others), and its music has no downloads: a car out of signal browses
  the albums, playlists and Recently added it saw last (Artists,
  Recently played and search need the server) and plays nothing new.
- The TV's display mode isn't matched for live channels.
- Videos on a USB drive are on TVs only. Their display mode isn't
  matched, as their frame rate is known only once they play; HDR10+ shows
  as HDR10 in the player's details; M2TS and MTS files aren't listed, as
  Media3 doesn't read their 192-byte packets.
