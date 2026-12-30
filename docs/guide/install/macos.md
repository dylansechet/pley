# Install Pley on a Mac

Install the Pley server on the Mac that has your movies. If your server runs
somewhere else and you only want to watch, get the
[desktop app](../apps/desktop.md).

You need a Mac with Apple silicon (M1 or newer) and macOS 12 or newer. On an Intel
Mac, use [Docker](docker.md).

## Install

Choose PleyServer, an app in the menu bar, or Homebrew if you like the terminal.
Only one can run at a time.

<!-- tabs -->

#### PleyServer

1. Download the Mac server from the [download page](https://pley.media/download).
   Open it and drag PleyServer to Applications.
2. Open PleyServer. macOS refuses the first time: click **Done**, not **Move to
   Trash**.
3. Open **System Settings → Privacy & Security**, scroll down and click **Open
   Anyway** beside PleyServer. Confirm with your password.
4. If macOS asks about devices on your local network, click **Allow**. The Pley
   apps find your server that way.
5. Click Pley's icon in the menu bar and choose **Start Pley at Login**.

On macOS 14 or older, instead of steps 2 and 3, Control-click PleyServer in
Applications, choose **Open**, then **Open** again.

#### Homebrew

1. In Terminal, install and start Pley, without `sudo`:

   ```sh
   brew install pley-media-server/tap/pley
   brew services start pley
   ```

2. If macOS asks about devices on your local network, click **Allow**.

Pley starts again each time you log in.

<!-- /tabs -->

## Open Pley

PleyServer opens Pley in your browser. With Homebrew, open the link this prints:

```sh
grep -o 'http://.*/setup?code=[^ ]*' ~/Library/Application\ Support/pley/logs/pley.log | tail -1
```

Then [make your account and add your movies](../quick-start.md#2-make-your-account).

Later, choose **Open Pley** in the menu bar icon's menu, or go to
`http://localhost:7539`.

## Let Pley read your media

If macOS asks to let Pley open a folder or a drive, click **Allow**.

For movies on a NAS, connect to it in Finder with **Go → Connect to Server**. In
Pley, its folders are under `/Volumes`, like `/Volumes/media/Movies`. Connect again
after each restart.

## Keep the Mac awake

Nobody can watch while the Mac sleeps. In **System Settings → Energy**, turn on
**Prevent automatic sleeping when the display is off**. On a MacBook, a setting
like it is under **Battery → Options**. It works while the MacBook is plugged in,
with the lid open.

## Update

<!-- tabs -->

#### PleyServer

1. Click Pley's icon in the menu bar and choose **Quit Pley**.
2. Download the new version, drag it to Applications and choose **Replace**.
3. Open it. macOS refuses again, so allow it as you did the first time.

#### Homebrew

```sh
brew update && brew upgrade pley
brew services restart pley
```

A new version can take half a day to reach Homebrew.

<!-- /tabs -->

Your data stays.

## Uninstall

<!-- tabs -->

#### PleyServer

1. In the menu bar icon's menu, turn off **Start Pley at Login**, then choose
   **Quit Pley**.
2. Move PleyServer from Applications to the Trash.

#### Homebrew

```sh
brew services stop pley
brew uninstall pley
```

<!-- /tabs -->

Your movies stay. To delete your accounts, libraries, watch history and Live TV
recordings too, move the
[data folder](../reference/data-folder.md#where-everything-is) to the Trash.

## If it doesn't work

- **There's no Open Anyway.** Open PleyServer once more, then look again. The
  button stays for about an hour.
- **Start Pley at Login is gray.** PleyServer runs from the disk image or the
  Downloads folder. Quit it, drag it to Applications and open it there.
- **PleyServer opens the browser but has no icon.** Homebrew's Pley is running.
  Stop it with `brew services stop pley`, then open PleyServer.
- **A library stays empty.** In **System Settings → Privacy & Security → Files &
  Folders**, let Pley open the folder or the drive.
- **Your TV or phone can't connect.** If the Mac's firewall is on, allow Pley in
  **System Settings → Network → Firewall → Options**.
