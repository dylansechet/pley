# Pley's Docker image

To install, update and use Pley with Docker, follow
[Install Pley with Docker](../../docs/guide/install/docker.md), also at
[pley.media/docs/install/docker](https://pley.media/docs/install/docker). On
Unraid, use [the template](../unraid/README.md).

This folder builds the image. It also has a stricter Compose setup, which builds
Pley from a checkout, locks the container down and publishes it on this computer
only, for a reverse proxy that handles HTTPS.

- [What the image holds](#what-the-image-holds)
- [Compose from a checkout](#compose-from-a-checkout)
- [Settings](#settings)
- [Hardware transcoding](#hardware-transcoding)
- [Behind a reverse proxy](#behind-a-reverse-proxy)
- [Recording Live TV](#recording-live-tv)
- [Everyday use](#everyday-use)
- [Starting the image as root](#starting-the-image-as-root)
- [Security](#security)
- [Troubleshooting](#troubleshooting)
- [Building and testing](#building-and-testing)

## What the image holds

- Pley and its transcoder on Debian 13, with
  [pley-ffmpeg](../ffmpeg/README.md) (FFmpeg 9).
- The GPU drivers for Intel and AMD: Mesa's VAAPI and Vulkan drivers, and on
  amd64 Intel's own VAAPI driver and its Quick Sync runtime
  (`libmfx-gen1.2`). On arm64, Rockchip's MPP and RGA. NVIDIA's libraries come
  from the NVIDIA Container Toolkit.
- No setuid or setgid program. `tini` is the first process, and
  [`pley.sh`](pley.sh) runs Pley as an ordinary user. `pley health` answers
  Docker's health check.
- The licenses, with FFmpeg's and libplacebo's sources, in `/usr/share/doc`.

It keeps its data in `/config` (`PLEY_DATA_DIR`, also `HOME`), listens on
`0.0.0.0:7539` (`PLEY_BIND`) and expects media under `/media`.

## Compose from a checkout

You need Docker Engine with the Compose plugin, or Docker Desktop.

1. Get Pley and run the setup script:

   ```sh
   git clone https://github.com/pley-media-server/pley.git
   cd pley/deploy/docker
   ./setup.sh
   ```

   On its first run it writes `.env` (Pley runs as you, with hardware
   transcoding on the GPUs Docker can use), builds the image, which takes
   several minutes, and starts Pley.

2. Open the link it prints, which has a one-time setup code, and create the
   administrator account. The [quick start](../../docs/guide/quick-start.md)
   goes on from there. Libraries are folders under `/media`, such as
   `/media/Movies`. Media goes in [`media/`](media/README.md) here unless `.env`
   says otherwise.

Pley is now on `http://127.0.0.1:7539`, on this computer only: point your
reverse proxy at it ([below](#behind-a-reverse-proxy)).

**Without the script**, or on Windows:

```sh
cp .env.example .env        # then edit it: media folder, user, port
docker compose up -d
docker compose logs pley    # the setup link
```

## Settings

All in `.env`. [.env.example](.env.example) explains each one.

| Setting | Default | What |
|---|---|---|
| `PLEY_CONFIG_DIR` | `./config` | Database, artwork and caches |
| `PLEY_MEDIA_DIR` | `./media` | Your media, read-only at `/media` |
| `PLEY_RECORDINGS_DIR` | `./recordings` | Live TV's recordings, once you uncomment that volume in `compose.yaml` ([Recording Live TV](#recording-live-tv)) |
| `PLEY_UID`, `PLEY_GID` | `1000` | The user Pley runs as: owns the config folder, reads the media |
| `PLEY_LISTEN` | `127.0.0.1:7539` | Where the web port is published |
| `COMPOSE_FILE` | `compose.yaml` | The add-ons turned on (below) |
| `PLEY_RENDER_GID` | | Intel / AMD: the GPU render node's group |
| `PLEY_RENDER_DEVICE` | `/dev/dri/renderD128` | Intel / AMD: which GPU |
| `PLEY_ROCKCHIP_GID` | | Rockchip: the group of MPP's device |
| `PLEY_ROCKCHIP_EXTRA_GID` | | `compose.rockchip.extra.yaml`: the group of RGA's device |
| `PLEY_MALI_LIBRARY` | `/usr/lib/aarch64-linux-gnu/libmali.so.1` | `compose.mali.yaml`: the Mali driver (libmali) Pley loads, any copy on the host |
| `PLEY_MALI_GID` | `PLEY_GID` | `compose.mali.yaml`: the group of `/dev/mali0`, where Pley doesn't have it already |
| `PLEY_PROXY_NETWORK` | `proxy` | `compose.proxy.yaml`: the proxy's Docker network |
| `PLEY_PLEX_LISTEN` | `127.0.0.1:32400` | `compose.plex.yaml`: where the Plex-compatible API is published |
| `PLEY_JELLYFIN_LISTEN` | `127.0.0.1:8096` | `compose.jellyfin.yaml`: where the Jellyfin-compatible API is published |
| `PLEY_IMAGE` | `pley:local` | The image. A release is `ghcr.io/pley-media-server/pley:<version>` |
| `PLEY_PULL_POLICY` | `build` | `build` from this checkout, or `missing` for a release |
| `PLEY_SHM_SIZE` | `2gb` | `/dev/shm`, for transcoding in memory |
| `PLEY_LOG` | `info` | Log detail (`debug` to look into a problem) |

These are Compose's settings, for the host's side. Only `PLEY_LOG` is passed on
to the server under the same name. `PLEY_RECORDINGS_DIR` names a folder on the
host here; as one of the server's own
[variables](../../docs/guide/reference/configuration.md) it names the folder Pley
records in. To give the server a variable of its own, set it under `environment`
in `compose.override.yaml`.

**Add-ons** are compose files listed in `COMPOSE_FILE`, separated by `:`
(`;` on Windows), for example
`COMPOSE_FILE=compose.yaml:compose.vaapi.yaml:compose.jellyfin.yaml`:

| File | What |
|---|---|
| `compose.vaapi.yaml` | Intel or AMD hardware transcoding |
| `compose.nvidia.yaml` | NVIDIA hardware transcoding |
| `compose.rockchip.yaml` | Rockchip hardware transcoding (arm64) |
| `compose.rockchip.apparmor.yaml` | With `compose.rockchip.yaml`, on a host with AppArmor: Rockchip's HEVC, VP9 and AV1 |
| `compose.rockchip.extra.yaml` | With `compose.rockchip.yaml`, where RGA's device has a group of its own: Rockchip's decoding |
| `compose.mali.yaml` | With `compose.rockchip.yaml`: HDR tone mapped on Rockchip's Mali GPU, with a Mali driver from the host ([read Security first](#security)) |
| `compose.proxy.yaml` | A reverse proxy in Docker: no published port. Needs Compose 2.24 or newer |
| `compose.plex.yaml` | The [Plex-compatible API](../../docs/COMPATIBILITY.md) on port 32400 (without it, it answers on Pley's port) |
| `compose.jellyfin.yaml` | The [Jellyfin-compatible API](../../docs/COMPATIBILITY.md) on port 8096 (without it, it answers on Pley's port) |

Your own changes go in `compose.override.yaml` next to `compose.yaml` (git
ignores it). Compose reads it by itself unless `COMPOSE_FILE` is set; then
add it to the list.

**More media folders:** `PLEY_MEDIA_DIR` can be a folder holding all your
disks (`/mnt`). Or mount each extra folder at a path of its own, outside
`/media`, in `compose.override.yaml`, always read-only:

```yaml
services:
  pley:
    volumes:
      - /mnt/archive/Movies:/archive/Movies:ro
```

## Hardware transcoding

`setup.sh` turns it on at its first run for the GPUs Docker can use, and on
later runs points out one Pley doesn't use yet.

| GPU | What Pley uses | By hand |
|---|---|---|
| Intel, AMD | VAAPI, Quick Sync (Intel 11th generation and newer), Vulkan tone mapping | Add `compose.vaapi.yaml`, and set `PLEY_RENDER_GID` to `stat -c %g /dev/dri/renderD128`. With several GPUs, `PLEY_RENDER_DEVICE` picks one (`ls -l /dev/dri/by-path` names them) |
| NVIDIA | NVENC, NVDEC, CUDA scaling, Vulkan tone mapping | Install the driver and the [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html), then add `compose.nvidia.yaml` |
| Rockchip (RK3588, RK3568 and the like) | MPP decoding and encoding, RGA scaling | On Rockchip's kernel, add `compose.rockchip.yaml`, and set `PLEY_ROCKCHIP_GID` to `stat -c %g /dev/mpp_service`. [More below](#rockchip) |
| Rockchip's Mali GPU (RK3588 and the like) | HDR tone mapping (OpenCL), with a Mali driver from the host | Never turned on by `setup.sh`. [More below](#rockchips-mali-gpu) |

- **Intel.** The drivers are in the amd64 image only, and work from the 5th
  generation (Broadwell) on. Quick Sync works on 11th-generation Core (Tiger
  Lake) and later, Arc and the N100 family, since Debian 13 has only Intel's
  current runtime (`libmfx-gen1.2`). Older Intel graphics transcode with VAAPI
  instead: the same video engine through another driver interface.
- **HDR** is tone mapped on the GPU when it has Vulkan (on Rockchip, OpenCL
  on the Mali GPU with `compose.mali.yaml`), else on the CPU.
- **Other arm64 boards**, such as a Raspberry Pi, and Rockchip without
  Rockchip's kernel, transcode on the CPU.
- **Docker Desktop on Windows** can't hand Pley the GPU in a way it can use
  for HDR: install [Pley for Windows](../../docs/guide/install/windows.md)
  instead.

To check, look for the encoders in the log
(`docker compose logs pley | grep encoders`), or see
[Check that it's used](../../docs/guide/server/transcoding.md#check-that-its-used).

### Rockchip

Rockchip's own kernel has `/dev/mpp_service`: board makers' images and Armbian's
vendor kernels do.

- **Devices.** Pley's user must be able to read and write MPP's device
  (`/dev/mpp_service`) and RGA's (`/dev/rga`). Pley sends every frame MPP
  decodes through RGA: without RGA's device, the CPU decodes while the chip
  still encodes. `setup.sh` checks both. At its first run it adds
  `compose.rockchip.extra.yaml` with `PLEY_ROCKCHIP_EXTRA_GID` where RGA's
  device has a group other than MPP's, and on every run it says which
  device Pley may not open and what to set, with the udev rules for one
  only root may open ([Troubleshooting](#troubleshooting)). If
  `/dev/dma_heap` has another group than `/dev/mpp_service`, add it under
  `group_add` in `compose.override.yaml`.
- **The device tree.** MPP knows which chip it runs on, and so which codecs it
  has, only from the device tree, which Docker hides. `compose.rockchip.yaml`
  shows it (`security_opt: systempaths=unconfined`; Podman:
  `unmask=/sys/firmware` instead). Without it, MPP knows H.264 and none of
  HEVC, VP9 or AV1, and **Settings → Transcoder** says so.
- **AppArmor.** On a host with AppArmor (`docker info` lists `apparmor` among
  its security options, as on Ubuntu), Docker's AppArmor profile denies
  reading the device tree as well. `compose.rockchip.apparmor.yaml`, after
  `compose.rockchip.yaml`, runs Pley without that profile
  (`security_opt: apparmor=unconfined`), since Docker can't lift one rule of
  it. [Security](#security) says what that gives up. `setup.sh` adds it at its
  first run and says so; on later runs it says when it is missing.

### Rockchip's Mali GPU

Tone mapping on it accepts flaws in the Mali GPU's kernel driver that Rockchip's
kernels so far don't fix: read [Security](#security) first. It takes the Mali
GPU's vendor driver on the host (`/dev/mali0`), and Arm's user-space driver,
libmali.

- Add `compose.mali.yaml` beside `compose.rockchip.yaml`. Set
  `PLEY_MALI_LIBRARY` where `libmali.so.1` isn't
  `/usr/lib/aarch64-linux-gnu/libmali.so.1`, and `PLEY_MALI_GID` to
  `stat -c %g /dev/mali0` where it is none of `PLEY_GID`, `PLEY_ROCKCHIP_GID`
  and `PLEY_ROCKCHIP_EXTRA_GID`.
- The image carries no Mali driver: libmali has to match the kernel's, so
  `compose.mali.yaml` mounts one from the host read-only, and OpenCL in the
  container loads it alone (`OCL_ICD_VENDORS`). `PLEY_MALI_LIBRARY` can name
  any copy on the host, in a folder of its own if need be: it need not be the
  one the system itself uses.
- Where the system has none, it comes from the packages of
  [libmali-rockchip](https://github.com/tsukumijima/libmali-rockchip/releases),
  a community mirror of Rockchip's libmali
  ([JeffyCN/mirrors](https://github.com/JeffyCN/mirrors/tree/libmali)),
  paired with kernels as in
  [Jellyfin's guide](https://jellyfin.org/docs/general/post-install/transcoding/hardware-acceleration/rockchip/):
  `libmali-valhall-g610-g24p0-gbm` for the 6.1 kernels of Armbian and
  Ubuntu-Rockchip and for Rockchip's 5.10, `libmali-valhall-g610-g13p0-gbm`
  (in an earlier release than the latest) for other vendors' 6.1 kernels.
  A libmali built for GBM (`-gbm`) links only libraries the image has;
  one built for X11 or Wayland may need more.
- The Mali GPU also needs its firmware, which has to match the kernel's
  Mali driver and normally comes with the kernel. Newer Rockchip kernels
  build it into their Mali driver (the kernel log says "use 'driver
  built-in firmware'"); others load it from the host's `/lib/firmware`, as
  `mali_csffw.bin` or named after the driver's release
  (`<release>.mali_csffw.bin`). libmali-rockchip's G610 packages, whatever
  their version, all install the same `/lib/firmware/mali_csffw.bin`,
  made for g24p0's driver: on a kernel with an older driver that loads
  that file, they can replace the firmware it needs with one that doesn't
  match it.

## Behind a reverse proxy

Pley serves plain HTTP; the proxy adds HTTPS.
[Reverse proxies and HTTPS](../../docs/guide/server/reverse-proxy.md) sets up
Caddy, nginx, Nginx Proxy Manager, Traefik and others, and
[Apps and reverse proxies](../README.md#apps-and-reverse-proxies) explains what
Pley needs from them. Set Pley up before the proxy makes it reachable from the
internet.

- **A proxy on this computer:** point it at `http://127.0.0.1:7539`.
- **A proxy in Docker** (Caddy, Traefik, Nginx Proxy Manager): add
  `compose.proxy.yaml`. Pley joins the proxy's network, publishes no port,
  and the proxy reaches it at `http://pley:7539`. Create the network once
  (`docker network create proxy`) and attach the proxy to it, or set
  `PLEY_PROXY_NETWORK` to the proxy's own. For Traefik, copy the `labels` from
  the guide's [Traefik example](../../docs/guide/server/reverse-proxy.md#set-up-your-proxy)
  into `compose.override.yaml`.
- **A proxy on another computer:** publish Pley on this computer's LAN
  address (`PLEY_LISTEN=192.168.1.10:7539`) and let only the proxy reach it.
  Docker's port rules go around ufw and firewalld, so filter in the
  `DOCKER-USER` chain:
  `iptables -I DOCKER-USER -p tcp --dport 7539 ! -s <proxy address> -j DROP`.

## Recording Live TV

[Record Live TV programs](../../docs/guide/live-tv/recordings.md) says how
recording works. Recordings go in `/config/recordings`, on the config volume. To
give them a disk of their own with this setup:

1. Make the folder, owned by the user Pley runs as (`PLEY_UID` and `PLEY_GID`):
   Compose doesn't make it.
2. Uncomment the `/recordings` volume in `compose.yaml`.
3. If the folder isn't `./recordings`, set `PLEY_RECORDINGS_DIR` in `.env`. It
   does nothing while the volume is commented out.
4. Run `./setup.sh`, or `docker compose up -d`.
5. In **Settings → Live TV → Recording**, set **Recordings folder** to
   `/recordings`. **Check** says whether Pley can write there, and how much is
   free.

A folder inside the container but on no volume is refused: recordings there
would go with the container.

## Everyday use

From this folder:

| To | Run |
|---|---|
| See the log | `docker compose logs -f pley` |
| Update | `git pull && ./setup.sh` |
| Stop, start | `docker compose stop`, `docker compose start` |
| Remove the container (data stays) | `docker compose down` |
| Set a lost password | `docker compose exec pley pley reset-password <user>` |
| Back up | `docker compose stop && tar -czf pley-config-$(date +%F).tar.gz -C config . && docker compose start` |

`setup.sh` also fetches newer base images, with Debian's security fixes. The
backup command takes the whole config folder, `./config` unless
`PLEY_CONFIG_DIR` says otherwise.
[Back up and restore Pley](../../docs/guide/server/backups.md) says what is in it,
and why the database alone isn't enough.

**A published image** instead of building: set
`PLEY_IMAGE=ghcr.io/pley-media-server/pley:<version>` and
`PLEY_PULL_POLICY=missing`, and update with
`docker compose pull && docker compose up -d`.

## Starting the image as root

Started with `user:`, as above, Pley runs as that user. A plain `docker run`,
and NAS systems such as Synology, TrueNAS and Unraid, start containers as root.
[`pley.sh`](pley.sh) then runs Pley as `PUID`:`PGID` (1000 unless set), gives
that user the config folder when it belongs to another one, as on a first start,
and joins the groups of the GPUs passed in. It drops every capability, and logs
what it changed.

The guide has the [`docker run` command](../../docs/guide/install/docker.md#install)
and the options for [Intel, AMD and
NVIDIA](../../docs/guide/install/docker.md#graphics-card). For Rockchip, add:

- `--device` for `/dev/dri`, `/dev/mpp_service`, `/dev/rga` and
  `/dev/dma_heap`.
- `--security-opt systempaths=unconfined`, with
  `--security-opt apparmor=unconfined` on a host with AppArmor
  ([why](#rockchip)). Never with `PUID=0`: root could then change the host's
  kernel settings, and the log warns of it.
- For HDR on the Mali GPU, as `compose.mali.yaml` hands it over
  ([Security](#security) first): `--device /dev/mali0`,
  `--mount type=bind,source=/usr/lib/aarch64-linux-gnu/libmali.so.1,target=/usr/lib/pley/mali/libmali.so.1,readonly`
  (which, unlike `-v`, stops rather than make a folder where the file
  isn't) and `-e OCL_ICD_VENDORS=/usr/lib/pley/mali/libmali.so.1`. `source` can
  be any copy of `libmali.so.1`.

## Security

This is the Compose setup in this folder. The container starts locked down;
nothing here needs changing for Pley to work.

- **One port, on this computer only** (`127.0.0.1`), so the reverse proxy,
  with its HTTPS and access rules, is the only way in. Network discovery
  (the apps' broadcast and Bonjour, and finding Google Cast and AirPlay
  devices) is off, since it can't work on Docker's own network. With host
  networking, remove `PLEY_NO_DISCOVERY`, and turn on Bonjour and casting in
  **Settings → Network**. The transcoder listens inside the container only.
- **Not root, no privileges.** Pley runs as your user, with every Linux
  capability dropped and `no-new-privileges`; the image has no setuid
  programs.
- **Read-only everywhere but its data.** The image is read-only, `/tmp` can't
  run programs, and media is read-only. Pley can write in the config folder
  and, if you mount one, the recordings folder. The config folder is private
  (`chmod 700`): it holds the database and the key that encrypts two-step
  sign-in secrets.
- **Only the GPU, not the machine.** The Intel/AMD add-on hands over one
  render node; NVIDIA's goes through the toolkit; Rockchip's hands over
  its video engines' devices and `/dev/dri`, and shows the hidden system
  files, the device tree among them, which a user without capabilities
  can read but not change. On a host with AppArmor,
  `compose.rockchip.apparmor.yaml` also takes Docker's whole AppArmor
  profile off Pley, not only its rule for the device tree: the profile
  keeps a container from mounting and from writing the kernel's settings.
  Pley is still not root, has no capabilities and can gain none, so it
  can do neither, and its image stays read-only. The profile is also the
  layer that would still hold if Pley ran as root, and root could change
  the host's kernel settings: with Rockchip, never run Pley as root
  (`PLEY_UID=0` or `PUID=0`) outside rootless Docker. The image warns in
  its log when it starts as the host's root where Docker hasn't mounted
  the kernel's settings read-only, as it hasn't in a privileged container
  either.
- **The Mali GPU only if you choose it.** `compose.mali.yaml` hands Pley
  `/dev/mali0`, through which it talks to the Mali GPU's kernel driver,
  whose flaws attackers have used to take a device over from a process
  without privileges: CVE-2022-38181, CVE-2023-4211 and CVE-2024-4610,
  for example, are on CISA's list of Known Exploited Vulnerabilities. A
  flaw in Pley could reach that driver too, so `setup.sh` never turns it
  on. Turn it on only with a kernel whose Mali driver has all of Arm's
  security fixes, and keep it up to date; without it, HDR is tone mapped
  on the CPU. Arm's
  [bulletin of September 2026](https://support.arm.com/documentation/111552/1-0/)
  lists flaws in the Valhall kernel driver, the Mali-G610's, fixed only in
  r56p0 and later: r54p0 to r55p0 have CVE-2026-7476, for example, and
  CVE-2026-9040 goes back to r19p0. Rockchip numbers its releases 25 below
  Arm's, and as of December 2026 none of its kernels has r56p0's driver:
  the newest, g29p1, is Arm's r54p1. Unless a kernel's vendor says its
  older Mali driver carries those fixes, turning `compose.mali.yaml` on
  accepts those flaws. `sudo dmesg | grep 'Kernel DDK version'` shows the
  version of the kernel's Mali driver.
- **Bounded.** Processes are capped and Docker's log is rotated. On a machine
  that does other work, also cap memory and CPU in `compose.override.yaml`
  (`mem_limit: 8g`, `cpus: 6`; each transcode takes about 1 GB).
- **Provenance.** Each release's image has build provenance:
  `gh attestation verify oci://ghcr.io/pley-media-server/pley:<version> --repo pley-media-server/pley`.

The guide covers Pley's own side
[before you open it to the internet](../../docs/guide/server/remote-access.md#before-you-open-pley-to-the-internet),
and [SECURITY.md](../../SECURITY.md) how Pley protects itself.

## Troubleshooting

[Find your problem](../../docs/guide/troubleshooting.md) covers Pley itself.
This table is about this setup.

| What you see | What to do |
|---|---|
| `Permission denied` for `/config` | The config folder isn't `PLEY_UID`'s: `sudo chown -R <PLEY_UID>:<PLEY_GID> config`, or set `PLEY_UID`/`PLEY_GID` to its owner (`ls -ln`) |
| A library stays empty, or "cannot open /media/…" | `PLEY_UID` can't read the media. If a group can (`ls -ln`), put its id in `PLEY_GID` |
| `bind source path does not exist` | A folder in `.env` is missing. Create it: Compose doesn't, as it would belong to root. With `compose.mali.yaml`, no `libmali.so.1` is where `PLEY_MALI_LIBRARY` says: `ls /usr/lib/aarch64-linux-gnu/libmali*` finds an installed one, and [Rockchip's Mali GPU](#rockchips-mali-gpu) says where to get one |
| `group_add items at 0 and 1 are equal` (or other numbers) | Two settings give Pley the same group, which Compose before 5.5.1 refuses (`grep GID .env` lists them): leave out `PLEY_MALI_GID` where it repeats `PLEY_ROCKCHIP_GID` or `PLEY_ROCKCHIP_EXTRA_GID`, and `PLEY_ROCKCHIP_EXTRA_GID` where it repeats `PLEY_ROCKCHIP_GID`. Where `PLEY_GID` is `PLEY_ROCKCHIP_GID`, `compose.mali.yaml` needs Compose 5.5.1 or newer |
| `port is already allocated` | Something else uses 7539: change `PLEY_LISTEN` (`127.0.0.1:7600`) and your proxy |
| Transcodes stay on the CPU | `docker compose logs pley \| grep encoders` lists the encoders found. Intel/AMD: `docker compose exec pley ls -l /dev/dri` should list `renderD128`. NVIDIA: `docker compose exec pley nvidia-smi` should list the GPU. Rockchip: `docker compose exec pley ls -l /dev/mpp_service /dev/rga` should list both (missing on the host: not Rockchip's kernel) |
| The log says "a Mali GPU (/dev/mali0) is here, but OpenCL doesn't work with it" | The Mali driver didn't load in the container. `docker compose exec pley ls -l /dev/mali0 /usr/lib/pley/mali/libmali.so.1` should list both (`PLEY_MALI_LIBRARY` names the host's libmali), and `docker compose exec pley ldd /usr/lib/pley/mali/libmali.so.1` says "not found" for a library the image lacks: a libmali built for GBM needs none. `/dev/mali0`'s group must be `PLEY_MALI_GID`, `PLEY_GID`, `PLEY_ROCKCHIP_GID` or `PLEY_ROCKCHIP_EXTRA_GID`. libmali must fit the kernel's driver (g24p0 or g13p0, [Rockchip's Mali GPU](#rockchips-mali-gpu)), and where `sudo dmesg \| grep 'firmware image'` says "Failed to load firmware image", the kernel's Mali driver didn't find its firmware |
| The log says "Pley may not open /dev/rga" (or `/dev/mpp_service`) | Pley's user may not open one of Rockchip's devices: without RGA's, the CPU decodes while the chip still encodes; without MPP's, nothing runs on the chip. Run `./setup.sh` again: it names each device Pley may not open and what to set. By hand, `ls -ln /dev/mpp_service /dev/rga` shows each one's group and mode: RGA's group, where it isn't `PLEY_ROCKCHIP_GID`, goes in `PLEY_ROCKCHIP_EXTRA_GID`, with `compose.rockchip.extra.yaml` in `COMPOSE_FILE`. A device only root may open needs a group on the host: a udev rule such as `KERNEL=="rga", GROUP="video", MODE="0660"` in `/etc/udev/rules.d/99-pley-rockchip.rules` (the group `stat -c %G /dev/mpp_service` names), then `sudo udevadm control --reload && sudo udevadm trigger` and `docker compose up -d --force-recreate`. A test by hand as root (`sudo` on the host, `docker exec -u 0`) opens devices Pley's user can't; `docker compose exec pley` runs as Pley's user |
| Rockchip transcodes H.264 on the chip, but not HEVC, VP9 or AV1 | MPP can't read the device tree (the log warns "Rockchip's MPP can't read the device tree"): the container needs `security_opt: systempaths=unconfined`, which `compose.rockchip.yaml` has, and on a host with AppArmor `compose.rockchip.apparmor.yaml` too ([Rockchip](#rockchip)) |
| Rootless Docker | `PLEY_UID=0` and `PLEY_GID=0` (what `setup.sh` picks): root in the container is you. The host's render group doesn't carry over, so Intel and AMD transcoding stays off |

## Building and testing

`docker build -f deploy/docker/Dockerfile -t pley .` in the repository's root
builds the image for this computer's architecture. The web app and the programs
are built in it, and FFmpeg comes from the published pley-ffmpeg image that
`FFMPEG_IMAGE` names.

CI builds the image (the `docker` job in `.github/workflows/server.yml`), for
arm64 too where a pull request changes this folder, pley-ffmpeg or
`Cargo.lock`. Then it:

- checks that FFmpeg has what the hardware paths use, and transcodes an HDR10
  clip,
- checks what each Compose add-on changes,
- starts Pley with `setup.sh` and checks the container's lockdown,
- starts it as root with a `PUID` and `PGID`, and checks who it runs as,
- checks what hides `/sys/firmware` from a container, and the warning for the
  host's root.

A release builds each architecture on a computer of its own, and publishes one
image for both.
