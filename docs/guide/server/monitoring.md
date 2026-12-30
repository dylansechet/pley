# Dashboard and logs

See who is watching, find out what's wrong with your server, and read its log.
You need to be an administrator, in a browser or the desktop app. On an Android
phone, the Dashboard is under **Me → Manage server**.

## See who is watching

Open **Settings → Dashboard**. **Now playing** has a card for everything that
plays, with the person, the device and how the video gets there:

| On the card | What it means |
|---|---|
| **Direct Play** | The device gets the file as it is |
| **Remux** | The picture is sent as it is, but the sound may be converted. The player says **Direct stream** |
| **Transcode** | The video is converted, which takes the most work |
| **GPU** | Your graphics card converts it |
| **CPU** | The processor converts it |
| **Hybrid** | Both do |
| **Copy** | The picture isn't converted |

![Now playing on the Dashboard](../../images/guide/now-playing.webp)

If you see **CPU** and have a graphics card, [set it up](transcoding.md).

**Recently played**, further down, lists who watched what.

## Stop a stream

1. On the card, choose **Stop**.
2. Type a **Message** for the person's screen if you want. You only see the
   field when they use one of Pley's own apps.
3. Choose **Stop** again.

They can start it again. To keep someone out, [disable their
account](people.md#disable-or-delete-someone).

## Free disk space

**Storage**, further down the Dashboard, shows how much space Pley's pictures,
previews and cache take. **Clean up** deletes those that nothing uses. Pley also
does this every day.

## Check the server's health

Open **Settings → Troubleshooting**. **Health** has anything that needs you at
the top, as a **Problem** or a **Warning**, often with a link to the setting
that fixes it. A **Note** may be fine as it is.

![Health on the Troubleshooting page](../../images/guide/health.webp)

Choose **Check again** after you fix something. It also looks for drives that
aren't connected.

**Recent plays** has the last 30 plays since Pley started, why each video was
converted, and the error if it didn't start.

## Read the log

The log is at the bottom of **Settings → Troubleshooting**. Choose **Warnings
and errors** to see only what went wrong.

For more detail, turn on **Debug log** and do again what went wrong. It turns
itself off after 30 minutes.

If Pley doesn't start, [read the log on the server
itself](../reference/data-folder.md#where-everything-is).

> [!WARNING]
> Don't post the whole log in public. It names people, titles and addresses, so
> [share a report](../troubleshooting.md#ask-for-help) instead.

## If it doesn't work

| What you see | What to do |
|---|---|
| There's no **Settings** or **Dashboard** | Your account isn't an administrator. Ask the person who runs the server |
| **Manage server** asks you to sign in again on Android | Sign in with the phone's browser, not a code, and tick **Manage the server** |
| **Transcoder** says **Unavailable** | [Restart Pley](../reference/data-folder.md#stop-start-or-restart-pley). Until it's back, nothing can be converted |
