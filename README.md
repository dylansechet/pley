<p align="center"><img src="apps/web/public/favicon.svg" width="96" height="96" alt=""></p>

<h1 align="center">Pley</h1>

<p align="center">A self-hosted media server for movies, shows, music, audiobooks and live TV.</p>

<p align="center"><a href="docs/guide/apps.md"><img src="docs/images/platforms.svg" alt="Apps for Android TV, Samsung TV, LG TV, Roku, Kodi, Android, Windows, macOS and Linux"></a></p>

<p align="center">
<a href="LICENSE"><img src="https://img.shields.io/badge/license-AGPL--3.0-F0B27A" alt="License: AGPL-3.0"></a>
<a href="https://discord.gg/wSsVdRRnT3"><img src="https://img.shields.io/badge/discord-join-5865F2?logo=discord&logoColor=white" alt="Pley's Discord"></a>
<a href="https://github.com/pley-media-server/pley/pkgs/container/pley"><img src="https://img.shields.io/badge/docker-ghcr.io-2496ED?logo=docker&logoColor=white" alt="Docker image"></a>
<a href="https://ca.unraid.net/apps/pley-0qqukvc0gs8hmc"><img src="https://img.shields.io/badge/unraid-community%20apps-F15A2C?logo=unraid&logoColor=white" alt="Pley in Unraid's Community Apps"></a>
<br>
<!-- latest releases: written by scripts/release.mjs when an app is released -->
<a href="https://github.com/pley-media-server/pley/releases/tag/release-2026-12-29"><img src="https://img.shields.io/badge/Media%20Server-0.2.0-0284C7" alt="Media Server 0.2.0"></a>
<a href="https://github.com/pley-media-server/pley/releases/tag/release-2026-12-29"><img src="https://img.shields.io/badge/Desktop-0.1.19-0284C7" alt="Desktop 0.1.19"></a>
<a href="https://github.com/pley-media-server/pley/releases/tag/release-2026-12-29"><img src="https://img.shields.io/badge/Android-0.1.34-0284C7" alt="Android 0.1.34"></a>
<a href="https://github.com/pley-media-server/pley/releases/tag/release-2026-12-29"><img src="https://img.shields.io/badge/Samsung%20(web)-0.1.29-0284C7" alt="Samsung (web) 0.1.29"></a>
<a href="https://github.com/pley-media-server/pley/releases/tag/release-2026-12-29"><img src="https://img.shields.io/badge/Samsung-0.1.27-0284C7" alt="Samsung 0.1.27"></a>
<a href="https://github.com/pley-media-server/pley/releases/tag/release-2026-12-29"><img src="https://img.shields.io/badge/LG-0.2.0-0284C7" alt="LG 0.2.0"></a>
<a href="https://github.com/pley-media-server/pley/releases/tag/release-2026-12-29"><img src="https://img.shields.io/badge/Kodi-0.1.24-0284C7" alt="Kodi 0.1.24"></a>
<a href="https://github.com/pley-media-server/pley/releases/tag/release-2026-12-29"><img src="https://img.shields.io/badge/Roku-0.1.27-0284C7" alt="Roku 0.1.27"></a>
<!-- /latest releases -->
</p>

![Pley TV and phone apps](docs/images/apps.webp)

Pley runs on your own computer or NAS, and plays your media on your TVs, phones
and computers.

- Plays files as they are, or converts them on NVIDIA, Intel, AMD, Apple and
  Rockchip chips, with HDR10, HLG and Dolby Vision
- Quality that follows your connection, Skip Intro and Skip Credits
- Live TV from IPTV playlists, Xtream Codes and HDHomeRun tuners, with a guide
- Profiles with PINs, age limits, two-step sign-in, nine themes and ten languages
- Collections, playlists, and requests sent to Radarr and Sonarr
- Casting to Google Cast and AirPlay, a remote for your other devices, and Home
  Assistant
- Libraries, users and watch history brought over from Plex
- Works with Kometa, Tautulli and apps made for Jellyfin
- No Pley account, no analytics, and it plays at home without the internet

## Install

Follow the steps for your system: [Docker](docs/guide/install/docker.md),
[Unraid](docs/guide/install/unraid.md),
[Synology](docs/guide/install/synology.md),
[Windows](docs/guide/install/windows.md), [macOS](docs/guide/install/macos.md) or
[Linux](docs/guide/install/linux.md). The
[quick start](docs/guide/quick-start.md) then covers your account, your libraries
and your first movie.

With Docker on Linux, for media in `/srv/media`:

```sh
docker run -d --name pley --restart unless-stopped --stop-timeout 30 \
  -p 7539:7539 --shm-size 2g -v /srv/pley:/config -v /srv/media:/media:ro \
  ghcr.io/pley-media-server/pley:latest
docker logs pley    # shows the link to create your account
```

Pley runs as user and group 1000, who must be able to read your media. For
others, add `-e PUID=1001 -e PGID=1001` with the numbers that `id` shows.

## Apps

| Device | App |
|---|---|
| Computers | [Web](docs/guide/apps/web.md), [desktop](docs/guide/apps/desktop.md) for Windows, Mac and Linux, with downloads |
| Phones and tablets | [Android](docs/guide/apps/android.md), with downloads and Android Auto |
| TVs and players | [Android TV, Google TV, Fire TV](docs/guide/apps/android-tv.md), [Samsung](docs/guide/apps/samsung.md), [LG](docs/guide/apps/lg.md), [Roku](docs/guide/apps/roku.md), [Kodi](docs/guide/apps/kodi.md) |
| Everything else | [Apps made for Jellyfin](docs/guide/apps/jellyfin-apps.md) |

[Get an app](docs/guide/apps.md) helps you pick one and sign in on a TV. Apps for
[iPhone, iPad, Mac and Apple TV](docs/APPLE.md) and for [Xbox](docs/XBOX.md) are
in development.

## Speed and size

| Pley 0.2.0 | |
|---|---|
| Download for Linux, with the web app and without FFmpeg | 24 MB |
| Memory a new server uses, with its transcoder | 48 MB |
| With 10,000 movies, just after starting | 86 to 148 MB |
| The first page of 10,000 movies | 15 ms |
| A search through 10,000 movies, with a typo | 12 ms |

Measured on a Windows PC, on the computer itself. Times are the median of three
runs.

## Docs

The [user guide](docs/guide/quick-start.md), also at
[pley.media/docs](https://pley.media/docs), has everything about running and
using Pley.

| For developers and packagers | |
|---|---|
| Build and change Pley | [Contributing](CONTRIBUTING.md), [development](docs/DEVELOPMENT.md), [packages](deploy/README.md), [releasing](docs/RELEASING.md) |
| Write an app or a tool | [Use the API](docs/guide/develop/api.md), [the API in detail](docs/API.md), [Plex- and Jellyfin-compatible APIs](docs/COMPATIBILITY.md) |
| How it works | [Transcoder](docs/TRANSCODER.md), [quality](docs/QUALITY.md), [storage](docs/STORAGE.md), [themes](docs/THEMES.md), [security](SECURITY.md), [privacy](PRIVACY.md) |

![Pley's architecture: the apps talk to the server, which runs the transcoder, casts to Chromecast and AirPlay devices, reads metadata sources, IPTV providers and HDHomeRun tuners, sends requests to Radarr and Sonarr, and scans your media folders](docs/images/architecture.svg)

## Help

[Find your problem](docs/guide/troubleshooting.md) in the guide, open an
[issue](https://github.com/pley-media-server/pley/issues) for something broken,
or ask on [Discord](https://discord.gg/wSsVdRRnT3). Report a security problem
[privately](SECURITY.md#reporting-a-vulnerability).

## License

Pley is free software under the GNU Affero General Public License, version
3, with an additional permission for app stores ([LICENSE](LICENSE)). The
Kodi add-on is GPL-2.0-or-later. [LICENSING.md](LICENSING.md) explains both and
has the third-party notices. [CONTRIBUTING.md](CONTRIBUTING.md) and
[CLA.md](CLA.md) cover contributions and their license.
