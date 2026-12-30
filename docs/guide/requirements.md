# What Pley needs

Pley runs on most home computers and NASes, even small ones. Converting video for
devices that can't play it takes a faster one.

## Supported systems

| System | What you need |
|---|---|
| [Windows](install/windows.md) | Windows 11, or 64-bit Windows 10 version 1809 or newer |
| [Mac](install/macos.md) | Apple silicon and macOS 12 or newer |
| [Synology](install/synology.md) | DSM 7.1 or newer, an Intel or AMD processor, and FFmpeg from SynoCommunity |
| [Unraid](install/unraid.md) | Unraid 6.12 or newer |
| [Docker](install/docker.md) | Linux on a 64-bit Intel, AMD or ARM processor |
| [Linux](install/linux.md) | The same processors, a system as recent as Ubuntu 22.04, and FFmpeg 7.1 or newer |

- **Raspberry Pi** and other ARM boards need a 64-bit system.
- **Synology with an ARM processor** can run Pley in
  [Container Manager](install/synology.md#install), on models that have it.
- **Intel Macs** can run Pley in Docker.
- **Windows on ARM** works, but converts video on the processor.
- **Older Linux on Intel or AMD** needs the `linux-x86_64-static` archive from
  [Pley's releases](https://github.com/pley-media-server/pley/releases).

## Processor and memory

If your devices play your files as they are, almost any computer will do. Each video
that Pley [has to convert](watch/playback.md#see-how-a-video-plays) needs a graphics
card or several fast processor cores, and about 1 GB of memory.

If your computer is too slow for that, turn off **Settings → Transcoder → Allow video
transcoding**. Videos that need converting then don't start.

## Graphics card

A graphics card helps if you have 4K or HDR videos that some of your devices can't
play, or if several people watch away from home. The graphics built into many
processors count too. For 1080p, the processor alone is often enough.

| Graphics | Where it works |
|---|---|
| Intel, 5th generation or newer | Windows, Synology, Unraid, Docker, Linux |
| AMD, NVIDIA | Windows, Unraid, Docker, Linux |
| Apple silicon | Mac |
| Rockchip RK3588, RK3568 | Docker and Linux, with Rockchip's own kernel |

On Windows, use Pley's installer instead of Docker, which can't make full use of the
card. [Use your graphics card](server/transcoding.md) has the setup.

## Disk space

Your movies can be on any drive or network share the computer can open. Pley's own
files go in its [data folder](reference/data-folder.md), best on a fast disk inside
the computer.

That folder grows with your library's pictures, and with
[Live TV recordings](live-tv/recordings.md), which take about 8 GB for an hour of HD.
To save space, turn off **Settings → Server → Seek previews**, the pictures over the
seek bar.

## Network

Pley uses TCP port 7539, and UDP port 7539 for the apps to find the server. It needs
the internet for posters and details, but not to play your files at home.
