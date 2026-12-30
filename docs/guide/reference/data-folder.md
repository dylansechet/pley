# Folders, logs and commands

Find where Pley keeps its data and its log, stop and start it, and see what you
can delete when the disk fills up.

## Where everything is

| Pley runs on | Data folder | Log |
|---|---|---|
| Docker | The folder you mounted as `/config`, like `/srv/pley` | `docker logs pley` |
| Unraid | `/mnt/user/appdata/pley` | **Docker** tab, Pley's icon, **Logs** |
| Synology, the package | `/var/packages/pley/var` | `logs/pley.log` in that folder, over [SSH](../install/synology.md#use-ssh) |
| Synology, Container Manager | `/volume1/docker/pley/config` | The container's **Log** |
| Windows, as a service | `C:\ProgramData\pley` | **Pley Media Server logs** in the Start menu |
| Windows, in the notification area | `%LOCALAPPDATA%\pley` | **Pley Media Server logs** in the Start menu |
| Mac | `~/Library/Application Support/pley` | **Show Logs** in the menu bar |
| Linux, as a service | `/var/lib/pley` | `sudo journalctl -u pley` |
| Linux, started by hand | `~/.local/share/pley` | `logs/pley.log` in that folder |

If you chose another data folder, **Settings → Dashboard** shows it as **Data
directory**. The log is also `logs/pley.log` in the data folder on every system,
and at the bottom of **Settings → Troubleshooting**.

## Stop, start or restart Pley

| Pley runs on | How to stop it |
|---|---|
| Docker | `docker stop pley` |
| Unraid | **Docker** tab, Pley's icon, **Stop** |
| Synology, the package | **Package Center**, Pley, **Stop** |
| Synology, Container Manager | **Container Manager → Project**, `pley`, **Stop** |
| Windows, as a service | `Stop-Service pley` in PowerShell, as an administrator |
| Windows, in the notification area | **Quit Pley** in its icon's menu |
| Mac | **Quit Pley** in the menu bar, or `brew services stop pley` |
| Linux, as a service | `sudo systemctl stop pley` |
| Linux, started by hand | **Quit Pley** in the tray, or <kbd>Ctrl</kbd>+<kbd>C</kbd> in its terminal |

- **To start it**, use the same command with `start` instead of `stop`, choose
  **Start** or **Run**, or open Pley again.
- **To restart it**, stop it, then start it.
- **For PowerShell as an administrator**, right-click the Start button and choose
  **Terminal (Admin)** or **Windows PowerShell (Admin)**.

## What you can delete

> [!WARNING]
> Stop Pley before you delete, copy or move anything in the data folder. A copy
> of the database made while Pley runs may be broken.

| File or folder | What it has | Delete it? |
|---|---|---|
| `cache`, `logs`, `tmp` | Resized pictures, the log, temporary files | Yes |
| `transcode` | Converted video, and up to 64 GB of prepared downloads | Yes |
| `media` | Seek previews and chapter pictures | Yes. Making them again can take days |
| `backups` | Copies of the database | Yes, but keep the newest |
| `recordings` | Live TV recordings | Only in Pley, under **Live TV → Recordings** |
| `pley.db`, `pley.db-wal`, `pley.db-shm` | Accounts, libraries, watch history and settings | No |
| `secret.key`, `server-id` | The server's keys and identity | No |
| `metadata`, `avatars`, `subtitles` | Posters, profile pictures, subtitles people added | No |
| `pley.toml` | The [configuration file](configuration.md), if there is one | No |

Without `secret.key`, everyone has to sign in to the apps again, people with two-step
sign-in need a recovery code, and AirPlay devices have to be paired again.

## Free some space

- In **Settings → Dashboard → Storage**, choose **Clean up**. It deletes pictures
  and previews that nothing uses.
- Turn off **Settings → Server → Previews for whole libraries**. Pley then makes
  seek previews only for titles people open. To remove the others, stop Pley and
  delete `media`.
- Move converted video to another disk in **Settings → Transcoder → Transcode
  folder**, then restart Pley.
- Move recordings, about 8 GB for an hour of HD, in **Settings → Live TV →
  Recording → Recordings folder**.

In Docker or as a service, Pley first needs
[permission to write there](../live-tv/recordings.md#record-to-another-disk).

## Move the data folder

Choose a disk inside the computer. The database can break on a network share.

On Windows, run Pley's installer again and choose the new place on its **Data
folder** page. It offers to copy the data. On other systems, stop Pley, copy the
whole folder, then:

| Pley runs on | What to change before you start it |
|---|---|
| Docker | Your side of the `/config` folder in `compose.yaml` |
| Unraid | **Config** in the template |
| Mac | In the old folder's `pley.toml`, add `data_dir = "/Volumes/Media/pley"`. Make the file if it isn't there |
| Linux, as a service | Run `sudo systemctl edit pley` and add the lines below. The user `pley` must own the folder |

```ini title="override.conf"
[Service]
Environment=PLEY_DATA_DIR=/srv/pley
ReadWritePaths=/srv/pley
```
