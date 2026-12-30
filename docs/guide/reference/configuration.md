# Configuration file, variables and command line

Set Pley's port, folders and FFmpeg in a file, with variables or on the command
line. Everything else is in the web app's [settings](settings.md).

The command line wins over a variable, and a variable over `pley.toml`. What you
set on the command line or in a variable can't be changed in the web app.

## Change the port

- **Installed on the computer**: open **Settings → Network** and change **Port**.
- **In Docker**: change the first number under `ports`, as in `"8000:7539"`, then
  run `docker compose up -d`.
- **On Unraid**: change **Web UI** in the container's template.

Pley's apps look for the server on 7539 only. With any other port, type it after
the address in each app, like `192.168.1.10:8000`.

## The pley.toml file

Put `pley.toml` in the [data folder](data-folder.md#where-everything-is), then
[restart Pley](data-folder.md#stop-start-or-restart-pley). Every key is optional.

```toml title="pley.toml"
bind = "0.0.0.0:7539"
transcode_dir = "/srv/transcode"
recordings_dir = "/srv/recordings"
```

- A misspelled key or a missing quote keeps Pley from starting. The log names the
  line.
- Write whole paths. On Windows, use `/` in them, as in `"D:/transcode"`.
- The web app writes to this file too, and keeps your other lines and comments.

[pley.example.toml](../../../pley.example.toml) shows most keys with comments.

On the command line, a key is written with dashes: `transcode_dir` is
`--transcode-dir`.

## Folders

| Key | Variable | What it sets |
|---|---|---|
| `data_dir` | `PLEY_DATA_DIR` | The [data folder](data-folder.md#where-everything-is) |
| `transcode_dir` | `PLEY_TRANSCODE_DIR` | Converted video. `transcode` in the data folder by default, and when this one can't be used |
| `recordings_dir` | `PLEY_RECORDINGS_DIR` | Live TV recordings, unless **Settings → Live TV** names a folder. `recordings` in the data folder by default |

## Network

| Key | Variable | What it sets |
|---|---|---|
| `bind` | `PLEY_BIND` | Where Pley listens. `0.0.0.0:7539` by default, which is every network. In Docker, set the variable, because the file's `bind` is ignored |
| `plex_bind` | `PLEY_PLEX_BIND` | The Plex-compatible API: `web` (Pley's port, the default), `off`, or an address like `0.0.0.0:32400` |
| `jellyfin_bind` | `PLEY_JELLYFIN_BIND` | The Jellyfin-compatible API: `web` (the default), `off`, or an address like `0.0.0.0:8096` |
| `discovery` | `PLEY_NO_DISCOVERY` | Whether Pley's apps find the server by themselves. `true` by default. The variable, set to `true`, or `--no-discovery` turns it off, and Bonjour too |
| `bonjour` | `PLEY_NO_BONJOUR` | Whether Apple devices find it by Bonjour. `false` by default. The variable, set to `true`, or `--no-bonjour` keeps it off |
| `bonjour_adapters` | None | The networks for Bonjour, as a list: `["Ethernet"]`. By default all that Pley listens on, except Tailscale's |
| `bonjour_host_name` | None | The name before `.local`: letters, digits and hyphens, 63 at most |

`bind` takes a port alone (`8000`), an address with a port, or several separated by
commas:

```toml title="pley.toml"
bind = "127.0.0.1:7539, 192.168.1.10:7539"
```

Put an address that is always there first: Pley doesn't start without it. It tries
the others again every 30 seconds.

## FFmpeg and the transcoder

| Key | Variable | What it sets |
|---|---|---|
| `ffmpeg` | `PLEY_FFMPEG` | The FFmpeg program. By default the one that came with Pley, or the system's |
| `ffprobe` | `PLEY_FFPROBE` | FFmpeg's `ffprobe`. Same default |
| `transcoder_path` | `PLEY_TRANSCODER_PATH` | The `pley-transcoder` program. By default the one beside `pley` |
| `transcoder_max_jobs` | None | The most conversions at once, whatever the web app's limits say. 8 by default |
| `transcoder_url` | `PLEY_TRANSCODER_URL` | A transcoder [on another computer](#convert-on-another-computer) |
| `transcoder_token` | `PLEY_TRANSCODER_TOKEN` | The password shared with it, at least 16 characters |

## Options that aren't in the file

| Variable | What it sets |
|---|---|
| `PLEY_CONFIG` (`--config`) | Another place for `pley.toml` |
| `PLEY_LOG` (`--log`) | How much goes in the log: `error`, `warn`, `info` (the default), `debug` or `trace` |
| `PLEY_NO_TRAY` (`--no-tray`) | `true` for no icon in the notification area or the menu bar |
| `PLEY_WEB_DIR` (`--web-dir`, or `web_dir` in the file) | A folder with another web app |
| `PLEY_VAAPI_DEVICE` | On Linux, which Intel or AMD graphics card to use, like `/dev/dri/renderD129`. The first by default |
| `PLEY_TRANSCODER_MAX_HW_JOBS` | How many conversions use the graphics card at once. 8 by default. The rest use the processor |
| `PLEY_TRANSCODER_MAX_PREVIEWS` | Files whose seek previews are made at once, 1 to 16. The default is 5, or 1 on a Mac |
| `PLEY_TRANSCODER_CPU_DECODE` | `never` keeps the processor from helping the graphics card with HDR video. `auto` by default |

## Set a variable

<!-- tabs -->

#### Docker

Add it under `environment` in `compose.yaml`, then run `docker compose up -d`:

```yaml title="compose.yaml"
    environment:
      PUID: 1000
      PGID: 1000
      PLEY_LOG: debug
```

`PUID` and `PGID` are the user and group Pley runs as, 1000 by default.

#### Unraid

Click Pley's icon and choose **Edit**, then **Add another Path, Port, Variable,
Label or Device**. Set **Config Type** to **Variable**, **Key** to the variable's
name and **Value** to its value.

#### Linux service

Run `sudo systemctl edit pley`, add the variable, then run
`sudo systemctl restart pley`:

```ini title="override.conf"
[Service]
Environment=PLEY_LOG=debug
```

#### Windows, Mac, Synology

Use `pley.toml` instead. For a more detailed log, turn on **Settings →
Troubleshooting → Debug log**.

<!-- /tabs -->

## Commands

| Command | What it does |
|---|---|
| `pley` | Starts the server |
| `pley reset-password <user>` | [Sets a new password](../troubleshooting/connection.md#reset-the-administrators-password). `--admin` also makes the account an administrator |
| `pley health` | Succeeds if the server on this computer answers |
| `pley save-config` | Writes the options before it to `pley.toml`, as in `pley --bind 8000 save-config` |
| `pley service install` | Windows: installs Pley as a service, or updates it |
| `pley service start`, `stop`, `uninstall` | Windows: starts, stops or removes the service. Its data stays |
| `pley --help`, `pley --version` | Lists the options, or shows the version |

If your data folder isn't the default one, add `--data-dir` and the folder.

## Convert on another computer

A computer with a better graphics card can convert video for Pley. It has to see
your media, and your Live TV recordings, under exactly the same paths as the
server, like `/srv/media/movies`.

> [!WARNING]
> The two computers talk without encryption. Keep port 7540 on your home network
> or a VPN.

1. On that computer, install the graphics driver. On Linux, install FFmpeg 7.1 or
   newer too.
2. From [Pley's releases](https://github.com/pley-media-server/pley/releases), get
   the server's `.tar.gz` for Linux or `.zip` for Windows, in your server's version.
   Extract it.
3. Make up a token of at least 16 random characters, for example with
   `openssl rand -hex 32`.
4. In the extracted folder, start the transcoder with your token. On Linux:

   ```sh
   PLEY_TRANSCODER_TOKEN="YOUR_TOKEN" ./pley-transcoder --listen 0.0.0.0:7540
   ```

   On Windows, in PowerShell:

   ```powershell
   $env:PLEY_TRANSCODER_TOKEN = "YOUR_TOKEN"
   .\pley-transcoder.exe --listen 0.0.0.0:7540
   ```

   It stops when you close the window.
5. If that computer has a firewall, let in TCP port 7540 from the Pley server.
6. On the Pley server, add that computer's address and the token to `pley.toml`,
   then [restart Pley](data-folder.md#stop-start-or-restart-pley):

   ```toml title="pley.toml"
   transcoder_url = "http://192.168.1.20:7540"
   transcoder_token = "YOUR_TOKEN"
   ```

**Settings → Transcoder** then says **External transcoder at** and the address.
This transcoder runs 8 conversions at most. For more, add `--max-jobs` to its
command. `./pley-transcoder --help` lists its other options.
