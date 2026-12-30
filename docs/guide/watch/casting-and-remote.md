# Play on a TV from your phone

Pick something on your phone or computer, play it on the TV, and use your phone as
the remote.

This works with every TV that has [the Pley app](../apps.md). A Chromecast or an
Apple TV works only in the server's own home, once the person who runs it
[turns it on](#turn-on-google-cast-and-airplay).

## Send something to the TV

1. On the TV, open Pley and choose your profile.
2. On your phone or computer, open what you want to watch.
3. Choose **Play on…**, then the TV. On an Android phone, it's the cast icon beside
   **Play**. For a channel, it's **Watch on**.

   ![The Play on… menu on a movie's page](../../images/guide/play-on.webp)

You can send movies, shows, music, playlists and channels, but no audiobooks or
collections. You send from a browser, the desktop app or an Android phone.

If someone else in your home is using Pley on that TV, it switches to your profile
first. If you have a PIN, you type it on your phone.

## Use your phone as a remote

The remote button is at the top of **Home** on an Android phone, and at the top of
every page in a browser or the desktop app. It shows while Pley is open on another
of your devices, even if you started the video there.

![The remote button on Home, and the remote](../../images/guide/phones-remote.webp)

Use it to pause, skip, stop, go to the next episode or channel, and change
**Audio**, **Subtitles** and **Quality**.

## Play on a Chromecast or Apple TV

Once they're turned on, these show under **Play on…** too. They play movies,
channels and one episode at a time. Music doesn't work.

- Choose the audio and subtitles before you send a movie. You can't change them
  while it plays.
- You can close Pley on your phone, and the TV keeps playing.
- If the TV shows a code, type it in Pley. You only do this once.

The picture is up to 4K HDR on Chromecast Ultra, Chromecast with Google TV (4K),
Google TV Streamer and Apple TV 4K. TVs with Google TV or Android TV get 4K without
HDR, and the rest get 1080p. The sound is stereo, or 5.1 on an Apple TV.

## Turn on Google Cast and AirPlay

You need to be an administrator, and the server has to be on the same network as
the TV.

1. If Pley runs in Docker, use the [host network](../install/docker.md#network)
   and remove `PLEY_NO_DISCOVERY` from `compose.yaml`. On Unraid, set **Network
   Type** to **Host** or **br0**.
2. In **Settings → Network**, check that **Found by the Pley apps** is on, and
   that **Listen on** isn't **Only this computer**.
3. Turn on **Cast to Google Cast and AirPlay devices**.
4. If the server has a firewall, allow TCP port 7539 and every UDP port, from your
   home network only.

Everyone in your [home](../server/people.md#profile-or-account) can use them.
Friends you invited can't.

## If it doesn't work

- **Play on… isn't there.** Open Pley on the TV and choose a profile. If a video
  is playing on your phone, go back to the title's page.
- **Your Roku isn't listed.** On the Roku, open **Settings → Server → Switch
  server**, choose **Enter an address** and type the server's home address, like
  `192.168.1.10`. Casting to a Roku doesn't work through an `https://` address.
- **Your Chromecast or Apple TV isn't listed.** If you were invited from another
  home, you can't use them. Otherwise, ask the person who runs your server to go
  through [the steps](#turn-on-google-cast-and-airplay).
- **"… didn't play it".** The server's firewall may block the TV. Check step 4.
- **"… didn't answer".** Open Pley on the TV again.
