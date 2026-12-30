# Pley's Windows installer

To install, update and use Pley on Windows, follow
[Install Pley on Windows](../../docs/guide/install/windows.md), also at
[pley.media/docs/install/windows](https://pley.media/docs/install/windows). This
page is for silent installs, `pley service`, and building the installer.

- [What Setup installs](#what-setup-installs)
- [Setup's choices](#setups-choices)
- [Install without the wizard](#install-without-the-wizard)
- [By hand: `pley service`](#by-hand-pley-service)
- [Without installing](#without-installing)
- [Security](#security)
- [Troubleshooting](#troubleshooting)
- [Building and testing](#building-and-testing)

## What Setup installs

Setup needs an administrator, and Windows 10 version 1809 or newer.

- Pley and its transcoder in `C:\Program Files\pley-server`, with FFmpeg in
  `ffmpeg\` there. Releases carry [pley-ffmpeg's](../ffmpeg/README.md) Windows
  build: FFmpeg 9 with NVENC, Quick Sync, AMF and Vulkan tone mapping, and the
  patches for Intel GPUs the Docker image's has. On Windows on Arm, Windows
  emulates Pley and its FFmpeg, and Pley transcodes on the CPU.
- The service **Pley Media Server** (`pley`), or an entry that starts Pley at
  sign-in for the notification area. The service starts with Windows (delayed),
  restarts when it stops on its own, and has 50 seconds to stop at shutdown.
- A firewall rule named `pley`, for the kinds of network chosen in Setup. It lets
  Pley's TCP and UDP through on any port: the web port, the apps' broadcast and
  Bonjour's (UDP 5353), by which Apple's apps find the server once Bonjour is
  turned on in **Settings → Network**. So it still fits when the port changes
  there.
- **Pley Media Server** and **Pley Media Server logs** in the Start menu, and an
  uninstaller.

## Setup's choices

| Page | What you choose | Default |
|---|---|---|
| How Pley runs | Service, service as a user of its own, or notification area (below) | Service |
| Data folder | Where Pley keeps its database, artwork and settings; optionally a Pley you already use to copy from (stop it first) | `C:\ProgramData\pley`, or `%LOCALAPPDATA%\pley` in the notification area |
| Network | Only this computer, this computer and the networks you tick, or every network; the port; the Plex- and Jellyfin-compatible APIs | Only this computer (`127.0.0.1`), port 7539, both APIs on |
| Windows Firewall | The kinds of network to let Pley through on, from which devices, and whether Pley's apps can find the server | Private and domain networks, devices on them, apps can find it |

How Pley runs:

- **As a service with an account of its own** (recommended): it starts with
  Windows, before anyone signs in, as `NT SERVICE\pley`, an account with no
  password that can't sign in. For media on this computer.
- **As a service, as a user of its own**: Setup creates a standard user (`pley`)
  and can save its sign-in to your NAS. For media on a NAS.
- **In the notification area, as you**: runs with your account, network drives
  included, while you are signed in.
- **Let the service write only in its data folder** (on by default): the
  service can change nothing else and keeps only the privileges it needs.

An update starts from Setup's last choices, or from the options given to it. That
goes for the networks, the port and whether the apps find the server: what was
changed since in **Settings → Network** is replaced. The Plex- and
Jellyfin-compatible APIs are the exception: Setup reads what is set there and
keeps it.

A network adapter that isn't up when Pley starts (Wi-Fi, Tailscale) is retried
every 30 seconds.

## Install without the wizard

```
pley-server-<version>-windows-x86_64-setup.exe /VERYSILENT /SUPPRESSMSGBOXES /MODE=service /LISTEN=192.168.1.10
```

| Option | Values | Default |
|---|---|---|
| `/MODE=` | `service`, `user` (a user of its own) or `tray` | `service` |
| `/USER=` | The user's name, with `user` | `pley` |
| `/SHARE=`, `/SHAREUSER=` | The NAS and its user name, with `user` (password: below) | none |
| `/RESTRICT=` | `yes` or `no`: write only in its data folder | `yes` |
| `/AUTOSTART=` | `yes` or `no`: start at sign-in, with `tray` | `yes` |
| `/DATADIR=` | The data folder | as above |
| `/COPYDATA=` | A data folder to copy first | none |
| `/LISTEN=` | `local`, `all`, or the addresses of the networks to listen on, separated by commas | `local` |
| `/PORT=` | The port | `7539` |
| `/PLEX=` | `yes` or `no`: the Plex-compatible API, on Pley's port unless Settings → Network gave it one of its own | `yes` |
| `/JELLYFIN=` | `yes` or `no`: the same for the Jellyfin-compatible API | `yes` |
| `/FIREWALL=` | `private`, `domain`, `public` (separated by commas), or `none` | `private,domain` |
| `/FROM=` | `subnet` (devices on those networks) or `any` (a VPN too) | `subnet` |
| `/DISCOVERY=` | `yes` or `no`: Pley's apps can find the server | `yes` |

- An update keeps your last choices for options you leave out.
- Inno Setup's own options work too, such as `/DIR=` and `/LOG=<file>`.
- A silent install stops when the port is taken.
- A silent uninstall (`unins000.exe /VERYSILENT`) keeps the data folder. Add
  `/DELETEDATA` to delete it. Setup still leaves a folder that holds files it
  doesn't know as Pley's, and it doesn't know `recordings` and `subtitles`.

Setup logs its command line, so the NAS password goes in the environment
variable `PLEY_SHARE_PASSWORD`. Set it in an administrator's PowerShell and
run Setup from there:

```powershell
$env:PLEY_SHARE_PASSWORD = [Net.NetworkCredential]::new('', (Read-Host 'NAS password' -AsSecureString)).Password
.\pley-server-<version>-windows-x86_64-setup.exe /VERYSILENT /SUPPRESSMSGBOXES /MODE=user /SHARE=\\nas /SHAREUSER=media
```

**Media in a user's folder, and recordings.** The service reads your media as
`NT SERVICE\pley`, or as its own user (`pley`), whose name takes the other's place
in these commands. The guide has
[the one for media](../../docs/guide/install/windows.md#let-pley-read-your-media).
For a recordings folder outside the data folder, let the service write there:

```
icacls "D:\Recordings" /grant "NT SERVICE\pley:(OI)(CI)M"
```

`(OI)(CI)` covers what is inside, `RX` is read only and `M` is **Modify**. In
Explorer, the same is **Properties → Security → Edit → Add**: type
`NT SERVICE\pley`, on this computer, and tick **Read & execute** or **Modify**.

## By hand: `pley service`

What Setup runs, from an administrator's terminal:

```
pley --data-dir C:\ProgramData\pley --bind 127.0.0.1:7539 --plex-bind web --jellyfin-bind web ^
  --ffmpeg "C:\Program Files\pley-server\ffmpeg\ffmpeg.exe" ^
  --ffprobe "C:\Program Files\pley-server\ffmpeg\ffprobe.exe" service install
```

It saves the options in `pley.toml` in the data folder, installs or updates
the service, locks the data folder down, starts Pley, and prints its address
and setup link.

- `pley service install --help` lists the other options, such as
  `--account user`, `--create-user`, `--unrestricted`, `--share`,
  `--copy-data-from`, `--no-start` and `--dry-run`.
- `pley service start`, `stop` and `uninstall` do what they say.
- `pley save-config` saves the same options for a Pley that isn't a service.

## Without installing

`pley-server-<version>-windows-x86_64.zip` holds the same programs, with FFmpeg in
`ffmpeg\`. Extract it and run `pley.exe`. It runs as you, in the notification
area, with its data in `%LOCALAPPDATA%\pley`. Windows may ask whether to let it
through the firewall. To update, quit Pley and replace the folder.

## Security

- **Accounts.** `NT SERVICE\pley` can't sign in. The service's own user is a
  standard user with a random password, reset by each install; its NAS
  sign-in is in its own Credential Manager. Setup only changes or deletes a
  user it created.
- **Writes and privileges.** Unless you turn it off, the service can change
  only its data folder, and keeps two privileges: traversing folders, and
  the shared objects GPU drivers create. Impersonation is removed.
- **The data folder** (database, the key that seals two-step sign-in
  secrets, logs) is owned by the administrators and closed to other users.
  Setup refuses one that is, or contains, a link or junction. It sets the
  owner and permissions of every file in it only when the folder itself
  isn't set up that way already for the same accounts: on an update, the
  files inherit the folder's, and a library's artwork and seek previews
  are hundreds of thousands of files. `pley service install
  --reset-permissions` sets every file's again.
- **RedirectionGuard is off** for Setup, so the Pley it starts can follow
  WinGet's FFmpeg links and junctions in media folders. Setup writes only in
  Program Files and its own temporary folder.
- **Provenance.** Each release's installer has build provenance:
  `gh attestation verify <file> --repo pley-media-server/pley`.

[SECURITY.md](../../SECURITY.md) covers the server itself.

## Troubleshooting

The guide has
[the common problems](../../docs/guide/install/windows.md#if-it-doesnt-work).

- **Logs**: `logs\pley.log` in the data folder. The service is
  **Pley Media Server** in `services.msc`. Setup writes its own log in `%TEMP%`,
  or where `/LOG=` says.
- **A NAS isn't reached**: choose **As a service, as a user of its own**,
  name the NAS the same way the library paths do (`\\nas`, or its address,
  in both), and give a user the NAS knows.

## Building and testing

You need [Inno Setup](https://jrsoftware.org/isinfo.php) 6.7 or newer
(`winget install JRSoftware.InnoSetup`), plus Rust and Bun:

```
powershell -ExecutionPolicy Bypass -File scripts\build.ps1 -Archive -Installer
```

Or, from a release folder you already built:
`scripts\build-installer.ps1 -Release dist\pley-server-<version>-windows-x86_64`.

- **`-Ffmpeg <bin folder>`** picks the FFmpeg build to carry (default: the
  release folder's own `ffmpeg\bin`, else the one on `PATH`, following
  WinGet's link). Setup takes its DLLs and, from
  beside `bin`, its `LICENSE*`, `README.txt` and `source\` (a patched build's
  patch and script, which the GPL requires). `scripts\build.ps1 -Ffmpeg`
  puts the same in the release folder's `ffmpeg\`, and so in its `.zip`;
  releases build the installer from that folder. Releases use pley-ffmpeg's
  Windows build, which comes as such a folder: the FFmpeg workflow
  publishes it from `deploy/ffmpeg/Dockerfile.windows`, and the release
  takes the one for the recipe it is made from
  ([../ffmpeg/README.md](../ffmpeg/README.md)). Any other build works too,
  gyan.dev's full one for instance.
- **`-Flavor <name>`** names an installer built with a different FFmpeg:
  `-Flavor custom` makes `pley-server-<version>-custom-windows-x86_64-setup.exe`.
- `scripts\build.ps1 -Installer` passes `-Ffmpeg` and `-Flavor` on.
- `ISCC /DTest …` builds an installer that installs in the notification area
  without administrator rights, for trying Setup on a development computer.

CI builds the installer around stand-in programs when this folder changes (the
`windows-installer` job in `.github/workflows/server.yml`), so its script always
compiles. The `pley service` commands have tests of their own in `apps/server`.
