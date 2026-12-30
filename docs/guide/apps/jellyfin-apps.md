# Use Jellyfin apps with Pley

Jellyfin is another media server, and many of its apps can open a Pley server
too. Use one on an iPhone, iPad or Apple TV, while we work on Pley's own apps for
them.

You need:

- a Pley account with a password
- your username, which comes after the `@` in **Account → Profile and Security** in
  Pley's web app
- the server's address, like `https://media.example.com`

## Choose an app

Get it from its own website or your device's app store.

| Device | App | Tested with Pley |
|---|---|---|
| iPhone, iPad | Infuse or Streamyfin | Partly |
| Apple TV | Infuse | Partly |
| Android phone | Findroid | Yes |
| Android TV | Jellyfin for Android TV | Yes |
| Windows | Plezy | Yes |
| Kodi 21 | JellyCon | Yes |

On an iPhone or iPad you can also [use Safari](web.md#on-an-iphone-or-ipad).

## Sign in

1. In the app, add a Jellyfin server.
2. Type your Pley server's address in full. At home it looks like
   `http://192.168.1.10:7539`.
3. Sign in with your Pley username and password.

To sign the app out later, open **Account → Profile and Security → Tokens for
other apps** in Pley's web app and choose **Revoke** beside its name.

### With two-step sign-in

These apps have nowhere to type the code. If yours takes an API key or a token
instead, make one in Pley:

1. In Pley's web app, open **Account → Profile and Security → Tokens for other
   apps** and choose **New token**.
2. Type the app's name, and leave **Watch** as the only thing it may do.
3. If you use the app only at home, tick **This computer and home network**.
4. Choose **Make token** and copy the token. Pley shows it once.
5. Paste it where the app asks for an API key.

If the app takes only a password, use Pley's web app.

## What works

- Movies, shows, music, collections, playlists and search
- Subtitles, chapters, and skipping intros and credits
- Your languages, your place in each title and what you've watched, shared with
  Pley's own apps
- The [version](../watch/playback.md#choose-a-version) you picked in Pley
- Favorites, which are My List in Pley
- Finding subtitles online, if the person who runs your server
  [set it up](../libraries/metadata.md#subtitles-and-intro-times-from-the-web)

Live TV, audiobooks, lyrics and SyncPlay don't work, and neither does Quick
Connect, Jellyfin's sign-in with a code.

## If it doesn't work

- **The app finds no server.** Type `http://` or `https://` in front of the
  address, and at home `:7539` after it.
- **It still finds none, but a browser opens Pley.** Ask the person who runs your
  server to turn on **Settings → Network → Jellyfin-compatible API**.
- **The name or password is refused.** Try them in Pley's web app. If it asks for a
  code there, [use a token](#with-two-step-sign-in).
- **A video plays in Pley and fails in the app.** Choose a lower quality in the app.
