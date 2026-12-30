# Pley on a Samsung TV

Install Pley from your computer on a Samsung TV from 2018 or newer, then sign in
with your phone.

You need:

- A Windows, Mac or Linux computer on the same network as the TV.
- A free Samsung account.
- The Samsung file from the [download page](https://pley.media/download#samsung). If you
  aren't sure, take **Most TVs**.

## Turn on developer mode

1. On your computer, get
   [Apps2Samsung](https://github.com/Apps2Samsung/Apps2Samsung/releases/latest), a
   free installer made by neither Pley nor Samsung. On Windows, take the `.msi`
   file. On a Mac, take the one ending in `macos-arm64.dmg`, or `macos-x64.dmg` if it
   has an Intel processor.
2. Open it and choose **Fix Developer Mode** on your TV's card. It shows an address
   to type on the TV.
3. On the TV, open **Apps**, then **App Settings** at the bottom if it's there.
4. Press `12345` on the remote. If it has no number buttons, press **123** first.
5. Set **Developer mode** to **On**, type the address and choose **OK**.
6. Hold the remote's power button until the TV restarts and shows its logo.

## Install

1. In Apps2Samsung, pick your TV.
2. On the **Install** tab, choose **Install a file…** and pick Pley's file.
3. Sign in to your Samsung account if it asks.

### Update Pley

Install the newer file the same way, from the same computer. You stay signed in.

### Use Samsung's own tools

<details>
<summary>Install Pley from a terminal</summary>

1. Turn on developer mode with
   [your computer's address](../quick-start.md#find-the-servers-address).
2. Install the [Tizen SDK](https://download.tizen.org/sdk/Installer/tizen-sdk_10.0/):
   take the `web-ide` file for your system.
3. In its **Package Manager**, on the **Extension SDK** tab, add **Samsung
   Certificate Extension**.
4. Put Pley's file in your Downloads folder and rename it `pley.wgt`. If your
   computer hides the `.wgt` ending, type only `pley`.
5. Tell Command Prompt on Windows where the SDK is:

   ```bat
   set "PATH=C:\tizen-studio\tools;C:\tizen-studio\tools\ide\bin;%PATH%"
   ```

   Or the terminal on macOS or Linux:

   ```sh
   export PATH="$HOME/tizen-studio/tools:$HOME/tizen-studio/tools/ide/bin:$PATH"
   ```

6. Connect to the TV, with its address instead of `192.168.1.30`:

   ```sh
   cd Downloads
   sdb connect 192.168.1.30
   sdb devices
   ```

   The TV's line ends with its name, like `QN55S90C`.
7. In the SDK's **Certificate Manager**, make a **Samsung** profile for **TV** named
   `pley`, [as Samsung shows](https://developer.samsung.com/smarttv/develop/getting-started/setting-up-sdk/creating-certificates.html).
   Choose the privilege **Public** and add your TV. Keep the author certificate and
   its password: updates need them.
8. Install Pley, with your TV's name instead of `QN55S90C`:

   ```sh
   tizen install-permit -t QN55S90C
   tizen package -t wgt -s pley -- pley.wgt
   tizen install -n pley.wgt -t QN55S90C -- .
   ```

To update Pley, do steps 4 to 6 again, then the last two commands. For **Pley
(native)**, write `tpk` instead of `wgt` everywhere.

</details>

## Sign in

1. Open Pley and pick your server. If it isn't listed, choose **Enter an address**
   and type [the server's address](../quick-start.md#find-the-servers-address),
   like `192.168.1.10` or `https://media.example.com`.
2. Scan the code on the TV with your phone, and sign in there.
3. Check that the code matches your TV, then choose **Continue** and **Allow**.

![Home on a Samsung TV](../../images/guide/samsung-home.webp)

You can [switch servers or sign out](../watch/your-account.md#switch-servers-or-sign-out)
in **Settings**.

## Use the remote

Press Left at the edge of a page for the menu. Hold OK on a title to mark it as
watched, add it to a list and more.

| Button | In a video |
|---|---|
| OK | Pauses or plays |
| Up, Down | Shows the controls |
| Left, Right | 10 seconds back or forward. Hold to go faster |
| ◀◀, ▶▶ | 30 seconds back or forward |

In **Pley (native)**, OK shows the controls. After Left or Right, press OK to jump
there, or wait 5 seconds.

In Live TV, Up and Down change channel.

## Choose between the two apps

- **Pley**, from **Most TVs**, finds subtitles online and works with Voice Guide.
- **Pley (native)**, from **Tizen 9**, plays videos from a USB drive. It needs a TV
  from 2025, or an older one updated to Tizen 9.

A TV can have both.

## Limits

Samsung TVs don't show Dolby Vision: movies play in HDR10 or are converted. Neither
app has audiobooks, downloads or playback speed.

## If it doesn't work

- **Windows blocks Apps2Samsung.** Smart App Control is on, and turning it off can
  be permanent. Use another computer or
  [Samsung's own tools](#use-samsungs-own-tools). Apps2Samsung also runs on an
  Android phone, from its file that ends in `android.apk`.
- **Apps2Samsung doesn't find the TV.** Turn off any VPN on your computer. If the
  computer's address changed, turn on developer mode again.
- **The TV refuses an update.** Delete Pley from the TV, then install it again.
- **Videos are slow to start.** In **Pley**, turn on **Settings → Playback →
  Automatic buffer**.
- **Converted videos have no sound on a 2019 TV.** Turn off **Settings → Audio →
  Surround sound in converted videos**.
