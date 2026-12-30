# Every setting in Pley

Look up what a setting does, and its default. The tables follow the sidebar of
**Settings** in the web and desktop apps, which only administrators see.

On an Android phone or tablet, **Me → Manage server** has the Dashboard,
Libraries, Users and Invitations. What you choose for yourself, like your theme
and language, is in [your account](../watch/your-account.md).

On a page with **Save**, changes wait until you choose it. Only the **Transcode
folder** needs a restart.

## Libraries

**Add library**, or **More actions → Edit** for one you have:

| Setting | What it does | Default |
|---|---|---|
| **Type** | Movies, TV Shows, Mixed, Music or Audiobooks. Later, you can only turn a movie or TV library into a mixed one | Movies |
| **Name** | What everyone sees | The type's name |
| **Folders** | Where the files are. In a mixed library, each folder has a type: Automatic, Movies or TV Shows | None |
| **Make collections from TMDB** | Movie and mixed libraries. Turning it off deletes the ones it made. Needs a TMDB key | On |

**More actions → Cover…** sets the picture that some apps show for a library, up to
25 MB. Drag the libraries to change the order for everyone.

[Add and scan libraries](../libraries.md) has the steps.

## Live TV

**Home users** are the people who have **Member of this home** on in
[Users](#users).

### Sources

| Setting | What it does | Default |
|---|---|---|
| **Kind of source** | M3U playlist, Xtream Codes or HDHomeRun | M3U playlist |
| **Name** | What lists call it | The provider's address |
| **Playlist address** | For M3U: its `http://` or `https://` address | None |
| **Server**, **User name**, **Password** | For Xtream Codes: your account | None |
| **Address** | For HDHomeRun: its name or IP address | None |
| **Guide (XMLTV)** | A guide's address, or its path on the server | The one that comes with the source |
| **Connections** | How many channels can play at once, up to 100. For no limit, type 0. An HDHomeRun uses its number of tuners | 1 |
| **Sort groups A to Z** | Replaces the provider's order | Off |
| **When it's full, play its channels on another source** | Uses a source that has this on too, for channels with the same guide channel | Off |
| **Advanced → User agent** | The app name sent to the provider | Pley's own |
| The switch beside a source | Turns it off without losing its channels | On |

### Groups and channels

| Setting | What it does | Default |
|---|---|---|
| The switch beside a group | Shows or hides the group for everyone | Shown |
| **Hide**, **Show** | The same for the channels you select | Shown |
| **Name** | A channel name of your own | The source's |
| **Number** | What people type to reach the channel | The source's |
| **Guide channel** | An id in the source's guide, or another guide's address with `#id` at the end | The one that matches |

### Options

| Setting | What it does | Default |
|---|---|---|
| **Open to** | Everyone, Home users or Administrators only | Everyone |
| **Profiles with an age limit** | Lets them watch Live TV. Pley can't filter channels by age | Off |
| **People** | For one person: always, never, or as **Open to** says | As **Open to** says |
| **Deinterlace** | Makes 1080i and 576i channels smooth, by converting them | On |
| **Transcoded channels** | The most a converted channel has: 1080p, 720p or 480p | As the channel sends it |
| **Read again every** | How often channels and guides are read, from 3 hours to a week | Every day |
| **Leave out channels that don't play** | Hides channels that send nothing, and divider rows | On |
| **Guide kept ahead** | 1 to 14 days of programs | 7 days |

### Recording

| Setting | What it does | Default |
|---|---|---|
| **Record Live TV** | Turns recording on. It's in beta | Off |
| **Who may record** | Administrators only, Home users or Everyone who watches | Administrators only |
| **Who sees recordings** | Only who asked for them, Home users or Everyone who watches Live TV | Home users |
| **Extra time** | Starts early and ends late, up to 60 minutes each | 1 minute before, 3 after |
| **Recordings folder** | Where recordings go. An hour of HD takes about 8 GB | `recordings` in the data folder |
| **Keep free** | Recording stops when the disk has less than this | Automatic: 5% of the disk, between 10 and 100 GB |
| **Most space for recordings** | Recording stops when they take this much | Automatic: all but **Keep free**, or half of the free space on the data folder's disk |
| **Delete recordings after** | 7 days to a year. Recordings someone keeps stay | Never |
| **Make room for new recordings** | When space runs short, deletes watched recordings, then the oldest | Off |

## Users

| Setting | What it does | Default |
|---|---|---|
| **Regular account** or **Managed profile** | With a password, or without one | Regular account |
| **Username** | The name to sign in with | None |
| **Display name** | Shown in menus and the profile switcher | None |
| **Password**, **New password** | Sets the password. A managed profile becomes a regular account | None |
| **Administrator** | Can manage libraries, users and the server | Off |
| **Member of this home** | Shows the person in "Who's watching?", and makes them one of Live TV's **Home users** | On. Off for people you invited |
| **Disabled** | They can't sign in or play anything | Off |
| **Profile PIN** | 4 to 8 digits, asked for when switching to the profile | None |
| **Two-step sign-in → Turn off** | For someone who lost their phone and their recovery codes | |
| **Libraries** | All libraries, or only some | All libraries |
| **Age limit** | By rating, age or birthday | No limit |
| **Exceptions** | Labels whose titles always or never show | None |
| **Requests** | May ask for approval, may ask and be approved at once, or may not ask | May ask. Managed profiles and people with an age limit may not |
| **Devices → Sign out everywhere** | Signs the person out on every device | |

[People and profiles](../server/people.md) has the steps.

## Invitations

| Setting | What it does | Default |
|---|---|---|
| **Link expires** | After 1, 7 or 30 days, or never | 7 days |
| **Number of sign-ups** | How many people can use the link, up to 1,000 | 1 |
| **Note** | A reminder that only administrators see | None |
| **Libraries** | What the new accounts see | All libraries |
| **Age limit** | By rating or age | No limit |
| **Exceptions** | Labels whose titles always or never show | None |

## Requests

| Setting | What it does | Default |
|---|---|---|
| **Take requests** | Lets people ask for movies and shows you don't have. Needs a TMDB key | Off |
| **Movies per 7 days** | How many each account may ask for. Administrators have no limit | No limit |
| **Seasons per 7 days** | The same for shows, counted in seasons | No limit |

Radarr and Sonarr each have these. From **Quality profile** on, they show once
you choose **Connect**.

| Setting | What it does | Default |
|---|---|---|
| **Address** | Where Pley reaches it, like `http://localhost:7878` | None |
| **API key** | From its Settings, General, Security | None |
| **Quality profile**, **Root folder** | You can't approve a request until both are chosen | None |
| **Minimum availability** | Radarr: when it may take a release. Announced, In cinemas or Released | Released |
| **Language profile** | Sonarr 3 only | Sonarr's first |
| **Anime quality profile**, **Anime root folder** | For titles TMDB counts as anime | The ones above |
| **Season folders** | Sonarr: a folder for each season | On |
| **Search when added** | Looks for the title as soon as you approve it | On |

## Server

### General

| Setting | What it does | Default |
|---|---|---|
| **Server name** | Shown on the sign-in screen and in apps | Chosen in setup |
| **Pley's language** | For the server's own words, and for devices in a language Pley doesn't have | Chosen in setup |
| **Date format**, **Time format** | How dates and times look | Each device's own |
| **Country** | For age ratings, age limits and Discover's **Coming to cinemas** | Chosen in setup |

### Library scanning

| Setting | What it does | Default |
|---|---|---|
| **Watch folders for changes** | Picks up new, changed and deleted files by itself | On |
| **Detect intros and credits** | Compares episodes' sound to offer **Skip Intro** and **Skip Credits** | On |
| **Seek previews** | Thumbnails above the seek bar | On |
| **Previews for whole libraries** | Makes them after each scan. When off, Pley makes them when someone opens a title | On |
| **.strm files** | Plays [videos from web addresses](formats.md#play-videos-from-web-addresses-strm) | Off |
| **Preload media info from .strm files** | Asks each address for its tracks and length after a scan. Shown with **.strm files** on | Off |
| **When library work runs** | When Pley looks for intros and makes previews: Automatically, Between set hours or Whenever nothing plays | Automatically |
| **Wait for other programs** | Pauses that work while other programs use over 25%, 50% or 75% of the processor. Or never | Over 50% |
| **Periodic scan interval** | Minutes between scans of every library. 0 turns them off | 360 |

### Sign-in

| Setting | What it does | Default |
|---|---|---|
| **Require two-step sign-in** | [Everyone with a password](../server/people.md#require-two-step-sign-in) needs an authenticator app. Saving signs out people who haven't set it up | Off |

### Apps

| Setting | What it does | Default |
|---|---|---|
| **Apps by other publishers** | Lets people allow apps that aren't Pley's own. Turning it off signs those apps out | Off |

## Metadata

[Posters and details](../libraries/metadata.md) has where to get each key.

| Setting | What it does | Default |
|---|---|---|
| **TMDB API key** | Posters, summaries and matches for movies. Also for requests, collections and **Fix match…** | None |
| **TV shows** | TMDB, TheTVDB or TVmaze. Automatic takes TMDB if it has a key, or TheTVDB. A change fetches every show again | Automatic |
| **TheTVDB API key** | Your own key. Shown only if you saved one before | Pley's |
| **TheTVDB PIN** | For subscribers to TheTVDB | None |
| **Titles and summaries** | Their language, except from TVmaze, which is in English | Chosen in setup |
| **NFO files** | Reads `.nfo` files next to movies and shows. A change scans every library | On |
| **Music metadata** | Genres, dates and missing covers from MusicBrainz | On |
| **fanart.tv API key** | Artists' pictures and backgrounds | None |
| **Audiobook metadata** | Summaries, years and covers from Open Library and Audnexus | On |
| **Use TheIntroDB** | Asks TheIntroDB for the times of intros and credits. Needs **Detect intros and credits** | Off |
| **API key** (TheIntroDB) | Raises the limit from 5,000 to 100,000 lookups a day | None |
| **OpenSubtitles API key** | Turns on **Find subtitles…** in the player, and in Jellyfin apps that can look for them | None |
| **OpenSubtitles account** | Uses your account's larger daily quota | None |

## Transcoder

| Setting | What it does | Default |
|---|---|---|
| **Transcode folder** | Where converted video is kept while it plays | `transcode` in the data folder |
| **Hardware acceleration** | What converts video: Automatic, NVIDIA NVENC, Intel Quick Sync, AMD AMF, VAAPI (Linux), VideoToolbox (macOS), Rockchip MPP (Linux) or Software only | Automatic |
| **Hardware decoding** | Decodes on the graphics card when it can | On |
| **Software encoder preset** | Automatic, or `ultrafast` to `medium`. Faster ones use less processor and make larger files | Automatic |
| **HDR tone mapping** | How HDR becomes standard colors: Automatic, libplacebo, OpenCL, zscale or Disabled | Automatic |
| **Allow video transcoding** | When it's off, Pley converts only sound, and a video that needs converting doesn't start | On |
| **Max simultaneous video transcodes** | How many videos are converted at once. The next one is refused | 4 |
| **Max simultaneous total transcodes** | Those, and plays that convert only the sound or the container. Up to 64, but over 8 also needs [`transcoder_max_jobs`](configuration.md#ffmpeg-and-the-transcoder) | 4 |
| **Throttle transcodes** | Converts at playing speed once a buffer is ready | On |
| **Transcode in memory** | Keeps converted video in memory when there's room (Linux) | On |

## Network

In Docker, the container sets **Listen on** and **Port**.

| Setting | What it does | Default |
|---|---|---|
| **Listen on** | Only this computer, This computer and the networks chosen, or Every network | Every network. On Windows, Only this computer, unless you chose more in Pley's installer |
| **Port** | The web app's and the apps' port | 7539 |
| **Jellyfin-compatible API** | For Jellyfin apps, on Pley's port or [one of its own](../integrations.md#give-an-api-its-own-port) | On, on Pley's port |
| **Plex-compatible API** | For tools like Kometa and Tautulli, on Pley's port or one of its own | On, on Pley's port |
| **Found by the Pley apps** | Apps on your network find the server by themselves | On |
| **Found by Apple's devices (Bonjour)** | Announces the server to Apple devices | Off, unless you turned it on in setup |
| **Host name** | The `.local` name for Bonjour | `pley-` and a code |
| **Announced on** | The networks Bonjour is used on. Tailscale's only when chosen | Every network Pley listens on |
| **Cast to Google Cast and AirPlay devices** | Lists them under **Play on…** | Off |
| **AirPlay devices** | The ones paired with the server. **Forget** removes one | None |
| **Reached through a reverse proxy** | Addresses with a port, for [a proxy that leaves the port out](../server/reverse-proxy.md#when-your-address-has-a-port). Up to 16 | None |

## Troubleshooting

| Setting | What it does | Default |
|---|---|---|
| **Debug log** | Writes more to the log for 30 minutes | Off |
