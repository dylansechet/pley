# Watch Pley in a web browser

Open your server's address in a browser and watch, with nothing to install.

You need an account. If someone sent you an invitation,
[accept it first](../join-a-server.md).

## On an iPhone or iPad

1. In Safari, open the address you were given, like `https://media.example.com`.
2. Sign in with your username and password.
3. Open Safari's share menu and choose **Add to Home Screen**.

Pley then has its own icon and opens like an app. If you'd rather install one, try
[an app made for Jellyfin](jellyfin-apps.md).

## On a computer

1. Open your server's address, like `https://media.example.com` or
   `http://192.168.1.10:7539`.
2. Sign in with your username and password.

To give Pley its own icon:

- **Chrome:** open the **⋮** menu and choose **Cast, save, and share → Install page
  as app**.
- **Safari on a Mac:** choose **File → Add to Dock**.

## Use the player

On a computer, click the picture to pause, and double-click it for full screen. On
a phone, tap it to see the buttons. **Playback settings**, the button with two
sliders, has the quality, subtitles and speed.

![Playback settings in the web player](../../images/guide/player-menu.webp)

## Limits

- When the server has to convert a video for your browser, you get it without HDR
  and in stereo. Chrome and Edge play the most files as they are.
- A browser can [send videos to your TV](../watch/casting-and-remote.md), but can't
  receive them from your phone. The [desktop app](desktop.md) does both.

## If it doesn't work

- **The page doesn't open.** If the address is numbers, like `192.168.1.10`, type
  `http://` in front and `:7539` after it. If it still doesn't open, ask the person
  who runs the server.
- **Full screen is missing on an iPhone.** Choose another subtitle track. Subtitles
  made of pictures, as on Blu-ray discs, don't work there in full screen.
- **The video keeps stopping.** Choose a lower quality in **Playback settings**.

## Keyboard shortcuts

| Key | In a video | In Live TV |
|---|---|---|
| <kbd>Space</kbd> or <kbd>K</kbd> | Play or pause | |
| <kbd>←</kbd> <kbd>→</kbd> or <kbd>J</kbd> <kbd>L</kbd> | Back or forward 10 seconds | |
| <kbd>↑</kbd> <kbd>↓</kbd> | Volume | Change channel |
| <kbd>0</kbd> to <kbd>9</kbd> | | Go to that channel |
| <kbd>M</kbd> | Mute | Mute |
| <kbd>F</kbd> | Full screen | Full screen |
| <kbd>C</kbd> | Next subtitles, then off | List of channels |
| <kbd>I</kbd> | | What's on |
| <kbd>S</kbd> | Skip the intro or credits | |
| <kbd>&lt;</kbd> <kbd>&gt;</kbd> | Slower, faster | |
| <kbd>Esc</kbd> | Leave full screen, then the video | Close the list, or leave |

On any other page, <kbd>/</kbd> moves to the search box.
