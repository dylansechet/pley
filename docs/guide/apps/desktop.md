# Pley desktop app for Windows, Mac and Linux

Get Pley in its own window on your computer, with downloads you can watch
offline.

This app plays from a Pley server. If you don't have one, start with the
[quick start](../quick-start.md). If someone sent you an invitation,
[accept it first](../join-a-server.md).

## Install

Get the file for your system from the
[download page](https://pley.media/download). On an Intel Mac, or on Windows or
Linux with an ARM processor, use [the browser](web.md) instead.

<!-- tabs -->

#### Windows

1. Run the file that ends in `setup.exe`.
2. If Windows warns you, choose **More info → Run anyway**.
3. Open **Pley** from the Start menu.

#### Mac

1. Open the `.dmg` file and drag Pley to Applications.
2. Open Pley. macOS refuses the first time. Click **Done**.
3. In **System Settings → Privacy & Security**, click **Open Anyway**. On macOS 14
   and older, Control-click Pley and choose **Open** instead.

#### Linux

Open a terminal in your downloads folder.

- Debian, Ubuntu and similar:

  ```sh
  sudo apt install ./pley-desktop-*.deb
  ```

- Fedora and similar:

  ```sh
  sudo dnf install ./pley-desktop-*.rpm
  ```

- Others, with the AppImage:

  ```sh
  chmod +x pley-desktop-*.AppImage
  ./pley-desktop-*.AppImage
  ```

<!-- /tabs -->

To update Pley, install the newer file over the old one.

## Sign in

1. Under **Choose a server**, pick yours. If it isn't listed, type its address,
   like `192.168.1.10` or `https://media.example.com`, and choose **Connect**.
2. Sign in with your username and password.

To change servers, open the account menu and choose **Servers and downloads**.
**Sign out** is in the same menu.

## What you can do

- [Download movies and episodes](../watch/downloads.md#download-with-the-desktop-app)
  to watch offline.
- [Play videos and music here from your phone](../watch/casting-and-remote.md),
  while the app is open.
- Use the same [keyboard shortcuts](web.md#keyboard-shortcuts) as in a browser.

## If it doesn't work

- **The address "isn't encrypted".** Over the internet, the app opens only
  `https://` addresses. Use the server's, or
  [connect through a VPN](../server/remote-access.md).
- **"It proves itself as …" when you connect.** The reverse proxy in front of
  the server changes the address.
  [Check its settings](../server/reverse-proxy.md#what-pley-needs-from-a-proxy).
- **GStreamer is missing** (Linux). Install its plugins. On Debian and Ubuntu:

  ```sh
  sudo apt install gstreamer1.0-plugins-base gstreamer1.0-plugins-good gstreamer1.0-plugins-bad gstreamer1.0-libav gstreamer1.0-gl
  ```
