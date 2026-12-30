# Missing or wrong titles

Find what you see and try the fixes in order. You need to be an administrator,
in the web or desktop app.

## The library is empty

Open **Settings → Troubleshooting** and choose **Check again**. **Health** then
says what's wrong with each folder:

| Health says | What to do |
|---|---|
| It **doesn't exist** | Check its path. In Docker, use the one in the container, like `/media/movies` |
| It **can't be read**, or Pley **couldn't read some folders** | [Let Pley read it](#let-pley-read-a-folder) |
| It **is empty. Is its drive connected?** | Connect the drive. In Docker, check the path on your computer |
| It **doesn't answer**, or Pley **couldn't reach** it | Turn on the drive or NAS, and check the network share |

Then choose **Scan** beside the library in **Settings → Libraries**.

If Health finds nothing wrong in Docker, look inside the container:

```sh
docker exec pley ls /media/movies
```

If this lists nothing, correct the path before `:/media` in [your media
folders](../install/docker.md#media-folders).

### Let Pley read a folder

| Pley runs on | What to do |
|---|---|
| Windows | [Give Pley access](../install/windows.md#let-pley-read-your-media). For a NAS, sign in to it in File Explorer first, then type `\\nas\movies` instead of a letter like `Z:` |
| Mac | [Let Pley open it](../install/macos.md#let-pley-read-your-media). For a NAS, connect to it in Finder first |
| Synology | **Control Panel → Shared Folder → Edit → Permissions → System internal user**: give `pley` **Read only** |
| Unraid | Run **Tools → New Permissions** on the share |
| Docker | Set `PUID` and `PGID` to a user and group that can read it, never 0. `ls -ln /srv/media` shows whose it is |
| Linux | [Let the `pley` user read it](../install/linux.md#let-pley-read-your-media), and open every folder above it |

## New files don't show up

1. In **Settings → Libraries**, choose **Scan** beside the library. If the files
   appear, Pley isn't told of changes there. You can [scan more
   often](../libraries.md#keep-libraries-up-to-date).
2. Compare the names and folders with [the patterns](../libraries/naming.md). A
   show's folder goes directly in the library's folder.
3. Check the kind of file. Pley skips `.iso` and `.vob` files, `sample` folders
   and files, names that start with a dot, and `.strm` files until you [turn
   them on](../reference/formats.md#play-videos-from-web-addresses-strm).

## Movies have no posters or summaries

Movies need [a free TMDB key](../libraries/metadata.md#add-a-tmdb-api-key). If
you have one and **Settings → Troubleshooting** says **TMDB refused the key**,
copy it again.

## A movie or show is matched to the wrong title

Open the title, choose **More actions → Fix match…** and [pick the right
one](../libraries/metadata.md#fix-a-wrong-match). If nothing fits, search again
without the year.

## One movie shows twice, or two movies became one

- **It shows twice in one library:** use **Fix match…** on the copy with the
  wrong match.
- **Two movies became one:** use **Fix match…** to choose the right movie.
- **It shows in two libraries:** each library has its own, even when both use
  the same folder.

## Deleted files still show

In **Settings → Libraries**, choose **Scan** beside the library. If the titles
stay, Pley takes [their drive for offline](#a-drive-went-offline).

## A drive went offline

Its titles stay in Pley, and play again once it's back. If it won't come back,
take them out:

| What is gone | What to do |
|---|---|
| A folder of the library | In **Settings → Libraries**, choose **More actions → Edit**, remove the folder and save. If it was the only one, delete the library |
| A drive inside one of its folders | In **Settings → Troubleshooting**, choose **Check again**, then **Remove titles** beside the drive |
| Nothing: you emptied a library folder on Windows | Put a video in it and scan, or remove the folder |

> [!WARNING]
> Before you take a disk out of a pool like mergerfs, turn off **Watch folders
> for changes** and set **Periodic scan interval** to 0, both in **Settings →
> Server**. Otherwise the next scan removes that disk's titles.

## Changes to an NFO file don't show

1. On the title's page, choose **More actions → Edit details…**. Your own edits
   win over the file, so open the lock beside each field it should fill, then
   save.
2. In **Settings → Libraries**, choose **Scan** beside the library. **Refresh
   metadata** doesn't read the file again.
3. Check that **Settings → Metadata → NFO files** is on, and that the file has
   [the right name](../libraries/metadata.md#use-nfo-files) and is under 1 MB.
4. If you chose the match by hand, and the file names another title, choose
   **Fix match… → Undo Fix Match**.

## A title is missing for one person

In **Settings → Users**, open the person and look at **Access**:

| Setting | What it hides |
|---|---|
| **Libraries** on **Only some** | Everything in the other libraries |
| **Age limit** | Titles above it, movies and shows without a rating, and all audiobooks |
| **Exceptions**, **Never show** | Titles with those labels |

If **Settings → Libraries** says a library is waiting for Plex's labels, finish
the import or choose **Show it now**.

The Samsung and Roku apps, and apps made for Jellyfin, don't play audiobooks.
