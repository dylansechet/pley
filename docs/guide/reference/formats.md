# Supported formats

Pley reads nearly every video and audio format, and converts only what your device
can't play. To see what happened to a video, open
[Playback details](../watch/playback.md#see-how-a-video-plays) in the player.

## Files Pley finds

| Kind | File names that end in |
|---|---|
| Video | `.mkv` `.mp4` `.m4v` `.mov` `.webm` `.avi` `.divx` `.ts` `.m2ts` `.mts` `.mpg` `.mpeg` `.wmv` `.asf` `.flv` `.f4v` `.rmvb` `.ogv` `.3gp` |
| Music and audiobooks | `.flac` `.mp3` `.m4a` `.m4b` `.aac` `.ogg` `.oga` `.opus` `.wav` `.aiff` `.aif` `.wma` `.ape` `.wv` `.mka` `.dsf` |
| Subtitles | `.srt` `.ass` `.ssa` `.vtt` `.sup` `.smi` `.sub` (MicroDVD only) |
| Pictures | `.jpg` `.jpeg` `.png` `.webp` `.tbn` |
| Details | `.nfo` |
| Web addresses | [`.strm`](#play-videos-from-web-addresses-strm), once you turn it on |

Pley doesn't read disc images (`.iso`) or a DVD's `.vob` files.

In the web app, you can also add subtitles (`.srt`, `.vtt`, `.ass` or `.ssa`, up
to 2 MB) and artwork (JPEG, PNG, WebP or GIF, up to 25 MB).

## Video each app plays

| App | H.264 | HEVC | VP9 | AV1 |
|---|---|---|---|---|
| Web and desktop | Yes | If the browser does | If the browser does | If the browser does |
| Android | Yes | If the device does | If the device does | If the device does |
| Samsung TV | To 4K | To 4K; 8K on 8K TVs from 2019 | To 4K | On TVs from 2020 |
| LG TV | To 4K | To 4K; 8K on 8K TVs | To 4K from webOS 5; 1080p on webOS 4 | From webOS 5 |
| Roku | Yes | If the Roku does | If the Roku does | If the Roku does |
| Kodi | Yes | Yes | Yes | Yes |

- 4K plays only on a 4K TV or device. Others get 1080p or less.
- **10-bit H.264**, common in anime, plays in Kodi. Most other devices get it
  converted.
- **MPEG-2** plays on Samsung and LG TVs, in Kodi, and on some Android devices.
  **MPEG-4** (DivX and Xvid) plays on Samsung and LG TVs and in Kodi.
- **VC-1 and WMV** play in Kodi. Other apps get them converted.

## HDR each app shows

| App | HDR10 and HLG | HDR10+ | Dolby Vision |
|---|---|---|---|
| Web and desktop | If the browser plays 10-bit video and the screen shows HDR. Chrome and Edge on a computer do it on any screen | Plays as HDR10 | If the browser does |
| Android | If the screen does | If the screen and device do | If the screen and device do |
| Samsung TV | On HDR TVs | On HDR TVs | No. Plays as HDR10 or converted |
| LG TV | On HDR TVs | Plays as HDR10 | Profiles 5 and 8, on Dolby Vision TVs |
| Roku | If the TV does | If the TV does | Profiles 5 and 8, if the TV does |
| Kodi | Yes | Yes | If the device and screen do |

Everywhere else, the server converts HDR to standard colors, or to a kind of HDR
that the device shows.

**Dolby Vision profile 7**, from Blu-ray discs, plays in full on NVIDIA SHIELD and
in Kodi on CoreELEC, and on some LG TVs with [an experiment](../apps/lg.md#try-dolby-vision-fel-and-truehd). Other
Dolby Vision devices get profile 8.1, without the extra layer.

## Sound each app plays

AAC, MP3, Opus, Vorbis, FLAC and PCM play on nearly every device. For surround
sound, find your app:

| App | Dolby Digital and Digital Plus | Dolby TrueHD | DTS |
|---|---|---|---|
| Web and desktop | If the browser does | No | No |
| Android | If the device or receiver does | If the device or receiver does | If the device or receiver does |
| Samsung TV | Yes | No | No |
| LG TV | Yes | On some TVs, with [an experiment](../apps/lg.md#try-dolby-vision-fel-and-truehd) | On webOS 4. On some newer TVs, if the receiver does |
| Roku | If the Roku or receiver does | No | If the receiver does |
| Kodi | Yes | Yes | Yes |

- Samsung and LG TVs send Dolby sound to a receiver unless the TV's own digital
  sound output is set to PCM.
- Samsung TVs also play AC-4.
- Roku plays AAC in stereo only.
- APE, DSD and WMA music is converted everywhere but in Kodi.

## Subtitles each app shows

| Subtitles | How they show |
|---|---|
| SRT, ASS, SSA, WebVTT, PGS, in the video or beside it | In every app |
| MicroDVD and SAMI files, MP4 text in the video | In every app |
| VobSub and DVB, in the video | In every app but Roku, and in Kodi only when the file plays as it is. Otherwise the server puts them in the picture, which converts the video |

The web, desktop, Samsung, LG and Roku apps show ASS and SSA subtitles in their
own style, without the file's fonts, colors and positions.

## Containers each app plays

A video in another container is repackaged as it plays, which keeps the picture
as it is.

| App | Plays without repackaging |
|---|---|
| Web browser | MP4, M4V, MOV and WebM. MKV in Chrome, Edge and other browsers built on Chromium |
| Desktop app | The same as Edge on Windows. On macOS and Linux, it depends on the system |
| Android, Android TV and Fire TV | MKV, MP4, M4V, MOV, WebM, TS, AVI, FLV, MPG, 3GP |
| Samsung TV | MKV, MP4, M4V, MOV, WebM, TS, M2TS, AVI, MPG |
| LG TV | MKV, MP4, M4V, MOV, TS, M2TS, AVI, MPG |
| Roku | MKV, MP4, M4V, MOV, and WebM where the Roku plays VP9 or AV1 |
| Kodi | MKV, MP4, M4V, MOV, WebM, TS, M2TS, AVI, MPG, WMV, ASF, FLV, OGV |

If your browser converts most of your videos, try Chrome or Edge.

## What the server converts to

Video becomes H.264, or HEVC when it keeps its HDR. Sound becomes Dolby Digital
Plus 5.1, Dolby Digital 5.1 or AAC, whichever the device takes. A browser gets
stereo AAC.

HDR is kept on an HDR screen whose device plays 10-bit HEVC. You get standard
colors in a browser, when subtitles are put in the picture, and when the server's
[graphics card](../server/transcoding.md#hdr-to-sdr) can't make 10-bit HEVC.

## Play videos from web addresses (.strm)

A `.strm` file is a text file with the address of a video, for a movie or TV
library.

1. In **Settings → Server → Library scanning**, turn on **.strm files** and save.
2. Name each file like a movie or an episode, and put the address in it:

   ```text title="Orbit (2024).strm"
   https://media.example.com/orbit.mkv
   ```

The address has to start with `http://` or `https://` and lead to a media file. The
full path of a video on the server works too. Playlists (`.m3u8`), network paths
like `\\nas\movies` and relative paths don't.

If the site needs headers, put them after the address:
`https://media.example.com/orbit.mkv|User-Agent=VLC&Referer=https://example.com/`.

Pley reads a video's length, sound and subtitles when someone first opens it. To
have them after each scan, turn on **Preload media info from .strm files**. These
videos have no seek previews or intro detection.

If you turn **.strm files** off, their titles leave Pley.
