# Pley on Unraid

To install Pley, or when something doesn't work, read
**[Install Pley on Unraid](https://pley.media/docs/install/unraid)**. It covers the
install, your graphics card, Live TV recordings, updates and common problems, and
is in this repository as
[docs/guide/install/unraid.md](../../docs/guide/install/unraid.md).
[Quick start](https://pley.media/docs/quick-start) goes on from there.

This page is about the template itself, [`pley.xml`](pley.xml). It runs the
[Docker image](../docker/README.md) on Unraid 6.12 or newer.

## What the template sets

| Entry | Default | What |
|---|---|---|
| Web UI | `7539` | The port of the web app and the apps |
| Config | `/mnt/user/appdata/pley` | Database, artwork and caches |
| Media | `/mnt/user/media` | Your media, read-only, at `/media` |
| Recordings | empty | A share for Live TV's recordings, at `/recordings`. Empty, they go in Config |
| NVIDIA GPU | empty | The GPU's UUID (`NVIDIA_VISIBLE_DEVICES`), or `all`. It also takes `--runtime=nvidia` in **Extra Parameters** |
| PUID, PGID | `99`, `100` | The user and group Pley runs as: Unraid's `nobody` and `users` |
| Log level | `info` | `debug` to look into a problem |

PUID, PGID and Log level are under **Show more settings**. The template also sets
**Extra Parameters** to `--shm-size=2g`, for transcoding in memory, and
`--security-opt=no-new-privileges`. Keep both when you add to them.

An Intel or AMD GPU isn't an entry. A Device entry left empty falls back to its
default, and `/dev/dri` on a server without one would keep the container from
starting. So people add the device by hand, as the guide says. Quick Sync is used
from Intel's 11th generation (Tiger Lake) on, Arc included, and VAAPI before.

## How the container runs

Unraid starts every container as root. Pley's image doesn't stay root: it gives
the config folder to PUID:PGID if needed, joins the groups that may open the GPU,
and runs Pley as that user with every Linux capability dropped
([`pley.sh`](../docker/pley.sh)). Your media is mounted read-only, so Pley can
change nothing there. It writes in Config and, if you set it, Recordings.

Pley sees the free space of a whole share, but Unraid writes each file to one
disk. That is why the guide gives a recordings share a **Minimum free space**.

To see the encoders Pley found, look for `encoders` in the container's log.

## Changing the template

To try a change on an Unraid server, copy your `pley.xml` to
`/boot/config/plugins/dockerMan/templates-user/my-Pley.xml`, then choose **Pley**
under **Template** in **Docker → Add Container**.

CI checks that `pley.xml` parses, and starts the image as root with a PUID of 99
and a PGID of 100, as Unraid does (the `docker` job in
`.github/workflows/server.yml`).
