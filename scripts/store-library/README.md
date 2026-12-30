# The screenshot library

A made-up library for the screenshots on the website, in the docs and in the
[app stores](../../deploy/stores/README.md), so no real title's artwork
appears: twelve films, four shows, six albums, four audiobooks and fourteen
TV channels. The films and shows have their own posters, backdrops, stills,
plots and ratings, and files with what real ones have: 4K HDR10 and 1080p,
7.1 and 5.1 sound, subtitles, chapters. Everything plays: a video holds its
picture, music is quiet chords.

## Making it

It takes [Bun](https://bun.sh), Chrome or Edge (`CHROME` names one that isn't
in its usual place), `ffmpeg` with libx264, libx265 and zscale on `PATH`, the
internet for the titles' fonts, and about 12 GB of disk. `<dir>` is a folder
outside the repository, the same one each time.

```sh
bun scripts/store-library/art.mjs <dir>     # the pictures: art/
bun scripts/store-library/media.mjs <dir>   # the libraries' files: media/
bun scripts/store-library/live.mjs <dir>    # the channels, until it is stopped
```

`art.mjs <dir> <scene>` draws one scene's pictures again. `media.mjs` and
`live.mjs` keep what is there and make only what changed. Stop the server
first: on Windows, a file it has open can't be replaced.

The films' files look as large as real ones, up to 50 GB, and take little
room: the rest of each is empty and isn't stored. Copying one to another disk
may write all of it.

`live.mjs` serves a playlist, a guide of the hours before and after now, and
the channels' streams at `http://127.0.0.1:17571/playlist.m3u`, to this
computer alone. Another port goes after `<dir>`.

## Setting up a server

Start a server of its own, with a new data folder and no internet, so the
metadata providers can't match the made-up titles to real ones: set
`HTTP_PROXY`, `HTTPS_PROXY` and `ALL_PROXY` to a closed port, such as
`http://127.0.0.1:9`, and `NO_PROXY=127.0.0.1,localhost`. Then, with
`live.mjs` running, set it up with the code from its log:

```sh
pley serve --data-dir <dir>/data --bind 127.0.0.1:17570 --no-discovery --no-tray
bun scripts/store-library/setup.mjs http://127.0.0.1:17570 <setup code> <dir>
```

`setup.mjs` makes:

- three profiles: Alex, who runs the server, Sam, and Mia, a child who sees
  titles up to age 10. Alex's and Sam's passwords are in `<dir>/admin.json`;
- the Movies, TV Shows, Music and Audiobooks libraries;
- hand-picked and smart collections, and two playlists;
- Live TV, with favorite channels and a recording planned for the next day;
- things to resume, watched and rated, and My List.

It works only on a server that isn't set up yet, and leaves any other alone.
To start over, stop the server and delete `<dir>/data`. `<dir>/ids.json` has
the titles' ids, for scripts that open their pages.

## Changing it

- `catalog.mjs` has every title, with its plot, tracks or chapters, the
  collections, the playlists and the profiles; `channels.mjs` has the
  channels and what they show.
- `scenes/<scene>.glsl` draws a title's picture, and `scenes/<scene>.mjs` sets
  its type over it. `lib.glsl` has what the scenes share.
- `shade.mjs`, `chrome.mjs`, `ffmpeg.mjs` and `tones.mjs` run the scenes,
  Chrome and ffmpeg, and make the chords.

## Taking screenshots

- `bun scripts/store-library/web.mjs <server> <dir> [name …]` takes the web
  app's: the [guide's](../../docs/guide) go in `docs/images/guide`, the
  website's in `<dir>/site`, or in the folder after `--site`. It needs
  `live.mjs` running and a server on a new copy of `<dir>/data`, so that each
  run gives the same pictures. `web.mjs` lists them, each with its page, its
  steps and how it is cut; `tab.mjs` drives Chrome, shows made-up paths and
  addresses in place of this computer's, and holds what plays at one second.
  Screens that need TMDB, Plex, Radarr or a TV get made-up answers in the
  browser, from `answers.mjs`, with posters that `posters.mjs` draws.
- Alex sees a notice about TMDB on the Movies page, as the server has no key:
  close it first, or set `pley.notice.tmdbKey` to `true` in the browser's
  local storage.
- Intros and credits are found in the first minute. Seek previews are made in
  the background and take longer; a title that is opened gets its own first.
- Emulators reach the server at `10.0.2.2:17570`.
- Take phone screenshots at 1080 × 1920 (`adb shell wm size 1080x1920`):
  Google Play takes nothing longer than 2:1.
- The Xbox app's are the LG simulator's, with `--xbox` (in `apps/webos`):
  `cargo run -p pley-lg -- --xbox --size 1920x1080 --server <server> --route
  library:1 --keys "wait:4000" --screenshot library.png`. It draws no video:
  the player's (`--route player:<episode>`, `--screenshot-after 2500` while
  the controls show) goes over the episode's picture at that moment, as the
  console lays the app over its video: `ffmpeg -ss 26:26 -i <episode> -i
  player.png -filter_complex "[0:v]scale=1920:1080[v];[v][1:v]overlay"
  -frames:v 1 out.png`.
- `bun scripts/store-library/devices.mjs <tv.png> <phone.png>` draws the
  README's picture (`docs/images/apps.webp`) from screenshots of the TV and
  phone apps on Home, the phone at `pley_test`'s own 1080 × 2280. It needs
  `ffmpeg` on `PATH`.
