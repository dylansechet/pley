# PleyServer, Pley's Mac app

To install, update and use Pley on a Mac, follow
[Install Pley on a Mac](../../docs/guide/install/macos.md), also at
[pley.media/docs/install/macos](https://pley.media/docs/install/macos). It covers
PleyServer and Homebrew, both for Macs with Apple silicon.

## What a release has

- `pley-server-<version>-macos-arm64.dmg` holds PleyServer
  (`app.pley.server`), an app in the menu bar without a window or a Dock icon.
  Inside are `pley`, `pley-transcoder`, and
  [pley-ffmpeg's](../ffmpeg/README.md) `ffmpeg` and `ffprobe`, which decode,
  tone map HDR and encode on the Mac's GPU.
- `pley-server-<version>-macos-arm64.tar.gz` holds the same programs without the
  app, and [pley.plist](../launchd/pley.plist), a launchd agent.
  [Pley's Homebrew tap](https://github.com/pley-media-server/homebrew-tap)
  installs this archive.

PleyServer is signed ad hoc, with no Apple developer account behind it. So macOS
refuses it until its owner allows it, and asks again after each update. An ad hoc
signature still keeps Gatekeeper from calling the app damaged.

PleyServer, Homebrew's Pley and the archive's keep their data in
`~/Library/Application Support/pley`, so one can take over from another. Only one
can run at a time. **Start Pley at Login** in PleyServer's menu adds it to
**System Settings → General → Login Items**.

## From the archive, with launchd

For a Mac you set up yourself. The programs go in a folder of their own: the
transcoder runs the FFmpeg beside it, except in `/usr/local/bin` or
`/opt/homebrew/bin`, where Homebrew's would be. The license and sources of
`ffmpeg` and `ffprobe` are in `pley-ffmpeg`.

macOS may block downloaded programs that aren't signed. If it does, run this in
the extracted folder first:

```sh
xattr -d com.apple.quarantine pley pley-transcoder ffmpeg ffprobe
```

Then:

```sh
sudo mkdir -p /usr/local/pley
sudo cp -R pley pley-transcoder ffmpeg ffprobe pley-ffmpeg /usr/local/pley/
mkdir -p ~/Library/LaunchAgents
sed 's|/usr/local/bin/pley|/usr/local/pley/pley|' pley.plist > ~/Library/LaunchAgents/pley.server.plist
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/pley.server.plist
```

The agent starts Pley at login, and again when it fails. The setup link is in the
log, as with [Homebrew](../../docs/guide/install/macos.md#open-pley).

**To move to PleyServer**, stop the archive's `pley` before you open the app. The
data stays:

```sh
launchctl bootout gui/$(id -u)/pley.server
rm ~/Library/LaunchAgents/pley.server.plist
```

## Building and testing

On a Mac, `scripts/build.sh --archive` builds the archive and PleyServer's disk
image. `scripts/build-app.sh <release folder>` builds the disk image alone. Add
`--ffmpeg <folder>` to `build.sh` to carry
[pley-ffmpeg](../ffmpeg/README.md#building); without it, the app uses
Homebrew's FFmpeg or the one on `PATH`. An Intel Mac can
[build Pley from source](../../docs/DEVELOPMENT.md).

CI builds the app around stand-in programs when this folder changes (the
`macos-app` job in `.github/workflows/server.yml`). It checks what the disk image
holds, the app's id, its signature, and that each language it names has the words
macOS shows.
