# Install Pley on Linux

Run the Pley server as a service that starts with the computer.
[Docker](docker.md) is less work, because its image has FFmpeg and the graphics
drivers in it. If you only want to watch, get the
[desktop app](../apps/desktop.md).

You need an account that can use `sudo`, and Linux with systemd, as recent as
Ubuntu 22.04, on x86-64 or 64-bit ARM. A Raspberry Pi needs a 64-bit system.

## Install FFmpeg

Pley converts video with FFmpeg 7.1 or newer. Install your distribution's `ffmpeg`
package, then check it with `ffmpeg -version`.

Debian 12, Ubuntu 22.04 and Ubuntu 24.04 have an older one. There, get the `.deb`
for your system from
[jellyfin-ffmpeg](https://github.com/jellyfin/jellyfin-ffmpeg/releases): `bookworm`
is Debian 12, `jammy` is Ubuntu 22.04, `noble` is Ubuntu 24.04, and `amd64` is
x86-64. In the folder it's in, run:

```sh
sudo apt install ./jellyfin-ffmpeg*.deb
```

## Install Pley

1. Get the `linux-x86_64` archive from the
   [download page](https://pley.media/download), or `linux-arm64` for ARM. On a
   server without a browser, copy the link and run `curl -LO` with it.
2. Extract it and open its folder:

   ```sh
   tar -xzf pley-server-*.tar.gz
   cd pley-server-*/
   ```

3. Install the programs and the service, with a user named `pley`:

   ```sh
   sudo useradd --system --user-group --home-dir /var/lib/pley --shell /usr/sbin/nologin pley
   sudo install -m755 pley pley-transcoder /usr/local/bin/
   sudo cp pley.service /etc/systemd/system/
   sudo systemctl daemon-reload
   ```

4. Only with jellyfin-ffmpeg, run `sudo systemctl edit pley` and add these lines
   where the file says to:

   ```ini title="override.conf"
   [Service]
   Environment=PLEY_FFMPEG=/usr/lib/jellyfin-ffmpeg/ffmpeg
   Environment=PLEY_FFPROBE=/usr/lib/jellyfin-ffmpeg/ffprobe
   ```

5. Start Pley:

   ```sh
   sudo systemctl enable --now pley
   ```

<details>
<summary>On a desktop, without a service</summary>

Run `./pley` in the extracted folder instead of steps 3 to 5. It needs FFmpeg from
your distribution. Pley opens in your browser and shows an icon in the tray, where
you can turn on **Start Pley at login**. GNOME needs the AppIndicator extension for
the icon.

</details>

## Let Pley read your media

The user `pley` has to be able to open your folders. Try it with your own path:

```sh
sudo -u pley ls /srv/media/movies
```

If that says `Permission denied`, add `pley` to the group that owns the folder,
which is the fourth column of `ls -ld /srv/media/movies`:

```sh
sudo usermod -aG <group> pley
sudo systemctl restart pley
```

If it still can't, the group also needs access to the folders above it.

## Firewall

If the server has a firewall, open port 7539 for the apps:

<!-- tabs -->

#### ufw

```sh
sudo ufw allow 7539
```

#### firewalld

```sh
sudo firewall-cmd --permanent --add-port=7539/tcp --add-port=7539/udp
sudo firewall-cmd --reload
```

<!-- /tabs -->

[Google Cast and AirPlay](../watch/casting-and-remote.md#turn-on-google-cast-and-airplay)
need more open ports.

## Open Pley

1. Print the setup link:

   ```sh
   sudo journalctl -u pley --no-pager | grep 'setup?code=' | tail -1
   ```

2. Open it. On another computer, replace `localhost` with
   [the server's address](../quick-start.md#find-the-servers-address).
3. [Make your account and add your movies](../quick-start.md#2-make-your-account).

## Graphics card

A graphics card, or the graphics built into the processor, converts video much
faster. Install its driver, here with the package names of Debian and Ubuntu:

| Graphics card | Packages |
|---|---|
| Intel, 11th generation or newer | `intel-media-va-driver-non-free`, `mesa-vulkan-drivers`, `libmfx-gen1.2` |
| Intel, 5th to 10th generation | `intel-media-va-driver-non-free`, `mesa-vulkan-drivers`, `libmfx1` |
| AMD | `mesa-va-drivers`, `mesa-vulkan-drivers` |
| NVIDIA | NVIDIA's own driver |

On Debian, Intel's first package is in the `non-free` section. Leave `libmfx1` out
if your system doesn't have it, like Debian 13.

For Intel and AMD, also run `sudo systemctl edit pley` and add:

```ini title="override.conf"
[Service]
SupplementaryGroups=render video
```

Restart Pley with `sudo systemctl restart pley`, then
[check that it uses the card](../server/transcoding.md#check-that-its-used).
[Rockchip boards](../server/transcoding.md#rockchip) take other steps.

## Update

Delete the old archive and its folder. Then get and extract the new one, as in
steps 1 and 2 of [Install Pley](#install-pley), and run:

```sh
sudo install -m755 pley pley-transcoder /usr/local/bin/
sudo cp pley.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl restart pley
```

Your data stays, and so does what you added with `systemctl edit`.

## Uninstall

```sh
sudo systemctl disable --now pley
sudo rm -rf /etc/systemd/system/pley.service /etc/systemd/system/pley.service.d
sudo rm /usr/local/bin/pley /usr/local/bin/pley-transcoder
sudo systemctl daemon-reload
```

Your movies stay. To delete your accounts, libraries, watch history and Live TV
recordings too:

```sh
sudo rm -r /var/lib/pley
sudo userdel pley
```

## If it doesn't work

- **Pley doesn't start.** `sudo journalctl -u pley -n 50` shows why.
- **`cannot listen on 0.0.0.0:7539`.** Another program uses the port. To give Pley
  another one, run `sudo systemctl edit pley`, add
  `Environment=PLEY_BIND=0.0.0.0:8000` under `[Service]`, and restart Pley.
- **`GLIBC_… not found`.** Your system is too old for this archive. On x86-64, get
  the `linux-x86_64-static` one from
  [Pley's releases](https://github.com/pley-media-server/pley/releases). On ARM,
  use [Docker](docker.md).
