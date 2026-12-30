# Pley's Linux archive

To install, update and use Pley as a service, follow
[Install Pley on Linux](../../docs/guide/install/linux.md), also at
[pley.media/docs/install/linux](https://pley.media/docs/install/linux). The
[Docker image](../docker/README.md) brings FFmpeg and the GPU drivers with it.

## What the archive holds

`pley-server-<version>-linux-<arch>.tar.gz` has `pley`, `pley-transcoder`, the
systemd unit [pley.service](../systemd/pley.service),
[pley.example.toml](../../pley.example.toml), a README and the licenses. It
brings no FFmpeg.

| Archive | Runs on |
|---|---|
| `linux-x86_64`, `linux-arm64` | A system with the glibc of Ubuntu 22.04 or newer: they are built there |
| `linux-x86_64-static`, `linux-arm64-static` | Any x86-64 or 64-bit ARM Linux, such as DSM: they are built against musl |

`scripts/build.sh --archive` builds the archive for the computer it runs on, and
`--target x86_64-unknown-linux-musl` or `aarch64-unknown-linux-musl` a static one.
On a Mac, `PLEY_ZIGBUILD=1` builds those with cargo-zigbuild.

## What the unit sets up

- Pley runs as the user `pley`, which the guide's steps create.
- Its data is in `/var/lib/pley` (systemd's `StateDirectory`), which only that
  user can open.
- systemd starts it again when it fails, and gives it 45 seconds to stop: Pley
  stops its transcoder, and with it FFmpeg, before it exits.
- It is locked down. It has no capabilities and can gain none, and sees no other
  user's processes. The system is read-only to it, home folders too, except for
  its data folder. It can't touch the kernel's settings, the clock or
  namespaces, and uses only the network families it needs (IPv4, IPv6, Unix
  sockets, and netlink for the GPU drivers).
- `DevicePolicy`, `MemoryDenyWriteExecute` and `SystemCallFilter` are left out:
  GPU drivers and Mesa's shader compilers need what they would take away.

Put your changes in a drop-in, with `sudo systemctl edit pley`, so that an update
of `pley.service` keeps them. Then run `sudo systemctl restart pley`.

**Recordings in another folder** need it in the drop-in, as in
[Record to another disk](../../docs/guide/live-tv/recordings.md#record-to-another-disk):

```ini
[Service]
ReadWritePaths=-/srv/recordings
```

The `-` lets Pley start while that disk is away: only recordings fail then, and
say why. Recordings take the permissions of the folder they're written in, so
other apps that can read it can read them too.

While the service runs, `./pley` started by hand on a desktop only opens it in
the browser.

## FFmpeg

FFmpeg 9 is recommended. 8 works too, and 7.1 (Debian 13's) works without a few
speed-ups. Pley's own, [pley-ffmpeg](../ffmpeg/README.md), comes with the Docker
image and runs on Debian 13 only. For an FFmpeg that isn't on `PATH`, such as
[jellyfin-ffmpeg](https://github.com/jellyfin/jellyfin-ffmpeg/releases), set
`PLEY_FFMPEG` and `PLEY_FFPROBE` in the drop-in:

```ini
[Service]
Environment=PLEY_FFMPEG=/usr/lib/jellyfin-ffmpeg/ffmpeg
Environment=PLEY_FFPROBE=/usr/lib/jellyfin-ffmpeg/ffprobe
```

## Hardware transcoding

The guide has the packages and the drop-in for
[Intel, AMD and NVIDIA](../../docs/guide/install/linux.md#graphics-card), and
[what to do](../../docs/guide/server/transcoding.md#if-it-doesnt-work) when the
chip works by hand but not from the service. In addition:

- **Several GPUs.** Pley takes the first Intel or AMD one, and Quick Sync the
  first Intel one. `Environment=PLEY_VAAPI_DEVICE=/dev/dri/renderD129` picks
  another.
- **Rockchip** takes Rockchip's kernel, and jellyfin-ffmpeg's arm64 package as
  `PLEY_FFMPEG` and `PLEY_FFPROBE`. Add `SupplementaryGroups=render video` to the
  drop-in, with `/dev/mpp_service`'s group if it isn't `video`.
- **HDR on Rockchip's Mali GPU** (OpenCL) takes the GPU's vendor driver
  (`/dev/mali0`), Arm's user-space driver, libmali
  ([where to get it](../docker/README.md#rockchips-mali-gpu)), and
  `ocl-icd-libopencl1`. Add `/dev/mali0`'s group to `SupplementaryGroups` if it
  isn't `video`. Where libmali lists itself in no file in `/etc/OpenCL/vendors`,
  add `Environment=OCL_ICD_VENDORS=/usr/lib/aarch64-linux-gnu/libmali.so.1`.

  The Mali GPU's kernel driver has had flaws attackers used, and Rockchip's
  kernels so far lack Arm's fixes for some
  ([Security](../docker/README.md#security)). Use the Mali GPU only with a kernel
  that has them, and keep it up to date.

[Check that it's used](../../docs/guide/server/transcoding.md#check-that-its-used)
says how to see what Pley found.
