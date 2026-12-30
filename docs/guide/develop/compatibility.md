# Plex and Jellyfin APIs

Pley answers much of Plex's API and much of Jellyfin's, so what you write for either
can work with it. Tools that exist already are in
[Connect other tools](../integrations.md).

## Reach the APIs

Both answer on Pley's own port, 7539, and are on from the start. An administrator can
[give each a port of its own](../integrations.md#give-an-api-its-own-port) or turn it
off.

| | Plex-compatible | Jellyfin-compatible |
|---|---|---|
| Usual port of its own | 32400 | 8096 |
| Calls itself | Version `1.41.0.0-pley.` and Pley's version | `Jellyfin Server` 12.4.0 |
| Answers in | XML, or JSON with `Accept: application/json` | JSON |
| Answers without a token | `GET /identity` | `GET /System/Info/Public` |

On port 7539, Pley knows a Plex request by its `X-Plex-…` headers. Send the token as a
header or in the query with every request.

## Get a token

The person who runs your tool
[makes a token in Pley](../integrations.md#make-a-token) and chooses what it may do.
It starts with `pley_ct_`. A token from [Pley's own API](api.md) doesn't work here, and
this one doesn't work there.

| In Pley | What it allows |
|---|---|
| **Watch** | Browse and play, and change the account's own watch state, ratings and playlists. Every token has it |
| **See everyone's activity** | Read every account's streams and history, and where files are |
| **Manage libraries** | Scan, edit details, artwork and collections, and stop anyone's stream |

Only administrators can give the last two. To manage libraries and read file paths, a
tool needs both. No token can change accounts or the server's settings.

| API | Where |
|---|---|
| Plex | `X-Plex-Token`, as a header or in the query |
| Jellyfin | `Authorization: MediaBrowser Token="…"`, `X-Emby-Token`, or `api_key` in the query |

A Jellyfin app can also sign in with a name and password, at
`POST /Users/AuthenticateByName`, and gets a token that can only watch. Accounts with
two-step sign-in, and servers that require it, need a token from Pley instead.

- `401` means the token was revoked, went 90 days without use, or comes from an
  address it isn't allowed on. Changing the account's password ends it too.
- `403` means the token may not do what you ask.

## Try the Plex-compatible API

```sh
curl "http://192.168.1.10:7539/library/sections" \
  -H "X-Plex-Token: TOKEN" \
  -H "Accept: application/json"
```

With python-plexapi, which Pley is tested with:

```python
from plexapi.server import PlexServer

pley = PlexServer("http://192.168.1.10:7539", "TOKEN")
for movie in pley.library.section("Movies").all():
    print(movie.title, movie.year)
```

- **Ids**: a title's `ratingKey` is its id in Pley. For a collection it is the id
  plus 1,000,000,000, and for a playlist the id plus 2,000,000,000.
- **Paging**: `X-Plex-Container-Start` and `X-Plex-Container-Size`, as headers or in
  the query.
- **Filters**: one that Pley can't apply, like `hdr`, audio language, subtitle
  language, country or network, answers `400`.
- **Scans**: `GET /library/sections/{id}/refresh?path=…` scans the folder a new file
  is in. A path outside the library's folders scans the whole library. Needs **Manage
  libraries**.
- **Notifications**: the WebSocket `/:/websockets/notifications` reports playback,
  new titles and scans.
- **Editions**: `editionTitle.value` names a movie's edition, up to 100 characters.
- **Artwork**: upload the file, up to 25 MB. Pley fetches a picture by its `https`
  address only from the services its own metadata comes from, ThePosterDB and
  `raw.githubusercontent.com`.

## Try the Jellyfin-compatible API

```sh
curl "http://192.168.1.10:7539/UserViews" \
  -H 'Authorization: MediaBrowser Token="TOKEN"'
```

- **Ids** are 32 hexadecimal digits. Take them from an answer, because they aren't
  Pley's own ids.
- **Accounts**: a `userId` other than the token's own answers `403`, for
  administrators too. To read another account, use a token made on it.
- **Playing**: `POST /Items/{id}/PlaybackInfo` with a `DeviceProfile` returns the
  file, or an HLS address in `TranscodingUrl` when the device can't play the file as
  it is.
- **Watched**: `POST /UserPlayedItems/{id}` keeps the date you send as `datePlayed`.
- **Subtitles**: `GET /Items/{id}/RemoteSearch/Subtitles/{language}` finds them on
  OpenSubtitles, and a `POST` to the same path with the subtitle's id instead of the
  language adds one. `POST /Videos/{id}/Subtitles` adds your own file.
- **Scans**: `POST /Library/Media/Updated` with the paths that changed, or
  `POST /Library/Refresh` for every library. Both need **Manage libraries**.
- **What's playing**: `GET /Sessions` lists everyone's streams with **See
  everyone's activity**, and none without it.

## What neither API has

- Audiobooks and Live TV.
- Sign-in through plex.tv or Quick Connect.
- Finding the server on the network. Ask for its address.
- Remote control of another player.
- Webhooks. Follow the notifications, or ask for the sessions every few seconds.

The Plex-compatible API also has no photos, theme music or collection modes. The
Jellyfin-compatible API has no SyncPlay, lyrics, instant mixes, shared playlists,
plugins or scheduled tasks.

[COMPATIBILITY.md](../../COMPATIBILITY.md) has every endpoint, how each filter works,
and which apps have been tried.
