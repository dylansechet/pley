# Your media goes here

Pley's container sees this folder read-only, as `/media`. Keep movies, shows,
music and audiobooks apart, and add one library per folder in **Settings →
Libraries**: `/media/Movies`, `/media/TV Shows` and so on. Pley never changes or
moves your files, and git ignores what you add here.

To use media you already have, set `PLEY_MEDIA_DIR` in `.env` to its folder
instead.

```text
media/
├── Movies/
│   ├── The Night Train (2019).mkv
│   └── Orbit (2024)/
│       ├── Orbit (2024).mkv
│       └── Orbit (2024).en.srt
├── TV Shows/
│   └── Paper Lanterns (2022)/
│       └── Season 01/
│           ├── Paper Lanterns - S01E01.mkv
│           └── Paper Lanterns - S01E02.mkv
└── Music/
    └── The Lowlights/
        └── Night Ferry (2020)/
            ├── 01 - Lantern Song.flac
            └── cover.jpg
```

[Naming movies and shows](https://pley.media/docs/libraries/naming) covers
editions, ids, extras, subtitles and artwork, and
[Music and audiobook files](https://pley.media/docs/libraries/music-and-audiobooks)
the rest. In this repository they are
[naming.md](../../../docs/guide/libraries/naming.md) and
[music-and-audiobooks.md](../../../docs/guide/libraries/music-and-audiobooks.md).

Two shows of the same name are told apart by the years in their folders' names,
or by an id there or in `tvshow.nfo`.
