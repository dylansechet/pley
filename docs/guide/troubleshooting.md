# Troubleshooting

Look for what you see, and try the fix beside it.

## If you only watch

| What you see | Try this |
|---|---|
| A video stutters or keeps stopping | [A lower quality](troubleshooting/playback.md#video-stutters-or-keeps-buffering) |
| No sound | [Another audio track](troubleshooting/playback.md#no-sound) |
| Subtitles are missing, too small or late | [Change the subtitles](watch/subtitles-and-audio.md) |
| A message instead of the video | [Look up the message](troubleshooting/playback.md#a-movie-or-episode-wont-play) |
| The app doesn't find the server | [Type its address](troubleshooting/connection.md#the-app-doesnt-find-the-server) |
| You forgot your password | Ask the person who runs your server for a new one |
| The TV's code is refused | Ask the TV for a new one. Codes last 10 minutes |
| A movie, a show or Live TV is missing | Ask the person who runs your server to share it |
| A channel doesn't play | [Live TV problems](troubleshooting/live-tv.md) |
| Your TV isn't in **Play on…** | [Connect your phone and TV](watch/casting-and-remote.md#if-it-doesnt-work) |

## If you run the server

Open **Settings → Troubleshooting** in the web or desktop app first. **Health**
lists what's wrong. **Recent plays** says why a video was slow or didn't start.

| What you see | Fix |
|---|---|
| Phones and TVs can't open Pley | [Open it to your network](troubleshooting/connection.md#only-the-servers-own-computer-can-open-pley) |
| No movies, or new ones don't show up | [Check the folders](troubleshooting/library.md) |
| No posters | [Add a TMDB key](libraries/metadata.md#add-a-tmdb-api-key) |
| The wrong movie or poster | [Fix the match](troubleshooting/library.md#a-movie-or-show-is-matched-to-the-wrong-title) |
| High processor use | [Use the graphics card](troubleshooting/playback.md#transcoding-uses-the-processor-or-is-too-slow) |
| Apps can't sign in at your domain | [Fix the proxy](troubleshooting/connection.md#sign-in-fails-through-your-domain) |
| You forgot your own password | [Reset it](troubleshooting/connection.md#reset-the-administrators-password) |
| No programs in the TV guide | [Add a guide](troubleshooting/live-tv.md#channels-have-no-programs) |
| Pley fills the disk | [Free some space](reference/data-folder.md#free-some-space) |
| Pley doesn't start after an update | [Fix the update](install/updating.md#if-it-doesnt-work) |

If Pley or an app doesn't install, the fixes are on its own page, like
[Windows](install/windows.md#if-it-doesnt-work) or
[Samsung TV](apps/samsung.md#if-it-doesnt-work).

## Ask for help

If someone else runs your server, ask them. If you run it, make a report:

1. In **Settings → Troubleshooting**, turn on **Debug log**. Then do what went
   wrong again.
2. Choose **Create report** and write what happened.
3. Turn on **Include the log's warnings and errors**.
4. Choose **Copy** and paste it where you ask. Take out the titles and folder names
   you don't want to share.

| You have | Go to |
|---|---|
| Something broken | [GitHub issues](https://github.com/pley-media-server/pley/issues). Search there first |
| A question or an idea | [Pley's Discord](https://discord.gg/wSsVdRRnT3) |
| A wrong translation | [Correct it](develop/contributing.md#correct-a-translation) |
| A security problem | [Report it privately](https://github.com/pley-media-server/pley/security/advisories/new) |

> [!WARNING]
> Don't post the whole log. It names people, titles and addresses.
