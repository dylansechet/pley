# Add and scan libraries

Tell Pley which folders have your movies, shows, music and audiobooks. You need to
be an administrator. Pley never changes or deletes your files.

If you're coming from Plex, [import your libraries](moving-from-plex.md) instead.

## Add a library

1. Open **Settings → Libraries** and choose **Add library**.
2. Choose the **Type** and type a **Name**.
3. Choose **Browse…**, open your folder, like `D:\Movies`, and choose **Select
   this folder**. Add more folders the same way.
4. Choose **Add library**.

![The Add library window](../images/guide/add-library.webp)

Titles appear as Pley finds them, and their posters follow. Movies need [a free
TMDB key](libraries/metadata.md#add-a-tmdb-api-key) for posters. If titles come
out wrong, check the names of your [movies and shows](libraries/naming.md) or your
[music and audiobooks](libraries/music-and-audiobooks.md).

- On Synology, open `/`, then `volume1`, then your shared folder.
- In Docker and on Unraid, the folder has its name in the container, like
  `/media/movies`. If you can't find it, [give the container your
  media](install/docker.md#media-folders).
- You can't change the type later, except from **Movies** or **TV Shows** to
  **Mixed**.
- Two libraries can use the same folder, or one inside the other's, like `Kids`
  inside `Movies`. A movie in both is there twice, each with its own progress.
- On an Android phone or tablet, you can add any library except audiobooks, under
  **Me → Manage server → Libraries**.

## Mix movies and TV shows

If one folder has both, like documentaries, make a mixed library. If your movies
and shows are in separate folders, two libraries match more reliably.

1. In **Settings → Libraries**, choose **Add library**, then **Mixed**.
2. Add your folders.
3. Leave each folder on **Automatic**, or choose **Movies** or **TV Shows** if it
   has only one kind.
4. Choose **Add library**.

On **Automatic**, a video is an episode if its name has a number like `S01E01` or
`1x02`, or if it's in a show's season folder. Anything else is a movie. If Pley
gets one wrong, add `S01E01` to its name, or move it to a folder with the right
type.

Every app shows the movies and shows together, under **Titles**.

To mix a movie or TV library you already have, choose **More actions** (the **…**
button) **→ Edit**, tick **Mixed** and save. You can't undo this. Its folders keep
their old type until you choose **Automatic** beside them.

## Keep libraries up to date

Pley finds new, changed and deleted files by itself. For files on another computer
or a NAS, that can take until the next full scan, every 6 hours. To scan more
often, lower **Settings → Server → Periodic scan interval**, which is in minutes.

[Radarr and Sonarr](integrations/radarr-sonarr.md) can tell Pley as soon as a file
arrives. If a drive or NAS is off, its titles [stay until it's
back](troubleshooting/library.md#a-drive-went-offline).

## Scan now

In **Settings → Libraries**, choose **Scan** beside a library, or **Scan all**.

A scan reads only new and changed files. To read everything again, choose **More
actions → Force full rescan**. It takes much longer.

## Change or delete a library

In **Settings → Libraries**:

- **More actions → Edit** changes its name and folders. If you remove a folder, its
  titles disappear from Pley.
- Drag the libraries, or use their arrows, to change the order everyone sees.
- **More actions → Delete** takes the library out of Pley. Your files stay.

> [!WARNING]
> Don't delete a library to fix a problem. Everyone's watch history in it goes
> too.

## Rename or move files

Rename files, or move them between a library's folders, whenever you like.
Everyone keeps their progress, ratings and lists. A file you move to another
library starts over.

If a whole folder moves, like to a new drive:

1. Choose **More actions → Edit**.
2. Add the new folder and remove the old one.
3. Save once, after both, or people lose those titles from their lists.

## Remove a movie or episode

Delete the file yourself, or move it out of the library's folder. Pley removes the
title at its next scan. If you add it again within 180 days, people get their
progress back, unless Pley had no match for it.

To hide a title from someone, use [a
label](server/age-limits.md#always-show-or-hide-a-title).
