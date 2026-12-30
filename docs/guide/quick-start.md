# Quick start

Put Pley on the computer that has your movies, then watch them on your TV. If
someone invited you to their server, [join it](join-a-server.md) instead.

## 1. Install Pley

Use a computer that stays on, or a NAS (a storage box on your network). The files
to download are at [pley.media/download](https://pley.media/download).

<!-- tabs -->

#### Windows

1. In Windows **Settings → Network & internet**, open your connection's properties
   and choose **Private network**, or your TV can't connect.
2. Download the installer and open it. If Edge holds it back, open the **…** beside
   it and choose **Keep → Show more → Keep anyway**. At **Windows protected your
   PC**, choose **More info → Run anyway**, then **Yes**.
3. On **How Pley runs**, choose **In the notification area, as you** if your
   movies are on a NAS or in your own folders, like Videos. Pley then runs only
   while you're signed in to Windows.
4. On **Network**, choose **Every network, those that come later too**.
5. Keep the rest as it is and finish. Pley opens in your browser. Later, open
   **Pley Media Server** from the Start menu.
6. In Windows **Settings → System → Power**, set sleep to **Never**. Nobody can
   watch while the PC sleeps.

If there's no **Run anyway**,
[Windows is blocking the installer](install/windows.md#if-it-doesnt-work).

#### Mac

1. Download the `.dmg` file, open it and drag PleyServer to Applications.
2. Open PleyServer. macOS refuses the first time: click **Done**.
3. In **System Settings → Privacy & Security**, click **Open Anyway**.
4. If macOS asks about devices on your local network, click **Allow**. Pley opens
   in your browser.
5. Click Pley's icon in the menu bar and turn on **Start Pley at Login**.
6. [Keep the Mac awake](install/macos.md#keep-the-mac-awake). Nobody can watch
   while it sleeps.

On an Intel Mac, use [Docker](install/docker.md). On macOS 14 or older,
[steps 2 and 3 are different](install/macos.md).

#### Synology

For Intel and AMD models. **Control Panel → Info Center** shows yours. On an ARM
model, [use Container Manager](install/synology.md#install).

1. In Package Center, open **Settings → Package Sources → Add**. The name is
   `SynoCommunity` and the location `https://packages.synocommunity.com`.
2. Under **Community**, install **FFmpeg 8**, and on an Intel model **SynoCli
   Video Drivers** too.
3. Download Pley's `.spk` file, choose **Manual Install** and pick it. Accept DSM's
   warnings.
4. Copy the setup link that Package Center shows.
5. In **Control Panel → Shared Folder**, edit the folder with your movies. Under
   **Permissions → System internal user**, give `pley` **Read only** and save.

#### Unraid

1. On the **Apps** tab, search for Pley and install it.
2. Set **Media** to the share with your movies and click **Apply**.
3. On the **Docker** tab, click Pley's icon and choose **Logs**. Write down the
   code after `setup?code=`, like `ABCD-EFGH`.
4. Click the icon again and choose **WebUI**.

If there's no **Apps** tab, [add Pley without it](install/unraid.md).

#### Docker

For Linux, or a NAS that runs Docker Compose.

1. Run `id` in a terminal and note the numbers after `uid=` and `gid=`.
2. Save this in a new folder. Put your numbers in `PUID` and `PGID`, and change
   `/srv/media` to the folder with your movies:

   ```yaml title="compose.yaml"
   services:
     pley:
       image: ghcr.io/pley-media-server/pley:latest
       container_name: pley
       restart: unless-stopped
       stop_grace_period: 30s
       shm_size: 2gb
       environment:
         PUID: 1000
         PGID: 1000
       ports:
         - "7539:7539"
       volumes:
         - /srv/pley:/config
         - /srv/media:/media:ro
   ```

3. In that folder, start Pley and open its log:

   ```sh
   docker compose up -d
   docker compose logs -f pley
   ```

4. Copy the setup link from the log, then press <kbd>Ctrl</kbd>+<kbd>C</kbd>.

[Install Pley with Docker](install/docker.md) adds your graphics card.

#### Linux

On Debian 12, Ubuntu 22.04 or Ubuntu 24.04, [follow the full guide](install/linux.md)
instead, because their FFmpeg is too old.

1. Install your distribution's `ffmpeg` package, version 7.1 or newer.
2. Download the `linux-x86_64` archive (`linux-arm64` on ARM) and extract it.
3. In the extracted folder, install Pley as a service and open its log:

   ```sh
   sudo useradd --system --user-group --home-dir /var/lib/pley --shell /usr/sbin/nologin pley
   sudo install -m755 pley pley-transcoder /usr/local/bin/
   sudo cp pley.service /etc/systemd/system/
   sudo systemctl enable --now pley
   sudo journalctl -fu pley
   ```

4. Copy the setup link from the log, then press <kbd>Ctrl</kbd>+<kbd>C</kbd>.
5. [Let the user `pley` read your movies](install/linux.md#let-pley-read-your-media).

<!-- /tabs -->

## 2. Make your account

1. Use the page that opened in your browser, or open the setup link. If the link
   says `localhost` and you're on another computer, replace that with
   [the server's address](#find-the-servers-address).
2. Choose a username and a password of at least 8 characters. On Unraid, fill in
   **Setup code** with the code you wrote down.
3. Choose **Create account**.
4. On **Your server**, choose **Continue**. Posters come in part 5.

## 3. Show Pley your movies

1. Choose **Start fresh**, or [bring over your Plex server](moving-from-plex.md).
2. Under **Movies**, choose **Browse…** and find the folder with your movies:
   - **Windows:** open its drive, like `D:`, or **Home** for your own folders, like
     Videos. For a NAS, sign in to it in File Explorer first. Then type its path
     here, like `\\nas\media\Movies`, and choose **Go**.
   - **Mac:** open **Home** for your own folders, or `/Volumes` for another drive or
     a NAS.
   - **Linux:** open `/`, then the folders down to your movies.
   - **Docker or Unraid:** open `/media`.
   - **Synology:** open `/`, then `volume1`, then your shared folder.
3. Choose **Select this folder**.
4. Do the same for **TV Shows** and **Music** if you have them. Leave the rest
   empty, and choose **Start watching**.

   ![Choosing the folders of your libraries](../images/guide/setup-libraries.webp)

5. Open a movie and choose **Play**.

Pley never changes your files. If Browse can't open your folder, or no movies
appear, [let Pley read it](troubleshooting/library.md#let-pley-read-a-folder).

## 4. Watch on your TV

First, install Pley on it:

| Your TV | What you need |
|---|---|
| [Android TV or Google TV](apps/android-tv.md) | Just the TV |
| [Fire TV](apps/android-tv.md) | Just the TV |
| [Samsung](apps/samsung.md) | A computer on the same network, a free Samsung account |
| [LG](apps/lg.md) | A computer on the same network, a free LG developer account |
| [Roku](apps/roku.md) | A computer on the same network |
| [Kodi](apps/kodi.md) | Pley's zip file, where Kodi can open it |

For another TV, get [a streaming stick or box](apps.md) from this list.

Then sign in with your phone, on the same Wi-Fi:

1. Open Pley on the TV and pick your server. If it isn't listed, choose **Enter an
   address** and type [the server's address](#find-the-servers-address).
2. Scan the code on the TV with your phone, and sign in there.
3. Check that the code matches your TV, then choose **Continue** and **Allow**.

If the TV can't connect,
[open Pley to your network](troubleshooting/connection.md#only-the-servers-own-computer-can-open-pley).

## 5. Add posters

Movie posters and summaries come from TMDB, and Pley needs a free key to get them.

1. [Get a key](libraries/metadata.md#add-a-tmdb-api-key).
2. Paste it into **Settings → Metadata → TMDB API key**, then choose **Test** and
   **Save**.

If a movie gets the wrong poster, [name its file](libraries/naming.md) like
`Orbit (2024).mkv`.

## Find the server's address

If you were invited, it's the start of your invitation link, up to `/invite`.

On your own server, it looks like `192.168.1.10`. In a browser, type
`http://192.168.1.10:7539`.

| Pley is on | Where to look |
|---|---|
| Windows | **IPv4 address**, in your connection's properties in **Settings → Network & internet** |
| Mac | **System Settings → Network**, in your connection's details |
| Synology | **Control Panel → Info Center → Network** |
| Unraid | The address of its own web page |
| Linux | The first address that `hostname -I` shows |
