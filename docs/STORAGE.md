# Storage

What Pley keeps on disk, how to back it up, restore or move it, and how it
is cleaned up. Everything lives in the data folder (`--data-dir`, see [the
options](guide/reference/configuration.md#folders)). The guide has
[where that folder is](guide/reference/data-folder.md) on each system, and the
steps to [back it up and restore it](guide/server/backups.md) and to
[move it](guide/server/move.md). This page has what is behind them.

Your media and the artwork next to it are only read, never moved or changed.
Live TV's recordings, once an administrator turns recording on, go in
`recordings/` in the data folder, or in a recordings folder an administrator
chooses, and are deleted for their age, their series or to make room only as
the settings say ([API.md](API.md#recordings)). They aren't media of a
library: they show in Live TV alone.

## The data folder

```
<data>/
  pley.toml             the config file (unless --config names another)
  pley.db               the database (SQLite, WAL: also pley.db-wal, -shm)
  pley.lock             held while Pley runs: one server per data folder
  secret.key            encrypts authenticator secrets, keys hashes and proofs,
                        and is the key AirPlay devices are paired with
  server-id             the server's id (discovery, apps); older versions'
                        plex-machine-id is renamed to it
  metadata/blobs/       pictures that are metadata, named by their SHA-256
  media/ab/<fingerprint>/
    thumb.jpg           frame grab (movies and episodes without a still)
    trickplay/          seek-bar previews (sprite sheets)
    chapters/<n>.jpg    chapter pictures, cut from the previews
  subtitles/<file_id>/  subtitles people added, as UTF-8 .srt/.vtt/.ass/.ssa
  avatars/              profile pictures
  backups/              database backups
  cache/                safe to delete; old files are removed (see Clean-up)
  transcode/            the managed transcoder's work folder
  recordings/           Live TV's recordings (see Recordings)
  logs/pley.log         the server log, then pley.log.1 to .3 (10 MB each);
                        read in Settings → Troubleshooting
  tmp/                  temporary files of the Windows service
```

- **Pictures** (downloaded artwork, uploads, embedded album covers, people's
  photos) are stored once however many items use them. The database refers
  to them as `blob:<sha256>.<ext>`, never by absolute path, so you can move
  or remount the data folder (Docker). Downloads remember their URL, so a
  refresh that finds the same URL reuses the stored copy. Local artwork
  (`poster.jpg`, `fanart.jpg`, `cover.jpg`, …) is referenced by its path and
  always wins.
- **Generated files** are named by the media file's fingerprint (its
  OpenSubtitles hash: size plus a checksum of its first and last 64 KiB), so
  they follow a file that is moved or renamed. A changed file gets a new one.
- **`transcode/`** holds stream segments, the transcoder's caches and
  converted downloads; the transcoder prunes it
  ([TRANSCODER.md](TRANSCODER.md#work-folder)). Settings → Transcoder,
  `--transcode-dir` or `transcode_dir` in `pley.toml` move it elsewhere.
- Pley never writes next to your media.

## Recordings

Live TV's recordings go in `recordings/` in the data folder, Pley's own
recordings folder, unless an administrator chooses another in
**Settings → Live TV → Recording**; `recordings_dir` in `pley.toml`,
`--recordings-dir` or `PLEY_RECORDINGS_DIR` move Pley's own elsewhere. In
[deploy/docker](../deploy/docker/README.md#recording-live-tv)'s `.env`,
`PLEY_RECORDINGS_DIR` is something else: the folder on the host that Compose
mounts for them.

```
recordings/
  .pley-recordings/     recordings under way
  Show/Season 01/Show - S01E02 - Subtitle.ts
  Show/Show - 2026-12-20 - Subtitle.ts
  Films/Title/Title.ts
```

- An hour of HD takes about 8 GB. Where the data folder is on a small
  disk (a system disk, Docker's `/config`, Unraid's appdata), choose a
  recordings folder on a larger one
  ([how](guide/live-tv/recordings.md#record-to-another-disk)). With the most
  space set to Automatic, recordings on the data folder's disk take at most
  half of the space that is free there and that they already use, so they
  never crowd out the database.
- A recording's path is kept relative to the data folder when it's in
  it: copying the whole data folder to another computer, or restoring it,
  keeps its recordings. One in a folder of its own is kept by its full
  path, and that folder moves with it at the same path.
- Backups of the database don't take recordings. A backup of the whole
  data folder does, unless it leaves `recordings/` out.
- A recordings folder can't be inside or above a library's folder, and a
  library's can't be inside or above it, so no recording shows in a
  library too.

## Backups

- **Daily**: once a day, and at start when the last backup is over a day
  old, Pley writes `backups/pley-YYYY-MM-DD-HHMM.db` (the time in UTC) with
  SQLite's `VACUUM INTO` while it runs. Each copy is checked; the last three
  are kept. While the check at start finds the database damaged, no daily
  copy is made, so the good ones stay.
- **Before an upgrade**: before a new version changes the database schema,
  Pley writes a checked `pley-YYYY-MM-DD-HHMM-before-upgrade.db`, and doesn't
  start if it can't (a full disk, say). It is kept until the next upgrade.
- **On demand**: **Settings → Dashboard → Storage → Back up now**, or `POST
  /api/system/backups`. Such a copy counts among the three. `GET
  /api/system/backups` lists them, with the result of the database check that
  runs at every start.

A backup holds the database alone. `secret.key`, `server-id`, `pley.toml`,
pictures, added subtitles and recordings aren't in it. It is also on the disk
it protects, so copy the data folder to another one as well.

Daily and on-demand backups leave search's indexes empty. Pley makes them
from the library and its people alone, and they are about an eighth of a
large library's database. Pley fills them again the first time it opens a
restored backup, in a few seconds for a large library. While a backup is
written, `backups/` briefly holds a second copy, with the indexes, beside
it. A copy made before an upgrade keeps its indexes: it is restored with
the version Pley had before the upgrade, which may not know how to fill
them again.

Never copy `pley.db` while Pley runs: recent changes live in `pley.db-wal`,
so the copy would be stale or inconsistent. Use a backup.

**To restore one** ([step by step](guide/server/backups.md#restore-a-backup)):
stop Pley, move `pley.db`, `pley.db-wal` and `pley.db-shm` aside, copy the
backup to `pley.db`, and start Pley. A version older than the one that wrote
the backup refuses it when the schema changed in between, as it refuses the
database of a newer Pley: to go back, restore the copy made before the
upgrade ([how](guide/install/updating.md#go-back-to-an-older-version)).

**To move Pley to another computer**
([step by step](guide/server/move.md)): stop it and copy the whole data
folder. Without `secret.key`, people with two-step sign-in must use a
recovery code and set it up again (or an administrator turns it off for
them), Automatic quality forgets the networks it measured, and AirPlay
devices must be paired again. Without `secret.key` or `server-id`, apps no
longer recognize the server ([API.md](API.md#telling-servers-apart)): they
say another device answers at its address until they sign in again, and the
desktop app until the server is forgotten and connected again.

## Clean-up

Runs after scans that removed items, once a day, and on demand (**Settings →
Dashboard → Storage → Clean up**, or `POST /api/system/storage/clean`). `GET
/api/system/storage` reports the space used.

- Pictures and media folders nothing uses any more (a removed movie, a
  replaced poster) are removed.
- Nothing younger than an hour is removed, nor anything handed out in the
  last hour, however old. This is checked right before each removal.
- Added subtitles go once their media file leaves its library.
- Cache files go at the age below. Their names come from their source (path,
  size, modification time), so stale ones are never asked for again, and a
  file needed later is made again.

| Folder | What | Kept for |
|---|---|---|
| `cache/images` | resized pictures | 30 days |
| `cache/covers` | albums known to have no embedded cover | 30 days |
| `cache/subtitles` | subtitles converted to WebVTT, picture subtitles copied into Matroska (`.mks`) | 90 days |
| `cache/fingerprints` | audio fingerprints, and key frames with subtitle cues of the ends of files (intro and credits detection) | 90 days |
| `cache/bif` | seek previews as Roku's player and Plex apps take them (BIF), cut from the previews when asked for | 30 days |
| `cache/live/pictures` | Live TV channel logos and program pictures | fetched again after 7 days; removed after 30 days unused, or oldest first past 256 MB |
| `cache/live/downloads` | guide files being read | emptied at every start |
| `cache/live/silicondust` | each HDHomeRun's guide as last read from SiliconDust, read again until SiliconDust is asked the next day | replaced at each read; removed with its source |
| `cache/collections` | collections' posters Pley draws from their items' posters | 30 days |
| `cache/library-covers` | libraries' covers Pley draws from their titles' posters and backdrops (JPEG, 1280 × 720), one for each set of pictures shown | 30 days |
| `cache/discover` | TMDB's pictures for Discover and requests, as `<size>/<file>` (TMDB's size and file name), with no database row | 30 days, or oldest first past 256 MB |
