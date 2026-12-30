# Posters and details

Get posters and summaries for your movies, then correct what Pley gets wrong. You
need to be an administrator, in the web or desktop app.

## Add a TMDB API key

Movies need this free key for their posters and summaries. **Fix match…**, movie
series and [requests](../watch/requests.md) use it too. Shows, music and
audiobooks work without it.

1. On a computer, make a free account at
   [themoviedb.org](https://www.themoviedb.org) and sign in.
2. Open [themoviedb.org/settings/api](https://www.themoviedb.org/settings/api) and
   ask for a key. The form asks about an application: describe your Pley server,
   and give `http://localhost:7539` as its address.
3. Copy the API key.
4. In Pley, paste it into **Settings → Metadata → TMDB API key**.
5. Choose **Test**, then **Save**.

Pley fills in your libraries by itself.

## Fix a wrong match

Movies and shows need [a TMDB key](#add-a-tmdb-api-key) for this. Audiobooks
don't.

1. Open the title's page and choose **More actions** (the **…** button) **→ Fix
   match**.
2. Correct the **Title** or the **Year** (the **Author** for an audiobook), and choose
   **Search**.
3. Click the right one.

![The Fix match window](../../images/guide/fix-match.webp)

To go back, open **Fix match…** again and choose **Undo Fix Match**. For artists
and albums, correct the [tags in the
files](music-and-audiobooks.md#tags-that-matter).

## Edit details

1. On the title's page, choose **More actions → Edit details…**.
2. Change what you like. Separate genres with commas.
3. Choose **Save**.

![The Edit details window](../../images/guide/edit-details.webp)

Pley keeps the fields you change and locks them. To let it fill one in again,
click the lock, then **Save**.

With **Labels**, you can [show or hide a title for some
people](../server/age-limits.md#always-show-or-hide-a-title).

## Change a poster or background

1. On the title's page, open **More actions** and choose **Choose poster…** or
   **Choose background…**. Episodes have **Choose thumbnail…**, and audiobooks
   **Choose cover…**.
2. Click a picture, or choose **Upload a picture**.

**Use automatic artwork** goes back to Pley's choice. For artists and albums, or for
movies and shows without [a TMDB key](#add-a-tmdb-api-key), you can only upload.
You can also keep pictures
[beside your files](naming.md#posters-and-other-artwork).

## Set the default version

When a movie has several files, like 4K and 1080p, choose the one that plays for
people who haven't [picked a version](../watch/playback.md#choose-a-version).

1. On the movie's page, choose **More actions → Default version…**.
2. Pick a version, or **Automatic** to let each device choose.
3. Choose **Save**.

A TV that can't play your choice as it is gets another copy of the same edition,
if there is one. Episodes have no default.

## Name an edition

Do this if a file's name doesn't give the edition, or gives the wrong one. Your
files keep their names.

1. On the movie's or episode's page, choose **More actions → Editions…**.
2. Type a name, like `Director's Cut`, for each version.
3. Choose **Save**.

**Use the file's name** goes back.

## Choose where TV details come from

In **Settings → Metadata → TV shows**, **Automatic** uses TMDB if you added a key,
and TheTVDB otherwise. You can also always use **TMDB**, **TheTVDB** or
**TVmaze**, which is only in English. Pley then fetches every show again.

**Titles and summaries** sets the language.

## Get artists' pictures

1. Get a free personal key at
   [fanart.tv/get-an-api-key](https://fanart.tv/get-an-api-key/).
2. Paste it into **Settings → Metadata → fanart.tv API key**.
3. Choose **Test**, then **Save**.

Keep **Music metadata** on, or the pictures don't come.

## Subtitles and intro times from the web

Both are in **Settings → Metadata**, and off until you turn them on:

- **OpenSubtitles API key** lets people [find missing
  subtitles](../watch/subtitles-and-audio.md#find-missing-subtitles). Create a key
  at [opensubtitles.com/consumers](https://www.opensubtitles.com/consumers).
- **Use TheIntroDB** brings **Skip Intro** and **Skip Credits** to more episodes,
  with times from other viewers. Pley corrects times that come too early.

## Use NFO files

Pley reads the `.nfo` files that Kodi, Jellyfin, Radarr, Sonarr and other programs
keep beside movies and shows. They win over what Pley finds online, and your own
edits win over them. To ignore them, turn off **Settings → Metadata → NFO files**.

| For | File |
|---|---|
| Movie | `<file name>.nfo`, or `movie.nfo` in the movie's own folder |
| Show | `tvshow.nfo` in the show's folder |
| Season | `season.nfo` in the season's folder |
| Episode | `<file name>.nfo` |

<details>
<summary>Write your own NFO file</summary>

An id is enough to settle a match:

```xml title="Orbit (2024).nfo"
<movie>
  <title>Orbit</title>
  <year>2024</year>
  <uniqueid type="tmdb">12345</uniqueid>
</movie>
```

Pley takes the title, original title, sort title, year, release date, summary,
tagline, content rating, genres, studio and rating. It skips cast, sets, tags,
watched marks and picture addresses. Add `<lockdata>true</lockdata>` to keep Pley
from looking the title up online.

</details>

## If it doesn't work

- **One title has no details.** Choose **More actions → Refresh metadata**. If
  nothing comes, use **Fix match…** or [put its id in its
  name](naming.md#add-an-id-to-get-the-right-match).
- **A summary is out of date.** **Refresh metadata** updates it.
