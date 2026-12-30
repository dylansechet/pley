# Update Pley

Install the new version over the old one. Your accounts, libraries and watch
history stay.

Pley doesn't tell you about new versions. The
[download page](https://pley.media/download) has the newest ones, and **Settings →
Dashboard** shows your server's **Version** under **System**. To hear about each
release, open [Pley on GitHub](https://github.com/pley-media-server/pley), sign in
and choose **Watch → Custom → Releases**.

## Update the server

Pley restarts, so pick a time when nobody is watching.

| Pley runs on | How to update |
|---|---|
| Windows | Run the new installer, and [check its **Network** page](windows.md#update) |
| Mac, PleyServer | Quit Pley, then [replace PleyServer in Applications](macos.md#update) |
| Mac, Homebrew | `brew update && brew upgrade pley`, then `brew services restart pley` |
| Synology | [Install the new package](synology.md#update) with **Manual Install** |
| Unraid | In the **Docker** tab, click **Check for Updates**, then **apply update** beside Pley |
| Docker | `docker compose pull && docker compose up -d` in the folder with `compose.yaml`. [With `docker run`](docker.md#update), replace the container |
| Linux | [Replace the programs](linux.md#update), then restart the service |

In Docker, if your image ends in `:0.1`, change it to `:latest` or `:0.2`. `:0.1`
gets no more updates.

## Update the apps

Update the server first, because a new app can need it. Then install the new app
over the old one. If you remove the old one, you have to sign in again.

- **Web browser**: reload the page.
- **Android phone or tablet**: open the new file on the device.
- **Samsung TV**: install the new file
  [the same way, from the same computer](../apps/samsung.md#update-pley).
- **Any other app**: install the new file [the way you did the first one](../apps.md).

## Go back to an older version

You lose what happened since the update, like plays and new accounts.

Some updates change Pley's database, and an older version can't open a changed one.
Pley saves a copy first, in `backups` in its
[data folder](../reference/data-folder.md#where-everything-is). It keeps only the
last copy, so you can go back to the version from before that update, and no
further.

1. [Stop Pley](../reference/data-folder.md#stop-start-or-restart-pley).
2. In `backups`, look for a file whose name ends in `-before-upgrade.db`. If there
   is none, or it's older than your update, skip step 3.
3. [Put that copy back](../server/backups.md#restore-a-backup), but don't start
   Pley yet. The newer version would change the database again.
4. Get the older version from
   [Pley's releases](https://github.com/pley-media-server/pley/releases). Look for a
   release with `pley-server` files, as some have only apps.
5. Install it:

   | Pley runs on | How to install the older version |
   |---|---|
   | Windows, Linux | The same way as a new one |
   | Mac | Drag the older PleyServer to Applications and open it. Homebrew has only the newest version, but PleyServer opens the same data |
   | Synology, the package | Uninstall Pley and choose **Keep it**, then use **Manual Install** |
   | Unraid | Edit the container and change `latest` in **Repository** to the version, then click **Apply** |
   | Docker | Change `latest` in the image to the version, then run `docker compose up -d` |

In Docker and on Unraid, the version is the number in the names of the release's
`pley-server` files. Change it back to `latest` when you want updates again.

## If it doesn't work

If Pley doesn't start, [its log](../server/monitoring.md#read-the-log) says why.

- **`could not back up the database before upgrading it`.** The disk is full, or
  Pley can't write in `backups`. Make room, then start Pley again.
- **`was previously applied but is missing`.** This version is older than the
  database. Install the newer one again, or
  [go back with the copy](#go-back-to-an-older-version).
- **On Windows, your TV and phone can't connect after an update.** In Pley, set
  **Settings → Network → Listen on** to **Every network**.
