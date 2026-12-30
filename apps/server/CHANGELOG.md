# Changelog

Notable changes to Pley Media Server: the server, its transcoder and the web app it
embeds, with the Docker image, the Windows installer and the Mac app, newest first.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and versions follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
Releases are tagged `release-<date>`; [docs/RELEASING.md](../../docs/RELEASING.md)
describes how they are made.

## [Unreleased]

### Added

- An administrator can change the rating of a movie, show or episode in Edit
  details…, or through the API, and Plex and Jellyfin tools can set it too.
- Reset to defaults, in Edit details…, undoes every edit of a title's details.
  Unlocking one field brings its default back at once.
- Pley installs as a package on Synology NAS models with a 64-bit ARM
  processor, such as the DS118 and DS223, for playing files as they are:
  Allow video transcoding, Seek previews and Detect intros and credits start
  off there. A static Linux arm64 archive comes with it.

### Changed

- In Edit details…, every field has a lock, to keep it as it is without
  changing it. A field you empty stays empty.
- Continue Watching shows one unfinished episode of each show, the one its
  Play button starts, not all of them.
- Generating seek previews for MKV files is now much faster, especially for
  media on hard disks and network shares.

### Fixed

- Skip Credits and Up Next no longer come minutes early in episodes with more
  than one version. Pley checks those episodes again after the update.
- Titles whose file or folder name leaves out accents get their details and
  artwork: "Bjornstad" is found as "Björnstad".
- The last thumbnail in a video's seek previews is no longer black.
- Seek previews no longer show the same thumbnail several times in a row in
  some videos. After the update, Pley makes your libraries' seek previews
  again in the background, if it makes them after each scan.

## [0.2.0] - 2026-12-29

### Added

- An administrator can choose which version of a movie plays by default,
  in its page's More menu → Default version…, and the version of a movie
  or an episode you pick is remembered. Without either, each device plays
  the version it plays best. Jellyfin apps play the version you picked,
  else the default.
- An administrator can name the edition of each version of a movie or an
  episode, such as Director's Cut, in its page's More menu → Editions…,
  in place of the one its file name gives; Plex tools can set a movie's
  edition too.
- In Settings → Libraries, choose Mixed to detect movies and TV shows in the
  same folder or set each folder's type. Browse them together and in
  collections. A mixed library has an icon of its own, and its
  collections count titles, not only movies or shows. A library made mixed
  can't be changed back.
- Movie and TV libraries recognize RMVB and F4V files, including local paths in `.strm` files.
- Jellyfin apps that can look for subtitles find them on OpenSubtitles
  through Pley and add them to a title, or upload a file of their own. They
  offer it once Settings > Metadata has an OpenSubtitles API key.
- Audio and subtitle settings changed in a Jellyfin app are saved, and
  Jellyfin apps start titles with the languages you chose.
- Live TV channels that come as HLS in fragmented MP4 play and record.

### Changed

- The server answers many times faster when several people or apps use it at
  once.
- Large libraries, their filters and Home open faster, TV libraries with many
  episodes most of all.
- Posters and backdrops appear sooner the first time they are shown.
- Playing or downloading a file as it is takes the server less processor
  time.
- Scans of movie libraries with many trailers and extras are faster.
- The first start after this update takes longer on a very large server: over
  a minute with 200,000 files.
- The Docker tag `:0.1` stays at 0.1.34. If your container uses it, change it
  to `:0.2` or `:latest` to keep getting updates.

### Fixed

- With TheIntroDB on, Skip Credits and Up Next wait for the story's end when
  its times are too early or a scene comes during the credits. After the
  update, episodes with its times have no Skip Credits until Pley has checked
  them again, by itself.
- Skip Credits and Up Next come in more episodes, and as soon as the credits
  begin.
- Skip Intro skips the whole opening where a file's chapters or TheIntroDB end
  it early, and no longer a scene they take for it.
- An episode or movie replaced by a longer or shorter version no longer keeps
  the old one's Skip Intro and Skip Credits until Pley has checked the new one.
- A show's Play no longer goes back to an episode left part way once later ones
  were watched.
- A picture several people or pages ask for at the same moment is no longer
  sent to some of them at its full size.
- Channel logos shown small have no dark edge.
- Subtitles are no longer missing their end for good when a network share
  drops while they are read, and a file that couldn't be read during a scan
  is no longer taken for damaged. The next scan looks at such files again.
- Drawings and notes in ASS subtitles no longer show as text.
- The sound of some Live TV channels no longer plays seconds late.
- Live TV channels whose sound comes apart from their picture no longer fail
  to start at times when someone is already watching or recording them.
- A copy, show or album that becomes a title of its own, because it was split
  off, renamed or tagged anew, keeps the labels and the age rating you set
  that hide it from a profile.
- Jellyfin apps that ask for titles up to an age rating, as some
  screensavers do, get only those.
- Titles that sync tools such as CrossWatch mark watched through the
  Jellyfin-compatible API keep the date they were watched, instead of the
  time of the sync. A tool that asks for another account than its token's
  gets an error, instead of that token's own titles.
- Marking a show or a season watched keeps the dates of the episodes that
  were watched already.
- Signing in again in a browser ends its earlier session, which stayed in
  the list of devices.
- A damaged WebP picture can no longer make the server run out of memory.
- Importing from Plex gives titles that were only marked watched in Pley, by
  hand or by a sync tool, the dates they were watched on Plex. Import again
  to correct those, where ten or more were marked at once.
- Movies, shows and seasons get their details from TMDB even when an entry
  in their cast or crew there is incomplete.
- A Plex import's progress no longer shows a library as waiting again for a
  moment once its scan is done.
- Libraries can share a folder, or have one inside another's, such as Kids
  inside Movies. Titles this left with nothing to play have their files
  again after their library's next scan.
- Playing a damaged file says that it can't be played, instead of showing a
  server error.
- In a short window, the form for a library shows why it wasn't saved.
- On the web, playing on after a pause shows at once in the dashboard and on
  your other devices.

## [0.1.34] - 2026-12-23

### Added

- Live TV records, as a beta you turn on in Settings > Live TV > Recording: a
  program from the guide, or every new episode of a series. Recordings stay
  under Live TV, in Pley's data folder or a folder you choose (Settings
  checks Pley can write there), and play from Live TV's Recordings tab,
  never in your libraries. Settings also say who may record (administrators
  by default), who sees others' recordings, the extra time recorded before
  and after, the free space to keep and the most space recordings take
  (both Automatic unless you choose a size), how many days they're kept,
  and whether watched and old ones are deleted to make room. Anyone who
  records keeps the recordings they want and deletes their own, and a
  series can keep only its latest few.

### Fixed

- A library added just as the server starts is scanned once, not twice.
- A title copied into a library in a folder of its own appears minutes
  later, without waiting for others still being copied.
- A movie or show with no age rating of your country shows the US one, and
  profiles with an age limit see it by that. Those already in a library get
  it when their metadata is refreshed.
- A Live TV channel whose stream stands still is connected to again, or says
  it can't play, instead of staying frozen.
- Players paused on a Live TV channel no longer keep the server from
  answering anyone else.
- Channels stay in favorites, hidden or renamed when a Live TV source's
  address or password changes.
- Taking Live TV away from an account, or signing a device out, stops what
  it's watching.
- Live TV no longer goes over the limit on hardware sessions: more channels
  are transcoded on the processor.
- Failed sign-ins over IPv6 count by network, so changing address within one
  gives no more tries, and no made-up username can use up another account's.
- When a drive mounted in a library folder is disconnected, its titles stay
  in the library. Settings > Troubleshooting can remove them if it won't
  come back.
- A library asked to be scanned again during a scan shows as scanning until
  the second scan is done.
- A `.ts`, `.m2ts` or `.mpg` file played in a browser without converting its
  video starts at the right picture after a seek or a resume, not a few
  seconds later.
- When a disk or share drops out while a file's seek previews are being
  made, they are made again later.

## [0.1.33] - 2026-12-22

### Added

- Each library has a cover, the wide picture Jellyfin's apps show for it:
  one an administrator uploads in Settings › Libraries (a library's menu,
  Cover), or, without one, one Pley draws from the posters of the library's
  titles.
- Pley can be installed with Homebrew on Macs with Apple silicon:
  `brew install pley-media-server/tap/pley`.
- Settings > Troubleshooting shows what is wrong with the server and where
  to set it right, how the last plays went and the log, and makes a report
  to share with someone who can help.

### Security

- Libraries the server and the web app are built with are updated for
  their security fixes.

### Fixed

- Files downloaded through the Jellyfin- and Plex-compatible APIs keep
  accented letters and other scripts in their names.
- A person's page counts and lists only the episodes the profile may see.
- The server's log no longer holds the ids that open a stream, invitation
  codes, or what people search for.
- Another site's page can't sign you out of Pley in your browser.

## [0.1.32] - 2026-12-21

### Added

- Live TV can play an HDHomeRun tuner's antenna or cable channels: in
  Settings > Live TV, add a source of the HDHomeRun kind with its address
  on your network. Its guide comes from SiliconDust unless you give
  another.
- Tools that speak Jellyfin's API, such as HolyArrs, and Sonarr and
  Radarr through their Emby / Jellyfin connection, can have Pley scan the
  folders they just imported into, or every library, with a token that may
  manage libraries.

### Changed

- Search engines are asked not to list a Pley server's pages.

## [0.1.31] - 2026-12-20

### Changed

- TheTVDB no longer needs a key of your own, and Automatic uses it for TV
  shows when there's no TMDB key. Those shows are fetched again once, which
  can change their details and how specials are numbered; choose TVmaze to
  keep them as they are.
- Search finds movies and shows by a word in their summary as you type it,
  from the fourth letter: "mart" finds "Martin".

### Fixed

- Search stays fast during and after a large library's first scan.

## [0.1.30] - 2026-12-19

### Added

- Search also finds movies and shows by their tagline and summary.
- Search ignores accents and letter forms: "coeur" finds "Cœur", and
  "strasse" finds "Straße".

### Changed

- Backups are about an eighth smaller.
- Search lists the title you typed first.

### Fixed

- Moonfin on Roku plays movies and episodes.
- Search finds Korean, Japanese, Greek and Russian titles, whole or in part.

## [0.1.29] - 2026-12-17

### Added

- Skip Intro and Skip Credits can come from TheIntroDB for episodes Pley
  can't detect them in itself. Turn it on in Settings → Metadata.

### Changed

- Metadata and subtitle sources have a page of their own, Settings →
  Metadata.

### Fixed

- Episodes TMDB hasn't translated yet show their English title and
  summary.

## [0.1.28] - 2026-12-16

### Fixed

- When a browser can't play Pley's streams, the player says why and what to
  do, such as the Firefox setting to turn on. Live TV and music say the same.
- Skipping and resuming work in videos and music played as they are on
  older Samsung TVs, such as 2019 models, so they keep their own sound.
- Audio with more channels than a player decodes in its codec is converted
  for it, so 5.1 AAC on a Roku has sound.

## [0.1.27] - 2026-12-13

### Added

- The Mac app for Apple silicon comes with its own FFmpeg, so you don't
  need Homebrew's. It transcodes on the Mac's GPU.
- NVIDIA GPUs keep more of the work on the GPU when burning in subtitles
  or converting HDR to SDR.

### Changed

- HDR converted to SDR on a Mac looks sharper, with truer colors and more
  detail in highlights.
- FFmpeg is updated to 9.1 in the Docker image, the Windows installer and
  the Mac app. Converting audio to AAC is five times faster, and DTS to
  AC-3 a third faster.
- Intel GPUs on Windows convert HDR10 to SDR two to three times faster.
- Intel GPUs make better-looking H.264 at the same bitrate.

### Fixed

- Dim HDR video no longer shows black specks or a black picture when
  converted to SDR.

## [0.1.26] - 2026-12-12

### Added

- Japanese (`ja`) for the server's own words and the web app: hub titles, why
  a request couldn't be sent, and every page, named 日本語 in the language
  lists. Pick it on your Account page or in Settings → General, or let Pley
  follow your device's language. Dates are written the Japanese way
  (2026年12月10日, 午後3:05), and PleyServer on a Mac asks in Japanese to
  reach the local network.
- Korean (`ko`) for the server's own words and the web app: hub titles, why
  a request couldn't be sent, and every page. Pick it on your Account page or
  in Settings → General, or let Pley follow your device's language. On a Mac
  in Korean, the Mac app asks in Korean to reach the local network.

### Changed

- Rockchip boards decode Dolby Vision, phone video shown turned, and HDR
  stored in 8 bits on the chip, and tone map Dolby Vision on the Mali GPU.

### Removed

- The downloads for Windows on Arm and for Intel Macs. Windows on Arm runs
  the x86_64 installer and archive; an Intel Mac can run Pley in Docker.

### Fixed

- A message in Chinese that the web app ends with a full stop ends in "。", as
  on the TV apps.
- Two sentences in Chinese about a request, such as why it can't be made and
  what to do, follow one another with no space after "。".
- HDR video whose file doesn't say its bit depth is 10-bit to the apps and
  to players, as it is to the server.
- In Chinese, an audiobook's writers and readers, and when you may ask for more
  movies and seasons, are listed with "、" ("A、B、C"), not "A, B 和 C".
- Edit details takes genres separated by "、" or "，" as well as by commas.
- In Chinese, why a request was declined and when you can ask again, and the
  hint under an age limit set by birthday, follow one another with no space
  after "。".
- In Chinese, a date in the Date format picked names its month "12月" even in a
  browser that has no Chinese names for months, rather than in English.

## [0.1.25] - 2026-12-10

### Added

- Turkish (`tr`) for the server's own words and the web app: hub titles, why
  a request couldn't be sent, and every page. Pick it on your Account page or
  in Settings → General, or let Pley follow your device's language.

### Changed

- The Windows archive comes with FFmpeg, the same as the installer's, in its
  `ffmpeg` folder.

### Fixed

- More HDR video is decoded on the GPU, and is transcoded for players that
  play no 10-bit video.
- On a Rockchip board, a software encoder taking over from the chip's starts
  at once, without a "GPU decoding failed" warning.
- In the web app, Live TV's group search, and the one in Live TV's settings,
  find a name with a dotted İ ("türkiye" finds "TÜRKİYE"), and in Turkish a
  subtitle titled "İNGİLİZCE SDH" is listed as "İngilizce – SDH".

## [0.1.24] - 2026-12-09

### Added

- Audiobook libraries sort by author, each author's books by series.

### Changed

- Pley for iPhone and iPad may ask to manage the server, as Android's
  phones do: an administrator allows it by ticking "Manage the server" as
  the app signs in.

### Fixed

- A movie or episode stopped part way through a rewatch is in Continue
  Watching, and Play resumes it where it was left.
- Live TV channels keep playing past their first minute on LG TVs.
- In Simplified and Traditional Chinese, a title's Cast row is named for its actors.
- A subtitle track or cover whose FFmpeg hangs is given up on when its time runs out, rather than never.

## [0.1.23] - 2026-12-06

### Added

- German, for the web app and the server's own words.
- PleyServer, a Mac menu bar app, on a disk image
  (`pley-server-<version>-macos-<arch>.dmg`).
- A Date format and a Time format, apart from the language: yours under
  Account → Language, a default for every device under Settings → General.

### Changed

- More Live TV channels find their guide by name, such as ES| MTV HD
  finding ES| MTV.
- The Dashboard and Playback details say why the CPU decodes a Rockchip
  transcode.

### Fixed

- A Live TV guide that breaks off keeps the programs it had, and its
  source says so.
- A Live TV source's In the guide counts only the channels people see,
  and says how many of them have a guide.
- In the Plex-compatible API, Recently Added lists a TV library's newest
  episodes, as Plex does, and goes back past the newest 50; Tautulli's
  newsletter takes in shows that got a new episode.
- In the Jellyfin-compatible API, a user's name is the username they sign
  in with, LatestArr lists the libraries its account may open, and a token
  that may See everyone's activity lists every account at `/Users`. Neither
  it nor the Plex-compatible API lists disabled accounts.
- Rockchip boards decode video on the chip whenever they can.
- Docker's `setup.sh` gives Pley the group of Rockchip's RGA device, and
  Docker Compose starts Pley with the Mali GPU turned on where
  `/dev/mali0` has the same group as Rockchip's devices.

## [0.1.22] - 2026-12-04

### Added

- `.strm` files can point to a local media file path as well as an `http`
  or `https` address.
- Pley is in Polish: the web app and the server's own words, such as
  Home's rows. Pick it on your Account page or in Settings → General, or
  let Pley follow your device's language.
- Season folders named in Polish (`Sezon 01`) are read as seasons. For a
  library scanned before, use Force full rescan in Settings → Libraries.
- Artists get a picture and background from fanart.tv, with a free
  personal key in Settings → Server → Metadata. Pictures in an artist's
  folder win.

On Samsung TVs:

- The server log says why the TV asked again for something it failed to
  play, and the error its player gave.

### Fixed

- Movies and shows deleted from a library folder, leaving it empty, leave
  the library and Continue Watching at the next scan, except on Windows
  outside Docker.
- A movie's NFO file written as an episode's (`<episodedetails>`), as some
  tools write for every video, gives the movie its title, summary, date
  and other details, from the next scan.

## [0.1.21] - 2026-12-03

### Added

- Music libraries list their albums as well as their artists.

### Changed

- HDR tone mapping on a Rockchip board's Mali GPU (`compose.mali.yaml`)
  uses less CPU.
- The Docker guide says where to get libmali, and that Rockchip's kernels
  lack some of Arm's Mali security fixes.

### Fixed

- Music artists sorted by last played are in the order they were played.
- Live TV drops to 1080p in a browser that can't play a channel's 4K
  picture, instead of stopping.
- Full screen works in Live TV on an iPhone.
- The dashboard lists Live TV channels among the transcoder's jobs, and
  says when one is scaled down.
- The transcoder's log names the tone mapper that actually runs.
- 4K HDR10+ tone mapped with OpenCL no longer stalls, and HDR10+ without
  brightness metadata is no longer too dark.

## [0.1.20] - 2026-12-01

### Added

- The dashboard shows the quality a transcode's HDR is tone mapped at
  (high, balanced or fast).
- Rockchip boards in Docker can tone map HDR on their Mali GPU with
  `compose.mali.yaml`, which hands Pley the system's own Mali driver. It
  stays off unless turned on (`deploy/docker/README.md` says why), and
  the log says what is missing where the GPU is there but OpenCL doesn't
  work with it.

### Changed

- Where Rockchip's MPP can't read the device tree, the log's warning names
  the Docker option that is missing: `systempaths=unconfined` where Docker
  hides it, `apparmor=unconfined` where AppArmor refuses it.
- The Docker image warns in its log when Pley runs as the host's root
  (`PUID=0` outside rootless Docker) where it could change the host's
  kernel settings: with Rockchip's add-on, or in a privileged container.
- With the software encoder's preset on automatic, a transcode starts and
  seeks on a quick preset, so the picture comes sooner, then moves to the
  best-looking one the computer is measured to encode at twice real time,
  up to `faster`. Several transcodes at once leave room for each other.
- A playback or a seek starts sooner while other transcodes run: those
  well ahead of their players pause for that moment.
- A skip forward to just past what a transcode has made starts at once,
  rather than waiting for the transcode to get there.
- HDR tone mapped to SDR on the processor is about twice as fast, so a
  computer without a GPU tone mapper (a Rockchip board, say) keeps up
  better, and it looks as it does tone mapped on a GPU. Dolby Vision
  profile 5 keeps its colors there too.

### Fixed

- The desktop app no longer stops on an error once signed in to a server
  at an http address.
- Rockchip in Docker decodes HEVC, VP9 and AV1 on the chip on a host with
  AppArmor too, Ubuntu among them: Docker's AppArmor profile denies reading
  the device tree that `compose.rockchip.yaml` shows, and
  `compose.rockchip.apparmor.yaml` runs Pley without that profile.
  `setup.sh` adds it on a first run; an installation set up before adds it
  to `COMPOSE_FILE` in `.env` (`setup.sh` says when).
- The web app no longer stops loading, for up to a minute, after Pley's
  address is opened several times in a row in one browser: each page the
  browser kept for Back held one of the six connections it opens to a
  server.
- A software transcode at 50 or 60 frames a second starts quickly on a
  small computer.
- A transcode tone mapping HDR on the GPU goes back to its best quality
  once the others beside it end.
- The dashboard shows no speed for a transcode paused ahead of its player,
  and the frames a second it makes now.
- A transcode whose bitrate changes as it plays (Samsung, LG, Kodi and Roku
  on Automatic) shows the bitrate it is made at.
- A transcode moving to another preset or tone mapping as it plays no
  longer, now and then, writes again a segment a player is fetching.
- A transcode that moves to another preset, bitrate or GPU share as it
  plays leaves no gap in the sound where its new process takes over,
  whether the CPU or the GPU encodes it, which made the web player stop
  for a moment. MPEG-TS, MPEG-PS and Ogg files and `.strm` media
  are read as before.

## [0.1.19] - 2026-11-28

### Added

- Themes: Account → Appearance picks Midnight, Midday, Twilight, Starlight,
  Moonlight, Nightshade, Greenlight, Sunshine (a bright one for children)
  or Blacklight (black and white), and an accent over any of them (Sky,
  Violet, Miami, Gold, Mint or Amber) that colors the logo too, kept for
  each profile on each device.

### Changed

- A profile's initial on its avatar is dark or white, whichever reads
  better on its color.
- The web player's Up Next card shows the next title's name without its
  picture, so it covers less of the credits.
- Skip Intro and Skip Credits show on their own for 8 seconds as the intro
  or credits begin, then only with the player's controls, so they don't sit
  over the picture the whole time.
- When the server can't be reached, the web app says what to check, and
  "Pley is offline" floats over the page instead of pushing it down.
- Account is laid out as Settings is: its sections down the side, one at a
  time. In a narrow window, both pick their section from one menu.
- HDR video converted for playback stays HDR only where a GPU encodes
  10-bit HEVC, where no GPU encodes at all, or with tone mapping turned
  off. A GPU that encodes H.264 but not 10-bit HEVC (Rockchip's chips,
  older Intel and NVIDIA graphics) has it tone mapped to SDR, which keeps
  up, rather than encoded on the CPU, which fell far behind. Settings →
  Transcoder says so; downloads still keep HDR.

### Removed

- The web app no longer has a sleep timer, for videos or audiobooks.

### Fixed

- Rockchip in Docker decodes HEVC, VP9 and AV1 on the chip, and encodes
  HEVC there: `compose.rockchip.yaml` shows Rockchip's MPP the device tree
  it tells the chip by (`security_opt: systempaths=unconfined`), which
  Docker hides. An installation set up before needs the new file; until
  then Settings → Transcoder says what is missing.

## [0.1.18] - 2026-11-27

### Added

- Live TV plays a channel as the provider sends it when the device decodes
  it (HEVC and 10-bit included), and transcodes only for players that need it.
- Playback details in the web app's Live TV player.
- Settings → Server can preload media info from `.strm` files after each
  scan (tracks, length, size), so listings show it before they play; off
  by default.
- The web app's sidebar can be narrowed to its icons by the button at its
  foot, beside Settings; each browser remembers how it was left. Narrowed,
  its icons show their names in a tip on hover, as the remote's button and
  Sort libraries now do.
- Hardware transcoding on Rockchip chips (RK3588, RK3568 and the like)
  with Rockchip's own kernel: Rockchip MPP in Settings → Transcoder; the
  arm64 Docker image has it, with `compose.rockchip.yaml`.

## [0.1.17] - 2026-11-25

### Added

- Audiobooks in apps that show them: an app's request with
  `X-Pley-Features: audiobooks` gets audiobook libraries as the web app
  does. Pley for Android asks for them.
- A player can ask for the next track ahead (`ahead`), to play it
  without a gap: it isn't shown as playing on the dashboard, to remotes
  or in Tautulli until it plays.

### Changed

- Where Dolby Vision needs another FFmpeg, the transcoder settings name
  Pley's own first: the one its Windows installer and Docker image bring.

### Fixed

- Live TV channels played as they are no longer stall every few seconds in the
  browser, and play on after a few seconds when their provider's stream starts
  over.
- An NFO file with a very long content rating no longer holds a library
  scan up.
- A damaged Matroska file no longer makes the transcoder take memory for
  more than the file holds.
- What metadata services and IPTV providers answer is refused once it
  passes a size limit, rather than read whole first.
- With FFmpeg 7.1 or 8, a converted file whose subtitles end before the
  credits do is kept, rather than thrown away as cut short.
- Apps and tools that edit through the Plex- or Jellyfin-compatible API, such
  as Kometa, can no longer change audiobooks, which those APIs don't show.

## [0.1.16] - 2026-11-24

### Added

- A TheTVDB or IMDb id in a show folder's name (`{tvdb-…}`, `{imdb-tt…}`)
  finds the show, as a TMDB id (`{tmdb-…}`) does.
- An audiobook's page has the ⋯ menu movies and shows have. Administrators
  can edit a book's authors, narrators and series with its other details,
  fix its match by picking an Open Library work or an Audible recording
  (searched by title and author, or by its ASIN), choose its cover from
  Audible's and Open Library's, and refresh its metadata.
- Editions named in a movie's file or folder name without the
  `{edition-…}` tag, such as Director's Cut, Extended, Theatrical,
  Unrated, Remastered or IMAX, are versions of one movie with their names.
  Copies already listed as movies of their own join it once every file is
  scanned again.

### Changed

- Movies, shows, music and audiobooks without a picture show Pley's mark
  on their placeholder instead of their title, which the caption under
  it shows, with a clapperboard, a TV, notes or a book in it for their
  kind of library. Where nothing beside a picture names it, the title
  stays.
- Pley's license gains a permission for app stores: Pley may be
  distributed through stores whose terms add restrictions of their own,
  as long as its source stays available.
- An idle server and its transcoder use far less of the processor and
  wake it far less often.
- Files added or changed in a large library, or named in a refresh from
  another tool, show up sooner.
- A title a metadata source had nothing for gets its details once the
  source adds them, without a Refresh.

### Fixed

- Different shows whose folders have the same name, in two of a library's
  folders or named alike but for their punctuation, are no longer one show
  when the ids in their folders' names or `tvshow.nfo` files differ. A show
  already made of two is split at the next scan without losing what was
  watched.
- Episodes added to a show that already has its details get theirs at the
  next scan, and so do those of a show whose seasons TMDB didn't answer
  for.
- Renaming or moving files within a library no longer loses their
  progress, watched state, ratings, history, My List, playlists or added
  subtitles, and a movie or episode replaced by a copy named differently,
  or deleted and added again within 180 days, gets its watch state back.
- Home and a TV library's Recommended tab open at once after a big scan,
  also in a library of thousands of shows.
- Music playing in the web app pauses once Play on… sends something to
  another device, rather than playing in both places.
- Credits that something follows no longer bring up Up Next: a game
  show's thinking music shared by every episode, music two episodes share
  in a scene, or credits with an after-credits scene. Those credits only
  offer Skip Credits, and Up Next comes at the end. The pictures decide
  where credits end, shared music in a scene no longer gets Skip Credits,
  credits found from the pictures no longer begin in a dark scene before
  them, credits no one speaks after (by the subtitles) still bring Up Next,
  chapters of more credits after the credits (Fan Club Credits) count with
  them, and Plex apps get the same last credits. Libraries are analyzed
  again in the background.

## [0.1.15] - 2026-11-22

### Added

- A Live TV channel its source's guide lacks can take a guide of its own:
  the address of an XMLTV guide, in its Guide channel in the lineup, with
  `#` and the channel's id after it for a guide of many channels.
- A Live TV channel whose source has all its connections in use can play
  on another source that has the same channel and a connection free: When
  it's full, play its channels on another source, in both sources' settings.
- Live TV's categories can be hidden for a wider guide on large screens;
  the category is then picked from the button above the guide.
- A Live TV source can list its groups A to Z instead of in its provider's
  order, on every app: Sort groups A to Z, in the source's settings.
- The dashboard charts the network next to the CPU and memory, and lists who
  Pley is sending to and how fast, apps of the Plex and Jellyfin APIs by
  their account and device.

### Fixed

- The recommended folder layouts in Settings → Libraries are in Chinese.
- Traditional Chinese uses the words people use in Taiwan, such as 影集 for
  a show, 單集 for an episode, 藝人 for an artist, 類型 for a genre and 項目
  for an item, and quotes with 「」.
- Simplified Chinese calls an artist 艺人 everywhere.
- Jellyfin apps that retry after a playback error, as jellyfin-web does,
  get the video converted and then the sound too, rather than the same
  stream again: their requests not to copy the video or the audio
  (`AllowVideoStreamCopy`, `AllowAudioStreamCopy`) are kept, and the sound
  is never made again in the codec that failed.

## [0.1.14] - 2026-11-20

### Added

- Simplified and Traditional Chinese in the web app and the server's messages.
- `.strm` files in movie and TV libraries play like videos on disk, on every
  app, and their addresses never leave the server. An administrator turns
  them on in Settings → Server.
- A movie library can turn off its collections from TMDB, for a tool such as
  Kometa to make its own.
- A collection without a poster shows its first films' posters. In Change
  poster, administrators can add an icon and a color, or upload a poster.
- Audiobooks get summaries, years and covers from Open Library, and
  narrators, series and genres from Audnexus. Administrators can turn this
  off in Settings → Server.

### Changed

- The web app's English is spelled the American way (color, favorite).
- Playlists is a row under the libraries in the web app's sidebar.
- The Franchises category of collections is Box sets (`box_sets` in the API).

### Fixed

- Copies of a movie matched to the same TMDB title are one movie with
  versions, keeping what was watched. Fix Match separates them.
- AAC sound copied from MPEG-TS or AVI files plays on the Apple apps.
- Names with accents from a Mac are matched on TMDB. Force full rescan
  matches ones already scanned.
- The web app's search finds audiobooks by title.

## [0.1.13] - 2026-11-18

### Added

- Collections have categories: Highlights, Franchises, Other (for those
  without one) and administrators' own, in an order administrators choose.
  Administrators choose which collections are rows on Home and on a
  library's Recommended tab, and in what order; Recently Added, Recently
  Released, Top Rated and a new Top Unwatched are collections in each
  movie and TV library (Top Unwatched isn't a row until an administrator
  adds it), and collections of the same title are one row on Home.
- Kometa's group labels, such as Seasonal, put collections under
  categories, and its `visible_library` and `visible_home` place
  collections on Recommended and Home.
- A library's Collections tab groups collections by category and filters
  them by category (and, for administrators, by how they were made), and
  administrators arrange the rows on Home
  and the Recommended tab and restore Pley's own collections. The
  Recommended tab no longer ends with a row of every collection.
- The Plex import brings smart collections whose filters Pley can apply,
  puts collections under categories by their group labels, and keeps
  which rows Plex showed on Home and Recommended, in Plex's order.
- Audiobook libraries, in the web and desktop apps: books from `.m4b`
  files or folders of audio files, found as Audiobookshelf finds them
  (`Author/Series/Book`, with `CD 1` folders inside a book, and a book in
  several `.m4b` files kept as one). Their authors, narrators, series,
  summary and cover come from the files' tags, including the series tags
  Libation, tone and Audiobookshelf write, else from their folders. `.m4b`
  files' chapters are read, and they play directly where `.m4a` does.
- Play on an audiobook goes on in the part heard last, where it was left,
  and books part way through are in a new Continue Listening row on Home
  and in their library. A part is finished only in its last 30 seconds,
  not at 90 % as a film is.
- In the web app, audiobook libraries can be added, and a book's page
  says how much is listened and lists its parts or chapters. Its player
  follows the chapter playing, skips back 15 seconds and on 30, plays from
  0.75× to 3×, and has a sleep timer.
- Live TV channels play on Google Cast and AirPlay devices from Watch on…,
  and the remote changes channel there.

### Changed

- Home's rows keep the order administrators give them, whatever order
  the libraries are listed in, shared or a profile's own.
- The Jellyfin-compatible API is on by default, on Pley's port as the
  Plex-compatible one is, on servers that update too. It stays off where it
  is set off, as on a server whose Settings → Network was saved before,
  which saved it off. Settings → Network turns it on or off.
- The Windows installer's Network page has a Jellyfin-compatible API box
  beside the Plex one (`/JELLYFIN=` for a silent install), ticked unless
  Pley has the API off. An update keeps what Settings → Network set for
  either API, a port of its own included.
- Casting to Google Cast and AirPlay devices has a switch in Settings →
  Network, off by default and on updated servers too: Play on… lists
  those devices once an administrator turns it on.

### Fixed

- Plex apps play music they transcode with the Jellyfin-compatible API on
  Pley's port too.
- Kometa's smart collections for labels with `+`, `&` or `,` in their
  name, such as Disney+ Movies, list their movies instead of nothing.
- Stop in Pley stops a Google Cast device every time. The connection
  closed so abruptly that the device could lose the stop, most often
  with Pley on Windows.
- On a phone, the home banner's buttons keep to one line: Resume leaves
  out the time left, which Continue Watching shows just below, and More
  info reads Más info in Spanish.
- The Live TV guide's times no longer show through the top bar's Your
  devices menu.
- Play on… lists Google Cast and AirPlay devices only where Pley listens
  on an address of their network. Behind a reverse proxy, with Pley
  listening on its own computer alone, it listed them all and every cast
  failed; the log now says why none is listed.
- A cast from a Play on… list opened more than 5 minutes earlier looks
  for the device again, where it answered that the device wasn't on any
  more.
- An AirPlay cast of an MP4 played as it is shows the subtitles picked,
  where it dropped them. It plays without them, as before, when the server
  can't make the stream that shows them.
- When the server's limit on streams is reached, a cast ends what its
  device plays only if that makes room for the new stream, where it could
  stop the device for nothing.

## [0.1.12] - 2026-11-16

### Added

- A new app permission, "Manage the server", lets Pley's own apps manage
  libraries, accounts and invitations and show the dashboard. It is never
  given with a TV's code. Settings, network, transcoder, backups, Live TV,
  other administrators' accounts and one's own role stay in the web app.
- An app manages the server only when an administrator ticks Manage the
  server as it signs in. An account that isn't an administrator's never
  gives an app that, nor approving requests, so becoming one later wakes
  neither in its apps.
- An administrator's rights in an app hold only in an app that
  administrator allowed, on their profile picked at the device, not one a
  cast switched to.
- Home members can cast movies and episodes to Chromecasts, Google TVs,
  TVs with Cast built in, Apple TVs and most TVs with AirPlay 2 on the
  server's network, and control them from the remote as Pley's own
  players. They show subtitles, and Cast devices take their volume from
  the remote. Chromecast Ultra, Chromecast with Google TV, Google TV
  Streamer, TVs with Google TV and Apple TV 4K get HEVC, and 4K and HDR
  where they play them. An AirPlay device that asks for a code is paired
  once, with the code it shows, and administrators can forget pairings in
  Settings → Network. A TV running a Pley app is listed once, as the app.
  Macs are listed as computers, and the server's own Mac isn't listed.
  They're listed while discovery is on in Settings → Network.
- The dashboard says what plays each session: a Pley app, an app through
  the Plex or Jellyfin API, Google Cast or AirPlay. Stopping one offers a
  message only for Pley apps, the only ones that show it.
- Live TV goes into the browser's picture in picture, as videos do; next
  and previous, in its small window or on the keyboard, change channel.

### Changed

- The page where an app signs in is shorter: what the app needs, a line
  each; managing the server as a box to tick; and one line on what it
  can't change.
- HDR made SDR keeps the master's brightness up to SDR's white, with the
  standard BT.2390 curve, instead of darkening the mid-tones; black and
  letterbox bars stay black.
- Dolby Vision profile 7 with a full enhancement layer is transcoded from
  its HDR10 base layer, where it was tone mapped by its Dolby Vision
  brightness before.
- The Docker image and the Windows installer carry Pley's own FFmpeg, with
  jellyfin-ffmpeg's improvements for Intel graphics.

On Intel graphics:

- 4K HDR made SDR transcodes about twice as fast, on less of the CPU, and
  two at once each keep up better. Transcodes run up to a quarter faster
  again where the GPU has a low-power encoder, and Linux and Docker get the
  same faster transcodes as Windows.
- HDR kept as HDR and burned-in picture subtitles stay on the GPU, and Dolby
  Vision and HDR10+ do where the CPU would decode them.
- 4K Dolby Vision at 60 frames a second, or several at once, keeps up with
  its Dolby Vision picture on Windows, profile 5 too, with Pley's own
  FFmpeg.

### Fixed

- Settings → Live TV → Channels lists a source's channels when one is
  picked, where the server answered with an error.
- Clean up counts the old cache files and subtitles it removes, where it
  could say there was nothing to clean up.
- In a short window, Play on… and the web app's other menus scroll within
  it rather than running past its top or bottom.
- HDR transcodes no longer pick a picture quality too slow to keep up, or
  a lower one than the GPU has time for, after the server starts.
- HDR10 that doesn't say how bright it is no longer comes out far too dark
  with Pley's own FFmpeg, in transcodes (OpenCL's too), seek previews and
  thumbnails.
- Dolby Vision profile 5 plays on a server without a graphics card instead
  of failing to start.
- With the experimental Dolby Vision full enhancement layer turned on, a
  profile 7 file that keeps the layer's metadata but not the layer plays
  from its base layer instead of never starting.
- Seek previews and frame grabs of Dolby Vision profile 7 with a full
  enhancement layer look like the video, made from the base layer.
- In Plex and Jellyfin apps, a show that just got a new episode comes
  first in Recently Added rows that mix libraries, and in Kometa's Last
  Episode Date Added and Jellyfin's Date Episode Added sorts.
- Plex-compatible edits and requests of more than 500 titles at once, as
  Kometa sends them, reach all of them. An edit of more than 5,000 titles,
  or more than 5,000 added to a collection or playlist at once, is refused,
  so nothing changes.
- Play on… with a title that has several versions starts the other device
  with the audio and subtitles picked, in whichever version it plays.

On Intel graphics:

- Quick Sync works on Linux when an NVIDIA or AMD card comes first.
- Transcodes no longer fail when every Quick Sync session is busy.
- 4:2:2 and 4:4:4 H.264, from some cameras and screen recordings, plays.
- Once HDR transcodes have moved to Quick Sync or OpenCL tone mapping,
  another one started beside them gets the best picture the GPU keeps up
  with, and one of them goes back when there is room.
- 720p and 4K HDR transcodes in fMP4 keep playing when another stream
  makes the GPU busy, instead of stopping.
- A video Quick Sync can't decode plays, decoded another way, instead of
  stopping.
- Burned-in picture subtitles on films cropped to wide screen show at the
  bottom.
- A file that couldn't be read no longer keeps Dolby Vision off OpenCL
  until the server restarts, nor one GPU decoding error keeps Dolby Vision
  and HDR10+ from being decoded by the GPU.

## [0.1.11] - 2026-11-14

### Added

- Activity monitors such as Tracearr can connect through the
  Jellyfin-compatible API with a token that sees everyone's activity, and
  show what everyone is playing.
- Setup asks for the server's name, languages, country, TMDB key and
  whether Apple devices find it by Bonjour, then whether to bring over a
  Plex server or start fresh with Movies, TV Shows and Music libraries.
- Moving from Plex: setup and Settings → Libraries can import a Plex
  server's libraries, its Home users as profiles with their restrictions
  and the PINs typed for them, and each person's watch history, ratings,
  labels, collections, playlists and matches (docs/MOVING_FROM_PLEX.md).
- Home and Settings → Libraries show a Plex import step by step while it
  runs, and its report once it ends.
- Home shows administrators how far new libraries' first scans are.
- Settings → Server has a Country, for age ratings, age limits and Coming
  to cinemas.
- Settings → Network says when Pley is on Docker's own network, where
  devices can't find it, and how to fix that.
- In a container with no media folder mounted, adding a library says how
  to mount one.

### Changed

- Settings → Server calls its languages Pley's language and Titles and
  summaries, and names them instead of showing codes.
- Seek previews, intro detection and fingerprinting wait until first
  scans and Plex imports are done.
- A video that has to be remuxed or converted starts sooner while a
  library is being scanned.
- Home and a library's page show a new library's titles as its files are
  read.
- The dashboard's Now playing shows whether each stream is playing or
  paused, and its time moves on while it plays.

### Fixed

- Infuse opens a Pley server through the Jellyfin-compatible API instead
  of saying "An error occurred" after signing in.
- Live TV channels with AC-3 audio, such as US broadcast channels, and
  channels whose stream breaks off as they start, play in the browser and
  the desktop app instead of tuning forever.

## [0.1.10] - 2026-11-12

### Added

- Settings → Transcoder can turn video transcoding off. Videos then play
  as they are or with only their sound transcoded, and one a device can't
  play says why. The Plex- and Jellyfin-compatible APIs follow it too.
- "Max simultaneous video transcodes" limits how many streams transcode
  video at once, within the total limit.

### Changed

- The note under "Transcode in memory" is shorter.
- Dropdowns' carets sit in from the edge, and a dropdown that can't be
  changed is greyed out.
- Number fields in Settings and a title's Edit are only as wide as their
  numbers need.

### Fixed

- A movie titled with a number takes its year from its file name, like
  other movies. A full rescan merges any that showed twice.
- Sync tools such as WatchState copy resume points to Pley through the
  Jellyfin-compatible API.

## [0.1.9] - 2026-11-08

### Added

- In Settings → Users and Invitations, the age limit is set "By rating"
  (one of 29 countries' ratings, the metadata region's first) or "By
  age", each showing only its own fields, and lists show it that way
  ("Up to PG-13"). A limit the old list didn't offer shows as its age, no
  longer as "No limit". `GET /api/ratings/systems` gives the ratings, and
  users and invitations keep the system in `max_age_system`.
- An account's age limit can follow its age: "By birthday" asks for the
  month and year of a birthday, and the limit goes up on the first of that
  month each year, until it ends at 21. Only administrators see the
  birthday, never the account itself or its apps.
- Exceptions by label: in Settings → Users and Invitations, a profile
  can always see titles with some labels, even above its age limit, and
  never see titles with others, whatever their rating (a label on a show
  or album counts for its episodes and tracks). Discover leaves the hidden
  ones out, and they can't be asked for. Labels are set in a title's Edit
  details, and only administrators see them; `GET /api/labels` lists them.
- Setting an age limit without a TMDB key says that unrated movies are
  hidden, with a link to add a key.
- The web and desktop apps' home screen opens on a banner: the newest
  films and shows you haven't watched, full width under the top bar, each
  with its plot, Play, More info and My List, taking turns every few
  seconds (holding still under the pointer, and for those who ask their
  system for less motion). Swipe between them on a phone.

### Changed

- The Docker image comes with FFmpeg 9, as the Windows installer does,
  in place of Debian's 7.1.
- Age limits read a rating with its country's ratings, so that one of the
  same name in another country isn't misread: "A" is for all ages in
  Denmark, Spain and Mexico and for adults in India, and the UK's PG is
  8. Ratings from TMDB, TheTVDB and NFO files keep their country; NFO
  files with several countries' give the metadata region's. Changing the
  region in Settings works every age out again.
- Edit details says which country's ratings a title's rating is read
  with: the country written before it ("GB:15"), the one it came with, or
  the metadata region's, or where the region has none here, the US's and
  others in common use.
- A user's settings are in three tabs, Profile, Access and Devices, and
  label exceptions fold into one line, such as "Never show 2 labels",
  until they're opened.
- Labels are picked in one field of chips: the arrow keys move through the
  labels titles carry, Enter or a click adds one, and a label no title has
  yet can still be added.
- Plex and Jellyfin apps no longer show titles' labels, which label
  exceptions go by, except to tokens that may manage libraries (Kometa's).
  Their other apps filter by label as if titles had none, so a label
  guessed tells them nothing; smart collections made by a label still
  find their titles.

### Fixed

- An NFO file's rating with a slash in it, such as India's "U/A 13+" or
  Portugal's "M/18", is read whole, no longer as "U" or "M", which allowed
  younger viewers. A file that gives a bare `<mpaa>` and a
  `<certification>` naming countries gives the latter's.
- A Live TV channel given a guide channel by hand, or a channel without
  one renamed as the guide names it, shows its programmes once the
  source's guide is read again for it, no longer after the next guide
  refresh.
- Refreshing a Live TV source, or changing it, while it is being read
  reads it again after that read, no longer nothing.
- HDR video that libplacebo tone maps plays again in the Docker image and
  with other FFmpeg 7 installs: the transcoder no longer asks it for a
  shader cache that FFmpeg before 8.0 doesn't have.
- A Live TV channel whose playlist id isn't in the guide shows the
  programmes of the guide channel found for it, rather than "No guide".
  That guide channel is now also found when the guide writes the same id
  in another case or with other dots and dashes (`Kika.de` and `KIKA.de`).
- A quality fits a film wider than 16:9 into its box: 1080p of a 2.40:1
  film is 1920×800, no longer 2592×1080, so it isn't wider than the
  screen and plays on players that decode H.264 up to level 4.1.
- Live TV channels served as HLS with their sound in an audio track of
  its own, as many broadcasters serve theirs, play with sound: the
  default track is put into the picture's stream.

## [0.1.8] - 2026-11-06

### Added

- Pley is in English, French and Spanish: each device's language by
  default (the sign-in page has a globe to pick another), or the one an
  account picks on its Account page, which follows it everywhere. The
  server language, in Settings → General, is for the server's own words
  (Home's rows, the tray's menu) and for devices in a language Pley
  doesn't have.
- Jellyfin apps that show seek-bar previews, such as Findroid and
  Streamyfin, show Pley's as you scrub: the same previews Pley's own players
  use. Jellyfin for Android TV doesn't show them.
- The web and desktop apps' remote offers Skip Intro and Skip Credits while
  what a device plays is in an intro or the credits, as its player would;
  `GET /api/sessions` gives each session's intro and credits. Its back
  button goes 30 seconds, as far as forward.
- Your remote lists the TVs and other devices of everyone in your
  household, not only those on your profile, each with the profile it is
  on. Sending one something switches it to your profile first, so it plays
  as you, after your PIN when your profile has one.
- A device that gives itself a TV's name and id on the TV's profile is
  listed beside the TV ("Living room TV (2)"), never in its place: the TV
  is listed again the moment it is back from being off or reconnecting,
  and what you send the TV reaches the TV alone.
- The web app's Play on… lists your household's devices too, and asks for
  your PIN in its menu's place when your profile has one. The desktop app
  switches to the profile of the remote that sends it something, as a TV
  does, and says so when it can't. An administrator's remote sends only to
  Pley's apps, never to a browser or the desktop app, which would stay
  signed in with the administrator's rights.
- Jellyfin apps make, rename, fill, reorder and delete your playlists, and
  with a token that may manage libraries, make and change collections. Each
  playlist entry has an id of its own, so an app removes or moves the one
  you picked when a title is there twice.
- Pley reads the NFO files Kodi, Jellyfin, Emby, Radarr, Sonarr,
  tinyMediaManager and MediaElch keep next to movies, shows, seasons and
  episodes. Their ids decide what a title is matched to, and their titles,
  summaries, dates, genres, content ratings and other fields win over
  TMDB's, TheTVDB's and TVmaze's; your own edits still win over them, and
  Fix Match to another title sets them aside. Without a TMDB key, movies
  with NFO files get their metadata from them. Jellyfin's lockdata keeps an
  item from being fetched online. Settings → Server has a switch for it, on
  by default.
- Scripts and tools edit metadata through the Jellyfin-compatible API with
  a token that may manage libraries: titles' fields, locks, pictures and
  Fix Match, as Pley's own editor does them.
- In the web and desktop apps, an item's Edit details says which fields
  come from its NFO file, and Fix match says when a title was matched by
  hand, with Undo Fix Match to let its NFO file decide again.

### Changed

- The web and desktop apps' remote shows a command at once (the place a
  seek goes, playing or paused), and keeps what plays while a next starts
  the one after. Previous and Next sit at its edges, with the skips and
  Play or Pause centred between them. A device that plays is chosen for
  its controls, whose bar is the only one shown; one ready to play is only
  listed.
- Signing in on the web and in the desktop app goes straight in as the
  profile the browser was last used as, when it has no PIN, where a
  household of several profiles was asked "Who's watching?" each time. A
  profile with a PIN, or another person signing in, still picks first.
- The web and desktop apps' video player no longer brings up its controls
  when a remote pauses it, seeks or changes its audio, subtitles or
  quality: a brief notice says what changed ("Paused", "+30 s", "Jumped
  to 12:34", "Subtitles off"), and the controls show as before once you
  move the mouse, tap or press a key. On Live TV a remote's change of
  channel shows only the channel's tuning screen.
- With TMDB as the TV source, a show with an IMDb or TheTVDB id but no
  TMDB id is found by that id before it is searched for by name.
- The web and desktop apps' menus open above their button where the
  window has no room for them below, as in a short window.
- Jellyfin apps' streams go as far as Pley's own apps' do, by what their
  device profile says: HEVC copied, or made in HEVC to stay HDR, in fMP4
  segments where the app asks for them, VP9 and AV1 copied into fMP4, HDR
  and Dolby Vision kept where the app shows them, and 5.1 sound (E-AC-3 or
  AC-3) where it takes it. They were H.264 or copied HEVC, in SDR, with
  stereo AAC.
- Why a request couldn't be sent to Radarr or Sonarr ("Radarr isn't
  answering", "Radarr refused: …") is in the language each administrator
  sees Pley in, on Requests and in the notice that it failed, as is "Added
  by hand". What Radarr and Sonarr say themselves stays as they said it.
  A send that can't reach them says it isn't answering, as approving
  does, where it gave the network's error.

## [0.1.7] - 2026-11-05

### Added

- Pley for Home Assistant can sign in with a code, as Pley's TV apps do.
  It shows as Home Assistant in your signed-in apps and on a TV it plays
  something on.
- A new permission, activity, lets an app see what's playing and stop it.
  On an administrator's account, Pley's own apps allowed it see what
  everyone plays and stop it, as the dashboard does; other apps, and
  everyone else's, see and stop only the profile's own.
- In the desktop app the web app takes casts, as a TV does: your other
  devices' Play on… lists it by its system ("Pley for Windows"), and what
  they send it plays there with the tracks picked, saying where it came
  from. A browser tab is still a remote only.
- The server lets a user's devices control what plays on their other
  devices: it lists the user's own sessions with the device each plays
  on, Live TV channels included, and passes play, pause, seek, skip, next
  and previous to players that say they obey them (on Live TV, next and
  previous change channel). Only the session's own user controls it;
  administrators can still only stop other people's, a Live TV channel
  now too. `/api/activity`'s sessions say which device they play on.
- Jellyfin apps that say they take media control obey a user's remotes
  through their socket: pause, play, seek, skip, next and previous. Plex
  apps can still only be stopped.
- The web and desktop apps have a remote in the header while something
  plays on another of your devices: it shows what plays there and how far
  along, and plays, pauses, seeks, skips, goes to the next or previous
  title or channel and stops it. Their players obey the remote too, and
  the dashboard says which device each session plays on.
- Every session says which device plays it, the same for everything one
  sign-in plays, and what kind of device that is (a TV, a phone, a
  tablet, a computer, a browser): what the player says, else what the
  server tells from the app. Remotes and dashboards can key players by
  it, and pick TVs out.
- A user's remotes can cast to their other devices: an app that keeps its
  event stream open as a receiver is listed, and plays the title,
  playlist or Live TV channel sent to it, as its own Play would, and says
  which device sent it, by the name that device gave itself. Only the
  user's own devices are listed and cast to, an administrator's too.
- Remotes change the audio track and the subtitles of what plays on
  another device: sessions list their file's tracks and which play, and
  players that say they take a change of track switch to the one picked.
  Jellyfin apps that take media control switch track too.
- Remotes change the quality of what plays on another device, from the
  qualities its Quality menu offers for the file, and show which it plays.
  A cast plays with the audio track and subtitles picked on the remote's
  page, and a Live TV channel on a remote shows how far along the
  programme is and what's on next.
- The web and desktop apps' remote has Audio, Subtitles and a new Quality
  as icons beside Stop, and asks before it stops what plays. On a Live TV
  channel it shows the programme's progress and what's next, with
  channel buttons. Play on… from a title's page plays with the audio and
  subtitles picked there, and the video player takes a remote's change of
  quality as its own menu does.
- The web and desktop apps' remote lists your other devices that are on,
  those playing first, then those ready to play, and changes the audio
  track and the subtitles of what plays on one. Play on… beside Play
  (Shuffle on… beside Shuffle, Watch on… for a Live TV channel) plays a
  title, music, a playlist or a channel on one of them, and opens the
  remote on it. Their video player takes a remote's change of audio and
  subtitles as its own menu does, and tells remotes which it plays.

### Changed

- Requests on the web: a sign-in from before the app could ask says "Sign in again to ask
  for movies and shows" without a second line, and its button reads Sign in.
- The setup page says more plainly where the setup code is: opening Pley
  from its tray icon fills it in, and on a server without one it's in
  Pley's log.
- When the server can't be reached, the web app and the desktop app say
  "Pley is offline", where they said "Can't reach the server.
  Reconnecting…". The desktop app's Downloads stays beside it.
- In the web and desktop apps, a movie or show in Discover or Search's
  Discover results that a library has whole opens its library page, where
  it plays, not a page with only Open on it. A show partly there still
  opens its Discover page, to ask for more seasons.

### Fixed

- Someone who isn't an administrator no longer hears when other people's
  playback starts or stops: the event for it goes only to that person's
  own devices and to administrators.
- Music paused in the web app stays on your other devices' remotes: it
  says it is paused every 30 seconds, where it used to drop off after a
  minute and a half.

## [0.1.6] - 2026-11-04

### Added

- Search finds titles, people and Live TV channels typed with a slip ("the
  matirx", "kaenu reeves"), with words run together or apart
  ("spiderman"), or without an apostrophe ("the captains log"); when
  nothing is found that way, titles and names alike enough to what was
  typed are.
- Live TV search finds a channel by the words of its name in any order
  ("f1 sports"), and with a quality its name doesn't have ("news hd"), and
  what's on by its title's words, punctuation and accents aside.

### Fixed

- The web app's search no longer keeps the Live TV channels of an earlier
  query on the page, under results that don't match them.
- A search for a title with its year ("alien 1979") finds that year's
  title instead of nothing.

## [0.1.5] - 2026-11-03

### Added

- Pley's apps for iPhone and iPad, Apple TV and Mac can sign in, as
  "Pley for iPhone and iPad", "Pley for Apple TV" and "Pley for Mac". The
  Apple TV signs in with a code, as the other TVs do; an iPhone or iPad
  may too.
- Devices and watch history name Pley's Apple apps by device: Pley for
  iPhone, iPad, Mac or Apple TV.
- A player may say it runs on a desktop (`form: "desktop"`).
- The server can announce itself on the local network by Bonjour
  (`_pley._tcp`), with its id, name and version, so Apple's devices find it
  without its address. It is off until turned on in Settings → Network
  (`bonjour = true`; `--no-bonjour` keeps it off, as `--no-discovery`
  does), which also chooses the networks it is announced on, for a
  server that is also on a VPN, a container network or a guest Wi-Fi, and
  the host name its addresses go by (`pley-` and the server id's start
  unless another is chosen). It follows a rename, and goes out only from
  adapters on the local network, answering only the devices there.
  Windows Firewall's rule for Pley
  already lets it through (UDP 5353), and the Synology package offers
  DSM's firewall a **Pley (Bonjour)** rule for it.
- Apple's devices can stream HEVC, HDR and Dolby Vision as they are: a
  player that asks for fMP4 segments first gets its streams in fMP4 rather
  than MPEG-TS, with VP9 and AV1 copied too where it decodes them. Other
  players stream as before.
- Streams say when their video carries no closed captions, so Apple TV
  shows one Subtitles menu, not two. Files scanned before this say nothing
  until they are scanned again; captions in a TV recording's frames are
  found and still offered.
- A Jellyfin-compatible API, for Jellyfin's apps and others built on its
  API: they sign in with Pley's accounts, browse the libraries, play files
  as they are or as HLS from Pley's transcoder, with subtitles and Skip
  Intro, and keep watch state, favorites (My List) and ratings with Pley's.
  It is off until turned on in Settings → Network, on Pley's port or one of
  its own (Jellyfin's is 8096; `--jellyfin-bind`, and `compose.jellyfin.yaml`
  for Docker). Each sign-in gets a token of its own, which works on the
  compatibility APIs only, never on Pley's own, and never as an
  administrator; accounts with two-step sign-in can't sign in from these
  apps yet ([COMPATIBILITY.md](../../docs/COMPATIBILITY.md)). It shares
  Pley's port with the Plex-compatible API: a request that names itself
  Plex's goes to that one.
- Account has Tokens for other apps: one for each tool or player that uses
  the Plex- or Jellyfin-compatible API, made there and shown once to copy,
  or by a Jellyfin app signing in, with its device and last use, to revoke.
  A token does only what it was allowed: watching and, for an
  administrator's, seeing everyone's activity (for activity monitors such
  as Tautulli) or managing libraries (for library tools such as Kometa:
  refreshes, edits, collections). Neither makes the token an administrator
  or lets it manage accounts or the server's settings, and both go with the
  administrator's role, at once. A token can be limited
  to the addresses or networks it is used from, or the home network; from
  elsewhere it is refused, and so are the streams it started.
- Movie and show libraries can be filtered by resolution (4K, 1080p, 720p,
  SD) and by dynamic range (Any HDR, HDR including Dolby Vision and HDR+,
  Dolby Vision, HDR+, HLG, SDR),
  each title by its best file (a show by its best episode), and shown and
  sorted by the version that matches: a film filtered by Dolby Vision shows
  its Dolby Vision file's badges and bitrate. The choices are those the
  library has, and smart collections and playlists saved from a filtered
  library keep them. Kometa's movie collections by resolution work too.

### Changed

- Search finds as many people and Live TV channels as titles, up to 200 of
  each, where it stopped at 12 people and 12 channels. The web app shows
  two rows of each group of results and **Show all** for the rest.
- Library posters on the web carry their quality badges ("4K", "DV",
  "HDR") only when the library is sorted by bitrate or filtered by
  resolution or dynamic range: on every poster they mostly said the same
  thing.
- The web app's sidebar is more compact, so more libraries and playlists
  fit without scrolling; Settings' list of pages matches it.
- Updating the Windows service no longer takes minutes on a large library:
  Setup no longer sets the permissions of every file in the data
  folder again when the folder is set up already.
- The server's id is kept in `server-id` in the data folder. An older
  version's `plex-machine-id` is renamed to it on start, so apps keep
  recognising the server.
- Search puts the closest matches first: a title, person or Live TV
  channel named exactly what was typed, then those whose name begins with
  it, then the rest.
- The web app's search shows movies, shows and episodes first, then
  music, then Live TV, then people.
- The LG TV app's sign-ins are listed as "Pley for LG TV", with the TV's
  webOS and model, now that the app names itself.
- The Plex-compatible API no longer takes Pley's session tokens, which
  opened all of Pley's own API too, administration included: Tautulli,
  Kometa, players and scripts that use one get `401` until they have a token
  for other apps. Make one for each in Account → Tokens for other apps
  (Tautulli needs "See everyone's activity", Kometa that and "Manage
  libraries") and put it where the tool had the old one
  ([COMPATIBILITY.md](../../docs/COMPATIBILITY.md#moving-from-session-tokens)).
  `PUT /:/prefs` answers `403` where it accepted and ignored the change.
- The Plex-compatible API's stream addresses, which players fetch without a
  token, work only for streams started with a token for other apps, while
  that token works; a web-player's playback can't be opened through them.
- The Plex-compatible API's filters take the operators and groups Kometa
  writes (`title%3D=`, `year%3E=`, `push=1` … `or=1` … `pop=1`), and numbers
  and dates take at least (`>=`) and at most (`<=`). A filter Pley can't
  apply (on `resolution`, `hdr`, audio language, an episode's fields under
  a show, and the like) answers `400` where it was ignored, which let a
  tool's change reach the whole library; a smart collection or playlist
  isn't made of one.
- Pictures chosen by address, through the Plex-compatible API or the
  artwork picker, may come from fanart.tv, ThePosterDB and GitHub's raw
  files (where Kometa's own images are) as well as TMDB, TheTVDB, TVmaze and
  the Cover Art Archive, and are re-encoded as uploads are. Other addresses
  are still refused.
- Through the Plex-compatible API, collections keep labels and are
  found by title and label; their order (`collectionSort`) and an item's
  place in it can be changed; items and collections list their pictures;
  and a playlist's title can be changed. Edits Pley can't keep (critic and
  audience ratings, cast and crew, countries, editions, collection modes,
  logos, theme music) answer `400` where they answered `200` and kept
  nothing.

### Removed

- The web player's Back 10 seconds and Forward 30 seconds buttons. Left
  and Right (or J and L) still seek 10 s.

### Fixed

- When someone takes the connection of the Live TV channel you watch, your
  players stop at once and say why ("Live TV stopped"), with Watch again,
  in the web app and the apps, where they used to play on until the
  stream ran out. Who took it, and for which channel, is said only to
  their own devices and, when you are both in the home, to you; anyone
  else is told only that the connection was needed. Someone starting the
  channel you watch shares its connection and stops nothing.
- Dolby Vision files whose container doesn't say they are Dolby Vision
  (some remuxes and older muxers leave that out) are found by what their
  frames carry. They are labelled Dolby Vision P8.1, P7 FEL and so on
  rather than HDR10 or HDR10+, and the next scan finds those already in a
  library. Players that show Dolby Vision get them repackaged with Dolby
  Vision named, since played as they are they would show the HDR10 base
  layer.
- Blu-ray subtitles that show two pictures at once, the first one forced,
  show both in the web app, and a picture the disc crops shows cropped.
- A password or PIN checked while the server is out of memory gets "Pley
  is busy checking passwords: try again in a moment" rather than "wrong",
  and no longer counts towards locking the account or the PIN.
- A sign-in with an unknown username takes as long as one with a real
  username even after the server was once too busy to prepare for it, so
  its timing no longer tells which usernames exist. A new password or PIN
  made while the server is out of memory, and a PIN an app checks while
  it is busy, are told "busy, try again" rather than failing.
- A picture sent to a collection or playlist through the Plex-compatible
  API no longer lands on the movie or show that had the same number:
  collections and playlists have keys of their own there. An episode's
  poster sent there becomes its still, the picture apps show.
- An uploaded poster keeps Kometa's overlay mark, so Kometa doesn't take a
  poster it drew on for an original and draw on it again.
- Kometa connects to the Plex-compatible API with a token that may manage
  libraries: library sections say so (`allowSync`), and a library's
  settings answer, with none to change.
- Tautulli no longer takes Pley for a server that is down when nothing has
  happened for 15 seconds: the Plex-compatible API's notifications send
  pings, as Plex's server does.
- The web player offers Subtitle style only while text subtitles show,
  where it changes something: picture subtitles (PGS, VobSub, DVB) keep
  their own look, and subtitles off have nothing to style.

### Security

- A crafted file's picture subtitles (PGS, DVB, VobSub) can no longer keep
  the web app busy: decoding one moment of them stops after a set amount
  of work, far more than real subtitles take, and that moment isn't shown.
- A crafted file's picture subtitles can no longer run the web app out of
  memory: a track is read up to 100,000 samples and 512 MiB, a moment's
  pictures are a 4K screen's pixels at most (2 pictures for PGS, 32 for
  DVB), and the frames kept decoded hold 128 MiB besides the one showing,
  their pictures ready to draw as much again. Real subtitles show as
  before.

## [0.1.4] - 2026-11-02

### Added

- Apps can make sure an address still leads to the server they signed in
  to before sending it their token: each sign-in gets a key of its own,
  and the server proves it holds it, for the address it was asked at. The
  desktop app gets a key for its window's session. A proof for a plain-http
  address goes only to the home network (403 from the internet), one for an
  https address only through a proxy on it, and none goes to a website's
  page, so a device elsewhere can't get one passed on. A reverse proxy must
  now pass on only the server's own names (deploy/README.md).
- A playback with keyed addresses has its file's PGS subtitles beside its
  media as pictures, each placed and timed (`subtitles-{index}.json` and its
  PNGs), for a player that can't decode PGS: Roku draws them over the video
  rather than have them burned in.

### Changed

- Seek previews, fingerprints and other background work pause while the
  subtitles of a film being played are read out of its Matroska file, a
  minute and a half at most each time, so on a NAS those come sooner while
  seek previews are being made.
- Picture subtitles (PGS, VobSub, DVB) that the apps draw show within a few
  seconds of a playback starting, where they could take up to a minute:
  the transcoder reads those around where the playback is out of a
  Matroska file first, at once, and the rest of the track after the
  playback's start. A `.mks` asked for with `at` (where the player is)
  starts there, and a seek while the rest is read has the pictures where
  the player went read at once. Kodi's `.sup` has everything read by the
  time it opens, not only the pictures around the start.
- A stream for Kodi with VobSub or DVB subtitles no longer starts a copy
  of them that Kodi never reads, which, in a Matroska file whose index
  doesn't list them, could read the whole film from a network share.
  Needs Pley for Kodi from the same release, which names the picture
  subtitles it shows beside a stream (`picture_subtitles_sideload_codecs`).
- A PGS subtitle file next to the media (`.sup`) is no longer copied as
  each playback starts, only when a player asks for it: Kodi reads it as
  it is.
- PGS subtitles of a Blu-ray remux come whole about twice as fast from a NAS
  or a slow disk: each picture is one read of the file, where it was two or
  three.
- A remux's picture subtitles aren't left to a read of the whole file (a
  quarter of an hour or more from a NAS) when a busy NAS makes reading
  them take over a minute, and a seek while the whole file is read for
  them still has the pictures where the player went, rather than none.
- The rest of a film's picture subtitles, read after those around where it
  plays, pauses while a playback starts or the pictures where a player
  seeks are read, so on a NAS a seek soon after a film starts has its
  subtitles in about a second, where it could take four.

### Security

- A Live TV playlist's own guide is used only when it is a web address
  (http or https). One naming a file or a network share
  (`url-tvg="//host/share/guide.xml"`) had the server open it, on Windows
  signing in to that share.
- People who aren't administrators no longer see FFmpeg's words, which
  name the server's files, in the activity's sessions or a download that
  failed, as apps already didn't.
- The folder browser (Settings, picking a library's or the transcoder's
  folder) is asked with `POST /api/fs`, no longer `GET`. Over plain HTTP
  browsers don't say which page asked for a GET, so another site's link
  or picture could have the server open a folder of its choosing while an
  administrator was signed in, and on Windows a share named so had the
  server sign in to it.
- A library's files are sent from the file checked: a file played as it is,
  pictures, a `.sup` beside the media and the compatibility API's files and
  subtitle files are opened once, checked, and read from what was opened.
  The file was checked and then opened again by its name, so someone who
  could write in a library folder could swap a link in between and have
  the server hand out its database or `secret.key`.
- Transcodes, downloads, frame grabs, album covers, subtitle copies and
  seek previews check that a file hasn't become a link to another kind of
  file since the scan, as playing it as it is does: the transcoder was
  handed whatever the link led to.
- Live TV's segments are kept to the transcoder's account in a transcode
  folder chosen elsewhere (`/tmp`, `/dev/shm`, a folder on a second Windows
  drive), as a playback's are: other accounts on the computer could read
  what played, or swap a segment. A link or a junction another account put
  in place of one of the transcoder's folders there is taken away rather
  than followed: the hourly clean-up of its caches could delete whatever
  it led to. One put back while the transcoder makes the folder is
  refused, and what it leads to keeps its permissions.
- While the transcoder isn't running, people and apps are told just that,
  no longer its last words as it went, which named files and accounts:
  administrators still find them in Settings → Transcoder and the log.
- A guide saved as a file on this computer is read only as one, and only
  up to a guide's size: no longer one on another computer
  (`//host/share/…`, `\??\UNC\host\share\…`, which a playlist could have
  saved before), a device or a pipe. A source with a guide file it couldn't read isn't saved.
- A channel's stream asked for with `take_over` takes another channel's
  connection only with a token: over plain HTTP, another site's link signed
  in by an administrator's cookie could end what others watched.

## [0.1.3] - 2026-11-02

### Added

- Pley installs on a Synology NAS as a package (`.spk`) for DSM 7 on Intel
  models, with FFmpeg from SynoCommunity's package and the NAS's GPU for
  transcoding. A static Linux build, `linux-x86_64-static`, is published
  with the other archives.
- A playback with keyed addresses has its seek previews beside its media,
  as a BIF file (`previews.bif`), which Roku's own player fetches and shows
  as you fast forward and rewind.

### Changed

- The web app's PIN pad stops once a profile's PIN is locked after too
  many wrong tries, as the other apps' pads do; a profile that got a PIN
  after the list was loaded asks it; and the profile in use shows its lock.
  `POST /api/auth/switch` answers a refused PIN with `code` `wrong_pin` or
  `pin_locked`.
- A library's posters in the web app show 4K and the dynamic range (DV,
  HDR10) whatever the sort, where they showed only when sorted by bitrate,
  and no longer the codec (H.264, HEVC) or a lower resolution (1080p,
  720p). The next start reads each file's dynamic range once, for the
  libraries to list it quickly.

## [0.1.2] - 2026-11-01

### Changed

- Seek-bar previews take about a fifth less space: they are saved at a
  JPEG quality that looks the same at their size. Previews made before are
  made again in the background, after the files that have none, in the
  hours library work runs; they serve until then.
- The seek previews Plex apps take (their BIF index, larger than the
  previews themselves) are kept in the cache for 30 days instead of for good
  beside the previews, and made again when asked for. Those kept so far are
  removed at the first start.
- Seek previews are made several at once where that is faster and disturbs
  nobody. A title someone opens no longer waits for the libraries'
  previews (made alone, though, where the transcoder has fewer than 4
  cores). The libraries' go one file per disk, up to four at once, in the
  hours library work runs: a second once nothing has played for 10
  minutes, more in the hours people rarely watch, while the processors and
  memory have room. A hard disk, an array of them, a ZFS pool or a network
  share is still read one file at a time; a solid-state disk takes up to
  four. With a transcoder from before this, on macOS, or with
  `PLEY_TRANSCODER_MAX_PREVIEWS=1`, previews are made one at a time, as
  before. The dashboard says how many are made at once.
- On Unraid, searching Apps for Plex, Jellyfin, Emby or IPTV also finds
  Pley, and Apps offers it only on Unraid 6.12 or newer.
- The Docker image has signed build provenance, as the release files do,
  and its page on GitHub lists only `linux/amd64` and `linux/arm64`.

### Fixed

- Streams play with an FFmpeg build whose segment list names segments by
  number alone, such as SynoCommunity's for Synology DSM. Before, the
  transcoder never saw a segment finish with such a build, so every stream
  that wasn't direct play waited forever.
- Seek previews of a file the transcoder couldn't reach for a moment (a
  share whose disks slept, a share not mounted yet) are made when the file
  is next opened or scanned, instead of being given up until a restart.
- Seek previews of very large files on slow disks are no longer given up
  after an hour, and those paused through a long transcode keep their work.
- In a container limited to a few processors, making seek previews no
  longer slows the server beside them.

## [0.1.1] - 2026-11-01

### Security

- Radarr's and Sonarr's addresses can't be link-local (`169.254.0.0/16`,
  `fe80::/10`), typed in or as their names resolve, and whatever answers
  there in their stead is never quoted back: only its HTTP status. Their
  answers are read 32 MB at most.

### Added

- Requests. Discover finds movies and shows on TMDB (trending, popular,
  upcoming, anime, or a search) and marks what the libraries have. People
  ask for a movie or a show's missing seasons; administrators approve or
  decline them, and accounts may be allowed to have theirs approved as
  asked, within limits per 7 days. Approved requests go to Radarr and
  Sonarr, whose downloads' progress shows, and a request's maker is told
  once a library has it. Turned on in Settings → Requests; who may ask is
  in Settings → Users, where profiles without a password and accounts with
  an age limit start without. `/api/discover`, `/api/requests` and
  `POST /api/settings/arr` ([docs/API.md](../../docs/API.md#requests)).
- Requests in Pley's apps: they ask with the new `requests` scope, and an
  administrator's Pley apps approve and decline with `approvals`; an app
  signed in before is told to sign in again. Discover's pictures come
  through the server at the size each screen draws them, kept for 30 days
  and 256 MB at most, so no app contacts TMDB. Discover marks shows partly
  in a library, titles declined lately, and each season's state; accounts
  with an age limit see only titles within it. A library title's page can
  show its request (`GET /api/items/{id}/request`). The request summary
  says what an account may do and what is new for it, and apps hear when
  to fetch it again.
- Accounts made from an invitation with an age limit, or given one later,
  don't ask for titles until an administrator lets them; accounts that may
  not ask still see and withdraw their own requests.
- A request says where it is (waiting for an administrator, sent to Radarr
  or Sonarr, downloading, importing, partly or wholly ready, or gone from
  the library since) and whether it has news its maker hasn't seen. Why a
  request failed, and where it was sent, are for administrators.
- Asking for a title someone has asked for already follows their request
  (*Tell me too*): its news comes to each follower, and following costs
  nothing against the limits. When its maker withdraws a request others
  follow, or their account is deleted, the earliest follower keeps it, and
  it counts against their limits from then.
  What was declined for an account may be asked for again after 30 days,
  and the answer says from when.
- Administrators' approvals answer at once while the request goes to
  Radarr or Sonarr in the background. An approval may keep only some of
  the seasons asked for and choose among Radarr's and Sonarr's quality
  profiles and root folders (`GET /api/requests/options`); an approved
  request not yet available may still be declined, and one may be marked
  as added by hand, so it is never sent.
- Requests are listed by several statuses at once, by what needs an
  administrator, by kind, person, title or news, and oldest first. Each
  request says what may be done to it, and request events say which
  request changed and go only to whom it concerns: a new request to
  administrators, a decision to its maker and followers, a request ready
  to each account that can open it, a failure to administrators.

- Administrators who use two-step sign-in can require it of everyone
  (Settings → Server → Sign-in). Whoever hasn't set it up is signed out
  everywhere, and sets it up at their next sign-in, right after the
  password: a QR code, or on a phone a link to the authenticator app, then
  the first code and the recovery codes. Joining with an invitation,
  switching to their profile and signing in a TV at `/link` set it up the
  same way. Settings → Users shows who hasn't set it up yet.
- Two-step sign-in moves to another authenticator app (Account → Use
  another app) with the password and a code of the current one, without
  turning it off.
- A code from the authenticator app pasted with a space in it ("123 456")
  signs in.

### Changed

- Pley is free software under the GNU Affero General Public License,
  version 3 (`AGPL-3.0-only`, `LICENSE`). The server and the transcoder
  give the address of their source (`GET /api/server`, which the web
  app's Account page links to; `GET /v1/info` and `--license`).

### Fixed

- The player's details say why Dolby Vision plays as its HDR10, HLG or
  SDR base layer: the screen doesn't show it, the player doesn't decode
  its profile or level, its remux doesn't name it, or HDR10+ comes with
  it on a player that doesn't show the two together ("HDR10 (Dolby Vision
  base layer, as this screen doesn't show Dolby Vision)").
- Dolby Vision with HDR10+ plays as it is for a player that says it shows
  the two together (`dolby_vision_hdr10plus`, Kodi on CoreELEC), rather
  than without its HDR10+ or as its base layer.
- The web app's title page shows the quality badges (4K, DV P8.1,
  HDR10…) of the version picked, not always the first version's.
- The web app's sidebar shows Live TV only once it has channels, for
  administrators too; they set it up in Settings → Live TV.
- Live TV's guide says Today, Tomorrow and Yesterday on the days daylight
  saving starts or ends too: a programme just after midnight tomorrow
  showed its date, or the day after tomorrow showed as Tomorrow.

## [0.1.0] - 2026-10-30

### Security

- A session signed out, or whose account was disabled or changed, could
  keep working for up to a minute when it was being checked at that
  moment.
- An administrator's own PIN changes only in Account, with the password,
  no longer through the users list with the session alone.
- The transcoder's folder for segments in memory (`/dev/shm`) is never one
  another account on the computer made first.
- A file's attached fonts are taken 1,000 at most.
- An account keeps at most 200 networks remembered for Automatic quality.
- Subtitles from OpenSubtitles download over https only.
- ctutils 0.4.7 (RUSTSEC-2026-0385).
- quick-xml 0.41 for XMLTV guides (RUSTSEC-2026-0194, RUSTSEC-2026-0195).
  A guide's title or description holding an HTML entity (`&nbsp;`) no
  longer comes out empty.

### Added

- Live TV: IPTV channels from an M3U playlist or an Xtream Codes account,
  with their XMLTV guide, watched in the web and desktop apps through the
  server, at home or away. A guide that scrolls through time, channel
  cards with what's on, favourites, recently watched, and a player with
  channel up and down, a channel list, pause and rewind (five minutes by
  default) and picture in picture. The server holds the provider's
  connections: a channel watched on several devices takes one, and when
  all are in use the apps say which channels hold them. Interlaced and
  non-H.264 channels are converted, on the graphics card where there is
  one. Settings → Live TV has the sources, the groups (a whole group or
  region hidden at once), the lineup (hide, rename, renumber, pick a
  guide channel) and who is watching what. Channels are browsed by group:
  groups named by region ("UK| Sport") fold under it,
  and channel up and down stay in the group. Lineups of tens of
  thousands of channels open at once: the apps fetch a page of channels
  and the guide of those in view.
- Live TV for players that can't send the token: a channel watched with
  `keyed_urls` gets a playlist address with a key of its own
  (`/api/live/media/{key}/index.m3u8`), so the Samsung and LG apps play it
  through the TV's own player.
- The web app draws picture subtitles (PGS, VobSub, DVB) over the video
  itself, so the file still plays as it is, or its stream keeps HDR,
  rather than having them burned in.
- A picture subtitle track still being copied out of a big file comes as
  far as it is (`X-Pley-Complete: 0`), and its copy starts as the playback
  does; one a Matroska file's Cues list comes whole in seconds.
- PGS tracks as `.sup` files (`/api/files/{id}/subtitles/{index}.sup`),
  for Kodi. Play responses say `pts_offset_ms`.
- Finding intros and credits and making previews for whole libraries run
  when they disturb nobody. Once nothing plays, what's likely to be watched
  soon goes first, at any hour: shows someone is watching, titles on a
  list or begun, what's new. The rest of the libraries waits for the hours
  people rarely watch, which the server learns from when something plays
  (from the watch history at first). Both wait while other programs keep
  the processors busy. Settings → Server → Library scanning sets when it
  runs (automatically, between set hours, or whenever nothing plays), shows
  the week as learned, and the dashboard says what waits and why.
- An Unraid template for the Docker image (`deploy/unraid`), with a
  step-by-step guide to installing Pley and giving it an Intel, AMD or
  NVIDIA graphics card.

### Changed

- Pley's apps are known by client IDs on `pley-media-server.github.io`,
  and the sign-ins they hold move to them.
- Links, the Docker image (`ghcr.io/pley-media-server/pley`) and the Unraid
  template are on `github.com/pley-media-server/pley`.
- Pley is Restricted, its licence terms to be determined (`LICENSE`), and
  the dashboard no longer shows the transcoder's licence.
- The Docker image can be started as root, as Unraid, Synology and TrueNAS
  start containers: Pley then runs as `PUID`:`PGID` (1000 unless set),
  gives that user the config folder, joins the groups of the graphics cards
  passed in, and keeps no capabilities. Started as a user, as the Compose
  setup does, it runs as that user, as before.
- The Docker image has Intel's full VAAPI driver, so 6th to 10th generation
  Intel graphics (Skylake to Comet Lake) transcode on the graphics card
  rather than the processor.
- The web app's sidebar has no line above Settings.
- Picture subtitles a player shows itself are burned in on any stream it
  asks for (Remux, Transcode), not only when the file can't play as it is.
- AMD graphics on Windows transcode faster: the frames reach AMD's encoder
  from the graphics card, where it copied them from system memory itself,
  several times slower.
- HDR tone mapping does less where the graphics card would fall behind the
  player: Pley times it when it starts, and each transcode takes the best
  quality that keeps ahead, counting the other HDR transcodes running.
- Several HDR transcodes at once keep up: one already running moves to the
  quality the graphics card can share as soon as another starts, and where
  AMD or Intel graphics fall behind even so, the processor decodes the
  video while it has cores to spare. Two 4K HDR films tone mapped to 4K at
  once went from 0.9× to 1.2× real time each on a Ryzen 5 5600G.
- The fastest tone mapping quality is faster where the picture shrinks by
  half at most (4K to 4K or 1080p), with the same picture: two 4K films
  made 1080p at once went from 1.0× to 1.65× real time each.
- HDR transcodes share the graphics card by what each needs of it: a 4K
  film made 1080p beside one kept 4K takes less than two kept 4K. The
  processor decodes only with cores to spare beyond what other programs
  use. Where transcodes fall behind anyway, the transcoder learns from it
  for a while: a cheaper quality, then the processor decoding, or the
  graphics card decoding again where the processor had no time to spare. A
  transcode waiting for its hard disk teaches nothing.
  `PLEY_TRANSCODER_CPU_DECODE=never` keeps the decoding on the graphics
  card.

### Fixed

- H.264 from AMD's encoder says its colours (BT.709), which it left out:
  players guessed, and some took 4K video for BT.2020.
- In a container given part of the computer's processors (`--cpus`,
  `--cpuset-cpus`) or under systemd's `CPUQuota=`, the transcoder counts
  what other programs leave it of those, not of the whole computer, before
  it decodes on the processor.
- Automatic quality in the web app keeps the original (direct play or
  remux) unless the picture stops for want of data for 2 s or more. Short
  waits and slow delivery moved it to a transcode (30 Mbps 4K for a 4K
  film) though the network carried the file: a browser keeps only seconds
  of a big file loaded ahead. From a stream in several sizes it now steps
  back up after calm minutes too, to the original when the network carries
  1.6 times it, measured from each segment's first byte rather than from
  the wait while the transcoder made it.
- Automatic quality in the web app no longer leaves the original for a
  wait the server caused: a remux whose audio is converted, waiting on a
  slow disk or the server's library work, went to a transcode and then
  between its sizes. A wait of 2 s or more at the original counts only on
  a network measured below 1.5 times the file's bitrate over the last 2
  minutes (where nothing measured it, the second such wait within 5
  minutes), and not when the browser had a second or more loaded ahead.
  A title that starts lower for what was remembered of the network goes
  back up after 20 s calm, as high as the network carries, the original
  included.
- A transcode is made at the bitrate of the quality picked: 20 and 12 Mbps
  1080p came out at 8 Mbps, 30 Mbps 4K at 20 and 2 Mbps 480p at 1.2. The
  original converted for a player that can't play it gets its quality's
  bitrate too (30 Mbps for a 4K remux). A quality never gets more than half
  again the file's own bitrate, nor more than the highest quality of its
  lines, whatever a player asks (an app of the compatibility API asking
  for its most). A stream in several sizes also comes at its own size's
  usual bitrate below such a quality (8 Mbps for 1080p), for a network
  that can't carry it.
- The web app's menus, tooltips and buttons over the video no longer
  change its colours as they show: their blurred backgrounds made Chrome
  and Edge take the video off the graphics card's overlay, where the
  driver's colour settings for video apply. They are plain dark now.

## [0.0.1] - 2026-10-29

### Added

- First release with a version of its own (builds before it carried 0.2.0,
  the version every app shared).

[Unreleased]: https://github.com/pley-media-server/pley/compare/release-2026-12-29...HEAD
[0.2.0]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-29
[0.1.34]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-23
[0.1.33]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-22
[0.1.32]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-21
[0.1.31]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-20
[0.1.30]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-19
[0.1.29]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-17
[0.1.28]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-16
[0.1.27]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-13
[0.1.26]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-12
[0.1.25]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-10
[0.1.24]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-09
[0.1.23]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-06
[0.1.22]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-04
[0.1.21]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-03
[0.1.20]: https://github.com/pley-media-server/pley/releases/tag/release-2026-12-01
[0.1.19]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-28
[0.1.18]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-27
[0.1.17]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-25
[0.1.16]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-24
[0.1.15]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-22
[0.1.14]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-20
[0.1.13]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-18
[0.1.12]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-16
[0.1.11]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-14
[0.1.10]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-12
[0.1.9]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-08
[0.1.8]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-06
[0.1.7]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-05
[0.1.6]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-04
[0.1.5]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-03
[0.1.4]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-02.2
[0.1.3]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-02
[0.1.2]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-01.2
[0.1.1]: https://github.com/pley-media-server/pley/releases/tag/release-2026-11-01
[0.1.0]: https://github.com/pley-media-server/pley/tree/14792b986c3f69d55bd07b39e84716da0e8e1645
[0.0.1]: https://github.com/pley-media-server/pley/tree/7e14bb9d498d054a73b2176cd8949b6864ffacd9
