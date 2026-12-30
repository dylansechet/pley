# Get an app

Find what you watch on, and get Pley for it.

## Which app to get

| You watch on | Get |
|---|---|
| Android phone or tablet | [Pley for Android](apps/android.md) |
| iPhone or iPad | Safari. Open your server's address, then **Share → Add to Home Screen**. Or use a [Jellyfin app](apps/jellyfin-apps.md) |
| Android TV, Google TV, Fire TV | [Pley for Android TV](apps/android-tv.md) |
| Samsung TV, 2018 or newer | [Pley for Samsung TVs](apps/samsung.md) |
| LG TV, 2018 or newer | [Pley for LG TVs](apps/lg.md) |
| Roku with Roku OS 15 or newer | [Pley for Roku](apps/roku.md) |
| Apple TV | A [Jellyfin app](apps/jellyfin-apps.md) |
| Kodi 20 or newer | [Pley's add-on](apps/kodi.md) |
| Computer | [Your browser](apps/web.md) or [the desktop app](apps/desktop.md) |

Jellyfin is another media server. Many of its apps can open a Pley server too.

Pley's apps are at [pley.media/download](https://pley.media/download). We're working
on getting them into the app stores, and on TestFlight for iPhone, iPad and Apple TV.
Until then, you also need a computer on the same network for Samsung, LG and Roku. To
update an app,
[install the newer file](install/updating.md#update-the-apps) over the old one.

If your TV isn't listed, use a streaming stick or box from the list. In the server's
own home, a TV with Google Cast or AirPlay can also
[play what your phone sends it](watch/casting-and-remote.md).

## Sign in on a TV

You sign in with your phone, so you never type your password on the TV.

1. Open Pley on the TV and pick your server. If it isn't listed, choose **Enter an
   address** and type it, like `192.168.1.10` or `https://media.example.com`.
2. Scan the code on the TV with your phone, and sign in there. Your phone has to be
   on the same Wi-Fi as the TV.

   ![Pley's sign-in on a TV](../images/guide/tv-sign-in.webp)

3. Check that the code matches your TV, then choose **Continue** and **Allow**.

   ![The TV's code on a phone](../images/guide/link.webp)

You can also type the TV's code on a device that's signed in already:

- **Android phone:** **Me → Link a TV**
- **Browser or desktop app:** **Account → Profile and Security → Apps → Sign in on
  a TV**

> [!WARNING]
> Only allow a code that's on a TV in front of you. Someone who sends you one is
> trying to get into your account.
