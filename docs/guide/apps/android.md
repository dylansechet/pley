# Pley on an Android phone or tablet

Watch at home or away, and save movies for when you're offline. For a TV, stick
or box, get [Pley for Android TV](android-tv.md) instead.

You need Android 8.0 or newer and an account on a Pley server. If someone sent
you an invitation, [accept it first](../join-a-server.md).

## Install

Pley isn't on Google Play yet, so you download it yourself.

1. On the phone, open [pley.media/download](https://pley.media/download#android) and
   choose **Download** beside **Android phones and tablets**.
2. Open the file once it has downloaded.
3. If Android asks, allow your browser to install apps, then go back.
4. Tap **Install**, then open Pley.

To update Pley, download the newer file and open it. You stay signed in and keep
your downloads.

## Sign in

1. Open Pley. If Android asks, let it find devices on your network.
2. Tap your server. If it isn't listed, tap **Enter an address**, type
   [the server's address](../quick-start.md#find-the-servers-address), like
   `192.168.1.10`, and tap **Connect**.
3. Tap **Continue in browser** and sign in with your username and password.
4. If you run the server, tick **Manage the server**. You can then look after it
   from **Me → Manage server**.
5. Tap **Allow**.

## Use the player

| Gesture | What it does |
|---|---|
| Double-tap the left or right side | Goes 10 seconds back or forward |
| Drag up or down on the right half | Volume |
| Drag up or down on the left half | Brightness |
| Pinch | Zooms |
| Swipe up or down, in Live TV | Changes channel |

![The video player on an Android phone](../../images/guide/phone-player.webp)

**Lock** ignores touches until you unlock it. If you leave Pley while a video
plays, it continues in a small window.

## Do more with your phone

- [Download movies and episodes](../watch/downloads.md#download-on-an-android-phone-or-tablet)
  to watch without internet.
- [Play something on your TV](../watch/casting-and-remote.md) and control it from
  the phone.
- [Sign in on a TV](../apps.md#sign-in-on-a-tv) with **Me → Link a TV** and the
  code on its screen.

## In the car with Android Auto

Listen to your music, playlists, audiobooks and the sound of Live TV. Downloads
don't play there. Android Auto hides Pley until you allow it:

1. On the phone, open Android Auto's settings and tap **Version** ten times.
2. Open the **⋮** menu, then **Developer settings**.
3. Turn on **Unknown sources**.

With Android 15 or newer, some cars also show Pley's videos while parked.

## If it doesn't work

- **Your server isn't listed.** Join the same Wi-Fi as the server, or type its
  address.
- **The address "isn't encrypted".** Away from home, you need the server's
  `https://` address. If it's your server, [set one up](../server/remote-access.md).
- **An `https://` address is refused.** Android doesn't accept certificates you
  made yourself. [Get one it trusts](../server/reverse-proxy.md).
- **"Sign in again to manage the server".** Tap **Sign in again**, and tick
  **Manage the server** in the browser.
- **A video keeps stopping.** Tap **Quality** and choose a lower one.
