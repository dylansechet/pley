# What Pley contacts

Pley's developers get nothing from your server or your apps. There is no Pley
account, no analytics, no crash report and no check for updates.

Your server does ask other services about your movies, shows and music. They see
your server's internet address, but not who watches what. Only an administrator
can change these settings.

## Services used from the start

The server asks these once you have a library of that kind.

| Service | What it gets | To stop it |
|---|---|---|
| **TheTVDB**: TV shows, when there is no TMDB key | Show titles, years and ids | Choose another source in **Settings → Metadata → TV shows** |
| **MusicBrainz** and the **Cover Art Archive**: music | Artist and album names, years and ids | Turn off **Settings → Metadata → Music metadata** |
| **Open Library**, with covers from the **Internet Archive**: audiobooks | Book titles and writers | Turn off **Settings → Metadata → Audiobook metadata** |
| **Audnexus**, with covers from **Amazon**: audiobooks | The book's Audible number, if its file has one | The same setting |

You can change the source of TV shows, but not turn it off.

## Services used once you set them up

| Service | What it gets | Setting |
|---|---|---|
| **TMDB**: movies, shows, collections and Discover | Titles, years and ids. With Requests on, also what people search for there | **Settings → Metadata → TMDB API key** |
| **TVmaze**: TV shows | Show titles and ids | **Settings → Metadata → TV shows** |
| **fanart.tv**: pictures of artists | The artist's MusicBrainz id | **Settings → Metadata → fanart.tv API key** |
| **OpenSubtitles**: subtitles | A fingerprint of the file, the title or its ids, the languages, and your account if you enter one | **Settings → Metadata → OpenSubtitles API key** |
| **TheIntroDB**: times of intros and credits | The show's ids, the episode's numbers and the file's length | **Settings → Metadata → Use TheIntroDB** |
| **Radarr** and **Sonarr**: requests | The requests you approve | **Settings → Requests** |
| **Your Live TV provider**, its guide, and the websites they name for pictures | Your account there, and which channels are watched | **Settings → Live TV** |
| **SiliconDust**: the guide of an HDHomeRun, unless you add another | A key that the tuner gives | **Settings → Live TV** |
| **Addresses in `.strm` files** | A request for the video. With **Preload media info from .strm files** on, also one after a scan | **Settings → Server → .strm files** |
| **Plex**, and **Gravatar** for profile pictures: moving from Plex | Your sign-in to Plex | **Settings → Libraries → Import from Plex** |
| **Apps by other publishers** | A request to the app's website when someone signs in with it | **Settings → Server → Apps by other publishers** |
| **ThePosterDB**, **GitHub** and the services above: pictures that a tool like Kometa sets | A request for the picture | The tool's token, in **Account → Profile and Security → Tokens for other apps** |

A tool that you give a token can read what the token allows, and send it on.
Tautulli and CrossWatch, for example, keep a copy of the watch history.

Your browser contacts some of these itself. When an administrator picks a match or
a picture for a title, the small pictures come straight from TMDB, Open Library,
the Internet Archive or Amazon. An import from Plex opens Plex's sign-in page.

## On your home network

These settings are in **Settings → Network**.

| What the server does | Setting |
|---|---|
| Answers Pley's apps when they look for it | **Found by the Pley apps**, on from the start |
| Announces itself to Apple devices | **Found by Apple's devices (Bonjour)**, off unless you turned it on in setup |
| Looks for Google Cast and AirPlay devices, and plays on them | **Cast to Google Cast and AirPlay devices**, off from the start |

A Google Cast device loads its player from Google.

## What the apps send

An app talks only to the server you sign in to. It sends your sign-in, the
device's name, kind and what it can play, what you watch and how far you get, and
your searches, lists and settings.

Some devices also get information from Pley:

- **Android TV and Google TV** show your Continue Watching in the home screen's
  Watch Next row.
- **Android Auto and the Google app** can browse your music, audiobooks and Live TV
  channels. The phone's media controls show what plays.
- **Alexa**, on a Fire TV, can play, pause and seek.

## What the server keeps

Accounts, watch history, the devices that signed in and the log stay in the
[data folder](data-folder.md). Whoever runs the server can see them. The
[privacy policy](../../../PRIVACY.md) covers the server and every app.

## Credits

This product uses the TMDB API but is not endorsed or certified by TMDB. TV
data from TVmaze is licensed
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). TV metadata
from TheTVDB; please consider adding missing information or subscribing.
Music data from MusicBrainz is public domain (CC0); covers from the Cover Art
Archive and artists' pictures from fanart.tv belong to their owners. Open
Library's data is public domain (CC0); audiobook data and covers from Audnexus
belong to their owners.
