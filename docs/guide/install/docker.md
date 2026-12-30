# Install Pley with Docker

Run Pley on a Linux computer, or on a NAS that runs Docker, like QNAP or TrueNAS.

[Unraid](unraid.md) and [Synology](synology.md) have their own pages. On
[Windows](windows.md) and on a [Mac with Apple silicon](macos.md), use Pley's
installer, because Docker Desktop can't make full use of the graphics card.

You need:

- Linux on x86-64 or 64-bit ARM, or an Intel Mac with Docker Desktop
- [Docker](https://docs.docker.com/engine/install/) with its Compose plugin:
  `docker compose version` prints a version

## Install

1. Run `id` in a terminal, without `sudo`. Note the numbers after `uid=` and
   `gid=`. They're your user and group, which must be able to read your media.
2. Make a folder for Pley and save this file in it:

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

3. Put your two numbers in `PUID` and `PGID`.
4. Replace `/srv/media` with your media folder. Check the spelling, because Docker
   makes an empty folder for a path that doesn't exist.
5. In the same folder, start Pley:

   ```sh
   docker compose up -d
   ```

6. Run `docker logs pley`. Near the end is a setup link, like
   `http://localhost:7539/setup?code=ABCD-EFGH`.
7. Open the link. On another computer, replace `localhost` with
   [the server's address](../quick-start.md#find-the-servers-address).
8. [Make your account and add your movies](../quick-start.md#2-make-your-account).
   Your folder is `/media` in Pley, so choose folders like `/media/movies`.

Pley keeps its own data in `/srv/pley`, which Docker makes. On a Mac, use folders
under `/Users` for both.

<details>
<summary>With docker run instead of Compose</summary>

Use this instead of steps 2 to 5, with your numbers and your folder:

```sh
docker run -d --name pley --restart unless-stopped --stop-timeout 30 \
  -p 7539:7539 --shm-size 2g \
  -e PUID=1000 -e PGID=1000 \
  -v /srv/pley:/config \
  -v /srv/media:/media:ro \
  ghcr.io/pley-media-server/pley:latest
```

To change an option later, run `docker stop pley && docker rm pley`, then your
command again. Your data stays.

</details>

## Media folders

Pley sees only the folders you list under `volumes`. For another disk, add a line,
then run `docker compose up -d` again:

```yaml
      - /mnt/disk2/shows:/shows:ro
```

Here, `/mnt/disk2/shows` on the computer is `/shows` in Pley. Then
[add the folder to a library](../libraries.md#add-a-library).

If you move your media later, change only the left side. Your libraries stay as
they are.

## Graphics card

A graphics card, or the graphics built into the processor, converts video much
faster. To let Pley use yours, add these lines under `pley:` in `compose.yaml`:

<!-- tabs -->

#### Intel or AMD

```yaml
    devices:
      - /dev/dri:/dev/dri
```

With `docker run`, add `--device /dev/dri`. Intel graphics work from the 5th
generation on.

#### NVIDIA

First install NVIDIA's driver and the
[NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html)
on the computer.

```yaml
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: all
              capabilities: [gpu, video, compute, utility, graphics]
```

With `docker run`, add `--gpus all`.

#### Rockchip

Add the devices and security options for
[Rockchip boards](../server/transcoding.md#rockchip).

<!-- /tabs -->

Run `docker compose up -d` again, then
[check that Pley uses the card](../server/transcoding.md#check-that-its-used).

## Network

In the Pley apps, choose **Enter an address** and type your server's address. On
Linux, the apps can find Pley by themselves, and you can
[turn on Google Cast and AirPlay](../watch/casting-and-remote.md#turn-on-google-cast-and-airplay),
once the container uses the computer's own network:

1. In `compose.yaml`, replace `ports:` and the line below it with
   `network_mode: host`. With `docker run`, replace `-p 7539:7539` with
   `--network host`.
2. Run `docker compose up -d` again.
3. If the computer has a firewall, allow TCP and UDP port 7539.

To use another port, change the first number under `ports:`, like `"8000:7539"`.
With `network_mode: host`, add `PLEY_BIND: 0.0.0.0:8000` under `environment:`
instead.

> [!WARNING]
> Don't count on ufw or firewalld to keep others out, because Docker opens port 7539
> past them. [Close Pley's own port](../server/reverse-proxy.md#close-pleys-own-port)
> instead.

## Update

In the folder with `compose.yaml`:

```sh
docker compose pull && docker compose up -d
```

With `docker run`, run this, then your own `docker run` command again:

```sh
docker pull ghcr.io/pley-media-server/pley:latest
docker stop pley && docker rm pley
```

Your data stays.

## Uninstall

In the folder with `compose.yaml`, run `docker compose down`. To delete your
accounts, libraries, watch history and Live TV recordings too, delete `/srv/pley`.
Your movies stay.

## If it doesn't work

- **`permission denied` from Docker.** Put `sudo` before each `docker` command.
- **A library stays empty.** Choose the folder's name in the container, like
  `/media/movies`, and check the path on the left of `:/media`. The user in `PUID`
  or the group in `PGID` must be able to read it. `ls -ln /srv/media` shows whose
  it is. Don't use 0 (root), except in rootless Docker, where 0 is you.
- **On Fedora or RHEL, Pley can't open any folder.** SELinux may be blocking it. Add
  `security_opt: ["label=disable"]` under `pley:`.
- **`port is already allocated`.** Another program uses port 7539.
  [Use another port](#network).
- **The log says `can't use the GPU`.** Run the `chmod` command it gives on the
  computer, then restart Pley.
