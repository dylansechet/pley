# Playback and quality

Skip the intro, change the speed, and get the best picture your connection allows.

## Skip the intro and the credits

Choose **Skip Intro** or **Skip Credits** when it appears. Pley never skips by
itself.

![The Skip Intro button on an LG TV](../../images/guide/tv-skip-intro.webp)

A new episode may not have the buttons until the server has checked it. Few movies
have them.

## Play the next episode

**Up next** starts the next episode after 10 seconds. Choose **Play now** to
skip the wait, or **Cancel** (the X in a browser or the desktop app) to stay.

To stop this for good on Android, Samsung, LG or Roku, turn off **Settings →
Playback → Play the next episode by itself**. In other apps, cancel each time.

## Change the speed

| App | How |
|---|---|
| Browser, desktop app, Android phone | **Playback settings** (the sliders) **→ Speed** |
| Android TV, LG | **Speed** in the player |
| Kodi | Turn on Kodi's **Settings → Player → Videos → Sync playback to display**, then use Kodi's player |
| Samsung, Roku | Not available |

The next title starts at normal speed again.

## Pick up where you stopped

Choose **Resume** on any device with your profile, or **From start** to begin
again.

To find a scene, move along the seek bar and look at the pictures. Some videos also
have **Chapters**.

## Choose the quality

| Quality | When to use it |
|---|---|
| **Automatic** | Leave it here. You get the original, or less when your connection can't keep up |
| **Original** | The picture is blurry and your connection is fast |
| A lower one, like **4 Mbps 720p** | The video keeps stopping, or you want to save mobile data |

![The Quality menu on Android TV](../../images/guide/tv-quality.webp)

While you watch, open **Quality** in the player. In a browser or the desktop app,
it's in **Playback settings**. Your choice also applies to the next titles.

An Android phone keeps one quality for Wi-Fi and one for mobile data, in **Me →
Settings**. In Kodi, set it in the add-on's **Settings → Playback → Quality**.

When **Automatic** lowers the picture, Pley tells you. It goes back up after a few
minutes without trouble.

## Choose a version

When a movie or an episode has several files, like a 4K and a 1080p copy, choose one
under **Version** on its page. On most TVs, that's in **Audio and subtitles**. Pley
remembers your choice on all your devices.

If a device can't play your version, or its screen is smaller, you get another copy
of the same edition.

Kodi has no **Version** menu and follows what you chose in another app. If you run
the server, you can
[choose what everyone else gets](../libraries/metadata.md#set-the-default-version).

## See how a video plays

**Playback details** tells you whether you're watching the original, and why if
you aren't.

- **Browser, desktop app and Android phone:** open **Playback settings → Playback details**.
- **Android TV, Samsung, LG and Roku:** choose **Info** in the player.
- **Kodi:** use Kodi's own codec information.

![Playback details in the web player](../../images/guide/playback-details.webp)

### Direct play, direct stream and transcoding

| What it says | What you get |
|---|---|
| **Direct play** | The original file |
| **Direct stream** | The original picture. Only the kind of file or the sound changes. The Dashboard calls it **Remux** |
| **Transcoding** | A picture the server converts while you watch, often smaller |

The server converts a video when:

- your device can't play its [format](../reference/formats.md)
- you chose a lower quality
- the subtitles have to be drawn into the picture

In a browser or the desktop app, converted videos lose HDR and surround sound.

While the server converts, the details show its **Speed**. Below `1.0×` it can't
keep up, and the video stops to load. Choose a lower quality or, if it's your
server, [use its graphics card](../server/transcoding.md).

## If it doesn't work

- **It says Transcoding, and you expected Direct play.**
  [Find out why](../troubleshooting/playback.md#it-says-transcoding-instead-of-direct-play).
- **The app gave up on the original.** On Android, Samsung and LG, **Play original**
  in **Quality** tries it again.
- **Original is the only quality.** The person who runs your server has turned off
  converting.
