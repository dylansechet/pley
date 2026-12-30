# Pley on an LG TV

Install Pley from your computer on an LG TV from 2018 or newer (webOS 4.0), then
sign in with your phone.

> [!IMPORTANT]
> [Extend developer mode](#keep-pley-from-expiring) at least every five weeks, or
> the TV deletes Pley.

You need:

- A Windows, Mac or Linux computer on the same network as the TV.
- A free LG developer account, from
  [webostv.developer.lge.com](https://webostv.developer.lge.com).
- The LG file from the [download page](https://pley.media/download#lg).

## Turn on developer mode

1. On the TV, open **LG Apps** (**LG Content Store** on older TVs) and install
   **Developer Mode**.
2. Open it and sign in with your LG developer account.
3. Turn on **Dev Mode Status**. The TV restarts.
4. Open **Developer Mode** again and turn on **Key Server**.
5. Write down the address and passphrase on the screen.

## Install

1. On your computer, install
   [webOS Dev Manager](https://github.com/webosbrew/dev-manager-desktop/releases/latest),
   a free installer made by neither Pley nor LG. On Windows, take the file that ends
   in `x64_en-US.msi`. On a Mac, take the `.dmg`.
2. Open it and add your TV. Keep **Use Developer Mode**, then choose **Next** and
   **Skip**.
3. Type the TV's address in **Address** and the passphrase beside **Dev Mode**, and
   choose **Finish**.
4. Under **Apps**, choose **Install** and pick Pley's file.

### Keep Pley from expiring

Developer mode lasts 1,000 hours, almost six weeks. Before it ends, choose
**EXTEND** in **Developer Mode** on the TV, or **Info → Renew session** in webOS Dev
Manager.

It ends early if you sign in to **Developer Mode** on another TV with the same
account, or restart the TV ten times without a network.

### Update Pley

Install the newer file the same way. You stay signed in.

### Use LG's own tools

<details>
<summary>Install Pley from a terminal</summary>

1. Install [Node.js](https://nodejs.org) 20 or newer.
2. Put Pley's file in your Downloads folder and rename it `pley.ipk`. If your
   computer hides the `.ipk` ending, type only `pley`.
3. In a terminal (Command Prompt on Windows), install LG's tools. If macOS or Linux
   refuses, put `sudo` in front.

   ```sh
   npm install -g @webos-tools/cli
   ```

4. Add the TV, with its address instead of `192.168.1.30`:

   ```sh
   ares-setup-device --add tv -i "host=192.168.1.30" -i "port=9922" -i "username=prisoner"
   ```

5. Get the TV's key. It asks for the passphrase:

   ```sh
   ares-novacom --device tv --getkey
   ```

6. Install Pley:

   ```sh
   cd Downloads
   ares-install -d tv pley.ipk
   ```

To update, do steps 2 and 6 again.

</details>

## Sign in

1. Open Pley and pick your server. If it isn't listed, choose **Enter an address**
   and type [the server's address](../quick-start.md#find-the-servers-address),
   like `192.168.1.10` or `https://media.example.com`.
2. Scan the code on the TV with your phone, and sign in there.
3. Check that the code matches your TV, then choose **Continue** and **Allow**.

![Home on an LG TV](../../images/guide/lg-home.webp)

You can [switch servers or sign out](../watch/your-account.md#switch-servers-or-sign-out)
in **Settings**.

## Use the remote

The Magic Remote's pointer and wheel work everywhere. Press Left at the edge of a page
for the menu. Hold OK on a title to mark it as watched, add it to a list and more.

| Button | In a video |
|---|---|
| OK | Shows the controls |
| Left, Right | 10 seconds back or forward. Hold to go faster |
| ◀◀, ▶▶ | 30 seconds back or forward |

In Live TV, Up and Down change channel, and OK lists them.

When you plug in a USB drive, **USB drive** in the menu plays its videos.

## Try Dolby Vision FEL and TrueHD

This experiment plays the full Dolby Vision of 4K Blu-ray copies, and sends TrueHD
to a receiver on eARC.

1. Turn on **Settings → Playback → Dolby Vision FEL and TrueHD**, if your TV has it.
2. For TrueHD, set the TV's **Digital Sound Output** to **Pass Through** and turn
   off **WOW Orchestra**.

It needs **Original** quality and normal speed.

## Limits

The LG app has no downloads. With webOS 23, 24 and 26, sound that the server
converts reaches a soundbar or receiver in stereo. Some older TVs forget your
sign-in when they restart.

## If it doesn't work

- **Pley is gone from the TV.** Turn on developer mode again, then install Pley with
  the new passphrase.
- **The computer can't connect to the TV.** Turn on **Key Server**, and type the
  passphrase with its capitals.
- **Pley stays on its opening picture.** Install the newest file.
