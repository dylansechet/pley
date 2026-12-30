# Pley on Roku

Install Pley on a Roku player or Roku TV from your computer, then sign in with your
phone.

You need Roku OS 15 or newer (**Settings → System → About** shows it), and a computer
on the same network as the Roku.

## Turn on developer mode

1. On the Roku's remote, press Home three times, Up twice, then Right, Left, Right,
   Left, Right.
2. Write down the address on the screen, like `192.168.1.30`.
3. Turn on the installer and accept Roku's terms.
4. Choose a password and write it down. The Roku restarts.

## Install

1. On your computer, get the Roku file from the
   [download page](https://pley.media/download#roku). Don't unzip it.
2. Open the Roku's address in a browser, like `http://192.168.1.30`.
3. Sign in as `rokudev` with the password you chose.
4. Choose **Upload** and pick the file. If you're asked, choose zip.
5. Install it. Pley opens, and stays at the bottom of the Roku's Home screen.

A Roku has room for one app installed this way, so Pley replaces any other.

### Update Pley

Install the newer file the same way.

## Sign in

1. Open Pley and pick your server. If it isn't listed, choose **Enter an address**
   and type [the server's address](../quick-start.md#find-the-servers-address),
   like `192.168.1.10` or `https://media.example.com`.
2. Scan the code on the TV with your phone, and sign in there.
3. Check that the code matches your TV, then choose **Continue** and **Allow**.

![Pley's sign-in on a Roku](../../images/guide/roku-sign-in.webp)

You can [switch servers or sign out](../watch/your-account.md#switch-servers-or-sign-out)
in **Settings**.

## Use the remote

Press Left at the edge of a page for the menu.

| Button | On a title | In a video |
|---|---|---|
| OK | Opens it | Shows the controls |
| Play | Plays it | Pauses or plays |
| <kbd>*</kbd> | Marks it as watched, adds it to a list | Opens the subtitles |
| Left, Right | Moves | 10 seconds back or forward |
| Rewind, Fast forward | | 30 seconds back or forward |

After Left or Right in a video, press OK to jump there, or wait 5 seconds.

In Live TV, Up and Down change channel, and Left lists them.

## Limits

The Roku app has no audiobooks, downloads or playback speed. Subtitles use the
Roku's own caption style, in its **Settings → Accessibility**.

## If it doesn't work

- **The browser can't open the Roku's address.** Join the same network, and type
  `http://` in front.
- **The Roku refuses the password.** Use the one you chose on the developer screen,
  capitals included. It isn't your Roku account's.
- **The install shows an error.** Delete Pley on that page and try again.
- **Your phone can't control the Roku.** In **Settings → Server → Switch server** on
  the Roku, choose **Enter an address** and type the server's home address, like
  `192.168.1.10`.
