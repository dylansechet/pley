# Set up Live TV

Watch your IPTV channels, or antenna channels from an HDHomeRun tuner, in every
Pley app. You need to be an administrator, in the web or desktop app.

Pley doesn't come with channels.

## Add your channels

1. Open **Settings → Live TV → Sources** and choose **Add a source**.
2. Choose what you have and fill it in:

<!-- tabs -->

#### M3U playlist

- **Playlist address**: the link from your provider. It often ends in `.m3u` or
  `.m3u8`, or has `get.php` in it.
- **Guide (XMLTV)**: the TV guide's address, if your provider gave you one.
  Otherwise leave it empty.
- **Connections**: how many channels your plan plays at once. It starts at 1.

Pley skips the movies and series in the playlist.

#### Xtream Codes

- **Server**: your provider's address with its port, like
  `http://provider.example:8080`.
- **User name** and **Password**: the ones from your provider.
- **Guide (XMLTV)**: leave it empty for your provider's guide.
- **Connections**: **Test** fills it in.

#### HDHomeRun

- **Address**: the tuner's IP address, like `192.168.1.20`. HDHomeRun's own app
  shows it. Scan for channels there first.
- **Guide (XMLTV)**: leave it empty for a two-day guide, or 14 days with
  HDHomeRun's DVR subscription.

Copy-protected (DRM) channels don't play.

<!-- /tabs -->

3. Choose **Test** to see how many channels Pley finds.

   ![Adding an M3U playlist](../images/guide/add-source.webp)

4. Choose **Add source**.

**Live TV** appears in the menu once Pley has read the channels. Pley reads them
again every day. To do it yourself, choose **Read again now**, the circling
arrows on the source.

If **Test** finds nothing, open the playlist's address in a browser. If no file
downloads, ask your provider for a new link.

## Choose who can watch

1. Open **Settings → Live TV → Options**.
2. Set **Open to** to **Everyone**, **Home users** (the
   [members of your home](server/people.md#profile-or-account)) or
   **Administrators only**.
3. To let children's profiles watch, turn on **Profiles with an age limit**. They
   get every channel. Pley can't filter channels by age.
4. Under **People**, choose **Always** or **Never** for anyone who's an
   exception.
5. Choose **Save**.

## Hide channels and groups

What you hide disappears for everyone, you included.

- **A whole group:** turn it off in **Settings → Live TV → Groups**. **Hide all**
  does it for a whole country.
- **Single channels:** tick them in **Settings → Live TV → Channels** and choose
  **Hide**. After a search, the box at the top ticks every channel found.

Pley also hides channels that don't play, and tries them again every few hours. To
see them anyway, turn off **Options → Leave out channels that don't play**.

## Rename or renumber a channel

In **Settings → Live TV → Channels**, choose the pencil on the channel and change
its **Name** or **Number**. Leave a field empty to go back to the provider's.

The guide lists channels by number. You can't change their logos.

## Fix a channel without a guide

1. In **Settings → Live TV → Channels**, change **Shown and hidden** to **Without
   a guide**.
2. Choose the pencil on a channel.
3. In **Guide channel**, type the channel's id in your guide, like `news.example`.
   In the guide's file, it's the `channel id`.

   ![Editing a channel](../images/guide/channel-editor.webp)

4. Choose **Save**.
5. In **Sources**, choose **Read again now**.

To use another guide for one channel, type that guide's address, `#`, then the
id:

```text
https://example.com/guide.xml.gz#news.example
```

## Use your own XMLTV guide

If your provider has no guide, search the web for an XMLTV guide for your
country. Edit the source and put the address in **Guide (XMLTV)**.

A file on the server works too:

- **Linux or a NAS:** its path, like `/srv/guides/guide.xml`.
- **Windows:** its path after `file://`, like `file://C:\guides\guide.xml`.
- **Docker:** its path inside the container. Mount its folder first.

Files on a network share don't work.

## How many people can watch at once

Your provider or tuner limits how many channels play at the same time. People
watching the same channel share one connection. A recording can need one too.

In the source, set **Connections** to what your plan allows. If you set it higher,
your provider refuses the extra channels. Pley sets it for an HDHomeRun.

When all are in use, the next person can join a channel that's already playing. To
free a connection, choose **Stop** under **Sources → Watching now**.

If two of your sources have the same channels, one can help when the other is
full. Edit both and turn on **When it's full, play its channels on another
source**. The channel needs the same **Guide channel** on both.
