# Privacy

Pley is a media server that you run on your own computer, and the apps
that play from it. This policy covers the Pley server and every Pley app:
the web and desktop apps, Pley for Android (phones, tablets, Android TV,
Google TV and Fire TV), which Form and Element publishes, the Samsung, LG
and Roku apps, and the Kodi add-on. It also covers the apps for iPhone,
iPad, Mac, Apple TV and Xbox, which are in development.

Updated 26 December 2026.

## In short

- Pley's developers collect nothing. They run no service that Pley needs,
  and Pley has no analytics, advertising, tracking or crash reporting.
- A Pley app sends what it needs to the Pley server you sign in to.
- A Pley server keeps its accounts, its libraries and what people watch
  on the computer it runs on, in the hands of whoever runs it: its
  administrator.
- A server asks services on the internet about what is in its libraries.
  It uses a few of them from the start: TheTVDB, MusicBrainz, the Cover
  Art Archive, Open Library and Audnexus. The others are off until its
  administrator sets them up. [What Pley
  contacts](docs/guide/reference/privacy.md) lists them all, with the
  setting for each.

## Who holds your data

Each Pley server is run by its administrator, often someone in your
household. Pley's developers have no access to it. If you use a server that
someone else runs, that person holds your account's data: ask them what the
server keeps, or to delete your account.

## What an app sends to its server

To sign in, show the libraries and play them, an app sends the server you
choose:

- **Your sign-in**, on the server's own page in the browser, or as a
  code that you approve on that page. The app keeps only the tokens
  the server gives it, on the device. The Android app and the native
  Samsung app encrypt them. The Samsung web app, the LG and Roku apps
  and the Kodi add-on keep them in their own storage on the device
  without encrypting them. In a browser and in the desktop app, a
  cookie keeps you signed in.
- **The device**: its name, its kind, the app and its version, its
  language, and what it can play (formats, screen, HDR, surround sound).
- **What you do in the app**: what you play and how far you get, what
  you add to My List and playlists, what you search for and request, and
  the settings you change.
- **The device's network address**, as any connection does.

Pley's desktop, phone, tablet and TV apps and its Kodi add-on send sign-ins
and tokens over plain HTTP only to addresses on a home network or a
Tailscale one: a server on the internet needs HTTPS.

On the device, an app keeps your settings, a copy of the pages and
pictures it has shown so it opens quickly and, on phones and tablets, the
downloads you make. Uninstalling it from a phone, a tablet or a TV removes
them. Videos you download with the desktop app are files in your own
folders, and stay until you delete them.

## What the server keeps

A Pley server keeps, in its data folder on the computer it runs on
([Pley's data folder](docs/guide/reference/data-folder.md)):

- **Accounts and profiles**: names, pictures, passwords and PINs (stored
  only as Argon2id hashes), languages and settings. For two-step sign-in,
  the authenticator's secret (encrypted) and the recovery codes (hashed).
  Accounts have no email address.
- **What each profile may see**: its libraries, its age limit, the labels
  it always or never sees and, where an administrator sets the limit by
  birthday, the month and year of birth.
- **What each profile watches and listens to**: progress, history,
  ratings, My List, playlists, requests, and in Live TV favorites, the
  channels watched last and recordings.
- **The devices and apps signed in**: their names, network addresses and
  when they were last seen, and what plays now, for the dashboard. For
  Automatic quality, how fast the networks they played on in the last 7
  days are, without those networks' addresses.
- **Logs** of what the server does, its requests and errors, and, until it
  restarts, the last 30 plays asked for. Administrators read them in
  Settings → Troubleshooting, and can make a report from there to give
  someone who helps them: Pley sends it nowhere itself.
- **Its libraries**: the files' names and details, their metadata,
  pictures and previews.

Each day it also writes a backup of its database in that folder. It keeps
the last three, and one made before an update.

## What the server sends elsewhere

The services below see the server's network address and what it asks, under
their own privacy policies.

The server asks these from the start, once it has a library of that kind:

- **TheTVDB**, for TV shows, unless the administrator adds a TMDB key or
  chooses another source: titles, years and IDs.
- **MusicBrainz and the Cover Art Archive**, for music: names of artists
  and albums, years and IDs.
- **Open Library**, for audiobooks: titles and writers. Its covers come
  from the Internet Archive.
- **Audnexus** (Audible's catalog), for audiobooks: a book's Audible
  number, when its file has one. Its covers come from Amazon.

It reads the names from the files' names, folders and tags. An
administrator turns the music and audiobook services off in Settings →
Metadata.

It asks these only once an administrator sets them up:

- **TMDB**, for movies and TV shows, **TVmaze**, for TV shows, and
  **fanart.tv**, for artists' pictures: titles, years and IDs.
- **OpenSubtitles**, when someone looks for subtitles: a checksum of the
  file, its title or IDs and the languages, with the administrator's key
  and account.
- **TheIntroDB**, for the times of intros and credits: a show's IDs, the
  season and episode numbers and the file's length.
- **Discover**: what someone searches for in Discover goes to TMDB,
  without their name, and its pictures come to the apps through the
  server.
- **Requests**: an approved request goes to the Radarr or Sonarr its
  administrator connects.
- **Live TV**: the server reads channels, their streams and guides from
  the IPTV providers, HDHomeRun tuners and guide addresses its
  administrator adds, and channels' logos and programs' pictures from
  the addresses these name. A provider sees which channels are watched.
  For an HDHomeRun without another guide, the server reads SiliconDust's
  (`api.hdhomerun.com`), with a key the tuner gives.
- **`.strm` files**: the server asks the address such a file names when
  someone opens or plays its title, and also after a scan where the
  administrator chose that.
- **Moving from Plex**: the server signs in to plex.tv, reads the Plex
  server it is pointed at, and takes each Plex user's picture from Plex or
  Gravatar.
- **Apps by other publishers**: when someone signs in with one, the server
  reads the app's description from its publisher's website.
- **Other apps and tools** its administrator lets in, through the
  Jellyfin-compatible and compatibility APIs (Tautulli, Kometa and the
  like), read what those APIs give them; Tautulli, the server's watch
  history. When a tool sets a picture by its address, the server fetches it
  from one of the services above, ThePosterDB or GitHub.

None of the services that describe the libraries is told who in the
household watches what.

On **the home network**, the server and its apps find each other with
announcements that stay on that network, as the server finds Google Cast and
AirPlay devices once an administrator turns casting on. A Google Cast device
loads its player from Google.

When an administrator chooses a picture or a match in the web app, the
candidates' pictures load in the browser straight from TMDB, Open Library,
the Internet Archive or Amazon.

## The device's own features

On some devices Pley hands things to the device's own features, which
keep them under the platform's privacy policy:

- **Android TV and Google TV**: the Watch Next row on the home screen
  shows the profile's Continue Watching, with titles, pictures and
  progress.
- **Android Auto and the Google app** browse the music, the audiobooks and
  Live TV's channels, and see what plays. The system's media controls, and
  the watches and headphones that use them, show what plays.
- **Fire TV**: Alexa plays, pauses and seeks.
- **Phones** sign in in the browser, in a private tab where the browser
  offers one and the app's settings allow it.

## Android permissions

- **Network, local network and nearby devices**: to find servers on the
  home network and reach them. Never for location.
- **Notifications**: the progress of downloads.
- **Videos (storage on older Android versions)**, on TVs: to play videos
  from a USB drive, asked for when its page opens. They are read on the
  TV only.
- **Alexa's media controls**, on Fire TV.

## Children

Pley isn't directed at children. A household's administrator may make
profiles for children, with age limits and PINs; what those profiles do
stays on the server like anyone else's, and never reaches Pley's
developers.

## Deleting your data

- Signing out of an app ends its sign-in on the server; uninstalling it
  from a phone, a tablet or a TV removes what it kept there. Account →
  Profile and Security signs out your other devices and apps.
- An administrator deletes an account or a profile in Settings → Users, on
  the web or on a phone. That removes what it watched, its lists, its
  settings and its sign-ins from the server. The household's other profiles
  stay. A request that other people follow stays, in the name of one of
  them. The server's logs and backups keep what they recorded until they
  are replaced.
- Whoever runs a server removes everything it holds by deleting its data
  folder, and the recordings folder if they chose one elsewhere.

## Changes and contact

This file is Pley's privacy policy, and its history on GitHub shows every
change. Ask about it in an
[issue](https://github.com/pley-media-server/pley/issues). For an app from an
app store, you can also write to the address on its listing there. Report a
security problem privately, as [SECURITY.md](SECURITY.md) says.
