# Name movies and shows

Copy these patterns, and Pley finds the right title, poster and details. The names
Radarr and Sonarr give work too, except for [daily shows](#daily-shows).

## Movies

```text
movies/
├── Orbit (2024)/
│   └── Orbit (2024).mkv
└── The Night Train (2024).mkv
```

A folder for each movie is best, as extras and artwork go in it. You can also sort
them, like `Drama/Saltwater (2021)/Saltwater (2021).mkv`.

Pley can't read disc images (`.iso`) or folders copied from a DVD or Blu-ray.
Convert them to `.mkv` first.

## Shows

```text
tv/
└── Paper Lanterns (2022)/
    ├── Season 01/
    │   ├── Paper Lanterns - S01E01.mkv
    │   └── Paper Lanterns - S01E02 - The Ferry.mkv
    └── Specials/
        └── Paper Lanterns - S00E01.mkv
```

> [!IMPORTANT]
> Put each show's folder directly in the library's folder. In
> `tv/Anime/Paper Lanterns`, Pley takes `Anime` for the show. Add `tv/Anime` to
> the library instead of `tv`.

- Number episodes in the order they aired. DVD order gives them the wrong details.
- `1x02` works too, and so does `02 - The Ferry.mkv` in a season's folder.
- A file with two episodes, like `S01E03-E04`, is listed as the first one.
- A show can be on several drives. Give its folder the same name on each.
- Two shows with the same name need the year in the folder's name, or [an
  id](#add-an-id-to-get-the-right-match).

### Specials

Put them in `Specials` or `Season 00`. Use the numbers TMDB or TheTVDB gives them,
or they get another special's details.

### Daily shows

`Paper Lanterns - 2024-05-01.mkv` works, with the year first. Dated episodes often
get no title or picture, so use season and episode numbers if you can.

### Anime

Give each season its own folder and start again from 1, like
`Season 02/Paper Lanterns - 03.mkv`. Numbers that run on over all seasons, like
`Paper Lanterns - 104.mkv`, usually get no episode details.

## Versions and editions

```text
Saltwater (2021)/
├── Saltwater (2021) - 1080p.mkv
├── Saltwater (2021) - 2160p.mkv
└── Saltwater (2021) {edition-Director's Cut}.mkv
```

Files with the same title and year are one movie, and people [choose a
version](../watch/playback.md#choose-a-version) on its page.

![A movie's page with its Version menu](../../images/guide/versions.webp)

- Usual editions work without the braces after the year, like
  `Saltwater (2021) Extended.mkv`. So do Director's Cut, Final Cut, Theatrical,
  Unrated, Uncut, Remastered, Special Edition and IMAX.
- You can also [name an edition in Pley](metadata.md#name-an-edition) and leave
  the file as it is.
- For two versions of an episode, use brackets:
  `Paper Lanterns - S01E01 [1080p].mkv`. Without them, Pley can take `1080` for an
  episode.
- Pley can't join a movie split into `cd1` and `cd2`. Join the files first.

## Add an id to get the right match

If two titles share a name, add an id from TMDB, IMDb or TheTVDB:

```text
movies/Orbit (2024) {tmdb-12345}/Orbit (2024).mkv
tv/Paper Lanterns (2022) {tvdb-12345}/Season 01/Paper Lanterns - S01E01.mkv
```

TMDB and IMDb have the id in the address of the title's page, and TheTVDB on the
page. `{imdb-tt1234567}` and `{tmdb-12345}` work for movies and shows, and
`{tvdb-12345}` only for shows. For a show, the id goes in the show's folder.

To leave the names as they are, [fix the match](metadata.md#fix-a-wrong-match) in
Pley.

## Trailers and extras

```text
Orbit (2024)/
├── Orbit (2024).mkv
├── Orbit (2024)-trailer.mkv
└── Behind The Scenes/
    └── Building the station.mkv
```

They appear under **Extras** on the title's page. Use one of these folders inside
the movie's or show's folder, or end the file's name like this:

| Folder | End of the name |
|---|---|
| `Trailers` | `-trailer` |
| `Behind The Scenes` | `-behindthescenes` |
| `Deleted Scenes` | `-deleted` |
| `Featurettes` | `-featurette` |
| `Interviews` | `-interview` |
| `Scenes` | `-scene` |
| `Shorts` | `-short` |
| `Extras`, `Bonus`, `Special Features` or `Other` | `-other` |

Don't sort movies into folders with these names. A movie in `Shorts` counts as an
extra.

## Subtitles

```text
Orbit (2024)/
├── Orbit (2024).mkv
├── Orbit (2024).en.srt
└── Orbit (2024).en.forced.srt
```

- Start with the video's name, then add the language: a code like `en`, or its
  English name. For Hindi, write `hin`, as `hi` means hearing impaired.
- `forced` marks subtitles for foreign parts only.
- A `Subs` or `Subtitles` folder beside the video works too. If the folder has
  several videos, give each its own: `Subs/<video's name>/English.srt`.

## Posters and other artwork

Your own pictures are used before the ones Pley finds. `.png` and `.webp` work
too.

| For | File |
|---|---|
| A movie or show | `poster.jpg` in its folder |
| Its background | `fanart.jpg` in its folder |
| A season | `poster.jpg` in the season's folder, or `season01-poster.jpg` in the show's |
| An episode | `<file name>-thumb.jpg` beside it |
| A movie that shares its folder | `<file name>-poster.jpg` beside it |

## If it doesn't work

- **Seasons show up as separate shows.** Folders like `Paper.Lanterns.S02.1080p`
  are directly in the library. Move them into one folder with the show's name.
- **Several movies have the same poster.** A `poster.jpg` in a shared folder goes
  to all of them. Rename it after its movie, like `Orbit (2024)-poster.jpg`.
- **An episode is listed by its file name.** Add its number, like `S01E02`.
