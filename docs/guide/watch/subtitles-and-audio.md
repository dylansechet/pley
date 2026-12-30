# Subtitles and audio

Choose your languages once, and Pley picks the right tracks for you.

## Set your languages

| App | Where to find it |
|---|---|
| Browser, desktop app | **Account → Language → Audio and subtitles** |
| Android phone | **Me → Audio and subtitles** |
| Android TV, Samsung, LG, Roku | **Settings → Profile** |
| Kodi | Your picture at the top of Pley's menu **→ Audio and subtitles** |

Set **Audio language**, then choose when **Subtitles** come on:

| Choice | What you get |
|---|---|
| **Off** | None, until you turn them on |
| **Only for foreign dialogue** | Subtitles for signs and foreign lines only. This is the default |
| **When the audio is in another language** | Subtitles when the sound isn't in your subtitle language |
| **Always** | Subtitles in your language whenever there are some |

For the last two, also choose a **Subtitle language**. Your choices apply on every
device.

## Change tracks while you watch

Open **Subtitles** or **Audio** in the player. In a browser or the desktop app,
they're in **Playback settings**, the button with two sliders. On a Roku,
<kbd>*</kbd> opens **Subtitles**.

Pley remembers your pick for that movie, or for the whole show.

## Change how subtitles look

Choose the size, font, background and position:

| App | Where to find it |
|---|---|
| Browser, desktop app | **Playback settings → Subtitle style**, while subtitles are on |
| iPhone, in full screen | The iPhone's own **Settings → Accessibility → Subtitles & Captioning → Style** |
| Android phone | **Me → Settings → Subtitle style** |
| Android TV, Samsung, LG | **Settings → Subtitles and display** |
| Roku | The Roku's own **Settings → Accessibility → Captions style** |
| Kodi | Kodi's own subtitle settings |

Subtitles made of pictures, as on Blu-ray discs and DVDs, keep their own look.

## Fix subtitles that are early or late

| App | Where to find it |
|---|---|
| Browser, desktop app | **Playback settings → Subtitles → Timing** |
| Android, Samsung, LG | **Subtitles → Sync** |
| Roku | **Subtitles → Subtitle sync** |
| Kodi | Kodi's own subtitle offset |

The device remembers it for that video.

## Find missing subtitles

1. Open **Subtitles** in the player (**Playback settings → Subtitles** in a browser
   or the desktop app) and choose **Find subtitles**. In Kodi, choose **Subtitles
   → Download**, then **pley**.
2. Change the language if you need to. Android, LG and Kodi look only in your
   subtitle language.
3. Choose a result. One marked **Made for this file** fits the timing.

![The Subtitles menu in the web player](../../images/guide/subtitles-menu.webp)

Everyone who can open the title can use them too.

If **Find subtitles…** is missing or isn't set up, ask the person who runs your
server to [add an OpenSubtitles key](../libraries/metadata.md#subtitles-and-intro-times-from-the-web). **Pley (native)** on
Samsung can't search, but shows what you found in another app.

## Add a subtitle file

1. Play the video in the web or desktop app.
2. Open **Playback settings → Subtitles → Add subtitle file**.
3. Choose an `.srt`, `.vtt`, `.ass` or `.ssa` file.
4. Choose its language, then **Add**.

If you run the server, you can also put subtitle files
[beside the video](../libraries/naming.md#subtitles).

## Fix audio that is out of sync

On Android TV, open **Audio** in the player and change **Audio delay**. On an
Android phone, **Audio** is under **Playback settings**. It lasts until the title
ends. In Kodi, use Kodi's own audio offset. The other apps don't have this.

## Surround sound

Use a TV app or Kodi, connected to a soundbar or receiver. Browsers and the desktop
app play converted sound in stereo.

| App | What to set |
|---|---|
| Android TV, **Pley (native)** on Samsung | Leave each format in **Settings → Audio** on **Auto** |
| **Pley** on Samsung | Leave **Pass through Dolby TrueHD** and **Pass through DTS** off |
| LG | Nothing. With webOS 23, 24 and 26, converted sound is stereo |
| Roku, Kodi | The Roku's or Kodi's own audio settings |

On a Samsung or LG TV, don't set the TV's digital sound output to PCM.

## If it doesn't work

- **You can't move or restyle the subtitles.** They're made of pictures. Choose
  another subtitle track.
- **The file has subtitles that Pley doesn't show.** Wait for the library's scan to
  end, then
  [check the other causes](../troubleshooting/playback.md#subtitles-are-missing).
- **There's no sound on a TV or receiver.** Choose another audio track. If that
  doesn't help, [try these fixes](../troubleshooting/playback.md#no-sound).
- **Pley converts the video when you turn subtitles on.** The server has to draw
  them into the picture. Choose a text track, like SRT.
