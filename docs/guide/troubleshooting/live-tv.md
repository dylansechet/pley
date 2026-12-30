# Live TV problems

If you only watch, try another channel, then tell the person who runs your server.
Most fixes are in **Settings → Live TV** in the web or desktop app.

## A channel doesn't start

If other channels play, the problem is this channel or your provider. Pley says why
after the channel's name:

| Message | What to do |
|---|---|
| **the provider doesn't have this channel now (404)** or **the provider sent nothing** | Try later. The channel is down |
| **the provider refused it** | Check that your account hasn't expired, and that no other app uses its connections |
| **the provider's stream is encrypted** | Nothing. Pley can't play it |
| **The server answered 503** | Find the reason in **Settings → Troubleshooting → Log**, on the line with `connection broke` |

If the channel plays in another player, your provider may refuse apps it doesn't
know. Edit the source, open **Advanced**, and set **User agent** to that player's,
like `VLC/3.0.20 LibVLC/3.0.20` for VLC.

If no channel plays, look at **Transcoder** in **Settings → Troubleshooting →
Health**. Channels in AV1 or VP9 never play.

## "All connections are in use"

Your provider limits [how many channels play at once](../live-tv.md#how-many-people-can-watch-at-once).

- **To watch now**, open one of the channels in the list. **Watch here instead**
  takes the connection of your own other device.
- **To stop someone else**, choose **Stop** under **Sources → Watching now**.
- **If your plan allows more channels**, edit the source and raise
  **Connections**. It starts at 1 for a playlist.

With an HDHomeRun, **no tuner is free** means that another app uses them.

## Channels have no programs

- **All channels of a source:** edit the source and put your provider's guide in
  **Guide (XMLTV)**. If it has none,
  [use another guide](../live-tv.md#use-your-own-xmltv-guide).
- **Some channels:**
  [choose each one's guide channel](../live-tv.md#fix-a-channel-without-a-guide).

Then choose **Read again now** on the source. If the guide can't be read, the
source says why beside **Guide**.

## Programs show at the wrong time

1. Check the clock and time zone of the device you watch on.
2. If one channel is off, it has another region's guide.
   [Choose its guide channel](../live-tv.md#fix-a-channel-without-a-guide).
3. If every channel is off by the same hours, the guide has no time zone.
   [Use another guide](../live-tv.md#use-your-own-xmltv-guide). Pley can't shift
   the times.

## A channel is missing

In **Settings → Live TV → Channels**, search for it.

- **It's hidden:** tick it and choose **Show**. If its whole group is hidden, turn
  the group on in **Groups**.
- **It's offline:** Pley tries it again every few hours. To list it anyway, turn off
  **Options → Leave out channels that don't play**.
- **It isn't there:** in **Sources**, choose **Read again now**. Pley skips
  copy-protected channels.

## Live TV isn't there for someone

In **Settings → Live TV → Options**, check:

1. **Open to**. **Home users** leaves out friends who aren't
   [members of your home](../server/people.md#profile-or-account).
2. The person's own line under **People**.
3. **Profiles with an age limit**, for a child's profile.

## A channel stutters or shows jagged lines

- **One channel stutters:** it's usually your provider. Compare it with another
  player.
- **Every channel stutters:** set **Options → Transcoded channels** to **720p**, or
  [use a graphics card](../server/transcoding.md).
- **Jagged lines when things move:** check that **Options → Deinterlace** is on.

## An HDHomeRun isn't found, or has no channels

1. Scan for channels in HDHomeRun's own app.
2. In **Settings → Live TV → Sources**, edit the source. In **Address**, use the
   tuner's IP address, like `192.168.1.20`, instead of `hdhomerun.local`.
3. Choose **Test**.

## A recording failed

**Live TV → Recordings** says why:

| Reason | What to do |
|---|---|
| **No connection was free to record it.** | [Free a connection](#all-connections-are-in-use) |
| **Its disk was too full.** | Free some space, or lower **Keep free** in **Settings → Live TV → Recording** |
| **Recordings took the most space they're given.** | There, raise **Most space for recordings** or turn on **Make room for new recordings** |
| **Parts are missing…** | Nothing. The connection was lost for a while, and Pley kept the rest |
| **Its channel is gone.** | Record the program on another channel |
| **Its folder couldn't be found…** or **Its file couldn't be written.** | Connect the disk, and [let Pley write in the folder](../live-tv/recordings.md#record-to-another-disk) |

If **Recordings folder** says **This folder is inside the container, not on a
mounted folder**, [mount it](../live-tv/recordings.md#record-to-another-disk)
first, or you lose the recordings when Docker updates Pley.
