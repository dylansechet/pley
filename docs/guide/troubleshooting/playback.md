# Playback problems

Try the fixes in order. Only administrators can change the server's settings, so
ask the person who runs your server if that isn't you.

## No sound

1. In the player, choose another **Audio** track.
2. On a TV, change the sound settings:

| App | What to change |
|---|---|
| Android TV, **Pley (native)** on Samsung | In Pley's **Settings → Audio**, set the format, like **DTS**, to **Off** |
| **Pley** on Samsung | In Pley's **Settings → Audio**, turn off **Pass through DTS** and **Pass through Dolby TrueHD** |
| LG | If you turned on **Settings → Playback → Dolby Vision FEL and TrueHD**, turn it off |
| Roku, Kodi | Check Roku's or Kodi's own audio settings |

If only converted videos are silent in **Pley** on an older Samsung TV, turn off
**Surround sound in converted videos** there too.

## Subtitles are missing

If the player only offers **Find subtitles**, look for some online or
[add a file of your own](../watch/subtitles-and-audio.md).

If you know the video has subtitles, an administrator can have Pley read it again:

1. Wait until the library's scan is done.
2. In **Settings → Libraries**, open the library's **More actions** and choose
   **Force full rescan**. It can take a while.
3. If they're still missing, search **Settings → Troubleshooting → Log** for
   `could not probe`. It names the files Pley can't read.

If it says **Subtitle search isn't set up on this server**, an administrator can
add an **OpenSubtitles API key** in **Settings → Metadata**.

## Video stutters or keeps buffering

1. In the player, set **Quality** to **Automatic** or a lower one.
2. If your TV is on a cable, try 5 GHz Wi-Fi. The network port of many TVs is too
   slow for some 4K movies.
3. On Android TV, turn off **Settings → Playback → Tunneled playback** if you
   turned it on.

If it still stutters, open
[Playback details](../watch/playback.md#see-how-a-video-plays) while the video
plays. A **Speed** below 1.0× means that the server converts it too slowly.
[Speed it up](#transcoding-uses-the-processor-or-is-too-slow).

If only motion is jerky on Android TV, set **Settings → Playback → Match the
refresh rate** to **Always**.

## A movie or episode won't play

| Message | What to do |
|---|---|
| **The server is already running its maximum of 4 transcodes** | Wait for someone to finish, or [raise the limit](../server/transcoding.md#limit-how-much-pley-converts) |
| **Video transcoding is off on this server…** | Try another app, or turn on **Settings → Transcoder → Allow video transcoding** |
| **The transcoder isn't running: try again in a moment** | Wait a minute. If it stays, check **Settings → Troubleshooting → Health** |
| **This file can't be read: it may be damaged or incomplete** or **This title's file can't be played** | Play the file on a computer. If it fails there too, get another copy |
| **This video can't be played in your browser.** or **…on this device.** | Choose a lower **Quality**, or [another app](../apps.md) |
| **This browser can't play Pley's streams.** or **Media Source Extensions are turned off.** | In Firefox, open `about:config` and turn on `media.mediasource.enabled` and `media.mediasource.mp4.enabled` |
| **Message status unknown.** (LG) | [Update Pley on the TV](../apps/lg.md#update-pley) |
| **GStreamer is missing.** (Linux) | [Install its plugins](../apps/desktop.md#if-it-doesnt-work) |

For any other message, administrators can open **Settings → Troubleshooting →
Recent plays** to see why.

## The screen goes black when a video starts

A second or two of black is the TV changing its refresh rate. To stop it on Android
TV, set **Settings → Playback → Match the refresh rate** to **Off**.

## Colors look washed out, green or purple

1. In the player, choose a **Quality** below **Original**. If the colors are then
   right, keep it for this video.
2. If they're still wrong, set **Settings → Transcoder → HDR tone mapping** to
   **Automatic**.
3. If that page says **No tone mapper works here**, or only Dolby Vision looks
   wrong, [add what's missing](../server/transcoding.md#hdr-to-sdr).

## It says Transcoding instead of Direct play

**Playback details** says why:

| Reason | What to do |
|---|---|
| **HEVC video not supported.** | [Use an app](../apps.md) instead of the browser. Apps play more formats |
| **PGS subtitles burned in.** | Choose text subtitles, or none |
| **Lower quality picked.** | Set **Quality** to **Original** |
| **File not analyzed yet.** | Wait until the library's scan is done |

On Android, Samsung and LG, **Quality → Play original** tries the original file
again.

**Direct stream** is fine, because you get the original picture. If it says **DTS
audio not supported**, you can
[send surround sound to a receiver](../watch/subtitles-and-audio.md#surround-sound).

## Transcoding uses the processor, or is too slow

In **Settings → Troubleshooting → Health**, look at **Video conversion**. If you
don't see it, open **Fine**.

| It says | What to do |
|---|---|
| **No graphics card found: the processor converts video.** | [Set up your graphics card](../server/transcoding.md#set-up-your-graphics-card) |
| **On the processor, as chosen.** | In **Settings → Transcoder**, set **Hardware acceleration** to **Automatic** |
| **On the graphics card**, but the processor is busy | [Check that it's used](../server/transcoding.md#check-that-its-used) |

If the server has no graphics card that can help,
[limit how much it converts](../server/transcoding.md#limit-how-much-pley-converts).

## Skip Credits comes before the end

1. [Update the server](../install/updating.md).
2. Open the show's **More actions** and choose **Find intro and credits**.
3. If it still comes early, turn off **Use TheIntroDB** in **Settings →
   Metadata**, save, and do step 2 again.

## Samsung TVs from before 2020 jump back after a skip

1. Update the server and **Pley** on the TV.
2. If it still happens, connect to the server's home address, like `192.168.1.10`,
   instead of your domain.

If that works, your reverse proxy is the cause. It has to
[keep the capitals in header names](../server/reverse-proxy.md#what-pley-needs-from-a-proxy),
which HAProxy and Envoy don't.
