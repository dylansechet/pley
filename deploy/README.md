# Packages and deployment

To install, update or use Pley, read the [guide](../docs/guide/quick-start.md),
also at [pley.media/docs](https://pley.media/docs). This folder has what each
package and image is made from, and how it is built and tested.

| Folder | What it holds | In the guide |
|---|---|---|
| [docker](docker/README.md) | The image's Dockerfile, and a stricter Compose setup made to sit behind a reverse proxy | [Docker](../docs/guide/install/docker.md) |
| [unraid](unraid/README.md) | The Docker template for Unraid | [Unraid](../docs/guide/install/unraid.md) |
| [synology](synology/README.md) | The package for Synology's Package Center | [Synology](../docs/guide/install/synology.md) |
| [windows](windows/README.md) | The Windows installer | [Windows](../docs/guide/install/windows.md) |
| [macos](macos/README.md) | PleyServer, the Mac app | [macOS](../docs/guide/install/macos.md) |
| [linux](linux/README.md) | Notes on the Linux archive | [Linux](../docs/guide/install/linux.md) |
| `systemd`, `launchd` | The service files in the Linux and macOS archives | |
| [ffmpeg](ffmpeg/README.md) | pley-ffmpeg, the FFmpeg that Pley ships | [FFmpeg](../docs/guide/requirements.md#supported-systems) |
| [stores](stores/README.md) | The apps' store listings | [Apps](../docs/guide/apps.md) |

Every option of the server is in
[Configuration](../docs/guide/reference/configuration.md), and
[`pley.example.toml`](../pley.example.toml) is a file to start from.

## What a release holds

| File | What it is |
|---|---|
| `pley-server-<version>-linux-x86_64.tar.gz`, `linux-arm64` | The programs and a systemd unit, built on Ubuntu 22.04 |
| `pley-server-<version>-linux-x86_64-static.tar.gz`, `linux-arm64-static` | The same, built against musl, for a system whose glibc is too old for the others, such as DSM |
| `pley-server-<version>-windows-x86_64-setup.exe` | The Windows installer, with FFmpeg |
| `pley-server-<version>-windows-x86_64.zip` | The programs and FFmpeg, to run without installing |
| `pley-server-<version>-macos-arm64.dmg` | PleyServer, with FFmpeg |
| `pley-server-<version>-macos-arm64.tar.gz` | The programs, FFmpeg and a launchd file. Homebrew installs this one |
| `pley-server-<version>-synology-x86_64.spk`, `synology-arm64` | The Synology packages, for Intel and AMD, and for 64-bit ARM |

- The Docker image is `ghcr.io/pley-media-server/pley`, for amd64 and arm64. Its
  tags are the version (`<major>.<minor>.<patch>`), its minor version
  (`<major>.<minor>`) and `latest`.
- `pley` and `pley-transcoder` must stay in the same folder.
- Pley runs the FFmpeg its archive brings, unless `--ffmpeg` and `--ffprobe` name
  another. In the Windows archive it is in `ffmpeg\`, and in the macOS one beside
  `pley-transcoder`.
- Windows on Arm runs the x86_64 files. An Intel Mac runs Pley in Docker, or
  [built from source](../docs/DEVELOPMENT.md).
- [RELEASING.md](../docs/RELEASING.md) says how a release is made, and how to
  check its files against `SHA256SUMS` and their build provenance.

## Encoders in the log

At every start, the log has a line with the encoders FFmpeg can use: look for
`encoders [`. Pley tests them again when its version, FFmpeg or the graphics
cards change, and otherwise takes the last result, marked
`(cached capabilities)`.

## The tray icon

Pley shows an icon while it runs in a desktop session: in the notification area
on Windows, in the menu bar on a Mac, and in the tray on Linux with a
StatusNotifier host such as KDE, or GNOME with the AppIndicator extension. Its
menu opens Pley, scans the libraries, shows the logs, turns starting at login on
or off, and quits. On Windows and Linux, a click on the icon opens Pley.

Services, containers and SSH sessions never show it, and `--no-tray` turns it
off.

## Firewall and remote access

[Watch away from home](../docs/guide/server/remote-access.md) compares the ways to
reach Pley from outside. These are the ports it uses:

| Port | For |
|---|---|
| TCP 7539 | The web app, the apps, and the Plex- and Jellyfin-compatible APIs. The only one that must be reachable |
| Another TCP port | An API that has [a port of its own](../docs/guide/integrations.md#give-an-api-its-own-port) (Plex's is 32400, Jellyfin's 8096) |
| UDP 7539 | Pley's apps finding the server on the local network. It follows the web port, but the apps look only on 7539 |
| UDP 5353 | Multicast DNS (mDNS): Apple's devices finding the server by Bonjour, and Pley finding Google Cast and AirPlay devices |
| UDP, a port picked for each cast | AirPlay devices asking for the server's clock |

Bonjour and casting are off until an administrator turns them on in **Settings →
Network**. Setup offers Bonjour too.

- **Google Cast.** The server connects to a device on TCP 8009, and once on TCP
  8008 to learn its model. The device fetches the video from the web port. So
  Pley looks for these devices only while that port listens on the local
  network, and not while it listens on this computer alone behind a proxy.
- **AirPlay.** The server connects to the port a device announces (TCP 7000 on an
  Apple TV) and to the one it names for its events. The device asks for the
  clock over UDP, so a firewall on the server must let the local network reach
  every UDP port.
- **Containers** are found, and find devices, only on the host's network
  (`--network host`, or Unraid's `br0`). `--no-discovery` turns off both.
- **Docker publishes ports past the host's firewall.** With a proxy on the same
  computer, publish Pley on `127.0.0.1` only.

## Apps and reverse proxies

[Reverse proxies and HTTPS](../docs/guide/server/reverse-proxy.md) has the setup
for Caddy, nginx, Nginx Proxy Manager, Traefik, Cloudflare Tunnel and DSM, and a
table of [what Pley needs from a
proxy](../docs/guide/server/reverse-proxy.md#what-pley-needs-from-a-proxy). The
reasons behind it:

- **`Host` and `X-Forwarded-Proto`.** Apps sign in on Pley's own page (OAuth 2.1),
  and Pley names itself after the address each request came to. An app refuses a
  server whose name differs from the address it used. The proxy replaces an
  `X-Forwarded-Proto` that the client sent.
- **Only Pley's own names.** Pley would name itself after any other `Host` too,
  and prove itself to apps under a name it no longer has. Caddy, Traefik and
  Nginx Proxy Manager answer only the names they are given. nginx sends other
  names to its first server, unless another one is the `default_server`.
- **`X-Forwarded-For`.** Pley believes it only from a proxy on the same computer,
  the local network or a Docker network.
- **The port in the address.** In nginx, `$http_host` keeps the port the client
  used and `$host` drops it. Where a proxy drops it, an administrator adds the
  address in **Settings → Network → Reached through a reverse proxy**, and Pley
  puts the port back. An address on `https`'s own port needs none of this.
- **No buffering.** Live updates are server-sent events, and video is sent as it
  is read.
- **More than 3 minutes for an answer.** A cast to a Google Cast or AirPlay device
  answers once the device plays. nginx gives up after 60 seconds by default and
  answers `504`.
- **Capitals in header names**, such as `Content-Length` and `Content-Range`, in
  HTTP/1.1 answers. Older Samsung TVs can't seek in a file sent without them, so a
  skip or a resume there becomes a stream, its sound often converted. Caddy,
  nginx, Traefik and Apache keep them. HAProxy writes names in lowercase unless
  `h1-case-adjust` gives it each one's capitals, with
  `option h1-case-adjust-bogus-client`. Envoy does too, unless its
  `header_key_format` says otherwise.

Pley's own apps can always sign in. Apps by other publishers are off until an
administrator turns them on in **Settings → Server → Apps**.

[docker/README.md](docker/README.md#behind-a-reverse-proxy) covers a proxy with
the Compose setup in this folder.
