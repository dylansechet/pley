# Record Live TV programs

Record a program or a whole series from the TV guide, and watch it later in any
Pley app. Recording is in beta and off until an administrator
[turns it on](#turn-on-recording).

## Record a program or a series

You can record in the web and desktop apps.

1. Open **Live TV → Guide** and choose a program.
2. Choose **Record**, or **Record series** for every new episode on that channel.

   ![A program opened from the guide](../../images/guide/record-program.webp)

To cancel, open the program again and choose **Cancel recording**. For a program
that's on now, choose **Stop recording**.

Your series are under **Live TV → Recordings → Series**:

- **New episodes only**: turn it off to record reruns too.
- **Options** sets how many episodes to **Keep**. Pley deletes the older ones.
- **Stop series** ends it, and keeps what's already recorded.

A channel needs [a guide](../live-tv.md#fix-a-channel-without-a-guide) before you
can record it. You can't set a start and end time by hand.

## Watch your recordings

Open **Live TV → Recordings**, in any app. Recordings don't show in your
libraries, on Home or in search.

![The Recordings page](../../images/guide/recordings.webp)

In the web and desktop apps, choose **Keep** so that Pley doesn't delete a
recording to save space, or **Delete** to remove it.

## Turn on recording

For administrators, in the web or desktop app.

1. Open **Settings → Live TV → Recording** and turn on **Record Live TV**.
2. An hour of HD takes about 8 GB. If the disk with Pley's data is small, set
   **Recordings folder** to [a folder on another disk](#record-to-another-disk).
3. Choose **Check** to see if Pley can write there, and how many hours fit.
4. Set **Who may record**. It starts as **Administrators only**.
5. Set **Who sees recordings**. It starts as **Home users**, the
   [members of your home](../server/people.md#profile-or-account). A profile with
   an age limit sees only its own.
6. Choose **Save**.

Pley starts 1 minute early and stops 3 minutes late. If your programs run over,
change it under **Extra time**.

Each channel being recorded uses one of your provider's
[connections](../live-tv.md#how-many-people-can-watch-at-once). Pley records up to
8 programs at once, for 12 hours at most.

## Limit the space recordings take

Recording stops before the disk is full. On the disk with Pley's data, it stops
after about half of the free space. To set your own limits, open **Settings → Live
TV → Recording**:

- **Most space for recordings** stops recording when they take this much.
- **Delete recordings after** removes them at the age you choose.
- **Make room for new recordings** deletes watched recordings first, then the
  oldest, when space runs short.

None of these deletes a recording marked **Keep**.

## Record to another disk

Pick a folder outside your libraries. Let Pley write in it first, then choose it
in **Recordings folder**.

| Pley runs on | What to do |
|---|---|
| Docker | [Mount a folder](../install/docker.md#media-folders) that the `PUID` user can write in, as `/srv/recordings:/recordings`. Choose `/recordings` |
| Unraid | Set **Recordings** [in the template](../install/unraid.md#live-tv-recordings), then choose `/recordings` |
| Synology package | In **Control Panel → Shared Folder**, edit the folder. Under **Permissions**, choose **System internal user** and give `pley` **Read/Write** |
| Windows service | In the folder's **Properties → Security → Edit → Add**, enter `NT SERVICE\pley` and give it **Modify** |
| Linux service | Follow the steps after this table |

On Linux, make the folder and open the service's settings:

```sh
sudo install -d -o pley -g pley /srv/recordings
sudo systemctl edit pley
```

Add these lines, save, then run `sudo systemctl restart pley`:

```ini title="/etc/systemd/system/pley.service.d/override.conf"
[Service]
ReadWritePaths=-/srv/recordings
```

What's already recorded stays in the old folder. Anyone who can open the new one
can watch the recordings in it.

## If it doesn't work

- **There's no Record button.** The program says why in the web app. Recording is
  off, or your account may not record.
- **A recording says Conflict.** Others use every connection at that time. Cancel
  one of them.
- **A recording failed.** Its row on the Recordings page says why.
  [Fix it](../troubleshooting/live-tv.md#a-recording-failed).
