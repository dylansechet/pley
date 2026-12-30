# Pley on Android TV, Google TV and Fire TV

You don't need a computer. Install Pley with the TV's own remote, then sign in with
your phone.

You need Android TV or Google TV with Android 8.0 or newer, or a Fire TV with
Fire OS 7 or newer.

> [!IMPORTANT]
> On a Fire TV, check that **Settings → My Fire TV → About** says Fire OS. Some
> newer sticks, like the 4K Select, have Vega OS and can't run Pley.

## Install

We're working on getting Pley into the TV's app store. For now, you get it with
**Downloader**, a free app.

<!-- tabs -->

#### Fire TV

1. Install **Downloader** from Amazon's Appstore.
2. Open **Settings → My Fire TV → About** and select your device's name seven
   times. On some, **My Fire TV** is called **Device**.
3. Go back, open **Developer options → Install unknown apps** and turn on
   **Downloader**.
4. In Downloader, open `pley.media/download`, scroll down to **Android TV and Fire
   TV** and choose **Download**.
5. Choose **Install** when it asks.

#### Android TV and Google TV

1. Install **Downloader** from Google Play.
2. In Downloader, open `pley.media/download`, scroll down to **Android TV and Fire
   TV** and choose **Download**.
3. When the TV asks, let Downloader install unknown apps, then go back.
4. Choose **Install**.

<!-- /tabs -->

### Update Pley

Install the newer file the same way. You stay signed in.

## Sign in

1. Open Pley and pick your server. If it isn't listed, choose **Enter an address**
   and type [the server's address](../quick-start.md#find-the-servers-address),
   like `192.168.1.10` or `https://media.example.com`.
2. Scan the code on the TV with your phone, and sign in there.
3. Check that the code matches your TV, then choose **Continue** and **Allow**.

![Pley's sign-in on Android TV](../../images/guide/tv-sign-in.webp)

You can [switch servers or sign out](../watch/your-account.md#switch-servers-or-sign-out)
in **Settings**.

## Use the remote

Press Left at the edge of a page for the menu. Hold OK on a title to mark it as
watched, add it to a list and more.

| Button | In a video |
|---|---|
| OK | Shows the controls |
| Left, Right | 10 seconds back or forward. Hold to go faster |
| Rewind, Fast forward | 30 seconds back or forward |

After Left or Right, press OK to jump there, or wait 5 seconds.

In Live TV, Up and Down change channel, and OK lists them.

When you plug in a USB drive, **USB drive** in the menu plays its videos, even if
your server is off.

## Set up surround sound

With **Auto** in **Settings → Audio**, Pley sends your TV or receiver the formats
it says it plays. If yours plays one that Pley converts, set that format to
**On**.

![The choices for a sound format on Android TV](../../images/guide/tv-audio-formats.webp)

## Limits

The TV app has no downloads, and you can't manage the server from it. Google TV
Streamer, Chromecast and onn. 4K Pro don't pass on Dolby TrueHD, DTS-HD or DTS:X.

## If it doesn't work

- **Your server isn't listed.** Put the TV on the same network as the server, then
  choose **Search this network**.
- **A video has no sound.** **Info** in the player names the sound format. Set it
  to **Off** in **Settings → Audio**. AC3 is Dolby Digital there, and E-AC3 is
  Dolby Digital Plus.
