# Pley HTTP API (v1)

The API the web app and Pley's own apps use (Android, desktop, Kodi, Roku,
Samsung, LG and Home Assistant, and the Xbox and Apple apps, which are in
development), for anyone writing a client or a script. [Use the
API](guide/develop/api.md) in the guide is the place to start: it signs an app
in and makes its first requests. Tools built on Plex's API (Kometa, Tautulli,
`python-plexapi`) and Jellyfin's apps go through the Plex- and
Jellyfin-compatible APIs instead, with tokens of their own that this API
refuses: [COMPATIBILITY.md](COMPATIBILITY.md).

The API is written down in two places:

- **This page** explains how things behave and why: signing in, who sees what,
  how a play is decided, what a player has to do.
- **An OpenAPI 3.1 description** lists every route, with its parameters, every
  field and every answer. Read it as a reference at
  <https://pley.media/docs/api/reference/>, or make a client from it.

The description is in [apps/server/openapi](../apps/server/openapi):
`openapi.yaml` has what every area shares, and each area has a file of its own.
`bun scripts/openapi.mjs openapi.json` joins them into one file. The server's
tests compare every answer they get with it, and fail when a route isn't in it.
`bun scripts/openapi.mjs --check` lists what is wrong with the files, without a
build. A route you add or change goes in both places.

The base URL is the server's address with `/api`:
`http://pley.local:7539/api`, or `https://media.example.com/api` behind a
reverse proxy. Sign in with `POST /api/auth/login` and send the token it
answers as `Authorization: Bearer <token>`; the web app uses the `HttpOnly`
cookie the same call sets. Apps by other publishers, and Pley's own apps,
sign in through OAuth 2.1 instead and get tokens limited to what the person
allowed ([Apps](#apps-oauth-21)). [Authentication](#authentication) has the
details.

## Contents

- [Conventions](#conventions)
- [Authentication](#authentication): [Who](#who), [Headers](#headers),
  [CORS for TV apps](#cors-for-tv-apps), [Errors](#errors)
- [Types](#types)
- [Public endpoints](#public-endpoints), [Auth](#auth),
  [Two-step sign-in](#two-step-sign-in), [Your account](#your-account),
  [Language](#language), [Compatibility tokens](#compatibility-tokens)
- [Apps (OAuth 2.1)](#apps-oauth-21): [Discovery](#discovery),
  [Telling servers apart](#telling-servers-apart),
  [Signing in](#signing-in), [Tokens](#tokens), [TVs](#tvs),
  [Lifetimes and limits](#lifetimes-and-limits), [Scopes](#scopes),
  [Signed-in apps](#signed-in-apps), [Profiles](#profiles),
  [Pley's own apps](#pleys-own-apps),
  [Apps by other publishers](#apps-by-other-publishers),
  [The consent page's endpoints](#the-consent-pages-endpoints)
- [Access rules](#access-rules)
- [Libraries](#libraries), [Items](#items),
  [Added subtitles](#added-subtitles)
- [Home & search](#home--search), [Continue Watching](#continue-watching),
  [My List](#my-list), [Cast and crew](#cast-and-crew),
  [Collections](#collections), [Playlists](#playlists)
- [Playback](#playback): [Play request](#play-request),
  [The audio track](#the-audio-track), [Keyed URLs](#keyed-urls),
  [Network memory and speed test](#network-memory-and-speed-test),
  [Version 2](#version-2), [HDR transcodes](#hdr-transcodes),
  [Several sizes](#several-sizes),
  [Dolby Vision remuxes](#dolby-vision-remuxes)
- [Downloads](#downloads)
- [Intro and credits detection](#intro-and-credits-detection),
  [Library work](#library-work)
- [Watch history](#watch-history)
- [Activity & events](#activity--events):
  [Stopping a stream](#stopping-a-stream),
  [Remote control](#remote-control), [Casting](#casting),
  [Watch state on other devices](#watch-state-on-other-devices)
- [Live TV](#live-tv)
- [Users](#users-admin), [Invitations](#invitations),
  [System](#system-admin), [Moving from Plex](#moving-from-plex-admin)

## Conventions

- Every endpoint is under `/api`. Unknown `/api` paths answer `404`.
- Requests and responses are JSON with `snake_case` keys, unless a row says
  otherwise.
- Timestamps are unix seconds. Durations and positions are milliseconds.
  Ids are integers unless stated otherwise.
- A field without a value is `null` or left out. The [types](#types) write the
  first as `| null` and the second with `?`: treat both the same.
- Paging: `GET /api/libraries/{id}/items` and `GET /api/history` take
  `offset` and `limit` and answer a `total` that counts every match, not
  just the page.
- API answers carry `Cache-Control: no-store` unless a row says otherwise.
- Text answers over 1 KiB are compressed when the request accepts it; media,
  images and the event stream never are.
- A request still running after 30 minutes answers `408`.
- The compatibility APIs, when they answer on the same port (both do by
  default), answer only requests that are their own (a path only one has,
  or its headers or token on a path both have).
  `/api/…` and `/.well-known/…` always belong to this API.

## Authentication

`POST /api/auth/login` signs in (so do `/api/setup`, `/api/auth/switch` and
accepting an invitation). The answer sets an `HttpOnly` cookie named
`pley_token`. Clients that send no `Origin` header (not browsers) also get
the token in the body; a browser keeps it in the cookie only, so no script
on the page sees it. Signing in with the cookie of an earlier sign-in ends
that one's session, which the new cookie takes the place of.

Every endpoint but the `public` ones takes the token in one of these:

| Where | Notes |
|---|---|
| `pley_token` cookie | the web app: `<img>`, `<video>` and hls.js requests carry it (same origin) |
| `Authorization: Bearer <token>` | the only place an app's token may go |
| `X-Pley-Token: <token>` | |
| `?token=<token>` | for external players such as VLC |

A missing or invalid token answers `401`; a non-administrator on an `admin`
route, `403`.

Apps sign in through OAuth ([Apps](#apps-oauth-21)). Their access tokens
(`pley_at_…`) go in `Authorization: Bearer` only, and the compatibility APIs
refuse them. Refusals of an app's token carry `WWW-Authenticate`
(RFC 6750 §3):

| Status | `code` | `WWW-Authenticate` | When |
|---|---|---|---|
| `400` | `bad_request` | `Bearer error="invalid_request"` | the token was sent anywhere but `Authorization` |
| `401` | `unauthorized` | `Bearer error="invalid_token"` | expired, signed out or unknown token; a refresh token sent as a bearer token; a disabled account |
| `403` | `insufficient_scope` | `Bearer error="insufficient_scope", scope="play"` | the token's scopes don't open the route. `scope` names the one that would; it is left out when none does ("apps can't do that: use Pley's web app") |

Tokens for other apps (`pley_ct_…`), which apps and tools that use the
compatibility APIs hold, open nothing here: wherever one is sent, the
answer is `401` with `code` `unauthorized`, `WWW-Authenticate: Bearer
error="invalid_token"` and the message "tokens for other apps work on the
Plex- and Jellyfin-compatible APIs only"
([Compatibility tokens](#compatibility-tokens)).

### Who

Each endpoint table has a **Who** column:

| Who | May call |
|---|---|
| `public` | anyone, without a token |
| `user` | any signed-in user; an app's token is refused (`403 insufficient_scope`) |
| `any app` | any signed-in user, and every app's token |
| `user`, and `server` | any signed-in user; of apps' tokens, only one allowed `server` |
| `library`, `play`, `playlists`, `profiles`, `requests`, `approvals`, `activity` | any signed-in user, and an app's token with that [scope](#scopes) (`HEAD` as `GET`); with `play` or `activity`, `activity` or `server`, a token with either |
| `admin` | administrators only (`403` for others); of apps' tokens, only Pley's own allowed [`server`](#scopes) on an administrator's account, on the routes that scope opens |
| `page` | Pley's consent page only ([its endpoints](#the-consent-pages-endpoints)) |

### Headers

- Every answer carries `X-Content-Type-Options: nosniff`,
  `X-Frame-Options: DENY`, `Referrer-Policy: same-origin`,
  `Cross-Origin-Opener-Policy: same-origin` and a `Content-Security-Policy`
  that loads only Pley's own scripts and styles.
- Every answer, the compatibility APIs' included, carries
  `X-Robots-Tag: noindex, nofollow`, and `GET /robots.txt` (`public`)
  answers `User-agent: *` and `Disallow: /`: search engines are asked to
  list nothing of a server reachable from the internet.
- Password checks queue, a few at a time. One that has waited 10 seconds
  answers `503`, as does one the server hasn't the memory for: neither
  counts as a wrong password or PIN.

### CORS for TV apps

Pley's Samsung app is a web app loaded from the TV itself, as the LG app
was before it became a native app, and a TV's web engine applies CORS.
Their requests come with `Origin: file://`, `null` or an `app://` address.
For those origins only, the API and
`/.well-known/oauth-authorization-server` answer CORS:

- a preflight lets `Authorization`, `Content-Type`, `Accept` and `Range`
  through, for 10 minutes;
- answers carry `Access-Control-Allow-Origin: *` and expose
  `WWW-Authenticate`, `X-Pley-Complete`, `ETag`, `Content-Range` and
  `Retry-After`.

A wildcard origin never lets a page read an answer made with cookies, so
these answers only carry what a token in `Authorization` opens. Keyed
media addresses answer CORS to every origin ([Keyed URLs](#keyed-urls)). The consent
page's endpoints (`/api/oauth/requests…`, `/api/oauth/device/verify`) never
answer CORS. A server's proof (`/api/server` with a `challenge`,
[Telling servers apart](#telling-servers-apart)) isn't made for any other
`Origin`, nor for `Origin: null` unless the User-Agent says webOS, as LG's
runtime does (`403`): a website's page in a sandboxed frame sends `null`
too, and can't set that header.

### Errors

Most errors carry:

```json
{ "code": "not_found", "message": "item 42 not found" }
```

Go by the status and the `code`: `message` is for people, and its words change.

| `code` | Status | When |
|---|---|---|
| `bad_request` | `400` | |
| `unauthorized` | `401` | |
| `two_step` | `401` | the account has two-step sign-in, and the code is missing or wrong |
| `two_step_setup` | `401` | the server requires two-step sign-in, and the account sets it up first: the body also has `setup`, the secret to add to an authenticator app ([Two-step sign-in](#two-step-sign-in)) |
| `forbidden` | `403` | |
| `insufficient_scope` | `403` | an app's token on a route its scopes don't open |
| `not_found` | `404` | also anything the user [may not see](#access-rules) |
| `conflict` | `409` | |
| `video_not_converted` | `409` | a play or a download that needs its video converted, on a server that [converts none](#a-server-that-converts-no-video) |
| `session_stopped` | `410` | the playback session was [stopped from elsewhere](#stopping-a-stream); the body also has `"error": "session_stopped"`, and `message` is what the person who stopped it wrote, or `null` |
| `too_many_requests` | `429` | attempt limits, below |
| `internal` | `500` | |
| `not_implemented` | `501` | |
| `unavailable` | `503` | |

Some routes have codes of their own, and errors with more fields (`setup`,
`retry_at`), which their sections give: [Auth](#auth),
[Remote control](#remote-control), [Casting](#casting), [Requests](#requests),
[Live TV](#live-tv) and [Moving from Plex](#moving-from-plex-admin) among them.

Some errors have no such body:

- A path, query or body the server can't read (a word where an id goes, JSON
  that doesn't parse, no `Content-Type: application/json`, a value a field
  doesn't take) answers `400`, `415` or `422` in plain text, and a body that is
  too large, `413`. Requests, the network memory, commands to a player, casts
  and pairing answer `400 bad_request` for a body they can't read.
- `405`, for a method the path doesn't have, and `408`
  ([Conventions](#conventions)) have no body.

**Attempt limits.** Sign-in, PIN, password and code attempts: 5 failures in
15 minutes, counting attempts still being checked. Sign-ins count per
account from each address (an IPv6 /64 on the internet counts as one), and
50 from all addresses together. Then `429`.

The OAuth token and revocation endpoints answer errors in OAuth's own form
instead (see [Tokens](#tokens)).

---

## Types

```ts
type Id = number;        // a library's, item's, file's or user's id is never reused, also once deleted
type Timestamp = number; // unix seconds

interface User {
  id: Id;
  username: string;
  name: string;                     // display name, or the username
  display_name: string | null;
  is_admin: boolean;
  managed: boolean;                 // profile without a password, reached by switching
  home: boolean;                    // listed in the household's profile switcher
  has_pin: boolean;
  avatar_url: string | null;
  avatar_color: string | null;      // "#38bdf8"
  all_libraries: boolean;           // false: only `library_ids`
  library_ids: Id[];
  max_age: number | null;           // age limit for movies and shows; null = none
  max_age_system: string | null;    // the rating system the limit is shown in, a country ("GB") or "age";
                                    // null = the server's country's (see Access rules)
  birth_month?: string;             // in /api/users only, when the limit follows a birthday: "2015-03"
  show_labels?: string[];           // in /api/users only: labels whose titles it sees above its age limit
  hide_labels?: string[];           // in /api/users only: labels whose titles it never sees (see Access rules)
  disabled: boolean;
  created_at: Timestamp;
  // Default tracks for titles without a remembered choice (see Your account):
  audio_language: string | null;    // ISO 639 code ("eng", "fr"); null = the file's default track
  subtitle_language: string | null; // null = the audio language
  subtitle_mode: "off" | "forced" | "foreign" | "always";
  language: "en" | "fr" | "es" | "de" | "pl" | "tr" | "zh-CN" | "zh-TW" | "ja" | "ko" | null; // the language Pley is in for the account; null = automatic (see Language)
  has_password: boolean;            // false: a managed profile, or an account without a password
  two_step: boolean;                // two-step sign-in is on
  request_access: "off" | "ask" | "auto"; // Requests: may not ask, asks an administrator, or approved as
                                    // made. Administrators: "auto" (in /api/auth/me, "ask" for an app by
                                    // another publisher: what asking from there does). Left out when made,
                                    // and for an invitation's accounts: "off" for managed profiles and
                                    // accounts with an age limit, else "ask". Adding an age limit to an
                                    // "ask" account makes it "off", unless the same change sets it
}

type LibraryKind = "movies" | "shows" | "music" | "audiobooks";

interface Library {
  id: Id;
  name: string;
  kind: LibraryKind;
  mixed: boolean;                   // a video library with a type for each folder
  folder_kinds?: ("auto" | "movies" | "shows")[]; // in paths order, only when mixed and paths are visible
  paths: string[];                  // empty except for administrators (not their apps' tokens, but for Pley's own allowed `server`)
  item_count: number;               // top-level items (movies, shows, artists, audiobooks) this user can see
  created_at: Timestamp;
  scanned_at: Timestamp | null;
  scanning: boolean;                // a scan is queued or running
  labels_pending?: boolean;         // when true: a Plex import is bringing Plex's labels to it, and profiles
                                    // with labels they never see don't see it until a run finishes
  tmdb_collections: boolean;        // Pley makes collections from TMDB in it; only a movie or mixed library uses it,
                                    // and the others are always true
}

interface LibraryCover {
  kind: "custom" | "drawn" | "none"; // an administrator's picture, one Pley drew from the library's
                                    // titles, or neither
  url?: string;                     // the picture, at a version that changes with what it shows; absent
                                    // when there is none
}

type ItemKind = "movie" | "show" | "season" | "episode" | "artist" | "album" | "track"
              | "audiobook" | "part"  // a book, and its files in order (one for an .m4b), which play
              | "extra";            // trailers and other bonus material (ItemDetail.extras)

interface UserState {
  position_ms: number;              // resume position, 0 if none
  watched: boolean;                 // containers: every leaf is watched
  play_count: number;
  last_played_at?: Timestamp;
  rating?: number;                  // the user's own rating, 0-10 (two points per star)
}

interface ItemSummary {
  id: Id;
  library_id: Id;
  kind: ItemKind;
  title: string;
  sort_title: string;               // part: its file's name, numbers padded ("part 0000000002"), which orders a book's parts
  year?: number;
  index?: number;                   // season, episode, track or part number
  parent_id?: Id;                   // episode: season; season: show; track: album; album: artist; part: audiobook
  parent_title?: string;
  parent_index?: number;            // episode: season number; track: disc number (not for parts)
  grandparent_id?: Id;              // episode: show; track: artist
  grandparent_title?: string;
  duration_ms?: number;
  rating?: number;                  // 0..10
  added_at: Timestamp;
  poster_url?: string;              // "/api/items/12/images/poster?v=1729600000" (append &w=<px>)
  backdrop_url?: string;
  thumb_url?: string;               // episode stills, video frame grabs (16:9)
  user_state: UserState;
  leaf_count?: number;              // show, season: episodes; artist, album: tracks; audiobook: parts
  viewed_leaf_count?: number;       // show, season: watched episodes; audiobook: finished parts
  child_count?: number;             // show: seasons; artist: albums
  summary?: string;                 // lists: episodes only, or every kind with `summaries=1`; always in ItemDetail
  release_date?: string;            // "YYYY-MM-DD"
  extra_type?: string;              // kind "extra": trailer | featurette | behind_the_scenes | deleted_scene |
                                    // interview | scene | short | other
  media?: MediaSummary;             // only in library listings
  authors?: string[];               // audiobook: its writers, for the line under its cover
}

interface MediaSummary {            // a movie's best file, or a show's episodes together
  bitrate: number | null;           // bits per second (show: its episodes' average)
  size: number | null;              // bytes (show: all its episodes)
  width: number | null;
  height: number | null;            // show: its largest episode
  video_codec: string | null;       // null for shows
  dynamic_range: "sdr" | "hdr10" | "hdr10plus" | "hlg" | "dolby_vision" | null; // show: its best episode's
}

interface ItemDetail extends ItemSummary {
  original_title: string | null;
  tagline: string | null;
  genres: string[];
  studio: string | null;
  content_rating: string | null;    // "PG-13"
  content_rating_country?: string;  // "US": the country it's from, when known; its age is read with that
                                    // country's ratings, else the server's country's
  tmdb_id: number | null;
  imdb_id: string | null;
  locked_fields: string[];          // fields an administrator edited (PATCH /api/items/{id}), and "match"
                                    // after Fix Match
  nfo_fields: string[];             // fields the item's NFO file sets, named as locked_fields are
  labels?: string[];                // administrators only (not apps): the item's labels
  files: MediaFile[];               // empty for containers (show, season, artist, album); a movie's
                                    // default version first, then the tallest first (Versions)
  default_file_id?: number;         // movies: the version an administrator made the default (files[0]);
                                    // absent without one (Automatic)
  picked_file_id?: number;          // the version this user last picked, which their item page and a
                                    // play without file_id start with; absent without one
  markers: Marker[];                // intro and credits (Skip Intro, Skip Credits)
  extras: ItemSummary[];            // movies and shows: trailers first, then other bonus material (kind "extra")
  cast: Credit[];                   // actors in billing order; episodes: guest stars; seasons: the show's
  crew: Credit[];                   // creators, directors, writers, producers
  in_watchlist: boolean;            // in the user's My List (movies and shows)
  live_recording?: true;            // a Live TV recording: it plays, but is in no library (Recordings)
  book?: Book;                      // audiobooks only
}

interface Book {                    // from its first part's tags, else its folders (docs/guide/libraries/music-and-audiobooks.md)
  authors: string[];                // "Unknown Author" when nothing says
  narrators: string[];              // may be empty
  series: string | null;            // "Series X"
  series_index: number | null;      // the book's place in its series: 2, or 2.5 between two books
  openlibrary_id?: string;          // the Open Library work it is matched to: "OL21745884W"
  asin?: string;                    // the Audible recording it is matched to: "B08G9PRS1K"
}

interface Credit {
  id: Id;                           // the person: GET /api/people/{id}
  name: string;
  role: "actor" | "creator" | "director" | "writer" | "producer";
  character?: string;               // actors: the part played
  photo_url?: string;               // "/api/people/7/photo?v=…" (append &w=<px>)
}

interface PersonSummary {
  id: Id;
  name: string;
  photo_url?: string;
}

interface PersonDetail extends PersonSummary {
  credits: {                        // newest first; episode credits count towards their show
    item: ItemSummary;              // a movie or show
    roles: { role: Credit["role"]; character?: string; episodes?: number }[];
  }[];
}

interface Marker {
  file_id: Id;                      // markers belong to a file: versions can be different cuts
  kind: "intro" | "credits";
  start_ms: number;
  end_ms: number;                   // credits that run to the end of the file end at its duration:
                                    // only those bring Up Next (players allow 15 s before it)
  source: "chapter" | "fingerprint" | "frames";
}

interface MediaFile {
  id: Id;
  path: string;                     // the file name only, except for administrators (not their apps' tokens)
  size: number;                     // bytes (a `.strm` file's media's; 0 until it is known)
  container: string | null;         // "mkv" | "mp4" | "webm" | "avi" | "mp3" | "flac" | ...
                                    // ("strm": a `.strm` file whose media isn't known yet)
  duration_ms: number | null;
  bitrate: number | null;           // bits per second
  width: number | null;
  height: number | null;
  video_codec: string | null;       // ffprobe codec name: "h264", "hevc", "av1", ...
  audio_codec: string | null;       // codec of the default audio stream
  streams: MediaStream[];
  edition: string | null;           // the one an administrator set (Versions), else from `{edition-Final Cut}`
                                    // in the file's or its folder's name, or of a movie's, its words there
                                    // (`Film (2010) - Director's Cut`)
  parsed_edition: string | null;    // the edition the name gives, whether or not one was set
  edition_edited: boolean;          // an administrator set `edition` (to none when it is null)
  selected_audio: number | null;    // track to start with for this user (their choice, else their
                                    // defaults); null = the file's default. Not player-specific:
                                    // a play request picks that language's best track for its
                                    // player (see The audio track)
  selected_subtitle: number | null; // likewise; null = off
  audio_picked: boolean;            // true: the user picked selected_audio for the show or movie;
                                    // false: automatic, so a title's page names the language, not a track
  chapters: Chapter[];              // from the container, by start time, at most 1,000 (empty if none)
}

interface Chapter {
  start_ms: number;
  end_ms: number;
  title: string | null;
  thumb_url?: string;               // picture of the chapter, once the file has seek previews
}

interface MediaStream {
  index: number;                    // ffprobe stream index (below 1000); subtitle files next to the video
                                    // 1000-8999; added subtitles 9000-9999 (see Added subtitles)
  kind: "video" | "audio" | "subtitle";
  codec: string;
  language: string | null;          // ISO 639-2 as found in the file: "eng"
  title: string | null;
  default: boolean;
  forced: boolean;
  bitrate?: number;
  // video
  width?: number;
  height?: number;
  frame_rate?: number;
  bit_depth?: number;               // the probe's; 10 for HEVC it gave none for that is Main 10, or HDR with no profile
  hdr?: boolean;
  dynamic_range?: "sdr" | "hdr10" | "hdr10plus" | "hlg" | "dolby_vision"; // "hdr10plus": PQ with HDR10+ in its frames
  dv_profile?: number;              // Dolby Vision profile (5, 7, 8, …)
  dv_bl_compat?: number;            // DV base-layer compatibility id: 1 = HDR10, 2 = SDR, 4 = HLG,
                                    // 6 = Blu-ray HDR10 (profile 7), 0 = none
  dv_el?: "fel" | "mel";            // profile 7's enhancement layer: full (picture data) or minimal;
                                    // absent: not known
  dv_unnamed?: boolean;             // Dolby Vision found in the frames' RPUs, which the file doesn't name
                                    // (no configuration record): played as it is, its base layer shows
  decode_order_times?: boolean;     // frames timed in decode order, not display order: the video is converted
  dv_level?: number;                // Dolby Vision level (absent with dv_unnamed)
  hdr10plus?: boolean;              // Dolby Vision and PQ streams: HDR10+ in the first frames (absent: not
                                    // looked for). On Dolby Vision, true means Dolby Vision + HDR10+
  hdr10_metadata?: boolean;         // Dolby Vision and PQ streams: HDR10's mastering display metadata in the
                                    // first frames, which some tone mappers need (absent: not looked for)
  hdr10_peak?: number;              // Dolby Vision and PQ streams: the brightness HDR10's static metadata gives,
                                    // in cd/m² (MaxCLL, else the mastering display's peak), which tonemapx is
                                    // told; tonemap_lut reads the frames' own (absent: not said, or not looked for)
  // Clients name the dynamic range the same way everywhere: "Dolby Vision P8.1", "Dolby Vision P8.4",
  // "Dolby Vision P5", "Dolby Vision P7 FEL" (or MEL; "P7" when not known, never "P7.6"),
  // "Dolby Vision P8.1 + HDR10+", "HDR10+", "HDR10", "HLG". Badges shorten "Dolby Vision" to "DV".
  level?: number;                   // codec level as ffprobe gives it (HEVC 5.1 = 153)
  pix_fmt?: string;                 // "yuv420p10le", …
  interlaced?: boolean;
  rotation?: number;                // degrees counterclockwise the picture is turned to be shown (phone
                                    // video: 90 or -90); absent when not turned
  mirrored?: boolean;               // the display matrix that turns it mirrors it too; absent when not
                                    // turned, and in older probes
  sample_aspect_ratio?: string;     // its pixels' shape: "32:27" on an anamorphic DVD, "1:1" square; absent
                                    // in older probes
  has_b_frames?: boolean;
  closed_captions?: boolean;        // its frames carry captions (CEA-608 or CEA-708); absent in older probes
  color_transfer?: string;          // "smpte2084", "arib-std-b67", …
  color_primaries?: string;
  color_space?: string;
  // video and audio
  profile?: string;                 // codec profile as ffprobe names it: "Main 10", "High", "DTS-HD MA",
                                    // "Dolby TrueHD + Dolby Atmos"
  // audio
  channels?: number;
  channel_layout?: string;
  sample_rate?: number;
  // subtitle
  external?: boolean;               // a file next to the media, or added subtitles
  added?: boolean;                  // added subtitles (uploaded, or from OpenSubtitles); external too
  text_based?: boolean;             // srt/ass/webvtt/mov_text: true; pgs/vobsub/dvb: false (drawn by players that can, else burned in)
}

interface Hub {
  key: string;                      // "continue_watching" | "continue_listening" | "my_list" | "recently_added:<library_id>" | ...
  title: string;
  library_id: Id | null;            // null for a row of several libraries
  collection_ids: Id[];             // the collections it shows; opening the row opens them
  items: ItemSummary[];             // up to 30
}

interface SubtitleTrack {
  index: number;
  codec: string;
  language: string | null;
  title: string | null;
  default: boolean;
  forced: boolean;
  external: boolean;                // a file next to the video, or added subtitles
  text_based: boolean;
  url: string | null;               // WebVTT url for text subtitles; null for picture subtitles
  added: boolean;                   // added subtitles (see Added subtitles)
  deletable?: true;                 // added subtitles this user may delete (an administrator, or who added
                                    // them); left out otherwise
}

interface PlaybackInfo {
  session_id: string;
  method: "direct" | "remux" | "transcode";
  url: string;                      // direct: the file's url. Otherwise the HLS playlist: master.m3u8 for
                                    // version 2 players with hls.master_playlist and for an adaptive
                                    // stream, else index.m3u8
  hls: boolean;
  file_id: Id;
  duration_ms: number;
  audio_index: number | null;
  subtitle_index: number | null;    // the subtitle burned in (only when burn_subtitles)
  burn_subtitles: boolean;
  audio_converted: boolean;         // the audio is converted (also in a remux, where the video is copied)
  subtitles: SubtitleTrack[];       // every subtitle track of the file
  reasons: string[];                // why it isn't played as it is, one short sentence each
  reason: string | null;            // the same in one line
  auto_quality: string | null;      // the original converted: the closest quality players offer ("30m" =
                                    // 30 Mbps 4K, "20m", "15m" = 15 Mbps 4K, "12m", "8m", "4m", "2m");
                                    // null when a quality was asked for
  video_range: string | null;       // what the screen gets of HDR video, for the player's details (null for
                                    // SDR): "Dolby Vision P8.1", "Dolby Vision P7 FEL", "HDR10+", "HLG",
                                    // "HDR10 (Dolby Vision base layer, as this screen doesn't show Dolby
                                    // Vision)", "HDR10+ (Dolby Vision base layer, as this player doesn't
                                    // decode profile 7)": the base layer plays for the screen, the
                                    // player's profiles or level, a file or remux that doesn't name Dolby
                                    // Vision,
                                    // or HDR10+ in the stream; "as Dolby Vision isn't shown here" for a
                                    // player that lists no profiles (Kodi and Roku can't tell their
                                    // screen from their decoders);
                                    // "HDR10 (Dolby Vision base layer)" when the video is converted from it,
                                    // "Dolby Vision P8.1 (converted from P7 FEL)",
                                    // "Dolby Vision P8.1 (HDR10+ left out)",
                                    // "HDR10 (this screen doesn't show HDR10+)", "HDR10 (HDR10+ left out)",
                                    // "HDR10 (converted from HLG)", "SDR (tone-mapped)", and
                                    // "Dolby Vision P5 not decoded (wrong colors)" for a direct play the
                                    // player insisted on. Version 1 players don't say which HDR formats
                                    // their screen shows, so their HDR10+ is named as it is
  adaptive: boolean;                // the transcode comes in several sizes the player moves between
  live_bitrate: boolean;            // the video is converted, and PUT …/bitrate changes its bitrate as it
                                    // plays. Not for a player that moves between sizes itself
                                    // (hls.variants; see Several sizes), nor for fMP4 segments
  original_only?: boolean;          // true on a server that converts no video (`transcode_video` off): the
                                    // player's Quality menu offers the original alone, and its Automatic
                                    // stays there (QUALITY.md). Left out otherwise
  pts_offset_ms: number | null;     // how far the stream's timestamps run ahead of the file's (its start
                                    // taken off, as `.mks` subtitles are timed): 1400 for HLS in MPEG-TS,
                                    // wherever it started, 0 in fMP4 (fMP4 segments); null for a direct
                                    // play. A player that knows the timestamp
                                    // of the frame it shows (hls.js: media time + initPTS) draws picture
                                    // subtitles at that minus this
}
```

**`summaries=1`.** Lists leave out synopses (a big library's would be
several times larger). `summaries=1` in the query of `GET /api/hubs/home`,
`/api/libraries/{id}/items`, `/api/items/{id}/children`,
`/api/collections/{id}`, `/api/collections/merged`, `/api/playlists/{id}`
and `/api/search` brings every item's `summary`, for clients whose
information page shows only what lists carry (Kodi).

---

## Public endpoints

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/health` | `public` | `{ "status": "ok" }` |
| GET | `/api/server` | `public` | `{ id, name, language, date_format, time_format, version, commit, source, setup_required, setup_code_required, two_step_required, proof?, address? }` |
| GET | `/api/oauth/device/qr?code=` | `public` | where to type a TV's code, as a QR code (PNG): see [TVs](#tvs) |
| POST | `/api/setup` | `public` | `{ username, password, setup_code }` → `{ user: User, token? }`: creates the first (admin) account and signs in |
| POST | `/api/auth/login` | `public` | `{ username, password, code?, setup_id? }` → `{ user: User, token?, recovery_codes? }` |
| GET | `/robots.txt` | `public` | asks every crawler to fetch nothing ([Headers](#headers)) |

- `/api/server`: `id` is the one [discovery](#discovery) answers with.
  `language` is the server [language](#language), for devices in a language
  Pley doesn't have. `date_format` and `time_format` are the formats every
  device writes dates and times in while its own are Automatic (`"auto"`
  when an administrator chose none). With `?challenge=…&proof_id=…` it also
  answers `proof` and `address`, for an app making sure this is its server
  ([Telling servers apart](#telling-servers-apart)). `commit` is the build's
  short hash, `"unknown"` when built without the repository. `source` is
  where the server's source code is offered; the web app's Account page
  links to it. The setup code is in the server's log. `two_step_required`:
  the server requires two-step sign-in of every account with a password
  ([Two-step sign-in](#two-step-sign-in)), so signing in may set it up
  first.
- `/api/setup`: `409` once a user exists; `403` without the right
  `setup_code`. 5 tries per 15 minutes from each address and 1000 from all
  addresses, then `429`.
- `/api/auth/login`: `401` for bad credentials. With two-step sign-in,
  `code` is a code from the authenticator app or a recovery code; without
  it, or with a wrong one, `401` with `code: "two_step"`. When the server
  requires two-step sign-in and the account doesn't use it yet, the same
  request sets it up: `401` with `code: "two_step_setup"` and `setup` (the
  secret, as `POST /api/me/two-step/setup` answers it, and its `id`) until
  `code` is the first code of that secret, sent with `setup_id`, its `id`;
  then the answer signs in and has `recovery_codes`, shown once. Only a
  request with `setup_id` gets the same secret again; any other gets a new
  one, which replaces it, so two people with the password never share
  one. Attempts are limited as in
  [Errors](#errors). A disabled account gets `403`, and its sessions stop
  working. It always makes a session: other apps and tools get a token of
  their own from Account → Profile and Security → Tokens for other apps, or by
  signing in to the Jellyfin-compatible API
  ([COMPATIBILITY.md](COMPATIBILITY.md#tokens-for-other-apps)).

## Auth

| Method | Path | Who | What |
|---|---|---|---|
| POST | `/api/auth/logout` | `public` | `204`, cookie cleared; ends the session of the token sent, if any. With an app's token, wherever it was sent, signs that app out (its whole grant ends); with a compatibility token, revokes it. `403` when another site's page asks with no token in a header, as for any change made with the cookie |
| GET | `/api/auth/me` | `any app` | `User` |
| PUT | `/api/auth/password` | `user` | `{ current_password, new_password }` → `204` |
| GET | `/api/auth/profiles` | `user` | `User[]`: home profiles this user can switch to (empty for non-home users) |
| POST | `/api/auth/switch` | `user` | `{ user_id, pin?, password?, code?, setup_id?, ticket? }` → `{ user, token?, recovery_codes? }`: this device becomes that profile |

- `GET /api/auth/me` with an app's token: `User & { scope: string,
  account_admin?: boolean }`. `scope` is what the app was allowed
  (`"library play"`); `is_admin`, `all_libraries` and `max_age` are the
  app's rights (`is_admin` is always false); `account_admin`, for Pley's own
  apps only, whether the account is an administrator who allowed the app
  (false for an app someone else allowed, and for any app a cast switched
  to an administrator's profile, until the profile is picked on the
  device).
- `PUT /api/auth/password` signs the user out everywhere but this device,
  signs out every app using the account or allowed by it, and ends the
  account's compatibility tokens.
- `POST /api/auth/switch` ends this device's old session. What the switch
  needs:
  - a profile with a PIN: the PIN. After 100 wrong PINs in a row it stops
    working until it is set again;
  - a profile without a PIN that can see more than yours (an administrator,
    a higher age limit, libraries yours can't open, titles that
    [label rules](#access-rules) keep from yours): its password, and its
    `code` with two-step sign-in, unless you are an administrator. One
    without a password, a managed profile, can't be switched to then:
    an administrator can give it a PIN;
  - any other profile without a PIN: nothing;
  - while the server requires two-step sign-in, a profile with a password
    that doesn't use it yet: its password, whatever else it has and
    whoever switches (`403` without one). Then it sets two-step sign-in up
    as a sign-in does (`two_step_setup` until `code` is the secret's first
    code, with `setup_id`), and the answer has its `recovery_codes`;
  - for a cast from another profile, `ticket`: the cast's `switch_ticket`, in
    place of the profile's PIN ([Casting](#casting)).

  `429` after 5 wrong tries in 15 minutes. A PIN refused is `403` with
  `code` `wrong_pin` (missing or wrong) or `pin_locked`, and a ticket that
  expired or was used, `ticket_spent`, as the apps'
  [switch-profile grant](#tokens) says by its `reason`.

### Two-step sign-in

Optional for each account with a password, unless an administrator
requires it of every one (below). After the password comes a 6-digit code
from an authenticator app (TOTP: SHA-1, 30-second steps) or one of ten
recovery codes. Each code works once. Wrong codes count like wrong
passwords; after 100 in a row only a recovery code signs in.
`pley reset-password` turns it off.

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/me/two-step` | `user` | `{ enabled, since: Timestamp \| null, recovery_codes_left }` |
| POST | `/api/me/two-step/setup` | `user` | `{ password, code? }` → `{ secret, uri, qr: { size, path }, expires_at, id }` |
| POST | `/api/me/two-step` | `user` | `{ code }` → `{ recovery_codes: string[] }`: turns it on, or moves it to the new secret |
| DELETE | `/api/me/two-step` | `user` | `{ password, code }` → `204`: turns it off; `403` while the server requires it |
| POST | `/api/me/two-step/recovery-codes` | `user` | `{ password }` → `{ recovery_codes }`: new codes; the old ones stop working |

- `setup` makes a new secret: `secret` is base32, `uri` its `otpauth://`
  URI (on a phone, a link to an authenticator app on it), and `qr` a QR
  code of it (`path` draws its dark modules on a `size`-wide grid).
- While it is on, `setup` moves it to another authenticator app, and takes
  `code` too: a code from the current app or a recovery code, as turning
  it off does (`401 two_step` without a right one). Until the new secret's
  first code, the current app keeps working.
- While the server can't use its `secret.key` (the log says why), `setup`
  answers `503` before checking anything, so no recovery code is spent,
  and codes from the authenticator app get `503` at sign-in: recovery
  codes still sign in.
- `POST /api/me/two-step` takes a code from the new secret within 30
  minutes, 5 tries (then `setup` again). It answers new recovery codes,
  shown once; after a move the old app's codes and the old recovery codes
  stop working.

**Requiring it.** An administrator who uses two-step sign-in can require
it of every account with a password (`require_two_step` in the
[settings](#system-admin), Settings → Server → Sign-in):

- Turning it on signs out everyone without it, on every device and app
  (sessions, apps acting as them or allowed by them, consent requests and
  codes in progress). Their sessions and app tokens stop working, and
  refreshes get `invalid_grant`, even ones that slip past the sign-out.
- Each sets it up at their next sign-in, right after the password, in the
  same request: `/api/auth/login` (above), an invitation's acceptance
  ([Invitations](#invitations)) and a switch to their profile
  ([Auth](#auth)) answer `two_step_setup` with the secret until its first
  code comes. Apps sign in on Pley's own pages, which do the same: a TV's
  person sets it up on the phone where they type the TV's code.
- Turning it off is refused (`403`): it can move to another app instead.
  An administrator turning it off for someone ([Users](#users-admin)) signs
  them out everywhere, and they set it up again at their next sign-in, as
  after `pley reset-password`.
- Managed profiles and accounts without a password have nothing to set up.
- While the server can't use its `secret.key` (the log says why, and
  `secret_key_ok` in [`/api/system`](#system-admin) is `false`), it stays
  required and nobody can set it up: a sign-in, invitation or switch that
  would set it up answers `503` instead, and makes no session or account.
  Accounts that use it sign in with a recovery code, and an administrator
  signed in so can stop requiring it.

## Your account

| Method | Path | Who | What |
|---|---|---|---|
| PATCH | `/api/me` | `user` | `{ display_name?, avatar_color?, audio_language?, subtitle_language?, subtitle_mode?, language? }` (`null` clears) → `User` |
| PUT | `/api/me/track-defaults` | `play` | `{ audio_language?, subtitle_language?, subtitle_mode? }` → the profile as [`GET /api/auth/me`](#auth) shows it |
| PUT | `/api/me/language` | `play` | `{ language }` (`"en"`, `"fr"`, `"es"`, `"de"`, `"pl"`, `"tr"`, `"zh-CN"`, `"zh-TW"`, `"ja"`, `"ko"`, or `null` for the server's) → the profile as [`GET /api/auth/me`](#auth) shows it |
| PUT | `/api/me/pin` | `user` | `{ pin: string \| null, password }` → `204`. 4–8 digits; `null` removes it; `403` for a wrong password, and for a managed profile (an administrator sets its PIN) |
| PUT | `/api/me/avatar` | `user` | raw image bytes (JPEG, PNG, WebP, GIF, BMP; ≤ 10 MB) → `User`. Stored as a 256 px square JPEG |
| DELETE | `/api/me/avatar` | `user` | `204` |
| GET | `/api/users/{id}/avatar` | `any app` | `image/jpeg`, for the profile switcher. Apps: only their own profile's and their household's, else `404` |
| GET | `/api/me/devices` | `user` | `Device[]`: `{ id, name, user_agent, ip, created_at, last_seen_at, current }` |
| DELETE | `/api/me/devices/{id}` | `user` | `204`, signs that device out |

`PUT /api/me/track-defaults` sets all three at once: a language left out is
`null`, a mode left out is `forced`. `400` for a language that isn't 2 or 3
lower-case letters, or an unknown mode. Apps use it, never `PATCH /api/me`
(name and picture stay in the web app).

**Track defaults.** Titles without a track choice start with:

- audio: the main track in `audio_language`, else the file's default;
- subtitles, by `subtitle_mode`:

  | Mode | Subtitles shown |
  |---|---|
  | `off` | never |
  | `forced` (default) | forced subtitles in the audio's language (they translate foreign dialogue) |
  | `foreign` | full subtitles in `subtitle_language` (or the audio language) when the audio is in another language |
  | `always` | full subtitles in that language whenever the file has them |

  Every mode but `off` falls back to forced subtitles.

A choice made for a show or movie wins over these defaults. Subtitles count
as forced when flagged so, or when their title says so ("forced", or
"signs" as in "Signs & Songs"). Languages match in any ISO 639 form (`en`,
`eng`; `fr`, `fre`, `fra`); an untagged or `und` track has no language.

## Language

The server, its web app and the desktop app are in English, French, Spanish,
German, Polish, Turkish, Chinese, Japanese and Korean (`en`, `fr`, `es`, `de`, `pl`,
`tr`, `zh-CN`, `zh-TW`, `ja`, `ko`). Simplified and Traditional Chinese are separate languages: `zh-Hans`
or plain `zh` picks `zh-CN`, while `zh-Hant`, `zh-TW` or a region that
writes traditional characters picks `zh-TW`. The language an account sees is, in order:

1. its own, `User.language` (`PATCH /api/me` with `{ "language": "fr" }`,
   or `PUT /api/me/language` from an app; `null`, Automatic, goes back to
   the next two);
2. the device's: one picked on the device (the web app's globe on the
   pages before signing in), else the first language of the browser or
   the system, or of the request's `Accept-Language`, that Pley has;
3. the server language, `Settings.language` (an administrator's choice in
   Settings → Server, under General; English until there is one), which
   `GET /api/server` shows as `language`.

An account's language is one of those ten codes; any other is `400`. The server writes its own words in that language:
Home's and the libraries' hub titles (`Hub.title`), and on requests why one
couldn't be sent (`MediaRequest.reason` of a failed one, `request_failed`'s
`reason`, an approval option's `error`) and `MediaRequest.note`. What
Radarr, Sonarr or the network said goes in those as it came. Apps send
`Accept-Language` with the language they show, and write the rest
themselves. Error messages (`message`) are in English. The web app loads
a language's words when it is first shown, and remembers the last one on
the device so the next visit starts in it. The desktop app's notifications
follow the same order, with the computer's languages in step 2: a language
picked with the globe in its window isn't one they see. The tray of a
server on a desktop is in the server language once an administrator has
chosen one, else the desktop's; its menu takes a new one when Pley starts
again (on Linux, the next time it opens).

Under the language, the Account page's Language section has Date format
(5 Dec 2026, Dec 5, 2026, 05.12.2026, 05/12/2026, 12/05/2026 or 2026-12-05)
and Time format (24-hour or 12-hour), each choice written as today's date
or the time now. They are kept in the browser (`pley.dateFormat`,
`pley.timeFormat`), not with the account, and take effect at once on every
page that writes a date or a time, in every tab. Automatic takes the
server's default when an administrator chose one in Settings → Server
(Date format and Time format, under Pley's language), which every app's
Automatic follows too. Without one, it writes a date as the language
shown does, except English, whose order is the region of the browser's
first language: the month first in the United States and the few regions
that write it so, or with no region, the day first everywhere else. Its
clock is the language shown's, in the browser's region when the browser is
in that language (en-GB keeps 24 hours, en-US 12). The rule and its
fixture are shared with every app
([TV_PLATFORMS.md](TV_PLATFORMS.md#dates-and-times)).

## Compatibility tokens

Tokens for other apps and tools that use the [compatibility
APIs](COMPATIBILITY.md#tokens-for-other-apps): those made here for a tool, a
player or a script, and one for each Jellyfin app signed in, named after it
and its device. They work there only, never on this API, for what their
scopes allow, from where their origins allow. The web app lists, makes and
revokes them in Account → Profile and Security, under Tokens for other apps
([the steps](guide/integrations.md#make-a-token)).

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/me/compatibility-tokens` | `user` | `CompatibilityToken[]`: your tokens, most recently used first |
| POST | `/api/me/compatibility-tokens` | `user` | `{ name, scope?, allowed_from? }` → `201` `CompatibilityToken & { token }`: a new token, shown this once |
| DELETE | `/api/me/compatibility-tokens/{id}` | `user` | `204`, revokes it at once; `404` unless it is yours |

```ts
interface CompatibilityToken {
  id: Id;
  name: string;                     // what it was called: 1 to 80 characters, no control characters
  scopes: string[];                 // "play", and "activity" or "manage"
  allowed_from: string[];           // "192.168.1.20", "10.0.0.0/24", "local"; [] = anywhere
  created_at: Timestamp;
  last_used_at: Timestamp | null;   // null until it is first used
  expires_at: Timestamp;            // 90 days after it was made or last used
  device: string | null;            // of its last use, from the User-Agent: "Kometa/2.1"
  ip: string | null;
}
```

- `scope` is space-separated; `play` is always there, named or not.
  `activity` (seeing every account's sessions, history and accounts) and
  `manage` (refreshes, edits, collections, stopping anyone's playback) are
  for administrators only: `403` for anyone else. Both are checked against
  the account at every use, so an account that stops being an administrator
  loses them at once. No scope administers accounts.
  [COMPATIBILITY.md](COMPATIBILITY.md#scopes) says what each allows. An
  unknown scope or a name out of bounds is `400`.
- `allowed_from` lists where the token may be used from: addresses,
  networks (`10.0.0.0/24`, `fd00::/8`) and `local` (this computer and the
  home network), 16 at most; a network is kept as its first address and
  length. Without it, anywhere. An entry that is none of these is `400`,
  naming it. From elsewhere the token answers as one that doesn't exist
  ([COMPATIBILITY.md](COMPATIBILITY.md#origins)).
- The token starts `pley_ct_` and is stored only as its SHA-256: no answer
  but the one that makes it has it.
- An account keeps 100 tokens at most; making another ends the least
  recently used.
- A token ends when it is revoked, after 90 days unused, and with the
  account's other sign-ins: a new password, signing out everywhere, the
  account's deletion. It doesn't work while the account is disabled.

## Apps (OAuth 2.1)

Apps sign in on Pley's own page and get tokens that open only what the
person allowed. Pley is an OAuth 2.1 authorization server
(draft-ietf-oauth-v2-1-16) with PKCE and client metadata documents
(draft-ietf-oauth-client-id-metadata-document-02), not an OpenID Connect
provider. The security design is summarized in
[SECURITY.md](../SECURITY.md#what-pley-does).

- Every app is public: no client secrets, no registration.
- An app's client ID is the https address of a JSON document that describes
  it.
- [Pley's own apps](#pleys-own-apps) are built in. [Apps by other
  publishers](#apps-by-other-publishers) sign in only when an administrator
  allows them.

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/.well-known/oauth-authorization-server` | `public` | server metadata ([Discovery](#discovery)) |
| GET | `/oauth/authorize` | `public` | the web app's consent page ([Signing in](#signing-in)) |
| POST | `/api/oauth/token` | `public` | tokens for a code, a refresh, a profile switch or a TV ([Tokens](#tokens)) |
| POST | `/api/oauth/revoke` | `public` | signs an app out ([Tokens](#tokens)) |
| POST | `/api/oauth/device` | `public` | a TV's code ([TVs](#tvs)) |
| GET | `/api/oauth/device/qr?code=` | `public` | the code's address as a QR code ([TVs](#tvs)) |
| GET | `/link` | `public` | the web app's page where a TV's code is typed ([TVs](#tvs)) |
| GET | `/api/oauth/profiles` | `profiles` | the household's profiles ([Profiles](#profiles)) |

### Discovery

**Finding servers on the network.** An app broadcasts the 5 bytes `pley?`
to UDP port 7539 (servers listen on their web port, on every address but
loopback). Each server answers from the address to use with one JSON
datagram:

```json
{ "pley": 1, "id": "3f2a…", "name": "Living room", "version": "0.9.0", "port": 7539 }
```

`pley` is the protocol version, `id` stays the same across restarts and
renames, and `port` is the web port on the address the answer came from.
Only senders on the local network get an answer, at most 100 a second.

Servers can also announce themselves by Bonjour (mDNS and DNS-SD), for apps
that browse rather than broadcast (Apple's), once an administrator turns it
on (`bonjour`). The service type is `_pley._tcp`, its port the web port, and
its instance name the server's name (at most 63 bytes). The TXT records
carry the UDP answer's fields:

| Key | Value |
|---|---|
| `pley` | `1`, the protocol version |
| `id` | the server's id, as in the UDP answer |
| `name` | the server's name (at most 64 characters and 250 bytes) |
| `version` | the server's version |

The SRV record names the host, `pley-` and the id's start, `.local`, or
the host name an administrator chose (`bonjour_host_name`), and its A
record the server's IPv4 address on the network that asked. A chosen host
name is probed for first: when another device answers for it, the
server goes by the generated one, and says so in its log; a network that
comes later is asked too, before the names are claimed there. The
announcement goes out from the IPv4 adapters with the web addresses that
are on the local network: private and link-local addresses, or only
those of them an administrator chooses (`bonjour_adapters`), so a
server that is also on a VPN, a container or virtual machine network, or a
guest Wi-Fi isn't announced there. Each network is told only the server's
address on it. 100.64.0.0/10 (Tailscale's, which carries no multicast,
and carriers' shared addresses) is announced on only when its adapter is
chosen. On `0.0.0.0` and, but on Windows, on `[::]` that is every
IPv4 adapter; a server listening on IPv6 addresses only isn't announced.

The server answers only queries from devices on those networks, at most
once a second for each question by multicast, and keeps nothing of what
other devices send. It follows a rename, and says goodbye when the server
stops. When another device answers for the instance name first, the
server takes `name (2)`, `(3)`…, so apps go by `id`. Anyone on the
network can announce or answer, so either way an app confirms a server it
found through its public endpoint (`GET /api/server`, [Public endpoints](#public-endpoints))
and its sign-in endpoints before it trusts it.

The UDP answer is on until an administrator turns it off, and Bonjour off
until one turns it on: the setup page offers it, and Settings → Network has
both (`discovery`, `bonjour`). `--no-bonjour` (`PLEY_NO_BONJOUR`) keeps
Bonjour off, and `--no-discovery` (`PLEY_NO_DISCOVERY`) both.

**Finding the sign-in endpoints.**
`GET /.well-known/oauth-authorization-server` (RFC 8414) says where
everything is, for the address it was asked at (`Cache-Control: no-store`).
Every other `/.well-known/` path answers `404`.

```json
{
  "issuer": "http://pley.local:7539",
  "authorization_endpoint": "http://pley.local:7539/oauth/authorize",
  "token_endpoint": "http://pley.local:7539/api/oauth/token",
  "revocation_endpoint": "http://pley.local:7539/api/oauth/revoke",
  "device_authorization_endpoint": "http://pley.local:7539/api/oauth/device",
  "response_types_supported": ["code"],
  "response_modes_supported": ["query"],
  "grant_types_supported": ["authorization_code", "refresh_token",
                            "urn:pley:params:oauth:grant-type:switch-profile",
                            "urn:ietf:params:oauth:grant-type:device_code"],
  "token_endpoint_auth_methods_supported": ["none"],
  "revocation_endpoint_auth_methods_supported": ["none"],
  "code_challenge_methods_supported": ["S256"],
  "scopes_supported": ["library", "play", "playlists", "profiles", "requests", "approvals", "activity", "server"],
  "pley_server_scope_clients": ["https://pley-media-server.github.io/pley/oauth/android.json",
                                "https://pley-media-server.github.io/pley/oauth/ios.json"],
  "authorization_response_iss_parameter_supported": true,
  "client_id_metadata_document_supported": false,
  "service_documentation": "https://github.com/pley-media-server/pley/blob/master/docs/API.md"
}
```

- `issuer` is the address the request came to: `https` when the first
  `X-Forwarded-Proto` value says so (else `http`), then the `Host` header,
  with a lower-case host, no default port and no trailing slash. A server
  reached at a home and a public address has a different issuer at each.
- Apps check that the issuer is the address they used (RFC 8414 §3.3), so a
  reverse proxy must pass the original `Host` ([Reverse
  proxies](guide/server/reverse-proxy.md)). For a proxy that drops the port,
  list the public address in the settings' `proxy_addresses`
  (`https://media.example.com:9999`): a `Host` without a port, for that
  scheme and host name, takes that port.
- A missing `Host`, or one with a path or a user name: `400`.
- `client_id_metadata_document_supported` is the
  [apps by other publishers](#apps-by-other-publishers) setting.
- `pley_server_scope_clients`, a member of Pley's own (RFC 8414 §2), lists
  the client IDs of Pley's own apps that may ask for `server`. The server
  refuses `server` to an app it doesn't list, but only after the person
  has signed in on its page, so an app asks for it only where its client
  ID is listed. Older servers leave the member out.

### Telling servers apart

An address an app saved can later lead to another device: on another
network, or after the router hands it out again. Before an app sends its
token to the address, the server there proves it is the one signed in to.

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/server?challenge=&proof_id=` | `public` | `/api/server`'s answer with `proof` |
| GET | `/api/server/proof-key` | `user` (session only) | `{ server_id, proof_id, proof_key }` |

**Proofs.** Every token answer carries `server_id`, `proof_id` and
`proof_key` ([Tokens](#tokens)): a key of this sign-in's own, the same at
every refresh and profile switch, which the server derives from its
`secret.key`, so another app's key can't pass for the server. The app
keeps the first it gets and never takes another for the same sign-in.
Before sending a token to an address, the app asks it to prove it holds
that key:

1. The app makes a challenge of 16 to 64 random bytes, written in base64url
   without padding (22 to 86 characters), and sends it with its `proof_id`.
2. The server answers `proof`, HMAC-SHA256 under the key of this text, in
   base64url without padding, where the address is the one it was asked
   at, written as its [issuer](#discovery) (`http://192.168.1.20:7539`,
   `https://pley.example.com`):

   ```text
   pley-server-proof\n<server id>\n<address>\n<challenge as sent>
   ```

3. The app computes the same with its `proof_key` and compares. Any
   answer without the right `id` and `proof`, a redirect or a `403`
   included, means another device answers at the address: the app keeps
   its token to itself. A `5xx` is the server, or a proxy before it, out of
   reach for now. The app follows no redirect for this: a proof counts only
   from the address itself. Roku's transfers follow redirects whatever the
   app asks, but a proof made at another address doesn't verify there.
   The answer's `address` says which address the server proved itself
   for: the desktop app names a proxy that passes another `Host` or scheme
   on when it differs.

For an access token, a proof counts for half an hour, until the device
changes networks or a request to the server gets no answer. A refresh
token, a profile switch's PIN and a sign-out wait for a proof of their own,
made then.

The proof covers the address, so a device elsewhere that passes the
challenge on to the server's public address gets a proof for that address,
which an app at the home address refuses. Passed on to the server's
plain-http port, it would name the home address itself: the server makes
no proof for a plain-http address to a client on the internet (`403`),
which is how such a request looks. Both the connection and the client a
proxy on it forwards for must be on the home network, which is the
server's own: private, loopback and link-local addresses, global IPv6 ones
in the server's own /64, and Tailscale's only when the server is on
Tailscale. An https address is a proxy's, as Pley has no TLS of its own,
and the server believes `X-Forwarded-Proto` for a proof only from a proxy
on the home network, as it does `X-Forwarded-For`: a client elsewhere
could name any https address in it. The address is the `Host` the proxy
passes on, so a proxy that passes on any name lets a client elsewhere
have a proof made for a name the server no longer has; the proxy must
pass on only the server's own names
([deploy/README.md](../deploy/README.md#apps-and-reverse-proxies)). Nor
does a website's page in a browser at home get a proof to pass on from
inside ([CORS for TV apps](#cors-for-tv-apps)), except in LG TVs' own
browser, which says webOS in its User-Agent as LG's TV app does. A
device that reaches the
server from the home network itself, or through a proxy that hides where
clients come from (Docker's userland proxy without `X-Forwarded-For`),
could still pass a challenge on; an https address is checked by its
certificate as well. A plain-http address that is a name (`nas.lan`) is
only as safe as the names the device's network gives: a network that
answers the proof's lookup with the server, through a VPN home, and the
token's with another device could pass it.

Pley's own sign-in has no token answer: the desktop app asks
`/api/server/proof-key` with its window's session for a key, and checks
the server with it before it opens it and before its own requests (its
notices and downloads). Each answer is a new key, whose `proof_id` is `s`
and 22 random base64url characters; the server derives the key from it
and stores nothing. Apps' tokens are refused there: they have their keys.

`400` for a challenge or `proof_id` that isn't written so, or one sent
without the other. `proof` is `null` while the server can't use its
`secret.key`; a new `secret.key` changes every key, as a new
`server-id` changes the server's id ([STORAGE.md](STORAGE.md)):
apps then refuse the server until they sign in again (the desktop app
until it forgets the server and connects again). The answer isn't cached.

The desktop app checks the requests it makes itself, and opens no plain
http address beyond the home network. The server's pages in its window
send the session on their own: once the app has a key, they open only
after a proof, and when the computer's addresses change and the way to the
server with them, or the computer wakes from sleep, the window leaves a
plain-http server within a second and opens it again through a proof. A
network that gives the computer the same addresses, joined in less than a
second, or another device taking the server's address on the same
network, goes unseen until the next proof. Forgetting a server deletes the
window's session there, which would otherwise go to whatever answers at
the address next, with no key left to check it. The window's cookies go
to every port of a host, so opening a server without a key on the host of
one with a key deletes them first.

Every app checks proofs: the Samsung (web and native), LG, Xbox, Android,
Kodi, Roku, desktop and Apple (iPhone, iPad, Mac and Apple TV) apps.

### Signing in

1. The app opens `/oauth/authorize` (a web app page) in the browser with
   these query parameters, each at most once. A parameter without a value
   counts as left out (OAuth 2.1 §3.1); other parameters are ignored, but
   `request` and `request_uri` are refused.

   | Parameter | Value |
   |---|---|
   | `response_type` | `code` |
   | `client_id` | the app's client ID |
   | `redirect_uri` | one of the app's return addresses, exactly as registered; a loopback one (`http://127.0.0.1/…`, `http://[::1]/…`) with any port |
   | `code_challenge` | `BASE64URL(SHA-256(code_verifier))`: 43 characters (PKCE, RFC 7636) |
   | `code_challenge_method` | `S256` (the only one) |
   | `scope` | optional: scopes separated by spaces; none means `library` |
   | `state` | optional, at most 1,024 bytes; sent back as it came |
   | `resource` | optional: this server's issuer, with or without a trailing `/` (RFC 8707) |
   | `response_mode` | optional: `query` |

2. The page signs the person in if needed and shows the app, the profile it
   will act as, what it will be able to do and where it goes back to.
   People are asked every time, for Pley's own apps too, and allow all that
   was asked or nothing.
3. The browser goes back to the return address by a `303`, keeping the
   address's own query, with:
   - allowed: `code`, `state` (when the app sent one) and `iss` (the
     issuer, RFC 9207);
   - refused: `error=access_denied`, `state` and `iss`.
4. The app exchanges the code at the [token endpoint](#tokens) within 60
   seconds.

An app Pley can't accept (unknown, refused, or apps by other publishers
off), or a return address it didn't register, is shown on the page and
never sent to the app. Other mistakes go back to the app with `error`,
`error_description`, `state` and `iss`, but only when the person clicks
"Back to the app" on a page that says where that goes (RFC 9700 §4.11.2):

| `error` | When |
|---|---|
| `unsupported_response_type` | `response_type` is not `code` |
| `invalid_request` | `response_type` is missing; `response_mode` isn't `query`; `request` or `request_uri` is given; the challenge is missing or not S256; `state` is over 1,024 bytes |
| `invalid_scope` | a scope Pley doesn't offer (`openid` included); `profiles` for an app that isn't Pley's own; more than the app's description allows |
| `invalid_target` | `resource` names another server |

### Tokens

`POST /api/oauth/token`, `POST /api/oauth/revoke` and
[`POST /api/oauth/device`](#tvs):

- take a form (`application/x-www-form-urlencoded`) of at most 16 KiB and
  never read cookies;
- read each parameter at most once; one without a value counts as left out,
  unknown ones are ignored (OAuth 2.1 §3.2);
- answer with `Cache-Control: no-store` and `Pragma: no-cache`;
- answer errors as `{ "error": "invalid_grant", "error_description": "…" }`
  (RFC 6749 §5.2), `400` unless said otherwise;
- refuse a `client_secret` (`400 invalid_client`) and an
  `Authorization: Basic` header (`401 invalid_client` with
  `WWW-Authenticate: Basic realm="pley"`): Pley's apps have no secrets;
- take `resource` only for this server (else `invalid_target`);
- answer `invalid_request` without a `grant_type`, `unsupported_grant_type`
  for an unknown one;
- have no rate limit (codes and tokens carry 256 random bits); TVs have
  [their own limits](#tvs).

A token answer:

```json
{
  "access_token": "pley_at_…",
  "token_type": "Bearer",
  "expires_in": 3600,
  "scope": "library play",
  "refresh_token": "pley_rt_…",
  "server_id": "3f2a…",
  "proof_id": "17",
  "proof_key": "q2Ez…"
}
```

`scope` is everything the app was allowed: what it asked for, less
`server` when the person left it unticked, and less the administrator's
rights an account that isn't an administrator's doesn't give ([the
consent page](#the-consent-pages-endpoints)). `refresh_token`
comes only for apps whose description lists the `refresh_token` grant
type (Pley's own apps do). `server_id`, `proof_id` and `proof_key` let the app make sure
later that an address still leads to this server ([Telling servers
apart](#telling-servers-apart)); the last two are left out while the
server can't use its `secret.key`.

**`grant_type=authorization_code`**: `code`, `client_id` and
`code_verifier` (43 to 128 of `A-Z a-z 0-9 . _ ~ -`). `redirect_uri`, when
sent, must be the one the code was sent to. A code works for 60 s. A
profile has at most 10 codes waiting (a new one drops its oldest) and 50
within a minute; the server keeps 1,000 at most. `invalid_grant` when:

- the code is unknown, expired or another app's, the return address differs
  or the verifier is wrong (the code stays usable);
- the code was exchanged already ("the code was used already"): the access
  the first exchange got ends too, since someone else has the code;
- the account was disabled since, or apps by other publishers were turned
  off (for theirs);
- the browser session that allowed it signed out since, or the account's
  sign-ins ended (a new password, "Sign out everywhere"): "the person who
  allowed it signed out since".

**`grant_type=refresh_token`**: `refresh_token` and `client_id`; `scope`
optional (wider than allowed: `invalid_scope`; narrower: ignored).

- Each refresh token works once; the answer has a new one. Apps refresh one
  at a time: a token used again, however many refreshes later, or two
  refreshes with the same token at once, end the app's access
  (`invalid_grant`, "refresh token used again: the app's access is ended").
  A refresh answer lost on the network means signing in again.
- `invalid_grant` also for an unknown, expired or other app's refresh
  token; a disabled account (the profile's, or the one that allowed it);
  while the server [requires two-step sign-in](#two-step-sign-in), either
  account signing in with a password alone ("this server requires
  two-step sign-in: sign in again to set it up"); apps by other publishers
  turned off; a grant with 10,000 refresh tokens on record (which ends).
- Refreshes never read an app's description again.

**`grant_type=urn:pley:params:oauth:grant-type:switch-profile`**: Pley's own
apps allowed `profiles` move to another profile of the household. Send
`client_id`, `refresh_token`, `profile` (an id from
[`/api/oauth/profiles`](#profiles)) and `pin` when the profile has one.

- The answer is new tokens acting as that profile. The app keeps its scope
  and who allowed it; its old tokens stop at once. A refusal spends
  nothing.
- The rules are the web app's [switch](#auth), from the rights of the
  profile the app acts as, without the administrators' exemption.
- Switching to the current profile with its `pin` checks that PIN (a TV
  asking "Who's watching?" at start). It follows a switch's rules (the
  same wrong-PIN answers, throttle and lock, counted with switches to it);
  a right PIN answers as a switch does. Without a `pin`, or for a profile
  without one, it is `invalid_request` with no `reason`, which apps read as
  "this server can't check PINs".
- A cast from another profile's remote carries a `switch_ticket`
  ([Casting](#casting)): sent as `ticket`, with `profile` the cast's
  `profile_id`, it stands for the PIN and the rest of the rules. It is good
  once, for this app on the profile it acts as now. The PIN was given on
  the caster's device, not this one: on an administrator's profile, an app
  switched so has none of the administrator's rights in apps (`server`,
  `approvals`, everyone's streams), whoever allowed it, until its next
  switch without a ticket, a PIN check of the current profile included.

| Answer | When |
|---|---|
| `unauthorized_client` | not one of Pley's own apps, or not allowed `profiles` |
| `invalid_request` | `profile` is missing or not an id, or it is the current profile and there is no PIN to check |
| `invalid_grant`, `"reason": "wrong_pin"` | the profile has a PIN, and it is missing or wrong |
| `invalid_grant`, `"reason": "pin_locked"` | its PIN stopped working after 100 wrong ones in a row |
| `invalid_grant`, `"reason": "throttled"` | too many wrong PINs for it lately (5 in 15 minutes) |
| `invalid_grant`, `"reason": "browser"` | it can see more than the app's profile and has no PIN: sign in to the app again and pick it in the browser (apps never see passwords) |
| `invalid_grant`, `"reason": "not_allowed"` | not a household profile, disabled, or can see more with neither PIN nor password |
| `invalid_grant`, `"reason": "ticket_spent"` | a cast's `ticket` that expired, was spent, or isn't this app's for this switch |
| `invalid_grant` | the refresh token doesn't work, as for a refresh (a spent one ends the grant) |
| `503 temporarily_unavailable` | Pley is too busy to check the PIN now: nothing is counted, try again |

**`POST /api/oauth/revoke`** (RFC 7009): `token` and `client_id`
(`invalid_request` without them; `token_type_hint` is ignored).

- An access or refresh token of that app, current, spent or expired, ends
  its whole grant: `200` with an empty body. The same for a token Pley
  doesn't know.
- Another app's token: `400 unauthorized_client`, and it stays (§2.1).
- A database failure: `503 temporarily_unavailable` with `Retry-After`. The
  token still works; the app tries again later (§2.2.1).
- `POST /api/auth/logout` with an app's token ends its grant too.

### TVs

TVs and other devices without a usable browser sign in with a code they
show (OAuth 2.0 Device Authorization Grant, RFC 8628). Only Pley's own apps
may: the Android app (also on Android TV and Fire TV), Pley for Kodi, Pley
for Roku, the Samsung, LG and Xbox apps, Pley for Apple TV, Pley for Home
Assistant, and Pley for iPhone and iPad (an iPad on a stand, an iPhone
shared by the household).

1. The TV calls **`POST /api/oauth/device`** with `client_id` and an
   optional `scope` (as at `/oauth/authorize`: none means `library`):

   ```json
   {
     "device_code": "…",
     "user_code": "BCDF-GHJK",
     "verification_uri": "http://pley.local:7539/link",
     "verification_uri_complete": "http://pley.local:7539/link?code=BCDFGHJK",
     "expires_in": 600,
     "interval": 5
   }
   ```

   - The TV keeps `device_code` (256 random bits) to itself, and shows
     `user_code` and `verification_uri`, or a QR code of
     `verification_uri_complete`.
   - User codes are 8 letters from `BCDFGHJKLMNPQRSTVWXZ` (RFC 8628 §6.1),
     shown as `BCDF-GHJK`.
   - Errors: `invalid_client` for an app that isn't Pley's own;
     `unauthorized_client` for one of Pley's own that doesn't sign in this
     way (the desktop app, Pley for Mac); `invalid_scope` as at
     `/oauth/authorize`; `429 temporarily_unavailable` past the limits
     below.

   A TV that can't draw a QR code shows
   **`GET /api/oauth/device/qr?code=BCDF-GHJK`**: the address as a PNG
   (black on white, 8 pixels a module, a quiet zone of 4 modules,
   `Cache-Control: no-store`). It looks nothing up, so anyone may ask; `400`
   for something that isn't a code.
2. The person opens **`/link`** (a web app page) on a phone or computer,
   signs in if needed (setting up two-step sign-in first when the server
   [requires it](#two-step-sign-in) and they don't use it yet), and types
   the code (any case, with or without the dash and spaces; from the QR
   code it comes filled in). The page shows the
   same consent as `/oauth/authorize`, with what the TV said it is and where
   it asked from. Nothing goes back through the browser.
3. Meanwhile the TV asks the token endpoint every `interval` seconds with
   **`grant_type=urn:ietf:params:oauth:grant-type:device_code`**,
   `device_code` and `client_id`:

   | Answer | When |
   |---|---|
   | `authorization_pending` | nobody has answered yet |
   | `slow_down` | it asked sooner than its interval, which is now 5 seconds longer for good |
   | tokens | the person allowed it: as for a code, acting as their profile; once |
   | `access_denied` | the person refused; or their sign-ins ended before the TV had its tokens (a new password, "Sign out everywhere", disabling, deletion); or the browser session that allowed it signed out since; once |
   | `expired_token` | 10 minutes went by; once |
   | `invalid_grant` | an unknown device code, another app's, one already answered, or a disabled account |

**Limits.** At most 20 sign-ins in progress from one address (an IPv6 /64
counts as one), 50 from one IPv6 /56, and 1,000 in all; nothing in progress
is dropped to make room. The address is the connection's or, behind a
reverse proxy on the same computer or network, the client it names last in
`X-Forwarded-For`. Past 10 wrong codes from one person, or 300 from
everyone, in 10 minutes, no code is looked up (`429`).

### Lifetimes and limits

| What | Lasts |
|---|---|
| Access token | 1 hour |
| Refresh tokens | rotated on every use; the app's access ends 90 days after its last token request |
| Apps by other publishers | asked about again a year after they were allowed |
| Code | 60 seconds, once |
| A request on the consent page | 10 minutes (a TV's: no longer than the TV's own) |
| A TV's code | 10 minutes, once |

- An access token never outlasts its grant. A grant keeps its 10 newest
  access tokens (older ones stop working) and ends with 10,000 refresh
  tokens on record.
- A profile has at most 100 apps signed in; past that, the least recently
  used is signed out.
- Apps are signed out when they or the person sign them out
  ([Signed-in apps](#signed-in-apps)), and by a new password, "Sign out
  everywhere", `pley reset-password`, deleting the account, and requiring
  two-step sign-in of an account without it. That covers
  every app acting as the account or allowed by it, and the apps it was
  signing in (codes not exchanged yet, allowed TVs that haven't fetched
  their answer).
- After `pley reset-password`, a running server honors app tokens it checked
  in the last minute for up to a minute, as it does sessions.
- Apps of a disabled account, or allowed by one, don't work while it is
  disabled. Turning apps by other publishers off signs all of them out.

### Scopes

| Scope | Allows |
|---|---|
| `library` | see the profile's libraries, playlists and watch history |
| `play` | play titles; keep the profile's place, watched marks, ratings, track choices and library order |
| `playlists` | make, change and delete the profile's playlists |
| `profiles` | switch to the household's other profiles. Pley's own apps only, since a profile's PIN is typed into the app |
| `requests` | ask for movies and shows the libraries don't have ([Requests](#requests)), and follow the profile's requests |
| `approvals` | approve and decline what people ask for, where the account is an administrator. Pley's own apps only; only an administrator gives it, with the rest of what the app asks for (it can't be left out: Pley's apps without it ask to sign in again on their requests screens) |
| `activity` | see what's playing and stop it: the profile's streams, and everyone's where the account is an administrator. Any app may be allowed it, but only Pley's own see and stop everyone's, and of those only Pley for Home Assistant asks for it |
| `server` | see the server's dashboard and manage its libraries, accounts and invitations, where the account is an administrator: the `admin` routes listed below. Pley's own apps only, and never with a TV's code ([TVs](#tvs)); only an administrator gives it, by ticking its box on the consent page. Of Pley's apps, Android's phones, iPhones and iPads ask for it |

An app's token opens only the routes whose **Who** is `any app` or one of
its scopes (`HEAD` as `GET`), and with `server` the `admin` routes listed
below. Every other route answers `403 insufficient_scope`: sign-in
settings among them, the server's settings, and editing collections and
titles' details.
Name, picture (`PATCH /api/me`), password, PIN, two-step sign-in, devices,
apps and switching by `/api/auth/switch` stay in the web app, for every
app.

What apps see:

- An app's token has no administrator rights of its own. On an
  administrator's account it sees every library without an age limit, as
  the account does, and administers nothing: history, sessions and
  collections answer it as they would anyone else. Three exceptions, on an
  administrator's account, for Pley's own apps alone, and only for an app
  that administrator allowed, on a profile picked at the device (not an
  app someone else allowed, nor any app a cast switched to the profile,
  which plays as it and nothing more until a switch without a cast's
  ticket): one allowed
  `server` manages the server (below), one allowed `approvals` manages
  requests (approves and declines them, marks them as added by hand, sees and
  deletes everyone's, and hears the managers' request events; see
  [Requests](#requests)), and one allowed `activity` (Pley for Home
  Assistant, the only one that asks for it) sees and stops what everyone
  plays, as the dashboard does: `/api/activity` lists everyone's sessions,
  its event stream hears everyone's `sessions_changed`, and
  `DELETE /api/sessions/{id}` stops anyone's
  ([Stopping a stream](#stopping-a-stream)). It still controls and casts to
  only its own profile's players, and gets none of the dashboard's library
  work. Any other app allowed `activity` sees and stops its profile's own
  sessions alone.
- One of Pley's own apps allowed `server` on an administrator's account
  manages part of what the web app's Settings do, and these `admin` routes
  answer it as they answer the administrator's own sign-in: libraries
  (`POST /api/libraries`, `/api/libraries/scan`, `/api/libraries/order`,
  `PATCH` and `DELETE /api/libraries/{id}`, `/api/libraries/{id}/scan`,
  `/api/fs`), accounts and invitations (`/api/users`, `/api/users/{id}`
  and its `devices`, `apps` and `two-step`, `/api/invites`, and what an
  age limit and its exceptions are picked from, `/api/ratings/systems` and
  `/api/labels`) and the dashboard (`/api/system`, `/api/system/resources`,
  `/api/system/storage` and its `clean`, `/api/transcoder`). It sees and
  stops everyone's streams as one allowed `activity` does, with the
  dashboard's library work, everyone's history (`all`, `user_id`, and
  removing anyone's plays) and libraries' folders (`paths`).
  What holds the server's keys, passwords and providers' addresses stays
  with the web app and answers `403 insufficient_scope`: the server's
  settings and their tests (`/api/settings…`), the network and its AirPlay
  pairings, the transcode folder, backups, the library work's schedule, a
  Plex import (`/api/import/plex…`, which holds a Plex token),
  [troubleshooting](#troubleshooting) (a log can name anything) with the
  drives it forgets (`/api/libraries/{id}/drives/forget`), and Live
  TV's settings and sources, and with them its lineup and tuners
  (`/api/live/lineup`, `/api/live/tuners`). Nothing it can reach carries
  a key or a password; in `/api/system`, the transcoder's `url` comes
  without a user name or password. It may not change the account's own
  name, password, PIN, two-step sign-in or role (`is_admin`, "change your
  own administrator role in Pley's web app"), see or sign out its devices
  and apps, disable it or delete it, and its administration ends at once
  when the account stops being an administrator. What makes an
  administrator, and other administrators' accounts, stay with the web app
  too (`403`): it makes no
  account an administrator (`is_admin: true` on `POST /api/users` or
  `PATCH /api/users/{id}`, "an administrator is made in Pley's web app"),
  and changes nothing of another administrator's account ("another
  administrator's account is changed in Pley's web app"): no
  `PATCH /api/users/{id}` of any field, no `DELETE /api/users/{id}`, and
  no `DELETE` of its `devices`, `apps/{grant}` or `two-step`. It reads
  them (`GET /api/users`, and their `devices` and `apps`). The role is
  checked again in the transaction that writes a change, so an account
  made an administrator meanwhile is refused, not changed. Accounts that
  aren't administrators', and profiles without a password, it changes as
  the web app does. `GET /api/auth/me` tells Pley's
  own apps whether the account is an administrator who allowed the app
  (`account_admin`), so one without `server` (signed in before it could
  ask for it, or allowed with the box left unticked) can offer to sign in
  again. A grant never gains a scope later: not by a refresh, a profile
  switch, or the account becoming an administrator. What `activity` reaches
  does grow then: an app the account allowed sees and stops everyone's
  streams once it is an administrator, as above.
- Libraries' `paths` are empty, but for one that manages the server, and
  files' `path` is the file name only.
- `/api/users/{id}/avatar` shows only the app's own profile, its
  household, and, to an app allowed `requests` while requests are on, the
  people named in the requests it may read: who decided its own, and for a
  manager who made or decided any. To one that manages the server
  (`server`), everyone's.
- When the transcoder can't read a file, its words (which name the file)
  are replaced by Pley's own: "this title's file can't be read right now",
  and "the conversion failed" for a session's `last_error`.
- No address Pley hands out carries a token: players send the header with
  every request, HLS playlists and segments included (see
  [Keyed URLs](#keyed-urls) for players that can't).
- The event stream ends when its token expires or the app is signed out;
  the app connects again with a new token. It carries request events only
  with `requests` ([Request events](#request-events)).

### Signed-in apps

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/me/apps` | `user` | `AppGrant[]`: apps acting as you or allowed by you, most recently used first |
| DELETE | `/api/me/apps/{id}` | `user` | `204`, signs that app out; `404` unless it acts as you or you allowed it |

Administrators see and sign out other users' apps under
[Users](#users-admin).

```ts
interface AppGrant {
  id: Id;
  client_id: string;
  name: string | null;              // Pley's own apps: their name; others: what the app calls itself (unchecked)
  first_party: boolean;             // one of Pley's own apps
  host: string;                     // the client ID's host
  scopes: string[];
  profile: { id: Id; name: string };     // the profile it acts as
  approved_by: { id: Id; name: string };
  device: string | null;            // of its last token request: "Chrome on Windows". Pley's Android, Kodi,
                                    // Roku, Apple, Samsung, LG and Xbox apps: their platform, e.g. "Android 15",
                                    // "Kodi 21.2; Windows", "iPadOS 16.7; iPad", "Tizen 7.0", "webOS 23",
                                    // "Xbox OS 10.0.26100; Xbox Series X"
  ip: string | null;
  created_at: Timestamp;
  last_used_at: Timestamp;
}
```

### Profiles

`GET /api/oauth/profiles` (Who: `profiles`) lists the household's enabled
profiles when the app's profile is in the household, else nothing:
`{ id, name, avatar_url, avatar_color, current, needs }[]`.

- `current`: the profile the app acts as.
- `needs`: what switching to it takes, by the rules above: `none`, `pin`,
  `password` (in the browser) or `locked`. A profile that has to set up
  two-step sign-in, which the server requires, needs `password`: picked in
  the browser, its password sets it up there.
- The current profile's `needs` is `none`: the app acts as it already.
  Pley's TV apps asking "Who's watching?" as they start ask its PIN when
  [`GET /api/auth/me`](#auth) says `has_pin`, and check it with the
  [switch-profile grant](#tokens).
- Usernames, roles, libraries, age limits and sign-in settings are left
  out.

### Pley's own apps

| App | Client ID | Return address |
|---|---|---|
| Pley for Android | `https://pley-media-server.github.io/pley/oauth/android.json` | `app.pley.android:/oauth/callback` |
| Pley for desktop | `https://pley-media-server.github.io/pley/oauth/desktop.json` | `http://127.0.0.1/oauth/callback`, `http://[::1]/oauth/callback` (any port) |
| Pley for iPhone and iPad | `https://pley-media-server.github.io/pley/oauth/ios.json` | `app.pley.apple:/oauth/callback` |
| Pley for Mac | `https://pley-media-server.github.io/pley/oauth/macos.json` | `app.pley.apple:/oauth/callback` |
| Pley for Apple TV | `https://pley-media-server.github.io/pley/oauth/tvos.json` | none: a code only |
| Pley for Kodi | `https://pley-media-server.github.io/pley/oauth/kodi.json` | none: a code only |
| Pley for Roku | `https://pley-media-server.github.io/pley/oauth/roku.json` | none: a code only |
| Pley for Samsung TV | `https://pley-media-server.github.io/pley/oauth/tizen.json` | none: a code only |
| Pley for LG TV | `https://pley-media-server.github.io/pley/oauth/webos.json` | none: a code only |
| Pley for Xbox | `https://pley-media-server.github.io/pley/oauth/xbox.json` | none: a code only |
| Pley for Home Assistant | `https://pley-media-server.github.io/pley/oauth/homeassistant.json` | none: a code only |

- Their descriptions are built into the server and never fetched, so they
  sign in to servers without internet access.
- All get refresh tokens. Pley for Home Assistant asks for `library`,
  `play` and `activity` alone: it shows and controls what plays, and plays
  nothing itself. The others may ask for every scope but `activity`, and
  the desktop app not for `requests` and `approvals` either: its window
  shows the server's own pages, signed in as the web app is.
- The Android app and Pley for iPhone and iPad may also sign in with a
  code, on a TV or a shared screen ([TVs](#tvs)). The Kodi, Roku, Samsung,
  LG, Xbox and Apple TV apps and Pley for Home Assistant sign in only that way:
  with no return address, `/oauth/authorize` never sends them a code.
- The Apple app has its own client ID on each kind of device, so someone
  with Pley for Mac and Pley for desktop on one Mac sees two sign-ins they
  can tell apart. Its User-Agent, `pleyApple/0.1.0 (iPadOS 16.7; iPad)`,
  gives the system first, so its sessions are named "Pley for iPhone",
  "Pley for iPad", "Pley for Mac" or "Pley for Apple TV".
- The Samsung app can't set its own User-Agent: the TV's web engine names
  the TV ("Samsung TV"; for an app's grant its system, "Tizen 7.0"). The LG
  app says `pleyLG/<version> (webOS <n>; <model>)`; a TV still on the
  earlier LG web app is named by its web engine ("LG TV", "webOS 23").
- The Xbox app says `pleyXbox/<version> (Xbox OS <build>; <model>)`, as in
  `pleyXbox/0.1.0 (Xbox OS 10.0.26100; Xbox Series X)`: its sessions are
  named "Pley for Xbox", and its grant shows the system and the model.
  Remotes see it by the model, which it sends as its `device_name`.
- Pley for Home Assistant says `pleyHomeAssistant/<version> (Home Assistant
  <version>)` and is named "Home Assistant", as people know it: a TV it
  sends something to says it plays from Home Assistant.
- The consent page marks them "Pley's own app". No other app may use a
  client ID on their host.

### Apps by other publishers

Off until an administrator turns them on (**Settings → Server → Apps**,
`third_party_apps`). Then anyone signed in may allow one for their own
profile. Turning it off signs them all out; codes and refreshes check it
too.

**Client ID.** An https address of at most 512 characters, in its standard
form (lower-case host, punycode, no default port, no dot segments, no stray
spaces), on a domain name with a dot (not an IP address, `localhost` or
`*.localhost`), with a path other than `/`, and with no port, user name,
query or fragment. It may not be on the host of Pley's own apps or on this
server's.

**Description.** A JSON object of at most 5,120 bytes, no field given twice:

| Field | Rule |
|---|---|
| `client_id` | the address it was read from, exactly |
| `redirect_uris` | 1 to 10 return addresses of at most 512 characters, each in its standard form and one of: https on exactly the client ID's host, without a port; a private-use scheme that is the client ID's host reversed (`apps.example.com` → `com.example.apps`), written `scheme:/path`; `http://127.0.0.1/…` or `http://[::1]/…`. Never `localhost`, a fragment or a user name |
| `client_name` | optional: at most 64 characters, shown without control and direction characters, as something Pley can't check |
| `grant_types` | optional (default `["authorization_code"]`): must list `authorization_code`; refresh tokens only with `refresh_token` |
| `response_types` | optional: must list `code` |
| `token_endpoint_auth_method` | optional: `none` |
| `scope` | optional: the most the app may ask for (never `profiles` or `approvals`) |

`client_secret` and `client_secret_expires_at` are refused. Other fields
(`logo_uri`, `client_uri`, `tos_uri`, `policy_uri`, `jwks`, `jwks_uri`, …)
are ignored and never fetched.

**Fetching.** Pley reads a description only when someone signed in opens
the consent page for the app, never for a TV:

- over https on port 443, from public addresses only (the resolver checks
  the address actually connected to), without a proxy, redirects, cookies or
  compression;
- 3 seconds to connect, 5 in all;
- the answer must be a `200` of JSON (`application/json` or
  `application/*+json`) of at most 5,120 bytes;
- at most 4 read at once (one per client ID), and 10 a minute per person
  (then `429`);
- valid descriptions are cached for their `Cache-Control: max-age`, between
  5 minutes and 24 hours (an hour without one; not at all with `no-store`
  or `no-cache`), at most 256. Failures are never cached;
- refreshes never read them: changes apply at the app's next sign-in.

The consent page names such an app by its client ID's host, then what it
calls itself, and says it isn't one of Pley's own. Logos aren't shown.

### The consent page's endpoints

Pley's own page uses these (Who: `page`); apps never do.

- They take the session cookie only, never `Authorization`, `X-Pley-Token`
  or `?token=`.
- A `POST` needs an `Origin` that is this server, and
  `Sec-Fetch-Site: same-origin` when the browser sends it. The `GET` takes
  `Sec-Fetch-Site` `same-origin` or `none`. Anything else: `403` ("this page
  must be opened from Pley itself").
- None of them answers CORS.

| Method | Path | Who | What |
|---|---|---|---|
| POST | `/api/oauth/requests` | `page` | `{ query }` (the page's query without `?`, at most 8 KiB) → a consent request |
| POST | `/api/oauth/device/verify` | `page` | `{ user_code }` (as typed) → a consent request for a TV |
| POST | `/api/oauth/requests/{id}` | `page` | `{ allow: boolean, scopes?: string[] }` → `{ continue_url }`, or `{ done: true }` for a TV's request |
| GET | `/api/oauth/requests/{id}/continue` | `page` | `303` to the app with the answer |

**`POST /api/oauth/requests`** answers
`{ status: "consent", id, expires_at, client: { id, host, name, first_party }, redirect: { kind: "web" | "app" | "loopback", to }, scopes, optional }`,
or for a mistake that goes back to the app
`{ status: "error", error, message, back_url, client, redirect }`, where
`redirect` says where "Back to the app" goes. `400` for an app or return
address Pley can't accept, `429` with too many descriptions read, `503`
with too many sign-ins in progress.

- `scopes`: what the account can give of what the app asked for. An
  account that isn't an administrator's never gives an administrator's
  rights (`approvals`, `server`): they're left out here and from the grant,
  whatever is sent. They would do nothing for such an account, and wake
  without anyone being asked if it became one. `activity` is given as
  asked: the profile's own streams, and everyone's once the account is an
  administrator ([What apps see](#scopes)).
- `optional`: those of `scopes` the person may leave out: `server`, which
  the app works without, when the app asked for it and the account is an
  administrator's. The page shows it as a box, unticked. Everything else in
  `scopes` is what the app needs, `approvals` included, allowed together
  or not at all. A TV's request has none: it never asks for `server`.

**`POST /api/oauth/device/verify`** answers the consent as above, with
`redirect: { kind: "device", to: "BCDF-GHJK", device, address }`.

- `device`: what the TV said it is when it asked for the code, unchecked
  (Pley's apps give their platform in their User-Agent's brackets, "Kodi
  21.3; Windows" or the Apple TV's "tvOS 18.2; Apple TV"; anything else is
  named as the sign-ins list names it).
  `address`: where it asked from. Each `null` when unknown.
- `400` for something that can't be a code; `404` for a code no TV shows
  (it counts as a wrong one); `409` for one answered already or shown on
  another session's page; `429` past the wrong codes' limit; `503` with too
  many sign-ins in progress.
- A code shown on a page whose session ended since (signed out, or switched
  profile) goes to whoever types it next. Typed again in the same session,
  the earlier page can't answer any more.

**`POST /api/oauth/requests/{id}`**: a TV gets its answer when it next
asks. The same answer again gets the same reply; the other answer `409`.
`404` when the request is over (for a TV, also once its code expired).

- `scopes`, with `allow: true`: the scopes the person allows, each one the
  app asked for. Only those in `optional` may be left out. Anything else
  (a scope the app didn't ask for, one Pley doesn't know, more than 8
  names, one the app needs left out) is `400` and decides nothing.
  Without it, everything in `scopes` is allowed. A refusal's is ignored.
- The code or the TV's tokens hold what was allowed, and the token answer's
  `scope` says so (RFC 6749 §5.1). An account that is no longer an
  administrator's by the time they are made gets none of an
  administrator's rights.

**`GET /api/oauth/requests/{id}/continue`** repeats while the code works and
wasn't exchanged, and for a minute after a refusal or a mistake. After
that, a browser following the link is sent (`303`) to the web app's
`/oauth/over` page, which says the request is over; a script gets `404`.
Never for a TV's request.

A request belongs to the person and browser session that opened the page,
and lasts 10 minutes. Each person has at most 10 waiting (the oldest goes),
the server 1,000. Requests end with the account's sign-ins (a new password,
"Sign out everywhere", disabling, deletion).

## Access rules

Administrators see everything. Other users see every library, or only those
in `library_ids`. With `max_age` they see only movies and shows whose
content rating allows that age:

- a rating is read with its country's ratings, since some mean different
  ages in different countries ("A" is for all ages in Denmark and for
  adults in India): the country TMDB or TheTVDB gave it under, or that an
  NFO file wrote before it (`GB:15`), else the server's country's (a rating
  typed by hand, a bare one from an NFO file). 29 countries' ratings are
  known, films' and TV's apart where they differ (Canada's PG is 10 for a
  film and 8 on TV); others go by US ratings and the number in them;
- a season or an episode goes by the strictest rating of its own, its season's
  and its show's;
- unrated titles are hidden;
- music is exempt. Audiobooks aren't, and have no rating: a book and its
  parts are hidden.

A profile's label rules make exceptions, by the labels on titles (set in
the edit dialog, `PATCH /api/items/{id}`, or by tools such as Kometa through
the Plex-compatible API):

- `show_labels`: a title with one of these shows even above the age limit,
  and even unrated;
- `hide_labels`: a title with one of these never shows, whatever its
  rating, also to an account without an age limit. Discover leaves out a
  title whose library copy has one, and asking for it is refused
  (`restricted`, without the label). A profile with any of these doesn't
  see a library a Plex import is bringing Plex's labels to
  (`labels_pending`), nor find its titles in Discover, until a run that
  brings it finishes or an administrator shows it
  (`PATCH /api/libraries/{id}`);
- "never" wins over "always". A label counts on the title or on what it's
  part of (a show for its seasons and episodes, an album or artist for its
  tracks), and is matched whatever its case;
- a rule never opens a library the account can't.

Each list holds at most 50 labels of at most 120 characters; a label in
both is `400`. Only administrators see them, in `/api/users`: an account
isn't told its own, nor the labels of a title.

Hidden libraries and items answer `404` everywhere: lists, hubs, search,
artwork, streams and the compatibility APIs.

The limit is an age, whatever the system it's picked in. `max_age_system`
says which system it's shown in: a country of the table below ("GB",
where 12 shows as "12, 12A"), or `age` for a plain age; `null` is the
server's country's. A limit no rating of the system has (8 in the US)
shows as an age. An unknown system is `400`.

A limit can follow a birthday instead: `birth_month` ("2015-03", the month
and year, never the day) makes `max_age` the account's age, which goes up
on the first of that month in the server's time and ends (`null`) at 21.
The server keeps `max_age` up to date, checking hourly, so everything that
reads it works as for a fixed limit. Only administrators see the birthday,
in `/api/users`: the account's own answers and apps never get it.
Invitations have fixed limits only.

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/labels` | `admin` | `{ label, items, rules }[]`: every label on a title or in a profile's or invitation's rules, by name, with how many titles carry it and how many rules name it |
| GET | `/api/ratings/systems` | `user`, and `server` | `{ region, systems: { country, name, ratings: { name, age, kind: "film" \| "tv" \| null }[] }[]}`: the server's country (`"GB"`) and each country's ratings, youngest first, as ages are read from them. A name is the board's own, or its shortest when that's a sentence; `kind` null is for films and TV alike. |

## Libraries

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/libraries` | `library` | `Library[]` in the user's order (query `order=shared`: the shared order) |
| POST | `/api/libraries` | `admin` | `{ name, kind, paths: string[], folder_kinds?, tmdb_collections?: boolean }` → `201` `Library`; queues a scan. `tmdb_collections: false` for a library that isn't `movies` or mixed is `400`; `409 recordings_folder` for a folder inside or above Live TV's recordings folder, while recording is on or some were made ([Recordings](#recordings)) |
| PUT | `/api/libraries/order` | `admin` | `{ ids: Id[] }` (every library, once) → `Library[]` in the new shared order |
| PUT | `/api/me/libraries/order` | `play` | `{ ids: Id[] }` (every library the user may open, once) → `Library[]` in the user's own new order |
| DELETE | `/api/me/libraries/order` | `play` | `Library[]` in the shared order, which the user sees again |
| GET | `/api/libraries/{id}` | `library` | `Library` |
| PATCH | `/api/libraries/{id}` | `admin` | `{ name?, paths?, folder_kinds?, labels_pending?, tmdb_collections? }` → `Library`; `labels_pending: false` shows it sooner than a Plex import would; `tmdb_collections` [below](#collections), and `false` for a library that isn't `movies` or mixed is `400`; `409 recordings_folder` as for a new library |
| DELETE | `/api/libraries/{id}` | `admin` | `204` |
| POST | `/api/libraries/{id}/scan` | `admin` | `{ force?: boolean }` → `202`. `force` re-probes files and refreshes metadata |
| POST | `/api/libraries/scan` | `admin` | `202`: scans every library |
| POST | `/api/libraries/{id}/drives/forget` | `admin` | `{ path }` → `202`: forgets the [drive that is away](#drives-in-a-library-folder) at `path` and queues a scan, which removes its titles; `404` when no such drive is known in the library, `409` when it is there, or when its folder can't be read or doesn't answer |
| GET | `/api/libraries/{id}/images/cover` | `library` | its cover as a picture (JPEG, 16:9), as this user sees it, resized to `w`; `404` when it has none, or the user may not open the library |
| GET | `/api/libraries/{id}/artwork/cover` | `admin` | `LibraryCover`: what its cover is, and its address |
| POST | `/api/libraries/{id}/artwork/cover/upload` | `admin` | a picture (the raw body, up to 25 MB) as the library's cover → `LibraryCover`; `400` when it isn't a picture Pley can read |
| DELETE | `/api/libraries/{id}/artwork/cover` | `admin` | back to the drawn cover → `LibraryCover` |
| GET | `/api/libraries/{id}/items` | `library` | `{ total, items: ItemSummary[] }`: top-level items, paged |
| GET | `/api/libraries/{id}/filters` | `library` | `{ genres: string[], years: number[], resolutions: string[], dynamic_ranges: string[] }`: what the titles the user may see can be filtered by |
| GET | `/api/libraries/{id}/hubs` | `library` | `{ hubs: Hub[] }`: movie and TV libraries `continue_watching:{id}`, then the collections on its Recommended tab ([Rows](#rows)); music libraries `recently_added:{id}`; audiobook libraries `continue_listening:{id}` and `recently_added:{id}`; empty hubs left out |

**Mixed libraries.** When creating or editing a movie or TV library, send
`folder_kinds` with `paths` to give each folder a type. Use `["auto"]` for
one folder with both movies and shows ([how Pley tells them apart](guide/libraries.md#mix-movies-and-tv-shows)).
For example,
`["movies", "shows"]` makes the first folder movies and the second TV
shows. The folders must be distinct and cannot contain one another.
Include both lists when changing folders or their types. With `paths`
alone, a mixed library's folders keep their types and new ones are `auto`.
Other edits keep the assignments. The library keeps its original `kind` for older clients.
With `mixed: true`, the title count, filters and default listing cover both
movies and shows.

**Covers.** A library has a cover, a wide picture (16:9) that Jellyfin's
apps show for it ([COMPATIBILITY.md](COMPATIBILITY.md#the-jellyfin-compatible-api)):
the picture an administrator uploads in Settings → Libraries, or, without
one, one Pley draws. Either is at most 1280 × 720, as large as the largest
tile an app shows it on: some apps load it whole whatever the tile's size.
An upload is cut to 16:9 around its middle and made no larger than that, so
every app gets what the administrator saw. A
drawn cover shows the posters of up to five of the library's titles: the
best rated titles the viewer may see that have a poster, the best of them
whole and in front, in the middle, the others behind it to either side,
each smaller and partly hidden. They stand over the backdrop of the first
of them that has one, blurred and darkened; without a backdrop, over the
posters' own colors. A poster keeps its shape. A music library's titles are
its albums, in their square covers: few artists have a picture. The posters
fill most of the cover's height and its middle, so the cover still reads on
a small tile, and in an app that cuts it to a strip. A cover never shows a
title its viewer may not see, and people who see the same titles get the
same picture.

The routes are shaped as other artwork's are: the picture under `images`,
what it is and changing it under `artwork`, which is an administrator's, as
a title's is. `LibraryCover` says which it is and where: `url` is the
picture's address with `v`, a version that changes when what the cover
shows does (another upload, or another title, poster or backdrop among
those drawn). At that address the picture is kept by caches for good; at
an older one, or without `v`, the cover answers as the one asking sees it
now, for a few minutes. So does a cover drawn while a title's picture can't
be read (its drive is away), without that title. A library with no upload
and no title with a poster has `kind` `none` and no `url`, and its picture
answers `404`. As with other artwork, `w` asks for a width. The cover isn't
part of `Library`: Pley's own apps show none, and the web app asks for it
where an administrator sets it.

**Order.** Libraries have one shared order, chosen by administrators (new
libraries go last), in Settings → Libraries. A user may choose their own,
with Sort libraries in the web app's sidebar. Lists of libraries and the
compatibility APIs' sections and views follow the user's order when there is
one (libraries it doesn't name, and new ones, after it in the shared order),
else the shared order. Home's rows have an order of their own
([Rows](#rows)). Users who may open only some libraries see those, in that
order.

- `PUT /api/libraries/order`: `400` when an id is listed twice, `409` when
  `ids` aren't the libraries there are (one was added or deleted since they
  were listed).
- `PUT /api/me/libraries/order`: `400` when an id is listed twice, `409`
  when `ids` aren't the libraries the user may open. It and `DELETE` send
  `libraries_changed` to the user's event streams.

**Audiobooks** are for Pley's own sign-in (the web app and the desktop app's
window, which show them) and for an app's request that says it shows them
with `X-Pley-Features: audiobooks` (comma-separated features, `audiobooks`
the only one yet). The Android app sends it with every API request and on
its event stream, not with pictures, which don't depend on it; the Kodi
add-on with every request, through its proxy too. The LG, Xbox and Apple
apps in this repository send it as well: LG's and Xbox's as Android's does,
and Apple's, on iPhone, iPad and Mac, with every request, pictures and event
stream included. Such a request gets them as Pley's own sign-in does, from
the libraries the account may open; an app that sends it with some requests
only keeps their answers apart from the others' (an HTTP cache of their
own), as they differ. Any other request with an app's token, an
administrator's included, gets no audiobook library: none in
`/api/libraries` or among Home's rows, `404` from a library's own routes, no
`continue_listening` on Home, no book or part in search or history, and no
scan or change of an audiobook library in `/api/events`, one added since the
stream opened too. The orders it sends (both `PUT`s above) list the
libraries it gets, and audiobook libraries keep their places among them. A
book asked for by its id is answered as to anyone who may see it. The
compatibility APIs list none ([COMPATIBILITY.md](COMPATIBILITY.md)).

**`GET /api/libraries/{id}/items`** query:

| Parameter | Values |
|---|---|
| `kind` | the library's top-level kind (default), `movie` or `show` to narrow a mixed library, or `album` in a music library: its albums rather than its artists, each with the artist as `parent_title`; another value: `400`. `GET /api/libraries/{id}/filters` takes it too |
| `sort` | `title` (default), `year`, `added`, `rating`, `user_rating`, `release`, `duration`, `last_played`, `bitrate`, `author` (audiobooks: the first author, case aside, then the series and the place in it, then the title; a book with no author, Unknown Author included, last either way); another value: `400` |
| `order` | `asc`, `desc`. Default: `desc` for `added`, `rating`, `user_rating`, `release`, `last_played` and `bitrate`, else `asc` |
| `watched` | `true`, `false`; `true` matches shows whose every episode is watched |
| `genre` | a genre name |
| `year` | `yyyy` |
| `resolution` | `4k`, `1080` (up to 1440p), `720`, `sd`: the title's best file's, a show's best episode's; another value: `400` |
| `dynamic_range` | `hdr` (Any HDR: any but SDR), `hdr10` (HDR: HDR10, HDR10+ and Dolby Vision), `dolby_vision`, `hdr10plus`, `hlg`, `sdr` (each alone; Dolby Vision + HDR10+ is Dolby Vision): the title's best file's, best in the order Dolby Vision, HDR10+, HDR10, HLG, SDR, a show's best episode's; another value: `400` |
| `offset`, `limit` | paging |
| `summaries` | `1`: with synopses ([`summaries=1`](#types)) |

Items leave out `backdrop_url` and `thumb_url` (grids show posters), and
carry `media`. The apps show its badges ("4K", "DV", "HDR") on posters
sorted by `bitrate` or filtered by `resolution` or `dynamic_range`, and
its bitrate and size under them sorted by `bitrate`. Filtered by either,
`media` describes the version that matches (a film's Dolby Vision file
rather than its higher-bitrate HDR10 one; a show's matching episodes), and
`sort=bitrate` orders by that version's bitrate.

`GET /api/libraries/{id}/filters` lists `resolutions` best first, only
those the titles have and only when they have two or more (one leaves
nothing to choose). It lists `dynamic_ranges` broadest first (`hdr`,
`hdr10`, `dolby_vision`, `hdr10plus`, `hlg`, `sdr`), each that keeps some
of the titles but not all, and not the same ones as a choice of fewer
kinds: Dolby Vision alone stands for an HDR that would keep only it, and HDR
for an Any HDR without HLG beside it. Music has neither.

Answers to `/items` carry an `ETag` and
`Cache-Control: private, no-cache`;
`If-None-Match` with the same tag answers `304` while the library, the
user's watch state and their access are unchanged.

### Drives in a library folder

A drive mounted below a library folder, or one a link there leads to, can
go away while the rest of the library folder stays. A scan that finds media
on another drive than the library folder's records which folder that drive
begins at. When a later scan finds no media there any more:

- the same folder had its files deleted, and their titles go;
- another folder (the mount point without its drive), one that can't be
  read, or none means that the drive is away, and its titles stay. Only a
  missing copy goes, of a title with a file elsewhere, and the subtitles
  people added to that copy with it;
- a link that is gone was deleted, and its titles go.

A drive on another one is told apart from it: one can go while the other
stays. The titles of a drive that is away stay until it is back, until other media
is found in its folder, or until an administrator has it forgotten.
`POST /api/libraries/{id}/drives/forget` takes the path as
[`diagnostics`](#troubleshooting) gives it, and looks at the folder first.
A library folder that held nothing else counts as away itself, and its
titles stay until it is removed from the library.

On Windows, outside Docker, the system doesn't say which folder is which,
and no drive is recorded. A folder that can't be read keeps its titles
there too.

## Items

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/items/{id}` | `library` | `ItemDetail` |
| GET | `/api/items/{id}/children` | `library` | `{ items: ItemSummary[] }` by index: a show's seasons, a season's episodes, an artist's albums, an album's tracks |
| GET | `/api/items/{id}/on-deck` | `library` | `{ item: ItemSummary \| null }`: the episode a show's or season's *Play* starts |
| GET | `/api/items/{id}/next` | `library` | `{ item: ItemSummary \| null }`: the episode or track after this one (autoplay) |
| GET | `/api/items/{id}/related?limit=` | `library` | `{ items: ItemSummary[] }`: "More Like This" (default 20, max 60) |
| GET | `/api/items/{id}/images/{poster\|backdrop\|thumb}` | `library` | `image/jpeg`; query `w=<px>` (optional resize, bucketed), `v=` (cache buster, ignored) |
| POST | `/api/items/{id}/prefetch` | `play` | `202` at once: read ahead what *Play* reads first |
| POST | `/api/items/{id}/progress` | `play` | `{ position_ms, duration_ms?, state, session_id?, age_ms?, audio_index?, subtitle_index?, quality? }` → `204` |
| POST | `/api/items/{id}/watched` | `play` | `204`; containers: every leaf. What is watched already keeps when it was last played, unless it is part way through again |
| POST | `/api/items/{id}/unwatched` | `play` | `204` |
| PUT | `/api/items/{id}/rating` | `play` | `{ rating: number \| null }` → `204`: the user's own rating (`user_state.rating`); `400` outside 0-10 |
| PUT | `/api/items/{id}/streams` | `play` | `{ file_id?, audio_index?, subtitle_index? }` → `204`: remembers track choices |
| PUT | `/api/items/{id}/version` | `play` | `{ file_id: number \| null }` → `204`: remembers the version of a movie, an episode or an extra the user picked; `null`, or the default, forgets it (Versions) |
| PUT | `/api/items/{id}/default-version` | `admin` | Movies: `{ file_id: number \| null }` → `204`: the version that plays for everyone who hasn't picked one; `null`: none, Automatic (Versions) |
| PUT | `/api/items/{id}/files/{file_id}/edition` | `admin` | Movies and episodes: `{ edition: string \| null }` → `204`: the version's edition, kept through scans; `""`: none; `null`: the one its name gives (Versions). `400` for more than 100 characters, control characters or ones that hide or turn text, or another kind of item; `404` for a file that isn't the item's |
| PATCH | `/api/items/{id}` | `admin` | `{ title?, sort_title?, original_title?, year?, summary?, tagline?, studio?, content_rating?, rating?, release_date?, genres?, authors?, narrators?, series?, series_index?, match?, lock?, labels? }` → `ItemDetail` |
| DELETE | `/api/items/{id}/edits` | `admin` | → `ItemDetail`: every edited detail is reset to its default |
| GET | `/api/items/{id}/matches?title=&year=&author=` | `admin` | Movies and shows: TMDB candidates `{ tmdb_id, title, original_title, year, overview, poster_url }[]` (needs a TMDB key). Audiobooks: `{ openlibrary_id, asin, title, authors, narrators, year, poster_url }[]` |
| POST | `/api/items/{id}/match` | `admin` | `{ tmdb_id }` (movies, shows), `{ openlibrary_id }` or `{ asin }` (audiobooks) → `ItemDetail`, re-matched and refreshed; a movie other copies were merged into lets them go first, each matched again on its own and kept apart from it; a movie matched to another copy's title goes into it, and the answer is that movie |
| GET | `/api/items/{id}/artwork/{poster\|backdrop\|thumb}` | `admin` | TMDB images `{ url, preview_url, width, height, language, votes }[]`; an audiobook's covers (`poster`) from Audible and Open Library, with `width` and `height` 0 |
| PUT | `/api/items/{id}/artwork/{kind}` | `admin` | `{ url }` (a TMDB image, or one on another host Pley takes pictures from: [COMPATIBILITY.md](COMPATIBILITY.md#editing)) → `ItemDetail`; downloaded and locked |
| POST | `/api/items/{id}/artwork/{kind}/upload` | `admin` | raw image bytes (≤ 25 MB) → `ItemDetail`; stored as JPEG, without the file's metadata but Kometa's overlay mark, and locked |
| DELETE | `/api/items/{id}/artwork/{kind}` | `admin` | `204`; back to local or downloaded artwork |
| POST | `/api/items/{id}/refresh` | `admin` | `202`: re-fetch metadata from the item's source |
| POST | `/api/items/{id}/analyze` | `admin` | `202`: find the intro and credits again |
| GET | `/api/items/{id}/subtitles/search` | `play` | `{ results: SubtitleResult[] }` ([Added subtitles](#added-subtitles)) |
| POST | `/api/items/{id}/subtitles` | `play` | `201` `SubtitleTrack` ([Added subtitles](#added-subtitles)) |
| DELETE | `/api/items/{id}/subtitles/{index}` | `play` | `204`; an added track of the title, by an administrator or whoever added it |

- **`GET /api/items/{id}`** of a movie or episode also starts reading its
  video ahead from where *Play* starts for the user, as `prefetch` does,
  without waiting.
- **`prefetch`**: *Play* is about to be pressed (a card's Play button has
  the pointer or focus). The transcoder reads ahead the parts a playback
  from the user's resume point reads first (`POST /v1/prefetch` in
  [TRANSCODER.md](TRANSCODER.md)), so they come from a cache; worth up to
  seconds for files on a network share. Movies, episodes and extras; a show
  or season: its on-deck episode; other kinds: nothing. At most once every
  two minutes per file.
- **`on-deck`**: the episode in progress, else next up (as in
  [Continue Watching](#continue-watching)), else the first unwatched, else
  the first. For an audiobook, its part the same way: the one part way
  through, whose `user_state.position_ms` is where Play takes it up.
- **`related`**: movies and shows of the same library sharing collections,
  directors, creators, top-billed cast, genres and a period, best first.
  Empty for other kinds.
- **`images`**: long-lived cache headers. Falls back to the parent's
  artwork (season → show); `404` if none.
- **`progress`**: `state` is `playing` (the default), `paused`, `stopped`
  or `buffering`. Movies, episodes, tracks, audiobook parts and extras
  only; other kinds answer `400`.
  - At 90 % or more the item is marked watched and the resume point
    cleared. An audiobook's part only in its last 30 seconds (or last
    tenth, when shorter): the last tenth of a book in one file is an hour.
  - `age_ms`: how long ago a late report was made (a download played while
    the server was out of reach, up to 90 days). It changes nothing when
    the item's state changed since (played elsewhere, marked watched).
  - `audio_index` and `subtitle_index`: the audio track the player plays
    and the subtitles it shows, by stream index (`-1`: none). With a
    `session_id` they are kept on the session for the user's remotes
    ([Remote control](#remote-control)), and a change sends
    `sessions_changed`. One left out, or out of range, keeps what was known.
  - A report that changes what the user's devices show sends
    `user_state_changed` ([Watch state on other devices](#watch-state-on-other-devices)).
  - When to send it: see [Playback](#playback).
- **`watched`, `unwatched`** send `user_state_changed` to the user's
  streams, unless nothing changed.
- **`rating`**: 0-10, rounded to half stars; `null` clears it.
- **`streams`** remembers the choice for the whole show (episodes) or the
  movie, as language, title and forced flag, so every episode starts with
  its own matching tracks.
  - `file_id` defaults to the version the user picked last, else the
    first ([Versions](#versions)).
  - `subtitle_index` `null` or left out: off.
  - `audio_index` left out keeps the audio chosen before (only subtitles
    were picked); `null` remembers none, so each play chooses as for a
    title without a choice. Players send it only when the person picked an
    audio track.
- **`PATCH`**: a value edits and locks the field (refreshes and scans keep
  it), and `""` empties it and keeps it so (a title and a sort title can't
  be empty). `lock` (`["year"]`) locks fields as they are.
  `ItemDetail.locked_fields` lists locked fields. An edit wins over the
  item's [NFO file](guide/libraries/metadata.md#use-nfo-files), whose fields
  `ItemDetail.nfo_fields` lists. `year` is 1800 to 2200. `rating` (0-10; movies, shows and
  episodes only) is the one everyone sees, which its source gives; users'
  own are `PUT /api/items/{id}/rating`'s. `match` takes only `null`, which
  undoes Fix Match: the NFO file's ids decide the match again (any other
  value: `400`). `labels` replaces the labels of a movie, show, season,
  episode, artist or album (at most 100, of at most 120 characters); labels
  aren't metadata, so they aren't locked and no refresh changes them.
  `authors` and `narrators` (lists of at most 50 names of at most 500
  characters), `series` (at most 500 characters) and `series_index` (0 to
  100,000, with decimals) are an audiobook's only (another kind: `400`).
- **Resetting**: `null` unlocks a field and puts its default back at once:
  what the NFO file says, else what the item's source gave last, which the
  server keeps under each edit and brings up to date with each refresh. So
  a reset works with the source off or out of reach; when it's on, it is
  asked again after the answer. An audiobook's field is first what its
  files say, since its sources only fill in the rest. **`DELETE …/edits`**
  resets every detail, as `null` does one; pictures, labels and the match
  stay, each being changed back in its own place. After Fix Match the
  earlier title's defaults are gone: a field reset before the refresh is
  empty.
- **`match`**: a show whose TV source is TVmaze or TheTVDB is found there by
  the chosen entry's IMDb and TheTVDB ids. The choice wins over the NFO
  file's ids, and `locked_fields` then lists `"match"`. When none of the
  NFO file's ids is the chosen entry's, its fields and lockdata stop
  applying and `nfo_fields` is empty, until Fix Match is undone or the
  file names that entry.
- **Audiobooks' `matches` and `match`** need Open Library and Audnexus on
  (Settings → Metadata; else `400`). `matches` searches Open Library by
  `title` (the book's own when left out) and `author` (with its own title,
  the book's first writer when `author` is left out; empty asks for no
  writer), with the book's own recording first when it
  has an ASIN; a `title` that is an ASIN (ten letters and digits, with a
  digit) looks that recording up on Audnexus instead. `match` takes one
  of `openlibrary_id` and `asin`: what the earlier match filled in goes
  (the book's details are its files' again, and a cover that came from a
  source), and the chosen work or recording is fetched. It wins over the
  search and over the ASIN in the book's files until Fix Match is undone,
  which forgets it the same way and finds the book again. `400` when the
  chosen book can't be fetched; the choice is kept, for the next refresh.
- **`refresh`** sources: movies, TMDB; shows, seasons and episodes, the TV
  source; artists, albums and tracks, MusicBrainz; audiobooks, Audnexus
  and Open Library. `400` when that source
  is off or lacks its key. An item its NFO file locks (`<lockdata>`) is
  never fetched, by `refresh` (still `202`) or by `match` to the title the
  file names.
- **`analyze`**: a movie's chapters, or every episode of the season of an
  episode, a season or a show. `400` for other kinds.

### Added subtitles

Anyone who can see a movie, episode or extra may add subtitles to one of its
files: a file uploaded from the web app, or one found on OpenSubtitles. On
servers newer than 0.1.34, Jellyfin's apps do both through the
Jellyfin-compatible API
([COMPATIBILITY.md](COMPATIBILITY.md#finding-and-adding-subtitles)).

- Pley keeps them in its data folder (`subtitles/`, see
  [STORAGE.md](STORAGE.md)), never next to the media.
- Clients get them like a subtitle file next to the video: an external text
  track (`external: true`, `text_based: true`, `added: true`) in
  `PlaybackInfo.subtitles` and the file's `MediaStream`s, with a WebVTT
  `url`. They are chosen by `subtitle_index` in `POST /api/playback` and
  `PUT /api/items/{id}/streams`, listed by the compatibility APIs (the
  Plex-compatible API's `/library/streams/{id}` serves them as they are,
  the Jellyfin-compatible API's `DeliveryUrl` as WebVTT or SubRip), and shown like any text
  track (a transcode that burns one in is given its file).
- Track indexes: a file's own tracks are below 1000, subtitle files next to
  the video 1000 to 8999 (in path order; more aren't listed), added ones
  9000 to 9999.
- An added track's index is unique among the files of its title, counting
  on from the highest (the lowest free one once 9999 is taken), so
  `DELETE /api/items/{id}/subtitles/{index}` needs no file. Indexes are
  never reused.

**Search**: `GET /api/items/{id}/subtitles/search?file_id=&language=`

- `file_id`: the title's file (default: the version the user picked last,
  else its first).
- `language`: OpenSubtitles' or Pley's language codes, comma separated
  (`en,fr`, `eng`, `pt-BR`; Portuguese and Chinese ask for both of their
  regions). Default: the user's subtitle language from their track
  choices, else their audio language, else `en`. `400` for anything that
  isn't a language code, or more than 20.
- OpenSubtitles is asked by the file's OpenSubtitles hash and the film's
  IMDb and TMDB ids (an episode: its show's, with its season and number),
  else by title and year.
- Results made for the file come first, then the most downloaded.
  Subtitles split over several files (CDs) are left out.

```ts
interface SubtitleResult {
  id: string;                 // opaque, passed back to POST: "opensubtitles:1923552:en"
                              // (plus ":hi", ":forced", ":srt" when they apply)
  provider: "opensubtitles";
  language: string;           // OpenSubtitles' code: "en", "pt-BR"
  name: string;               // the release it was made for, or its file's name
  format: "srt" | "vtt" | "ass" | "ssa"; // what it is added as (other formats come as SubRip)
  hearing_impaired: boolean;
  forced: boolean;            // foreign parts only
  downloads: number;
  matched: "hash" | "title";  // "hash": made for this very file
}
```

**Add**: `POST /api/items/{id}/subtitles` takes either:

- a search result: `application/json` `{ "result": "<id>", "file_id"?: n }`.
  It is downloaded from OpenSubtitles (with the account in the settings, if
  any, for its larger quota) and added in the result's language, named
  after its release;
- a file: `multipart/form-data` with `file` (`.srt`, `.vtt`, `.ass` or
  `.ssa`, at most 2 MiB), `language` (a code or English name: `en`, `eng`,
  `English`, `pt-BR`), and optionally `hearing_impaired`, `forced`
  (`true`/`false`) and `file_id`. Named after the file.

Either way the text is converted to UTF-8 (UTF-16 by its byte order mark,
else UTF-8 when valid, else Windows-1252) and checked to be the subtitles
it says (SRT cues; WebVTT with its header and cues; ASS/SSA with events; a
WebVTT file named `.srt` is taken as WebVTT). Its language is kept as ISO
639-2 where Pley knows it (`eng`). The answer is the new `SubtitleTrack`,
`deletable` for whoever added it.

| Status | When |
|---|---|
| `400` | not valid subtitles |
| `404` | a title the user can't see |
| `409` | the title has 1000 added tracks |
| `429` | adding a result when the day's OpenSubtitles downloads are used up (with OpenSubtitles' words: when the quota renews) |
| `503` | search or adding a result. `{ code: "unavailable", message, setup: false }` when the server has no OpenSubtitles API key: clients say "Subtitle search isn't set up on this server" (and point administrators to Settings → Metadata). `setup: true` when OpenSubtitles rejects the key or account, or can't be reached |

## Home & search

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/hubs/home` | `library` | `{ hubs: Hub[] }` |
| DELETE | `/api/continue-watching/{id}` | `play` | `204`: takes a title out of the user's Continue Watching |
| GET | `/api/search?q=&limit=` | `library` | `{ items: ItemSummary[], people: PersonSummary[], channels: LiveChannel[] }`: `items`, `people` and `channels` each up to `limit` (default 40, 1 to 200): titles (by their name, or by their tagline and summary), people, and Live TV channels by name, number or what's on, for those Live TV is open to. The apps ask for 200 |

- **Home** hubs, empty ones left out: `continue_watching` (in progress and
  next up), then `continue_listening` (audiobooks part way through; for
  an app's token only with `X-Pley-Features: audiobooks`, see
  [Audiobooks](#libraries)), then
  `my_list` ("My List", its 20 newest), then the rows administrators put
  on Home ([Rows](#rows)): collections, and each music and audiobook
  library's `recently_added:<library_id>`.
- **Search**: the closest matches first in each of `items`, `people` and
  `channels`: a name that is the whole of `q` (case, accents, apostrophes
  and punctuation aside; a title's sort title counts, so "office" is the
  whole of "The Office"), then names that begin with it, then a word of the
  name onwards, then the rest. Items have words in their title or original
  title starting with each word of `q`, written as the full-text indexes
  keep words: the accents of Latin letters aside ("amelie" finds
  "Amélie"), but not those of other letters, which the indexes keep
  ("чёрный", "αθήνα", "ゴジラ"; Korean syllables stay whole), and letters
  written two ways either way ("coeur" and "cœur", "strasse" and "Straße",
  "kadin" and "kadın"; œ, æ, ß, ł, ø, đ and ı), as compatibility forms
  ("spec" finds "ＳＰＥＣ"); a year ending `q` ("alien 1979")
  keeps the titles of that year (or one either side), unless none has the
  other words, when it is a word of the title ("blade runner 2049"). When
  more match than `limit`, the closest are kept, movies, shows, artists and
  audiobooks before their seasons, episodes, albums and tracks among
  equals, and they come by kind: movies, shows, seasons, episodes, artists,
  albums, tracks, audiobooks. An audiobook's parts are never found: they
  are its files, and one of a book in one file has the book's title.
  In the room those leave under `limit`, `items` also has the movies and
  shows whose tagline, summary and title have each word of `q` between
  them ("matrix neo"), whole or as its plural or singular ("keeper" finds
  "keepers") unless that is another word, in far more summaries ("news"
  doesn't find "new"). A word that isn't last is found whole only. The
  last, of four letters or more and not a number, may be half typed: when
  no summary has it whole, or it is ten times rarer than the likeliest
  word it begins ("mart" in a few summaries, "martin" in hundreds), it
  also finds the eight words it begins that the most summaries have, of
  the 32 likeliest those in a summary the profile can see, but for those
  in too many to tell them apart (see below): "mart" finds "martin" and
  "martial", while "star" doesn't find "starring". A word no summary has
  as typed is half typed, and finds its plural too ("keeper" finds
  "keepers"). In a search cut at eight words, the last kept is whole.
  First come those with the words side by side (a common word at either
  end aside) or in their title with the rest side by side in the summary,
  then titles found only by reading a word of `q` as another ("heist"
  read as "hoist": a word whole in a summary was meant as typed), then at
  most 10 found by the last word half typed, each group by kind. Summaries with the words
  apart come only when nothing else is found. Among them, those
  with the most of the words in their title come first, then the best
  rated; a rating on fewer than 10 votes (TMDB's count) counts as middling,
  as no rating does, and one from TVmaze or an NFO file as it is. A year
  ending `q` narrows them when it narrows the titles, and is a word when it
  is one of the titles'; when no title has the words either way, it
  narrows them, or else is a word. They are only looked for when `q` has a
  word that tells summaries apart: of four letters or more (three, once
  there are 20 summaries), or two in Chinese, Japanese or Korean, not a
  number, and in no more than one summary in a hundred (or 100, whichever
  is more), nor in half of them, counted over every library whoever asks.
  A common word alone ("love", "family") finds none, and common words
  together are looked for only when as few summaries have them all.
  Episodes' summaries aren't searched. In Chinese, Japanese and Korean, a
  word is found where a run of letters begins, as the summaries' index
  keeps such a run whole, and a word in other letters beside one by its
  beginning ("CIA" in "CIA는"). A summary written in compatibility forms
  ("第２次") is found by a search written so. The apps that group `items`
  by kind put the groups in the order of their first title, so the group
  with the title typed comes first. The Plex- and Jellyfin-compatible
  searches find them too, narrowed to the kinds and libraries they ask for
  before `limit` is applied.
  People have words starting with each word of `q`, the most credited
  first among equals. Channels match by name (its words in any order: "f1
  sports" finds "UK| SPORTS F1"; a quality such as "hd" that no channel
  has with the other words is left out), the beginning of their number or
  the title of what's on; a number typed in full counts as the whole name,
  a region before the name ("UK| News") doesn't count, and those found
  only by their number or what's on come after those found by name as
  typed. Apps show the titles first, then Live TV, then people.
- **Slips**: a word of `q` that no title, name or channel has stands for
  the closest words they have, the other words choosing between them:
  one letter added, dropped, changed or two swapped from 4 letters, two
  from 8, never the first letter ("matirx", "kaenu"); words written
  together or apart ("spiderman", "rentaboat"); an apostrophe left out
  ("captains log"). Numbers and words under 4 letters are only read as
  typed. When nothing is found that way either, names alike enough to `q`
  are (most of their letters in the same order: "sppjder man"). What these
  find comes after what `q` finds as typed, the closest first. Search keeps
  what it needs for this (the words of every title and name, and their
  pieces) in memory: it looks for changes to the library every few seconds
  and reads them again at most every half minute, so a title added during
  a scan may take up to about 35 seconds to be found by a slip. Nothing of
  it is written to the database or its backups.

### Continue Watching

Continue Watching holds the movies and episodes the user is part way
through, a rewatch too, plus the *next up* episode of each show they've
watched lately. Of a show with several episodes left part way, only one is
there: the one its *Play* starts, else the one played last. It takes the place
of the one played last, so the show stays where it was.
Next up is also what the show's *Play* starts (`on-deck`) when no episode
is in progress. Nor does one left part way hold the show back once a later
one was finished since: Play goes on after that one, while there is more to
see there. A special finished doesn't count for an episode left.

Next up is the episode right after the one watched most recently, when
that one is unwatched. When it was seen before:

- **A rewatch goes on in order**: the episode watched most recently was a
  rewatch (seen twice or more), and either nothing after it is unwatched,
  or the episode before it was rewatched too, after anything later was
  seen. Next up is the episode right after it, seen or not, so going
  through a show again never skips episodes.
- **Otherwise** (a gap filled, or one favorite seen again): the first
  unwatched episode after it, where the user had got to.

A place (`user_state.position_ms` above 0) is always an unfinished play:
reaching 90 % clears it. Apps resume a video there whether or not it is
watched. A seen episode part way through stands for its show (its Play,
in place of next up) while it is the show's last play.

Marking a show or a season watched ends a rewatch of the show: no episode
seen before comes next until the user plays one again. Unwatched ones still
do.

**Continue Listening** (`continue_listening` on Home and in an audiobook
library's hubs) holds the audiobooks the user is part way through, the
one heard last first: a part started, or one finished and another still
to hear. Its items are the books; `on-deck` says where each goes on. A
finished book leaves it. Audiobooks are never in Continue Watching, and an
app's token gets no Continue Listening unless its request has
`X-Pley-Features: audiobooks` ([Audiobooks](#libraries)).

**`DELETE /api/continue-watching/{id}`** takes a movie, or for an episode
(in progress or next up) its whole show, out of the user's Continue
Watching. A show's or season's id does the same; an audiobook's or its
part's takes the book out of Continue Listening; other kinds answer
`400`.

- It stays out of every Continue Watching (Home's, the libraries' hubs, the
  Plex-compatible API's On Deck and `continueWatching` hubs, the
  Jellyfin-compatible API's Resume and Next Up) until the user plays that
  movie or any episode of that show again: a progress report or watched
  mark newer than the hide.
- Progress and watched marks are kept.
- The Plex-compatible API's `PUT /actions/removeFromContinueWatching?ratingKey=`
  does the same.
- Either sends `user_state_changed` for the movie or show to the user's
  event streams, so their other devices fetch Home again.

### My List

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/watchlist` | `library` | `{ items: ItemSummary[] }`, newest added first |
| PUT | `/api/watchlist/{id}` | `play` | `204`: adds a movie or show (already there: no change). Other kinds: `400` |
| DELETE | `/api/watchlist/{id}` | `play` | `204`: takes it out (not there: no change) |

- Each user has their own list. Titles the user can't see (library access,
  age limit) are left out, and come back when they can again.
- A movie leaves the list once watched (played to the end, or marked
  watched here or through a compatibility API). A show stays until
  removed.
- `ItemDetail.in_watchlist` says whether a title is on it.
- Every change, a movie leaving by itself included, sends
  `watchlist_changed` to the user's own event streams.

## Cast and crew

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/people/{id}` | `library` | `PersonDetail`; `404` when the person has no credits this user can see |
| GET | `/api/people/{id}/photo` | `library` | image bytes; query `w=<px>`, `v=`. `404` without a photo |

- Credits come with the rest of the metadata. TMDB: movies' cast and crew;
  shows' everyone in any episode, and the creators; episodes' guest stars,
  directors and writers. TVmaze or TheTVDB: shows' main cast and creators.
- A person is known by the id of the source that credited them, so the same
  actor from two sources is two people.
- People appear only where the user can see an item they are credited in.
- Photos are downloaded from the source (TMDB, TVmaze, TheTVDB) the first
  time.

## Collections

Groups of movies or shows of one library, shared by every user.

- Pley makes four in each movie and TV library, which administrators
  change like any other: Recently Added (Recently Added Shows in a TV
  library that isn't mixed), Recently Released, Top Rated and Top Unwatched,
  smart collections in the Highlights category (`builtin` says which). They are
  named in each user's language until an administrator renames them. All
  but Top Unwatched start as rows on the library's Recommended tab: until
  the best rated are watched, Top Unwatched is Top Rated again.
- *Automatic* collections mirror TMDB's movie collections: each matched
  movie is filed under its `belongs_to_collection` (with that collection's
  poster and backdrop), and collections left empty are dropped. One is
  listed once two of its movies are visible to the user. A library whose
  `tmdb_collections` is off, for another tool such as Kometa to make its
  collections, has none: turning it off removes them all, with any edits
  to them (where they show, their artwork, films added by hand); turning
  it on fetches the library's metadata again, which makes them as TMDB has
  them.
- Administrators make their own and can edit either kind; an edited title
  is kept over TMDB's.
- The [access rules](#access-rules) apply: hidden items are left out, and a
  collection with nothing left to show answers `404` (empty manual
  collections are shown to administrators only).

```ts
interface Collection {
  id: Id;
  library_id: Id;
  title: string;
  summary: string | null;
  automatic: boolean;               // from TMDB
  sort: "release" | "title" | "custom";
  smart_filter: string | null;      // smart collections: the library filter that fills them
  category: { id: Id; key: string | null; title: string };   // Other (key "other") when it has none
  builtin: "recently_added" | "recently_released" | "top_rated" | "top_unwatched" | null;
  home_position: number | null;     // a row on Home, in this place; null: not one
  recommended_position: number | null;   // a row on its library's Recommended tab
  item_count: number;               // items this user can see
  artwork: "custom" | "icon" | "color" | "automatic";   // its poster: uploaded, an icon over its items' posters or on its color alone, or TMDB's or its items'
  icon: string | null;              // with artwork "icon" or "color": one of the icons below
  icon_color: string | null;        // and its color
  poster_url: string;               // see "Posters" below
  backdrop_url: string;
  created_at: Timestamp;
  updated_at: Timestamp;
}
```

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/libraries/{id}/collections` | `library` | `{ collections: Collection[] }` by title |
| POST | `/api/libraries/{id}/collections` | `admin` | `{ title, summary?, item_ids?: Id[], smart_filter?, category_id? }` → `201` `Collection & { items: ItemSummary[] }`; `400` for music and audiobook libraries, or a `category_id` that is no category's |
| GET | `/api/collections/{id}` | `library` | `Collection & { items: ItemSummary[] }` in the collection's order |
| PATCH | `/api/collections/{id}` | `admin` | `{ title?, summary? (null clears), sort?, smart_filter?, category_id? (null, or Other's id: none), on_home?, on_recommended?, icon? (null: the automatic poster), icon_color? (with icon or background; else the color it had, else blue), background? (`posters` or `color`) }` → `Collection & { items }`; `400` for an icon or color not listed below, or for `background` `color` with `icon` `null`. `on_home: true` puts it on Home with a collection of the same title (case aside) when there is one, else last; `on_recommended: true` last on its library's Recommended tab; `400` for a `category_id` that is no category's |
| DELETE | `/api/collections/{id}` | `admin` | `204` (an automatic one comes back when its movies are refreshed) |
| POST | `/api/collections/{id}/items` | `admin` | `{ item_ids: Id[] }` → `{ added: number }`. Only movies and shows of the same library; `400` if none could be added |
| DELETE | `/api/collections/{id}/items/{item_id}` | `admin` | `204` |
| PUT | `/api/collections/{id}/order` | `admin` | `{ item_ids: Id[] }` → `204`: these first in this order, the rest after; sets `sort` to `custom` |
| GET | `/api/collections/{id}/images/{poster\|backdrop}` | `library` | image bytes (`w`, `v` as for items), or a `307` to the item artwork it falls back to |
| POST | `/api/collections/{id}/artwork/poster/upload` | `admin` | raw image bytes (≤ 25 MB) → `Collection & { items }`, `artwork` `custom`; stored as items' uploads are. A poster set through the Plex-compatible API is the uploaded one too |
| DELETE | `/api/collections/{id}/artwork/poster` | `admin` | → `Collection & { items }`, `artwork` `automatic`, from an uploaded poster or an icon |
| GET | `/api/items/{id}/collections` | `library` | `{ collections: { id, title }[] }` the movie or show is in ("Part of …") |
| POST | `/api/libraries/{id}/collections/defaults` | `admin` | `{ restored: number }`: makes again those of Pley's four the library no longer has; `400` for music and audiobook libraries |

**Posters.** A collection's poster is, in this order: the one uploaded
(`artwork` `custom`); its icon (`icon`) in its color (`icon_color`) over
the posters of its first four items the viewer may see, in a 2×2 grid
(one fills it, two side by side, three one tall and two stacked) fading
into the color at the bottom (`artwork` `icon`), or on its color
alone (`background` `color`, `artwork` `color`); TMDB's, for an
automatic collection; those posters in a grid, laid out the same, when two
or more items have posters; else its first item's with a poster (a `307`); and when
none has one, or it's empty, its library's icon (as below) on `slate`.
Setting an icon drops an
uploaded poster and uploading one drops the icon. On its color alone a
poster always has an icon: set without one, it's the library's (`clapperboard`
for films, `tv` for shows, `music`, `book-headphones` for audiobooks,
`layers` for any other kind). Pley's four start with
icons: Recently Added a clock in blue, Recently Released a calendar in
teal, Top Rated a star in amber, Top Unwatched `eye-off` in pink. A drawn
poster changes with the items without the collection changing, so it's
served with a short cache (`max-age=300`) even at a versioned address, and
that address's version (`poster_url`'s `v`, and the Plex and Jellyfin
APIs' versions of it) changes with the items it's drawn from as the viewer
sees them: two viewers who may see different items never share it.

Icons (Lucide's names): `star`, `clock`, `calendar`, `eye-off`, `heart`,
`flame`, `trophy`, `award`, `sparkles`, `ghost`, `rocket`, `wand-sparkles`,
`drama`, `face-grinning`, `swords`, `zap`, `fingerprint`, `mountain-snow`,
`globe`, `landmark`, `video`, `dog`, `baby`, `users`, `popcorn`,
`book-open`, `snowflake`, `sun`, `leaf`, `tree-pine`, `clapperboard`, `tv`,
`music`, `book-headphones`, `layers`. Colors: `red`, `orange`, `amber`,
`green`, `teal`, `blue`, `violet`, `pink`, `slate`.

**Smart collections** hold no items. `smart_filter` is a library listing in
the Plex-compatible API's syntax: the query string of
`/library/sections/{id}/all`, such as `genre=Comedy&unwatched=1&sort=year:desc`
([COMPATIBILITY.md](COMPATIBILITY.md#searching-and-filtering)). A filter
Pley can't apply is refused (`400`). The collection shows what it
finds, in its order, as each user may see it. Its items can't be added,
removed or reordered (`400`); change the filter instead.

### Categories

A library's collections are grouped by category: Pley's own, Highlights
(`key` `highlights`, the collections Pley makes), Other (`other`, for
collections without one) and Box sets (`box_sets`, TMDB's), named in
each user's language, and administrators' own. They are shared by every
library, in the order administrators choose; a new server puts Other just
before Box sets. A collection without a category is sent with Other as
its `category`, so an app groups collections by `category` in the order
of this list, Other included; put in Other, it has none.
Group labels set through the compatibility APIs, such as Kometa's
`Seasonal`, put collections under categories too, made as they are needed
([COMPATIBILITY.md](COMPATIBILITY.md#searching-and-filtering)); a category an
administrator chose for a collection stays.

```ts
interface Category {
  id: Id;
  key: "highlights" | "other" | "box_sets" | null;     // null: an administrator's
  title: string;
  from_label: string | null;        // the group label it was made from
  position: number;
}
```

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/collection-categories` | `library` | `{ categories: Category[] }` in order |
| POST | `/api/collection-categories` | `admin` | `{ title }` (1 to 100 characters) → `201` `Category`, last; `409` if a category has that name, Pley's own in any language included |
| PATCH | `/api/collection-categories/{id}` | `admin` | `{ title }` → `Category`; `400` for Pley's own, `409` as above |
| DELETE | `/api/collection-categories/{id}` | `admin` | `204`; its collections are left without one, under Other; `400` for Pley's own |
| PUT | `/api/collection-categories/order` | `admin` | `{ ids: Id[] }` → `204`: these first in this order, the rest after |

### Rows

After Continue Watching (and My List on Home), Home and each movie and TV
library's Recommended tab show the collections administrators put there,
in the order they chose, each a row of its 30 first titles as the user
may see them. Each movie and TV library starts with Pley's collections
but Top Unwatched on its Recommended tab and its Recently Added on Home;
a music or audiobook library's Recently Added is a row on Home of its
own.

On Home, collections of the same title (case aside), in different
libraries or in one, are one row, keyed `collections:<id>,<id>`: each of
its titles once, in their common order when they share one (a smart
collection's sort, or newest or by title; a film library's newest first
and a TV library's, shows by their newest episode, are one), else one
collection's after another's. A row of one collection is keyed
`collection:<id>`, or `recently_added:<library_id>` (and likewise
`recently_released:`, `top_rated:`, `top_unwatched:`) for Pley's own, as
the rows were before they were collections. An untouched Recently Added
is called "Recently Added in <library>" there, and is a row of its own.

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/collections/merged?ids=` | `library` | `{ title, collections: { id, library_id }[], items: ItemSummary[] }`: a Home row of several collections (`ids` its `collection_ids`, comma-separated; the first 50 count), all its titles in the row's order; those the user can't see are left out, `404` if none is left |
| GET | `/api/home/rows` | `admin` | `{ rows: { key, title, collection_ids: Id[], library_ids: Id[] }[] }`: Home's rows after My List, every library's, empty or not |
| PUT | `/api/home/rows/order` | `admin` | `{ rows: string[] }` (keys) → `204`: these first in this order, the rest after |
| PUT | `/api/libraries/{id}/rows/order` | `admin` | `{ collection_ids: Id[] }` → `204`: the Recommended tab's order, as above |

Home's order is the same for everyone; a user's own library order doesn't
change it.

## Playlists

Ordered lists of a user's own, private to them (administrators included):
another user's playlist answers `404`.

- A playlist is for `video` (movies and episodes) or `audio` (tracks).
  Adding a show, season, album or artist adds its episodes or tracks in
  playing order. An item may be in a playlist more than once.
- Entries the user can no longer see are skipped in every answer but kept,
  so they come back if access is restored.
- At most 5,000 entries.
- The web player plays a video playlist in order (its *Next* is the next
  entry); music playlists go to the audio queue.

```ts
interface Playlist {
  id: Id;
  title: string;
  kind: "video" | "audio";
  item_count: number;               // visible entries
  duration_ms: number;
  artwork: string[];                // artwork urls of the first entries (≤ 4), for a mosaic
  smart_filter: string | null;      // smart playlists: the listing of library_id they play
  library_id: Id | null;
  created_at: Timestamp;
  updated_at: Timestamp;
}

interface PlaylistEntry {
  entry_id: Id;                     // identifies this entry (an item may appear twice)
  item: ItemSummary;
}
```

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/playlists` | `library` | `{ playlists: Playlist[] }` by title |
| POST | `/api/playlists` | `playlists` | `{ title, kind?, item_ids?: Id[] }` or `{ title, library_id, smart_filter }` → `201` `Playlist & { entries: PlaylistEntry[] }`. Without `kind`, the first visible item decides |
| GET | `/api/playlists/{id}` | `library` | `Playlist & { entries }` |
| PATCH | `/api/playlists/{id}` | `playlists` | `{ title?, smart_filter? }` → `Playlist & { entries }` |
| DELETE | `/api/playlists/{id}` | `playlists` | `204` |
| POST | `/api/playlists/{id}/items` | `playlists` | `{ item_ids: Id[] }` → `{ added: number }`; `400` when an item doesn't fit the playlist's kind |
| DELETE | `/api/playlists/{id}/items/{entry_id}` | `playlists` | `204` |
| PUT | `/api/playlists/{id}/order` | `playlists` | `{ entry_ids: Id[] }` → `Playlist & { entries }`: these first in this order, the rest after |

**Smart playlists** play what a listing of their library finds
(`smart_filter`, the syntax of smart collections), shows and albums as their
episodes and tracks, in the filter's order, at most 5,000 entries, as the
owner may see them. Their entries are keyed by item and can't be added,
removed or reordered (`400`). No playlist holds an audiobook's parts, so
one of an audiobook library is refused (`400`).

## Playback

| Method | Path | Who | What |
|---|---|---|---|
| POST | `/api/playback` | `play` | play request (below) → `PlaybackInfo` |
| GET | `/api/playback/{session_id}` | `play` | `{ session_id, method, transcode: TranscodeInfo \| null }`: the player's details (`transcode` null for a direct play) |
| DELETE | `/api/playback/{session_id}` | `play` | `204`; stops any transcode |
| PUT | `/api/playback/{session_id}/bitrate` | `play` | `{ max_bitrate }` (kbps) → `{ bitrate }`: change a converted video's bitrate as it plays |
| GET | `/api/playback/network?client_id=` | `play` | `NetworkAnswer` ([Network memory and speed test](#network-memory-and-speed-test)) |
| PUT | `/api/playback/network` | `play` | `{ client_id, probe_kbps, probe_complete? }` or `{ client_id, ceiling_kbps }` → `NetworkAnswer` |
| GET | `/api/playback/speedtest?bytes=` | `play` | that many bytes to time (`application/octet-stream`) |
| GET | `/api/playback/{session_id}/index.m3u8` | `play` | HLS VOD playlist (`application/vnd.apple.mpegurl`) |
| GET | `/api/playback/{session_id}/master.m3u8` | `play` | multivariant playlist naming the codecs ([Dolby Vision remuxes](#dolby-vision-remuxes)): `index.m3u8`, then a transcode's smaller sizes `v1.m3u8`… ([Several sizes](#several-sizes)) |
| GET | `/api/playback/{session_id}/{n}.ts` | `play` | MPEG-TS segment (`video/mp2t`) |
| GET | `/api/playback/{session_id}/init.mp4`, `…/{n}.m4s` | `play` | an fMP4 session's init segment and media segments (`video/mp4`; [fMP4 segments](#fmp4-segments)) |
| GET | `/api/playback/{session_id}/v{k}.m3u8`, `…/v{k}-{n}.ts`, `…/v{k}-init.mp4`, `…/v{k}-{n}.m4s` | `play` | a smaller size's playlist, init segment and segments, laid out as `index.m3u8`'s |
| GET | `/api/media/{key}/{file}` | `public` (the key) | a keyed session's media ([Keyed URLs](#keyed-urls)) |
| GET | `/api/files/{id}/stream` | `play` | the raw file, with `Range` (direct play) |
| GET | `/api/strm/{key}/{name}` | the transcoder (the key) | a `.strm` file's media, with `Range` ([.strm files](#strm-files)) |
| GET | `/api/files/{id}/subtitles/{index}.vtt?offset_ms=` | `play` | WebVTT of a text subtitle track |
| GET | `/api/files/{id}/subtitles/{index}.mks?at=` | `play` | a picture subtitle track in a Matroska file of its own (`video/x-matroska`) |
| GET | `/api/files/{id}/subtitles/{index}.sup` | `play` | a PGS track as a `.sup` file (Kodi's) |
| GET | `/api/files/{id}/trickplay` | `play` | seek-bar previews: `{ id, interval_ms, width, height, columns, rows, count, sheets, version }` |
| GET | `/api/files/{id}/trickplay/{n}.jpg?v={id}` | `play` | preview sprite sheet `n` |
| GET | `/api/files/{id}/chapters/{n}.jpg` | `play` | picture of chapter `n` (0-based, in the file's own order: `thumb_url` names it) |

- **`GET /api/playback/{session_id}`**: `403` for someone else's session
  (administrators see any); `404` "playback session expired" once it is
  gone; `410` when it was stopped.
- **`bitrate`**: for `live_bitrate` sessions. The video goes on at another
  bitrate from the segments its player hasn't fetched yet, at the same size
  and in the same playlist, so the player plays on without a new stream
  ([QUALITY.md](QUALITY.md#players-that-go-black-between-streams)). The
  answer is the bitrate it goes on at: within 1 Mbps and the session's own.
  A job the transcoder loses comes back at it. `400` for a direct play, a
  remux, an fMP4 session, or a transcoder too old.
- **`/api/media/{key}/{file}`**: `master.m3u8`, `index.m3u8` and `{n}.ts`
  of a stream, `file.{ext}` of a direct play, `previews.bif` of either.
  `HEAD` answers as `GET` without the body: for a segment, once it is made
  (the TV apps get a stream ready that way).
- **`.vtt`**: extracted or converted on demand, and cached.
  - `offset_ms` moves every cue that much later (earlier when negative,
    never before 0; at most ±600000), for players that can't move a track
    themselves (Roku's subtitle sync). `400` when it isn't a whole number.
  - An embedded track still being read out of its file comes partial: the
    cues found so far, with `X-Pley-Complete: 0` (not cached). Check that
    header and ask again for the rest. A Matroska file's track usually comes
    whole at once, read through its Cues when they list it.
  - Requests for a track being converted share that conversion, which goes
    on (to the cache) when they stop waiting. One that failed is tried again
    on the next request.
- **`.mks`**: PGS, VobSub (with its palette) or DVB, from the file or a file
  next to it, copied as it is. For players that show picture subtitles next
  to an HLS stream instead of having them burned in
  (`picture_subtitles_sideload`). Times are the original's from the start
  of the file, so it lines up with the playback position (also for an HLS
  stream started at a seek point; see `pts_offset_ms`). Made once per file
  version by the transcoder, cached, served with `Range`. `404` for a text
  track or anything but subtitles; `503` with a transcoder too old to make
  it, or none running at the moment.
  - While the track is copied out of its file, the answer is what is
    copied so far, with `X-Pley-Complete: 0` and `Cache-Control: no-store`;
    a `Range` of it says `*` for the length. Every answer is a Matroska file
    players read (the track's header at least). Ask again for the rest, as
    for `.vtt` (with a `Range` from what you have, if you like), and for all
    of it once it is whole: what came before may not be its start. A
    `Range` continues only a file still being written (its Segment's size
    unknown): one whose size is written came whole (the pictures around
    `at`), and more past it is another file, to ask for all of. A `Range`
    past the end of the file there now is answered `416` with
    `Content-Range: bytes */N`, N its length: a length other than that of
    the file you have is another file, to ask for all of too.
  - A Matroska file whose Cues list the track's blocks is read through
    them. Those around where the player is come first, within a few
    seconds: from half a minute before `at` (ms of the file's time, taken
    to the second; the playback's start for the copy a playback start
    begins) to two minutes after it. The whole track follows: within a
    minute or so from a network share for a Blu-ray remux's, whose
    thousands of pictures are a read each. A request whose `at` is away
    from where the copy started (a seek) has the pictures there read at
    once, from 10 s before it to 40 s after it, and is answered with
    those: the answer waits up to 12 s for that read (a first answer, up
    to 30 s for the track's header), so a player's timeout allows for
    that. So each request says where the player is then (`at=0` at the
    start too), a seek asks again at once, dropping the request it had
    under way, and the player asks again within half a minute as it plays
    on.
  - Otherwise the transcoder reads the whole file (minutes for a big one on
    a network share), and the answer is what it has copied so far, up to
    its last whole cluster. A copy through the Cues that fails past the
    pictures around `at` keeps answering with those until the transcoder's
    copy of the whole file comes past them, then with that copy; a seek
    meanwhile still has the pictures there read at once.
  - The copy starts as a playback starts whose player draws the track
    (`picture_subtitles_sideload`, and `picture_subtitles_sideload_codecs`
    when sent; the track the user picked for the title, or the profile's
    choice), rather than when it asks. What isn't around `at` waits for the
    playback's own start to be over. Only a track in the file, and only for
    a stream: a `.sup` next to the media is copied when the player asks,
    since its copy reads only that file.
- **`.sup`**: a PGS track (in the file or next to it) as a `.sup` file, for
  players that read those beside a stream but no Matroska (Kodi): a `.sup`
  next to the media as it is, an embedded track made from its `.mks`, with
  an empty display set at 0 first (a reader that takes a file's first time
  for its start starts it where the video does). The answer waits up to
  8 s for the whole track, then has what is copied so far
  (`X-Pley-Complete: 0`): through the Cues, everything read from around
  where the playback started on, as Kodi reads the file once. `404` for
  anything but PGS.
- **`trickplay`**: `404` while previews are being made (asking, or opening
  the item, queues them). None start during a playback's first 30 s nor
  while anything is transcoded: a playback that starts puts off every file
  being made, and a transcode all but one (which the transcoder pauses);
  they are made again later, in the order they were in, and never count as
  failed. A file the transcoder couldn't reach (a share not mounted) or
  couldn't read (a share that dropped) is asked for again the next time it
  is opened or scanned. Where the
  transcoder makes several at once, a title someone opens is made beside
  the libraries' previews rather than after them, unless a library file
  is read from the same disk, which waits for it. Where the transcoder has
  fewer than 4 cores (a container's limit counted), or the title's storage
  can't be told, it is made alone: every library file being made waits.
  Those of whole libraries wait for [library work](#library-work)'s
  hours, one file at a time or more ([How many at once](#how-many-at-once)).
  Previews an earlier version made (`version` lower than what the
  transcoder makes now) are made again as library work, after the files
  that have none and only in the hours for the rest of the libraries;
  they serve until then.
- **Sprite sheets**: thumbnail `k` is at column `k % columns`, row
  `k / columns` of sheet `k / (columns × rows)`, and shows the video at
  `k × interval_ms`.
- **Chapter pictures** are cut from the seek previews (a few seconds into
  the chapter); `404` until the file has previews.

### Play request

`POST /api/playback` body:

```ts
{
  item_id: Id;
  file_id?: Id;                   // default: the version that plays best on this player, of the
                                  // cut the user prefers ([Versions](#versions))
  audio_index?: number | null;    // ffprobe stream index; left out: the server picks (below).
                                  // Players name one only when the person picked it
  subtitle_index?: number | null; // only for picture subtitles to burn in (forces a transcode);
                                  // players that draw them (`picture_subtitles_sideload`) leave it out
  max_bitrate?: number | null;    // kbps; null or absent = original quality
  max_height?: number | null;     // 1080, 720, 480
  start_ms?: number;              // resume position; transcodes start producing there
  mode?: "auto" | "direct" | "remux" | "transcode"; // default "auto"
  client_id?: string;             // identifies the player (browser tab, device)
  keep_previous?: boolean;        // the client's last session plays on: don't end it (the player ends it
                                  // as it moves over)
  ahead?: boolean;                // with keep_previous: asked for ahead, to play once what plays ends (music's
                                  // next track, without a gap): not listed as playing (the dashboard, remotes,
                                  // the Plex and Jellyfin APIs) until its first progress report
  keyed_urls?: boolean;           // the player can't send the Authorization header: its addresses carry a
                                  // key (Keyed URLs)
  controls?: Control[];           // the remote's commands this player obeys (Remote control); left out: none.
                                  // Values the server doesn't know are left out
  device_name?: string;           // what the player calls its device ("Living room TV"), as remotes show it:
                                  // cleaned like an app's name, at most 64 characters. Left out: named from
                                  // the User-Agent ("Firefox on macOS")
  device_kind?: DeviceKind;       // what kind of device it plays on, for remotes that pick TVs out (Remote
                                  // control). Left out, or a value the server doesn't know: told from the app
  fallback_reason?: "unplayable" | "audio_unplayable" | "not_smooth" | "seek_refused"; // asked for again after
                                  // the player's last session failed, or refused a seek: why, for the server's log
                                  // alone. Unknown values are left out
  player_error?: string;          // the player's name for that failure ("PLAYER_ERROR_NOT_SUPPORTED_FILE"), or
                                  // how a refused seek failed ("SEEK_NOT_LANDED"), for the log alone: letters,
                                  // digits and `_`, at most 64; anything else is left out
  caps?: {                        // what the client decodes natively (left out: nothing)
    containers: string[];         // ["mp4","m4v","mov","webm","mp3","m4a","flac","ogg","wav"]
    video_codecs: string[];       // ["h264","hevc","vp9","av1"]
    audio_codecs: string[];       // ["aac","mp3","opus","flac","vorbis"]
    hdr?: boolean;                // shows HDR10 and HLG without tone mapping
    dolby_vision?: boolean;       // decodes Dolby Vision (needed for profile 5)
    // Version 2 (the Android and Apple apps); every field optional. Codec names are ffprobe's.
    caps_version?: 2;
    video?: {                     // every video decoder; a stream plays when one entry takes it
      codec: string;              // "h264", "hevc", "vp9", "av1"…
      hardware?: boolean;
      profiles?: string[];        // as ffprobe names them: "Main", "Main 10", "High", "Profile 2"…
      max_width?: number;         // limits left out aren't checked
      max_height?: number;
      max_fps?: number;
      max_bit_depth?: number;
      max_level?: number;         // numbered as a stream's `level` (HEVC 5.1 = 153, H.264 5.1 = 51)
    }[];
    hdr_types?: ("hdr10" | "hdr10plus" | "hlg" | "dolby_vision")[]; // what the screen shows, a decoder feeding it
    dolby_vision_profiles?: { profile: number; max_level?: number }[]; // decoded; used only with
                                  // `dolby_vision` in hdr_types, else they say the screen is what lacks it
    dolby_vision_hdr10plus?: boolean; // shows Dolby Vision + HDR10+ streams as Dolby Vision (below)
    audio_decode?: string[];      // decoded on the device
    audio_decode_channels?: Record<string, number>; // the most channels decoded of a codec in
                                  // audio_decode, for those that take fewer: {"aac": 2}
    audio_passthrough?: string[]; // sent as they are to a receiver: "ac3", "eac3", "truehd", "dts"
    audio_convert?: string[];     // the codecs sound may be converted to, of those it takes: ["ac3", "aac"] for
                                  // a player that may not play the E-AC-3 the server makes; left out: any it takes
    audio_channels?: number;      // the most channels the output takes: 2, 6, 8
    subtitle_codecs?: string[];   // shown by the player itself, pictures included ("hdmv_pgs_subtitle")
    picture_subtitles_sideload?: boolean; // shows picture subtitles from their `.mks` next to HLS too
    picture_subtitles_sideload_codecs?: string[]; // the picture codecs it shows so; left out: those in subtitle_codecs
    audio_track_switching?: boolean; // switches a file's audio tracks itself
    hls?: { master_playlist?: boolean;
            segments?: string[];  // "ts", "fmp4", the one the player would rather have first
                                  // (fMP4 segments)
            variants?: boolean }; // moves between a stream's sizes itself: transcodes come in several
                                  // (any caps version)
    display?: { width: number; height: number; refresh_rates?: number[] };
    device?: { form?: "phone" | "tablet" | "tv" | "desktop" | "unknown";
               tier?: "low" | "mid" | "high"; fire_tv?: boolean; model?: string };
  };
}
```

**How it plays** (`mode: "auto"`, version 1 caps; for `caps_version: 2` see
[Version 2](#version-2)):

- **direct** when the container and codecs are supported, the dynamic range
  can be shown, the requested audio track is the default one, nothing must
  be burned in and the bitrate fits;
- else **remux** (HLS, video stream copied) or **transcode** (HLS,
  H.264/AAC).

Rules:

- HDR10 and HLG need `caps.hdr`. Dolby Vision profile 5 needs
  `caps.dolby_vision`; profiles 7 and 8 play directly with either, since
  their base layer is HDR10 (8.1) or HLG (8.4). Otherwise the video is
  tone-mapped to SDR.
- Profile 5 plays only as it is: version 1 remuxes never name Dolby Vision,
  and unnamed it shows the wrong colors. So a profile 5 file that needs
  repackaging (Safari, and Matroska) is converted instead.
- Converted audio is stereo AAC. AAC and MP3 the player decodes are copied.
- `mode: "direct"` always returns the original file (for a browser that
  plays more than it reports; other audio tracks are then unavailable, and
  so are picture subtitles unless the player draws them itself).
  `"remux"` and `"transcode"` force HLS; `"transcode"` always re-encodes
  the video.
- A session started with a `client_id` ends that user's previous sessions
  on the same client (a quality or audio switch, the next episode) before
  the limits are checked.
- Streams the transcoder makes are limited twice: all of them by
  `max_transcodes` (video transcodes, remuxes, sound transcodes and
  music), and within that those that transcode video by
  `max_video_transcodes`, so some room stays for the cheap ones. Past
  either, a play request answers `503 unavailable` ("the server is
  already running its maximum of 4 transcodes", or "… of 2 video
  transcodes"). A direct play counts against neither. A copy the
  transcoder can only make by transcoding (a picture turned on its side, a
  file whose keyframes it doesn't know yet) is a video transcode: past
  their limit it doesn't start, and answers the same.
- If the transcoder loses a job (restart, expiry), the server recreates it
  with the same segment layout. When it can't, segments answer `404
  not_found` ("playback session expired"): start a new session at the
  current position.
- The HLS playlist covers the whole file (VOD), so seeking works natively;
  the server restarts FFmpeg at the right segment on seeks.
- Audio-only items (tracks) use the same endpoint and get a direct URL or an
  audio-only HLS stream.

#### A server that converts no video

With `transcode_video` off ("Allow video transcoding" in Settings →
Transcoder), the server copies video or doesn't play it:

- Direct plays and remuxes are as ever, and so is converted sound: a file
  whose video the player plays gets its audio converted in a remux. Music
  is converted as ever, a track never analyzed too.
- A quality asked for (`max_bitrate`, `max_height`) plays the original as
  it plays best: the limits are left out, and `mode: "transcode"` asked
  with them is answered as `"auto"` is, so a device that kept a quality
  plays the file as it is where it can, with no stream made of it.
- `mode: "transcode"` with no quality (a player whose decoder gave up on
  the file) copies the video into HLS, as `"remux"` does, rather than send
  the file again. So do the stream addresses of the Plex- and
  Jellyfin-compatible APIs, whatever quality they name: their apps opened
  a stream. `reasons` then has "Video transcoding is off on this server."
- A play that needs new frames (a codec, profile or HDR format the player
  can't play, picture subtitles to burn in, a file not analyzed yet, a
  picture turned on its side) answers `409 video_not_converted`, with the
  reasons in `message`. What the client plays goes on. `POST
  /api/conversions` answers the same for a download that would be
  converted. A file whose keyframes the transcoder doesn't know yet
  answers it once its stream is asked of the transcoder, after the
  client's last session ended; it plays once they are read.
- Every play answer has `original_only: true`, and remotes are listed the
  original alone as the player's qualities.
- Live TV follows its own settings (Settings → Live TV).

**Reporting.** The player sends `POST /api/items/{id}/progress` (with
`session_id`) every ~10 s while playing, on pause and when it plays on,
every ~30 s while paused, and with `state: "stopped"` when closing, then
`DELETE /api/playback/{session_id}`.

- A session not heard from for 90 s has lost its player: it leaves "Now
  playing" and its conversion stops (segments then answer `404`, "playback
  session expired"). After 15 minutes it is forgotten.
- A downloaded file played as it is reports without a session. Reports made
  while the server was out of reach are sent once it is back, each with its
  `age_ms`.

### Versions

A title's files are its versions: a 4K and a 1080p copy, or a theatrical
cut and a director's cut (`edition`). `files` lists them tallest first,
then in the order they were scanned, except that a movie's default
version, which an administrator chooses (`PUT
/api/items/{id}/default-version`, in the web app's Default version…),
comes first for everyone: `default_file_id` names it. Only a movie has a
default version, one for the movie as a whole: an episode's or an extra's
versions keep their order, and a show or a season has no default for its
episodes.

Each user's pick of a version in an item page's Version menu is
remembered too (`PUT /api/items/{id}/version`), per movie, episode or
extra, as track choices are: `picked_file_id` names it. Picking a
movie's default again forgets it, so the user follows the default from
then on. Without a default, any version picked is kept, the first one
too.
A default or a pick names its file, and the file's edition and height:
when the file is replaced (a better copy downloaded under another name),
the version of the same edition and height takes its place, else the
tallest of the same edition.

A version's edition comes from its name (`{edition-Final Cut}`), unless an
administrator sets it (`PUT /api/items/{id}/files/{file_id}/edition`, in
the web app's Editions…, or `editionTitle` through the Plex-compatible
API): a movie's or an episode's, to a name or to none, until it is set
back to the one its name gives. An edition typed as another version's,
but for case and spaces, is written as that version's, so the two are
copies of one cut. Scans keep an edition set so, through a file written
again in place or moved where its fingerprint finds it; a file under a
new name, or moved before it has a fingerprint, is a new version, and
takes its name's edition. Defaults and picks of a version, or of a file
it replaced, follow its new edition. When a version whose edition was set
by hand is replaced by a file under another name, a default or a pick
finds the replacement only if its name gives the same edition; with no
version of that edition left, it falls back to Automatic rather than play
another cut.

Where nothing names a version, each device plays the one that plays best
there. The user's pick, else the default, chooses the cut and the device
the copy: it plays when it plays as it is and is no taller than the
screen, otherwise the device's best of the versions of the same edition
plays. Without either (Automatic), the device's best of all plays. Best
is the version that plays as it is, then one copied into a stream, then
one converted; of those, one no taller than the screen, then the tallest,
then the highest bitrate, then the first listed. A play request without
`file_id` is decided so from its `caps` (the screen from `display`); the
apps decide so themselves, to show the version on the item's page, and
name it. The Plex-compatible API lists the default first, and the
Jellyfin-compatible API the user's pick, else the default
([COMPATIBILITY.md](COMPATIBILITY.md)).

### The audio track

Without `audio_index` the server picks, and `PlaybackInfo.audio_index` says
which track plays (a player that switches tracks itself plays that one in
direct play).

**Language**: the one the profile chose for the show or movie (a track it
picked), else its audio language, else the language of the file's default
track. Tracks of undetermined (`und`) or missing language are never swapped
for one another.

**Track**: of that language's tracks, the main sound (never a commentary or
an audio description, unless picked), then the one this player plays best:

1. as it is (decoded or passed through) rather than converted. A track that
   needs a stream counts as it is only when the stream copies it (AAC and
   MP3 for version 1 players and browsers; AC-3 and E-AC-3 too for version
   2). So an old Fire TV app that can't play a file's TrueHD default gets
   its stereo AAC copied, not its AC-3 5.1 converted to stereo;
2. a picked track's title (a stereo mix picked on purpose stays);
3. with the file as it is: the file's default, or any track for a player
   that switches tracks itself (`audio_track_switching`); other tracks need
   a stream;
4. as many channels as `audio_channels` says the output takes, mixed for no
   more than that (a stereo mix beats a 5.1 one folded down on stereo);
   lossless (TrueHD, DTS-HD MA, FLAC, PCM); Atmos or DTS:X when passed
   through; the bitrate. A track passed through counts its own channels,
   since the receiver decodes it: a 2.0 player passing AC-3 to a receiver
   gets the AC-3 5.1, not the stereo mix. Converted tracks count the
   channels and mix they come out with;
5. of converted tracks alike, the cheapest to convert: lossy before
   lossless, then fewer bits (Chrome's stereo AAC comes from a file's AC-3
   5.1, not its TrueHD 7.1);
6. the file's default, then the first.

A file whose video is converted anyway (a quality below the original,
which Automatic picks when the original doesn't play well, or a codec the
player lacks) plays no track as it is, so the track is chosen again for the
stream: one the stream copies beats the one the file would have played and
the stream would convert (a DTS default next to AC-3, on a box that decodes
both: the AC-3, copied).

Examples: a TV whose receiver takes TrueHD gets the TrueHD Atmos track;
with a 5.1 soundbar, the Dolby Digital track as it is rather than the
TrueHD converted; a phone, a stereo mix; Chrome, an AAC track copied into a
stream. Item details (`selected_audio`) don't know the player, so they give
the language's default track.

### Keyed URLs

Some players can't send headers with their media requests (Samsung's AVPlay
sets only a cookie and a User-Agent; LG's media pipeline takes only an
address), and an app's token goes only in the Authorization header.
A play request with `keyed_urls: true` gets a session whose addresses carry
a key of their own instead. Pley's Samsung, LG, Xbox and Roku apps ask for
keyed URLs, and so do the Apple apps, whose AVPlayer adds no header of its
own.

- `PlaybackInfo.url` is `/api/media/{key}/master.m3u8` (or `index.m3u8`)
  for a stream, whose playlists name their segments (and an fMP4 stream's
  `init.mp4`) relatively, so they carry the key too; `/api/media/{key}/file.mkv` for a direct play, named
  for the file's container, with `Range` and
  `Cache-Control: private, no-store`.
- The key is `pley_mk_` and 256 random bits, kept in memory only. It opens
  that session's playlists and segments, or its file, its seek previews and
  its file's PGS pictures, and nothing else: no API route takes it as a
  token.
- `/api/media/{key}/previews.bif` is the file's seek previews as a BIF file,
  for a player that fetches them itself (Roku's); `404` while they are being
  made, as for `trickplay`.
- `/api/media/{key}/subtitles-{index}.vtt` is the file's text track
  `index` (in it, next to it or added) as WebVTT, as
  `/api/files/{id}/subtitles/{index}.vtt` is, `offset_ms` too, for a player
  that fetches it itself, once (a Cast receiver). A track still being read
  out of a big file is waited for, up to 8 seconds, before what is read so
  far comes with `X-Pley-Complete: 0`. `404` for a picture track.
- `/api/media/{key}/subtitled-{index}.m3u8`, of a session playing a
  stream, is a playlist of the stream (`index.m3u8`) with text track
  `index` beside it, shown at once, for a player that shows only subtitles
  a stream's playlist names (an AirPlay device); `subtitles-{index}.m3u8`
  is the track's own playlist, in 30-second segments
  (`subtitles-{index}-{n}.vtt`, `n` from 0). A segment holds the cues shown
  in its time, after the `X-TIMESTAMP-MAP` that lines them up with the
  session's stream (MPEG-TS segments start 1.4 s past the file's time, fMP4
  segments on it). A segment of a track still being read out of the file
  waits, up to 20 seconds, until the read is past it, so a cast starts
  before the whole track is read. `404` for
  a picture track, or a session playing its file as it is.
- `/api/media/{key}/subtitles-{index}.json?at=` is the file's PGS track
  `index` as pictures, for a player that draws them without decoding PGS
  (Roku's): `{ complete, width, height, cues: [{ start_ms, end_ms, x, y,
  width, height, image }] }`.
  - `width`×`height` is the plane the pictures are placed on (a Blu-ray's
    1920×1080). Each cue shows its picture from `start_ms` until `end_ms`
    (the file's time, before the person's subtitle sync), `width`×`height`
    at `x`, `y` of the plane and within it, in order of time, never two at
    once.
  - `image` is the picture's address beside this one,
    `subtitles-{index}-{start_ms}.png?at=` with the list's `at`: a PNG with
    transparency, made of the track as the list was while it isn't whole
    (around `start_ms` without `at`).
  - It is made of the track's `.mks`, so `at` and the partial answers are
    as for it: while the track is copied, the cues so far (those around
    `at` first) with `X-Pley-Complete: 0`, less a last one whose end isn't
    copied yet; ask again for the rest.
  - `404` for anything but PGS (VobSub and DVB are burned in); `503` with a
    transcoder too old to copy the track ("update it"), or none running at
    the moment ("try again in a moment").
- It ends with the session (closed by its player, or forgotten after 15
  quiet minutes: `404` "playback session expired"), the account (disabled)
  and the app's sign-in (signed out, a new password): `404`. A session
  stopped from elsewhere answers `410 session_stopped` here too, with its
  message.
- Logs leave the key out (`/api/media/…/12.ts`).
- They answer CORS to any origin (`Access-Control-Allow-Origin: *`, a
  preflight letting `Range` through, `Content-Range` and `X-Pley-Complete`
  exposed), as a player outside Pley fetches them from a page of its own
  (a Cast receiver's, served by Google). They take no cookie or token, so
  a page that reads them reads only what their key opens.
- Everything else the player asks for (subtitles at their own address,
  sprite sheets, its reports) goes with the token as usual.
- **Live TV** works the same way: `POST /api/live/channels/{id}/watch`
  with `keyed_urls: true` answers `url` as
  `/api/live/media/{key}/index.m3u8`, whose segments are named relatively.
  The key opens that watching session's playlist and segments only, and
  ends with it (left, gone quiet for 45 s, or ended by another `watch`
  from the device), the account and the app's sign-in: `410
  session_stopped` then, as for the session's own address.

### Network memory and speed test

Automatic quality ([QUALITY.md](QUALITY.md)) starts at what the network
carries. The server remembers, per signed-in user, client and network, the
ceiling Automatic's last change left (for 24 hours) and the last speed test
(for 7 days). Only Automatic uses it; Original and a quality picked in the
menu never do.

The network is the one the request came from: the other end of the
connection, or the client a proxy on the server's own network forwards for.
An address on the server's own network (private, loopback, link-local,
Tailscale) is `"local"`; any other is an IPv4 address as it is, or an IPv6
address by its /64. Only a keyed hash of the address is stored, and rows
nobody wrote for 7 days are deleted.

```ts
// GET /api/playback/network?client_id=<id>, and PUT's answer
interface NetworkAnswer {
  local: boolean;              // this server's own network: never a speed test
  ceiling_kbps: number | null; // the most Automatic starts at here; null = no limit known
  source: "playback" | "probe" | null; // what set it
  since: number | null;        // when (unix ms)
  probe: boolean;              // run a speed test before starting Automatic
}
```

- `client_id`: the one the client sends in `POST /api/playback`, 1 to 128
  characters; missing or longer: `400 bad_request`.
- `ceiling_kbps`: a ceiling from playback set within 24 hours wins
  (`source: "playback"`); else a speed test within 7 days gives 70 % of what
  it measured (`"probe"`), or no limit when the whole test arrived in time
  (`probe_complete`); else `null`. `source` and `since` are `null` whenever
  `ceiling_kbps` is.
- `probe` is true only away from the server's network, with no speed test
  (or forget, below) from this client on this network within 7 days and no
  ceiling from playback within 24 hours.

`PUT /api/playback/network` stores what the client reports, with exactly one
of `probe_kbps` and `ceiling_kbps`, and answers as `GET`:

```ts
{ client_id, probe_kbps: 52000, probe_complete: false } // a speed test's result
{ client_id, ceiling_kbps: 8000 }  // Automatic's ceiling changed: a step down, or up to a quality
{ client_id, ceiling_kbps: null }  // back to Original, or Automatic picked again: forget
```

- Speeds are kbps from 1 to 10000000 (fractions are rounded). Anything
  else, both fields, or neither: `400 bad_request`.
- `probe_complete: true` (the whole test arrived inside the client's time)
  says the network is at least that fast: no limit is kept. Left out, it is
  `false`.
- `ceiling_kbps: null` clears the ceiling from playback and counts as a
  speed test that found no limit, for 7 days: nothing limits, and no test is
  due.

**`GET /api/playback/speedtest?bytes=<n>`** answers exactly `n` bytes
(default 33554432, 32 MiB; clamped to 65536–67108864) of incompressible
pseudo-random data, made as it is sent, with `Content-Length`,
`Cache-Control: no-store, no-transform`, never compressed.

- `bytes` that isn't a whole number: `400`.
- A user runs two at a time; a third answers `429 too_many_requests` until
  one ends or is dropped. One still going after 2 minutes is cut off.
- The client times it from the first byte and stops 2 s later (or when all
  has arrived): kbps = bytes × 8 / seconds / 1000, and `probe_complete` when
  it all arrived within the 2 s. Under 256 KiB arrived: report nothing.
- A client that can't read a body as it arrives (Roku) fetches
  `bytes=8388608` whole, times the whole request, and reports
  `probe_complete: false`.
- A server without these routes answers `404`: clients then use their own
  memory.

### Version 2

`caps_version: 2` turns on these rules. A report without it (the web app,
the Android app's web view, the Plex-compatible API's clients, and the
Jellyfin-compatible API's as it decides whether a file plays as it is)
decides as version 1,
whatever else it sends: the web app's `subtitle_codecs` and
`picture_subtitles_sideload` only tell the server it draws picture
subtitles from their `.mks` (it asks for no `subtitle_index` of a track it
draws, and for a burn-in when the `.mks` answers `404` or `503`). Version 2
reports still send the version 1 fields: `containers` always counts;
`video_codecs` and `audio_codecs` stand in only when `video`, or both
`audio_decode` and `audio_passthrough`, are left out.

- **Video.** Direct only when an entry of `video` takes the stream: its
  codec; its profile when the entry lists profiles (10-bit HEVC needs
  `Main 10`); its size (either way round), frame rate (0.01 fps of slack),
  bit depth and level. A codec may have several entries (4K at 30 fps and
  1080p at 60): any one will do. `max_bitrate` and `max_height` in the
  request are only the quality the person picked.
- **Dynamic range.** HDR10 needs `hdr10` in `hdr_types`; HDR10+ needs
  `hdr10plus` or `hdr10`; HLG needs `hlg`. Without them the video is
  converted: to an HDR format the screen shows when the player takes it
  ([HDR transcodes](#hdr-transcodes)), else tone-mapped to SDR. The reason
  says which ("HLG converted to HDR10.").
- **Dolby Vision** plays as it is when `hdr_types` has `dolby_vision` and
  `dolby_vision_profiles` lists the profile at or above its level.
  Otherwise:
  - 8.1 and 8.4 (and 9, and 10 on an AV1 entry) play their HDR10, HLG or
    SDR base layer when the screen shows it, by the rules above;
  - 7 is **repackaged** when the screen shows HDR10: the video is copied
    into HLS and plays as its HDR10 base layer (Media3 has no profile 7
    fallback), or is converted to 8.1 for a Dolby Vision player that reads
    master playlists (below). Converted otherwise;
  - 5, which has no base layer, is converted (to HDR10 or HLG where the
    screen shows it, else to SDR), and never repackaged without a master
    playlist: MPEG-TS segments lose the Dolby Vision signaling, which leaves
    its colors wrong.

  Players that read master playlists keep Dolby Vision in remuxes, and
  Dolby Vision + HDR10+ streams change: see
  [Dolby Vision remuxes](#dolby-vision-remuxes).
- **Audio** plays as it is when its codec is in `audio_decode` or
  `audio_passthrough`. A track with more channels than
  `audio_decode_channels` gives its codec plays as it is only when the
  codec is passed through; otherwise it is converted, never copied (a
  Roku decodes AAC in stereo only, so 5.1 AAC becomes E-AC-3 5.1 or
  stereo AAC). With `audio_track_switching`, a track other than the
  file's default needs no HLS: the player switches to it itself. A stream
  copies AAC, MP3, AC-3 and E-AC-3 the player lists, whatever the `mode`
  (`transcode` re-encodes only the video). So a player whose decoder fails
  on a track asks again with that codec left out of both lists: the server
  then picks another track that plays, or converts this one.
- **Picture subtitles** (PGS, VobSub, DVB) in `subtitle_codecs` are shown
  by the player when the file plays as it is. When it doesn't, or a
  stream is asked for (`remux`, `transcode`), they are burned in as for
  version 1 (HLS segments carry no subtitles). Subtitle
  files next to the media are always burned in. A player with
  `picture_subtitles_sideload` shows them next to the HLS stream from
  `/api/files/{id}/subtitles/{index}.mks` instead (or, for PGS it can't
  decode, as pictures from its keyed `subtitles-{index}.json`: Roku): it
  asks for no `subtitle_index`, so nothing is burned in (and HDR can stay
  HDR). A `subtitle_index` it does send is burned in as for any player.
  `picture_subtitles_sideload_codecs` names the codecs it shows so, when
  not all of `subtitle_codecs`' pictures (Kodi: PGS alone); the server
  copies only those out of the file as the stream starts.
- **Converting.** Video is converted to H.264, no bigger than the player's
  largest H.264 entry (a 4K file is made in 1080p for a 1080p stick, even
  when a higher quality is picked). HDR video the player can show stays
  HDR, in HEVC Main 10 ([HDR transcodes](#hdr-transcodes)). Audio in AAC,
  MP3, AC-3 or E-AC-3 that the player takes is copied; anything else is
  converted to:
  - E-AC-3 5.1 at 640 kbit/s when `audio_channels` is 6 or more, the source
    has more than two channels, and `eac3` is decoded or passed through;
  - else AC-3 5.1 at 640 kbit/s when `ac3` is;
  - else AAC with as many channels as the output takes, up to 5.1 and no
    more than `audio_decode_channels` gives `aac` (stereo for stereo
    outputs; a stereo source stays stereo).

  A player that sends `audio_convert` gets E-AC-3 or AC-3 made for it only
  when the list has it, and AAC otherwise, listed or not. Tracks played or
  copied as they are don't follow the list.
- **Segments** are MPEG-TS, or fMP4 for a player that puts `fmp4` first in
  `hls.segments` (see [fMP4 segments](#fmp4-segments)).

### fMP4 segments

Apple's players take HEVC, HDR and Dolby Vision in HLS only from
fragmented MP4 (fMP4) segments, not from MPEG-TS. A version 2 player whose
`hls.segments` lists `"fmp4"` before `"ts"` (or without `"ts"`) gets every
HLS session in fMP4, when the server's transcoder makes it
(`fmp4_segments` in its capabilities). A player that lists `"ts"` first
(the Android app sends `["ts", "fmp4"]`), every version 1 player,
downloads, Live TV and the Plex-compatible API get MPEG-TS, as before; a
Jellyfin app gets fMP4 when its device profile asks
([COMPATIBILITY.md](COMPATIBILITY.md#playing)).

- The playlists say `#EXT-X-VERSION:7` and name the init segment first,
  `#EXT-X-MAP:URI="init.mp4"` (a smaller size's `v{k}-init.mp4`); segments
  are `{n}.m4s` (`v{k}-{n}.m4s`), served as `video/mp4`. A name in the
  other format than the session's answers `404`.
- fMP4 carries what MPEG-TS can't: HEVC is copied (tagged `hvc1`), and so
  are VP9 and AV1 when an entry of `video` decodes them as they are.
- The init segment holds the encoder's settings, so the stream's bitrate
  can't change as it plays (`live_bitrate` is false, `PUT …/bitrate`
  answers `400`); a player moves between sizes instead
  ([Several sizes](#several-sizes)).
- The stream's timestamps are the file's (`pts_offset_ms` 0).
- An audio-only stream stays MPEG-TS, named `{n}.ts`.
- A job the transcoder loses comes back in the same format, or the session
  ends ("playback session expired").
- A player that lists only `"fmp4"`, with a transcoder that makes none,
  plays MPEG-TS as it takes it: H.264 only. Its HEVC is converted ("HEVC
  not supported in MPEG-TS."), and its HDR to SDR, since converted HDR is
  HEVC.

### HDR transcodes

HDR video a version 2 player gets converted (a lower quality picked, a
stream its decoders don't take, Dolby Vision profile 5, or HLG its screen
doesn't show) stays HDR when:

- an entry of `video` is HEVC, `hardware`, lists `Main 10` (or no profiles)
  with a `max_bit_depth` of 10 or more (or none), and takes the video's
  frame rate;
- the screen shows HDR10 (`hdr10` or `hdr10plus` in `hdr_types`) or HLG
  (`hlg`);
- the server's transcoder can (`hdr_transcode` in its capabilities: a
  10-bit HEVC encoder works), on a GPU where one encodes: with the
  hardware acceleration chosen, HEVC Main 10 is a GPU's, or no GPU
  encodes at all. Where a GPU encodes H.264 and only x265 encodes HEVC
  Main 10 (Rockchip's chips, older graphics), HDR is tone mapped into the
  GPU's H.264, which keeps up where x265 fell far behind, unless nothing
  would tone map it (Settings → Transcoder → HDR tone mapping disabled, or
  no tone mapper works). With Vulkan chosen, which encodes H.264 on the
  GPU only inside its tone-mapping pipeline, no GPU counts as encoding
  H.264 and HDR stays. A download keeps HDR whatever encodes it;
- no picture subtitles are burned in.

The video is then HEVC Main 10, no bigger than the largest such decoder
takes:

| Source | Screen shows HDR10 | Screen shows HLG only | Screen shows both |
|---|---|---|---|
| HDR10, HDR10+ | HDR10, as it is | HLG (libplacebo) | HDR10 |
| Dolby Vision 7, 8.1 | HDR10: the base layer | HLG (libplacebo) | HDR10 |
| Dolby Vision 5 | HDR10 (libplacebo applies the RPU) | HLG (libplacebo) | HDR10 |
| HLG, Dolby Vision 8.4 | HDR10 (libplacebo) | HLG, as it is | HLG |

- The source's HDR10 static metadata (mastering display, MaxCLL, MaxFALL)
  is kept; Dolby Vision's RPUs and HDR10+ are not (converted video never
  carries Dolby Vision). Video converted from HLG or Dolby Vision profile 5
  has no static metadata unless the source had some.
- Everything else (no such decoder, an SDR screen, an older transcoder,
  picture subtitles, a transcoder without libplacebo for a conversion) is
  tone-mapped to H.264 SDR. Version 1 players always are.
- The master playlist names it `hvc1.2.4.LLL.B0` with `VIDEO-RANGE=PQ` or
  `HLG`; the player's details say `video_out: "HEVC 3840×2160 HDR10"`.

### Several sizes

A player that moves between a multivariant playlist's variants itself
(`caps.hls.variants`, any caps version) gets each transcode in several
sizes from `master.m3u8` (`PlaybackInfo.adaptive`). See
[QUALITY.md](QUALITY.md#several-sizes-adaptive-bitrate) for what players do.

- Sizes: the one asked for (or the original's closest quality,
  `auto_quality`); the same size at its usual bitrate when that is lower
  (8 Mbps under 20 Mbps 1080p, 20 under 30 Mbps 4K); then 1080p, 720p, 540p
  and 360p below it, each at 8, 4, 2 or 0.7 Mbps and never more than the one
  above. A film wider than 16:9 goes by its width (1920×800 is 1080p).
- A smaller size with more than two thirds of the bits of the one above is
  left out. A remux, a direct play and a download come in one size.
- A smaller size's playlist is `v{k}.m3u8`, its segments `v{k}-{n}.ts`.
  Segment `n` of every size starts at the same time with a keyframe, so the
  player can move at any segment.
- The transcoder makes only the size asked for last (what the others made
  stays). A size it can't make in real time arrives slower than it plays, so
  the player moves down for it too.
- `TranscodeInfo.rendition` and `variants` say which size plays. A
  transcoder without `capabilities.hls_variants` makes one size.

### Dolby Vision remuxes

MPEG-TS segments carry a Dolby Vision stream's RPUs but can't name the
format, so players see plain HEVC (wrong colors for profile 5); a
multivariant playlist can name it. A version 2 player sending
`hls: { master_playlist: true }` gets `PlaybackInfo.url` pointing to
`master.m3u8` for every HLS session, remux or transcode, with one variant
(then a transcode's smaller sizes, see [Several sizes](#several-sizes)):

```
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-INDEPENDENT-SEGMENTS
#EXT-X-STREAM-INF:BANDWIDTH=85293600,AVERAGE-BANDWIDTH=43050000,CODECS="hvc1.2.4.L153.B0,ec-3",SUPPLEMENTAL-CODECS="dvh1.08.06/db1p",RESOLUTION=3840x2160,FRAME-RATE=23.976,CLOSED-CAPTIONS=NONE,VIDEO-RANGE=PQ
index.m3u8
```

- `CODECS` per RFC 6381: `avc1.PPCCLL`, `hvc1.P.C.LLLL.B0`, `mp4a.40.2`
  (AAC), `mp4a.40.34` (MP3, which Media3 takes for AAC unless it is told
  `mp4a.6B`, as the Android app does), `ac-3`, `ec-3`, and copied Opus and
  FLAC by their sample entries, `Opus` and `fLaC` (AVPlayer refuses a
  master playlist that writes them in lowercase).
- Dolby Vision kept in the remux is named: profile 5 as `dvh1.05.LL` alone
  (no base layer anything else decodes); profile 8 as the HEVC codec with
  `SUPPLEMENTAL-CODECS="dvh1.08.LL/db1p"` (8.1, `VIDEO-RANGE=PQ`), `/db4h`
  (8.4, `HLG`) or `/db2g` (8.2, `SDR`), which Media3 turns into a
  `video/dolby-vision` track; profile 7 as `dvh1.07.LL`.
- `VIDEO-RANGE` is `SDR`, `PQ` or `HLG`. `FRAME-RATE` has three decimals.
- `CLOSED-CAPTIONS=NONE` when the probe found no CEA-608/708 captions in
  the video. Captions in the frames (a TV recording's) survive copying and
  encoding, so a video with them, or one probed before probes said, gets
  nothing and players look for them. Without it, AVKit offers a captions
  menu of its own beside the app's subtitles.
  `BANDWIDTH` is twice the copied video's average (discs peak about there),
  or the encoder's rate. TS segments are the same as `index.m3u8`'s.
- In fMP4 ([fMP4 segments](#fmp4-segments)) the master playlist is
  `#EXT-X-VERSION:7`, and copied VP9 and AV1 are named `vp09.PP.LL.DD` and
  `av01.P.LLT.DD`. The init segment carries Dolby Vision as Apple's
  players read it: profile 5 tagged `dvh1` with its `dvcC` record; profile
  8, and profile 7 converted to 8.1, as `hvc1` with a `dvvC` record
  (profile 8, the level named, compatibility id 1 for 8.1), and the
  `dby1` brand. A remux that doesn't keep Dolby Vision carries no record.
  Profile 8.1 converted from 7 and HDR10+ left out work as in MPEG-TS.
- Without `master_playlist` (and for every version 1 player, the web player
  and the Plex-compatible API's clients) the session starts at `index.m3u8`, and
  remuxes name nothing.

For players with master playlists, the Dolby Vision rules of version 2
become:

- A **listed profile** (with a Dolby Vision screen, at or above the
  stream's level) still plays as it is. When the file needs repackaging
  anyway (the container, the audio, another track), the video is copied
  with Dolby Vision kept and named, **profile 5 included**.
- A **level the file overstates** (a re-encode that says 10 for 4K at 24
  fps): Dolby Vision is named at the level its size and frame rate need
  (the lowest whose pixel rate takes them in Dolby's table), when that is
  below what the file says. A decoder whose level is under the file's but
  takes the one the stream needs gets the stream repackaged, Dolby Vision
  kept and named ("…is repackaged to stay Dolby Vision: its file says level
  10, above this player's 9, where its picture needs 6."). As it is, Media3
  would refuse the level and play the base layer. A download stays the file
  as it is.
- **Profile 8 with compatibility id 6** (the Blu-ray's HDR10, a profile 7
  converted elsewhere with its id kept) has an HDR10 base layer, as 8.1:
  named `/db1p`, and played as HDR10 where Dolby Vision isn't shown.
- **Profile 7** for a player that lists 8 but not 7 (every Fire TV, Google
  TV devices) is **converted to 8.1** while repackaged: the enhancement
  layer is left out and each RPU rewritten (no residual, no enhancement
  layer resampling, P8.1 color coefficients; a full enhancement layer's
  curves become no-ops), as `dovi_tool`'s mode 2 does. The reason names the
  format as clients do: "Dolby Vision P7 FEL is converted to profile 8.1
  for this player.", ending ", without its enhancement layer" for a full
  one (`dv_el: "fel"`, whose 12-bit detail is lost), ", without its HDR10+"
  for Dolby Vision + HDR10+ (below), or both. Profile 8 must take the
  stream's level; otherwise the HDR10 base layer plays.
- **Dolby Vision + HDR10+** (`hdr10plus: true` on the stream, found when the
  file is analyzed) never plays as it is for a player that would decode it
  as Dolby Vision, unless the player says its decoding shows these
  (`dolby_vision_hdr10plus`, Kodi on CoreELEC): many Android TV devices'
  Dolby Vision decoders show black or freeze with HDR10+ in the stream
  (androidx/media#1895), whatever app plays it. It is repackaged with the
  HDR10+ messages taken out and Dolby Vision kept ("…plays as Dolby Vision
  without its HDR10+…"); without a master playlist, as its base layer with
  HDR10+ ("…plays as its HDR10+ base layer, repackaged…"). Players without
  Dolby Vision play these files normally. Files analyzed by an older server
  don't carry the flag until a forced scan of their library analyzes them
  again.
- **Dolby Vision the file doesn't name** (`dv_unnamed: true`: no
  configuration record, the RPUs found in the frames when the file is
  analyzed): as it is, a player decodes its base layer. A player that would
  decode it as Dolby Vision gets it repackaged with Dolby Vision named
  ("The file doesn't name its Dolby Vision P8.1."), by the rules above
  (profile 7 converted to 8.1, HDR10+ left out). Without a master playlist,
  and for a download, it plays as it is, as its base layer; profile 5,
  which has none, is converted. Files analyzed before the server looked for
  it are analyzed again by the next scan of their library.
- A server whose transcoder lacks `hls_master_playlist` in its capabilities
  decides as if no player read master playlists.

The player's details (`GET /api/playback/{session}`) say what became of it:
`transcode.dolby_vision` (`"kept"`, `"converted to 8.1"`) and
`transcode.hdr10plus_stripped`.

### .strm files

A `.strm` file in a movie or TV library names the address its media is at
([Play videos from web
addresses](guide/reference/formats.md#play-videos-from-web-addresses-strm)). To an app
it is a `MediaFile` like any other, and nothing in the API gives the address.

- `MediaFile.path` is the `.strm` file's. Until the media is known,
  `container` is `"strm"`, `size` is 0 and `streams` holds only the
  subtitle files beside it.
- With `strm_probe` on, once a scan of the library is done, what the media
  is gets found for every file it isn't known for yet (as `GET
  /api/items/{id}` finds it), a few files at a time; the apps are told the
  library changed (`library_changed`) every 30 s while that goes on and
  once at its end (what opening or playing an item finds meanwhile, at
  once, as at any other time, unless the walk is looking at that file
  then). An address that failed isn't asked again
  by a scan for a day, unless its file names another.
- `GET /api/items/{id}` of a movie, an episode or an extra finds what the
  media is when it isn't known, waiting up to 2.5 s for it; a play request
  and `POST /api/conversions` wait for it as long as it takes. Then
  `container`, `size`, the sizes and codecs and `streams` are the media's,
  as for a file.
- A play request decides as for a file. A direct play's address
  (`/api/files/{id}/stream`, or a keyed session's `file.{ext}`) gives the
  media through Pley, with `Range`, as the `Content-Type` of its container,
  with `Cache-Control: private, no-store` and no `ETag`. Its first request
  after the file changed or the server started waits for the media to be
  read once more. A stream is made
  by the transcoder as for a file.
- Errors: `404` when the file names nothing to play, `.strm` files are
  turned off (`strm_files`), the address or local path has nothing there
  (`404`, `410`) or can't be read, or what it gives isn't video or audio;
  `503` when the address doesn't answer or answers anything else; `501`
  when the transcoder is too old to read an address
  (`capabilities.remote_inputs`). The message says which.
- `GET /api/files/{id}/trickplay` answers `404` for good, an item's
  `thumb` isn't grabbed from the video, and `POST /api/items/{id}/prefetch`
  reads nothing.
- `GET /api/strm/{key}/{name}` is where the transcoder reads the media:
  Pley asks the address and passes the bytes on. It answers the transcoder
  only ([SECURITY.md](../SECURITY.md#strm-files)), `404` to anyone else. A
  transcoder run elsewhere is given the address the server has towards
  its host, and is answered when it asks from the host `transcoder_url`
  names.

## Downloads

A device that keeps a title to play away from the server downloads its
original (`GET /api/files/{id}/stream`, with ranges) when it plays it as it
is. Otherwise it downloads a file the server makes: the streams a playback
would stream, in one Matroska file, or MP4 for a player whose
`caps.containers` name `mp4` but not `mkv` (QuickTime).

| Method | Path | Who | What |
|---|---|---|---|
| POST | `/api/conversions` | `play` | the play request's body (`item_id`, `file_id?`, `caps`, `audio_index?`, `max_height?`, `max_bitrate?`, `mode?`) → `DownloadInfo` |
| GET | `/api/conversions/{id}` | `play` | `DownloadInfo` |
| DELETE | `/api/conversions/{id}` | `play` | `204`: stopped, unless done |
| GET | `/api/conversions/{id}/file` | `play` | the converted file (`video/x-matroska` or `video/mp4`) once whole, with `Range` |

```ts
interface DownloadInfo {
  id: string | null;         // the conversion; null for the original
  state: "direct" | "queued" | "running" | "done" | "failed";
  progress: number;          // 0 to 1 (1 for the original)
  size: number | null;       // bytes: the original's, or the converted file's once done
  error: string | null;      // why it failed (for administrators only: see below)
  url: string;               // the original, or the converted file
}
```

- The server decides as for a playback with the same body: what the player
  plays as it is downloads as it is (`direct`). Otherwise the transcoder
  makes the file: the video copied or made anew at `max_height` and
  `max_bitrate`, the sound made AAC. One conversion at a time, from the
  start, at full speed.
- Video is copied only when the player plays it as it is (a Dolby Vision
  profile it doesn't decode would stay in the file); otherwise it is made
  anew, no bigger than a version 2 player's screen (`display`: 1080p for a
  phone, also of a 4K film) and never with more than 1.5 times the
  original's bits (which a playback's quality could ask for a file with few
  bits).
- Asked again for the same file and choices, from any device, the same
  conversion answers (or the file it made); a failed one is tried again.
- Poll `GET /api/conversions/{id}` every few seconds until it is `done`,
  then fetch `url`.
- Converted files are kept a week after their last download (a download cut
  short goes on with `Range`), within the transcoder's limit; once gone,
  asking again makes them again.
- A conversion is known to the server once asked for since it started
  (else `404`: ask again), and to those who may see its title.
- `503` while the transcoder isn't running or the file can't be read (ask
  again later); `501` with a transcoder too old to convert, or to make MP4.
- Only administrators are told why a conversion failed (`error` is `null`
  for everyone else, apps included): the reason names the server's files,
  and the server's log keeps it.
- `DELETE` before the file is made stops the conversion; a file already
  made stays for whoever asks next. A conversion nobody asks about for an
  hour while it waits its turn is dropped (the device that wanted it went):
  asking again starts it again.

## Intro and credits detection

Markers come from four sources, in the order they are asked:

1. **Chapters** (`source: "chapter"`) titled like an intro or credits
   (*Intro*, *Opening*, *OP*, *Opening Credits*, *Ending*, *ED*, *Credits*,
   *End Credits*, …), for movies and episodes; not with a number before the
   name (*28. Ending*), since a film's numbered chapters are named for their
   scenes.
   *Credits* chapters shorter than 15 s (a logo at the very end) are
   ignored. Chapters named only for more credits right after the credits
   (*Fan Club Credits*, *Dubbing Credits*) are part of them. An *Intro*
   right before the *OP* is the scene before the opening, not an intro.
2. **TheIntroDB** (`source: "introdb"`), a community database of intro and
   credits times (<https://theintrodb.org>), asked by the show's TVDB, TMDB
   or IMDb id, the episode's numbers and the file's length, which tells a
   cut apart (`introdb`, off until an administrator turns it on; a show
   without such an id isn't asked). It finds what the chapters don't name,
   which a season holding one episode or a show whose intro changes every
   week needs, and it is asked before any fingerprint work: a season whose
   answers hold needs none, but for intros that aren't as long as the others
   (below). Its times are the episode's rather than the file's, so a
   different cut's may be a little off. A segment outside TheIntroDB's own
   limits (an intro of 5 s to 5 minutes, credits of 5 s or more) or outside
   the file is dropped, and so are credits that start in the first half of
   the file or over 10 minutes before its end. An intro without a start
   begins the file, and credits without an end run to the end of it.
   Its times are checked against what people say, by the file's own subtitles
   (a full embedded text track): they speak on where they say three or more
   sentences. A line without a mark at its end doesn't count, nor one other
   episodes have there too: both are mostly a song's words.
   An intro is dropped when people speak on in it and fewer than three of the
   season's episodes agree on its length (within 2 s): it holds a scene, a
   recap or a preview.
   Credits it starts before the episode is over, or before a scene within or
   after them, are corrected. They are early when people speak on in them. A
   start that three or more episodes of a season share is early for all of
   them when people speak on in the first 30 s (in all of them, when they
   last 45 s or less) of at least two, and of most of those whose subtitles
   tell, or when no subtitles say otherwise and it is a whole second that
   leaves over a twentieth of the episode (a guess), and for a file over 15 s
   longer than the others.
   Early credits begin at the first text on black there that people don't
   speak on after. Without such text, those of 45 s or less begin after the
   last line, and last no longer than nobody speaks at the end of three in
   four of the season's episodes that are spoken through (at least three): an
   episode may end without a word. The others are dropped, and so are those
   it ends before the file does.
   Credits it starts over 10 s (Up Next's countdown) before the text on black
   that the key frames show (as below) wait for it when one of those before it
   shows a picture: until then the episode goes on. When the subtitles have
   fewer than three lines there, that may be names over a picture, and the
   credits stay, unless three or more of the season's episodes have theirs on
   black at once and the subtitles have a line or a sound there, or it takes
   30 s or less.
   What is dropped is looked for below as if TheIntroDB had none. While there
   is no transcoder to read the files, the season waits for a later scan; an
   episode whose file isn't found, as when its drive is away, goes without
   credits until one.
   One request a file, and the answer is kept for 30 days
   (`introdb_lookups`), so analyzing a season again asks nothing; an answer
   of none is asked again on a scan after that, as the community may have
   added the episode, and so is an episode whose show is matched again or
   gets its ids only later; offline, or while TheIntroDB says to wait, the
   markers it gave before serve, and episodes it hasn't answered for yet
   keep what the chapters and the fingerprints find, and are
   analyzed again after a later scan. Turning `introdb` on looks at every
   library again, so episodes analyzed without it are asked too. A `429`
   holds requests back for its `Retry-After` or `X-RateLimit-Reset`, and
   until `X-UsageLimit-Reset` only once the day's lookups are used up.
   `introdb_api_key` is optional: reading needs no key, and one raises what
   may be asked from 30 requests in 10 seconds and 5,000 a day to 120 and
   100,000, which a large library's first scan needs. A key added while
   requests wait out a limit starts over at the higher one.
3. **Audio fingerprints** of episodes (`source: "fingerprint"`), for what
   neither answered, from Chromaprint fingerprints of the first half (at
   most 10 minutes) and the last 35 % (at most 8 minutes) of each episode.
   An intro is audio of 12 s to 3 minutes near the start that the nearest
   episodes of the season share (up to eight are compared; for a season with
   nothing shared, up to six of the show's other seasons). Credits are
   shared audio near the end. An episode is compared with every version of
   those, since a dub may have songs of its own, but never with its own other
   versions, which share all of its audio. Fingerprints are cached per file
   version, so a new episode needs only its own.
4. **Key frames** (`source: "frames"`), for credits no other episode shares:
   the last stretch of at least 15 s that is mostly text on black, in the
   last 35 % (at most 8 minutes), ending less than 2 minutes before the end
   of the file.

An intro from chapters or TheIntroDB may stop before the opening does, which
leaves its last titles to the episode, and one from TheIntroDB may take part
of a scene along. When it is 3 s or more shorter, or longer, than three or
more of the season's episodes agree on (within 2 s), its audio is compared
with the openings of the three nearest of them. A shorter one goes on as far
as they share it, at most to their length. Of a longer one only what they
share stays, and it is dropped when that is nothing.

Players offer the next episode when credits that run to the end of the
file begin; credits that something else follows (an after-credits scene, a
show's last minutes) only bring Skip Credits, and Up Next waits for the end
of the file. So credits end at the end of the file only when nothing but
credits follows them:

- Credits ending 15 s or less before the end run to it: what follows them
  that briefly is in practice a studio's logo, a channel's promo or black.
- Shared audio that stops earlier is settled by the key frames after it,
  which the transcoder reads for those files only (as it does for credits
  no episode shares). Key frames of true black, or text on it (no color, no
  gray), from where it stops are more of the credits, up to the first key
  frame that isn't one. When something else follows and text on black, in
  any color, comes after that, beginning on black rather than in a dark
  scene, the shared audio was a scene's music (a game show's thinking
  music, a song two episodes share) and the text on black are the credits.
  Otherwise they are credits only if text on black, or true black, shows
  while the shared audio plays, and stop where the pictures change (an
  after-credits scene); shared audio over pictures alone, short of the end,
  is no proof of credits and gives none. Credits this leaves shorter than
  10 s are none (a fade to black between two shots), and key frames that
  stop before the shared audio begins leave it as it is.
- Credits found from key frames begin at the first key frame on black
  (black, or text of any color on it) from which they run on, pages
  unbroken, for at least 15 s: a fade to black, a dark scene with flashes of
  black, or a night scene between black bars, before the roll is the
  episode's, and doesn't keep the credits from being found. Failing that,
  they begin where pages on black run unbroken to their end for at
  least 10 s (a short roll after shots cut between cards), else at their
  first page.
- Credits that still stop short of the end run to it when no one speaks
  from them to the end of the file: what follows is then a channel's
  promos, a logo or a preview, not a scene. That takes a full embedded
  subtitle track (not forced, nor only signs, songs, foreign parts or
  commentary; text first, then pictures) with three or more lines spoken
  in the 3 minutes before the credits, and nothing after them but music
  (♪, "[theme music]") and the subtitles' own credits: a sound
  ("[gunshot]") is a scene. The credits must also show as text on pure
  black within 21 s of their start, since their music can begin over a
  silent last shot; they then begin there. The transcoder reads the
  subtitles' cues with the key frames.

A background worker analyzes one season at a time after library scans (and
30 s after start-up) and waits while anything plays. A newer detection
version analyzes everything again by itself.

- A file whose size or date changed is analyzed again after the scan that
  finds it. When it is over a second longer or shorter than before (another
  cut), its old markers go at that scan; else they stay until then.
- A season not analyzed yet goes first as soon as one of its episodes
  plays: the episodes playing first, then the rest, each followed by a
  `library_changed` event so players pick up the markers. What its chapters
  name and TheIntroDB's intros come at once, TheIntroDB's credits once they
  are checked.
- Seasons an administrator asks for (`POST /api/items/{id}/analyze`) go
  next. The seasons scans find wait for library work's hours (below).
- No file is read while something is transcoded (a playback's or a
  download's), not even for that season; the others that play go before it
  meanwhile.
- Skipped when `detect_markers` is off or the transcoder's FFmpeg lacks
  Chromaprint (chapters are still used, and TheIntroDB's times too, which
  need no fingerprints).

## Library work

Intro and credits detection and seek previews for whole libraries
(`previews_in_background`) read whole files. They wait while anything
plays, and for a minute after. They also wait while other programs keep
more than `library_work_max_cpu` % of the processors busy, averaged over a
minute (Pley and the transcoder it starts don't count; a transcoder run
separately on the same machine does).

They wait, with fingerprinting, while new libraries fill in: from the
start of a library's first scan until no other first scan is queued (a
later scan of a library queued behind it doesn't hold them), and while a
Plex import runs (`waiting: "scanning"`). They would
read the same disks and write the same database as the scans and the
metadata fetch. Work already under way finishes, and what plays or is
opened doesn't wait. Then `library_work` decides:

- **`auto`** (the default): what is likely to be watched soon goes first,
  at any hour:
  - shows someone played an episode of in the last 30 days;
  - movies someone began in that time and hasn't finished;
  - titles on a watchlist;
  - shows with episodes added in the last 14 days that someone watched
    before;
  - the 20 newest movies of the last 14 days.

  The rest waits for quiet hours, learned from when something plays:
  - each hour of the week counts the minutes something played, older weeks
    weighing less (0.8 a week); an hour is quiet when something played in
    less than a tenth of its minutes;
  - each day's four quietest hours in a row are always quiet (counting only
    hours the server was up);
  - work begins only where this hour and the next are quiet;
  - until about a week is known, any hour is quiet; at first start the
    hours come from the last 8 weeks of watch history;
  - after 24 hours of the server being up without a quiet hour, the rest
    goes on whenever nothing plays.
- **`hours`**: all of it from `library_work_from` to `library_work_to`
  (hours of the day in the server's time; past midnight when `to` comes
  first, all day when they are the same).
- **`idle`**: whenever nothing plays.

A season whose hours end is put off and goes first at its next turn;
seek previews being made when their hours end are finished. The hours and
the processors hold back only the libraries' work: a title someone opens
gets its previews, a season being watched its markers, and an analysis an
administrator asks for runs, at any hour.

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/system/library-work` | `admin` | `WatchingHours` |

```ts
interface LibraryWorkStatus {
  mode: "auto" | "hours" | "idle";
  waiting: "playing" | "busy" | "hours" | "scanning" | null; // why the rest of the libraries waits now
  resumes_at: Timestamp | null;     // when the hours it waits for begin
  learned: boolean;                 // about a week of playback is known
}

interface WatchingHours extends LibraryWorkStatus {
  now: number;                      // the hour of the week now: 0 is Sunday 0:00, server time
  hours: {                          // 168, from Sunday 0:00
    playing: number | null;         // share of its minutes something played in, 0-1; null: not seen enough
    open: boolean;                  // work on the rest of the libraries may begin then
  }[];
}
```

### How many at once

The libraries' seek previews are made one file at a time. More go at once
where that disturbs nobody, four at most:

- a second in library work's own hours (above), once nothing has played
  for 10 minutes: someone who just stopped often starts something else,
  and a playback that starts puts off every file being made;
- a third and a fourth where this hour and the next were rarely watched
  (something played in under a tenth of their minutes, the four quietest
  hours a day kept for library work not counted; any hour until about a
  week is known);
- each only while the transcoder has a core idle, at least what each file
  being made takes, and 2 GB of memory free, as it measures them (a
  container's limits counted), and 20 s after the one before.

One file at a time is read from each hard disk, array of hard disks
(RAID), ZFS pool, network server, or disk of an Unraid or mergerfs pool,
and up to four from a solid-state disk or an array of nothing else: two
whole files read at once from one hard disk each go at a fraction of the
speed. Pley tells disks apart from the server's mounts (Linux, in a
container too: a partition is its disk's, an array its disks') or
Windows' volumes; for a file in an Unraid user share or a mergerfs pool,
it asks the pool which disk holds it. A file whose storage it can't tell
(the pool doesn't say which disk holds it, a file system on no disk it
knows, a share that didn't answer within a minute) is made alone; disks
it can't trace, and shares whose server it can't tell, count as one
storage. With a transcoder it didn't start, all files are one
storage, read one at a time. Something that plays puts the
libraries' files off within seconds. Transcoders from before this, and
those on macOS (which can't pause their work for a playback), make one at
a time; `PLEY_TRANSCODER_MAX_PREVIEWS=1` makes any transcoder do so
([docs/TRANSCODER.md](TRANSCODER.md)).

## Watch history

A play is recorded, with the device it played on, once it reaches the point
where the item counts as watched (90 %). Marking something watched by hand
is not a play.

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/history` | `library` | `{ total, entries: HistoryEntry[] }`, newest first |
| DELETE | `/api/history/{id}` | `play` | `204`; your own entries, or any for administrators |

`GET /api/history` query: `offset`, `limit` (default 50, max 200),
`item_id` (the item, or the episodes or tracks under it), `library_id`,
`since` (unix seconds); administrators also `user_id=<id>` or `all=1`.
Your own plays unless asked otherwise; entries of items you can't see are
left out, and for an app's token those of audiobooks, unless its request
has `X-Pley-Features: audiobooks` ([Audiobooks](#libraries)).

```ts
interface HistoryEntry {
  id: Id;
  viewed_at: Timestamp;
  device?: string;                  // "Chrome on Windows", or a compatibility API client's name
  user: { id: Id; name: string; avatar_url?: string; avatar_color?: string };
  item: ItemSummary;
}
```

## Requests

People ask for movies and shows the libraries don't have, found on TMDB
(*Discover*). A manager approves or declines each request; administrators'
own requests, and those of accounts whose `request_access` is `"auto"`, are
approved as they're made. Asking for what someone asked for already follows
their request instead, so its news comes to the follower too. An approved
request goes to Radarr (movies) or Sonarr (shows) where the
[settings](#system-admin) connect them, which find and download it, and is
*available* once a library has it: the movie, or every season asked for,
whole.

**Who.** A *manager* approves, declines and marks requests as added by
hand, and sees and deletes everyone's: an administrator's own sign-in, or
one of Pley's own apps on an administrator's account whose token has
`approvals` (other publishers' apps can't be allowed it). Anyone else, an
administrator's app without `approvals` included, sees only the requests it
made or follows. Discover and asking need `request_access` `"ask"` or
`"auto"`; an account whose `request_access` is `"off"` still lists, reads
and withdraws its own requests, with their pictures, and stops following
others'. An
administrator's account asks without limits, and its requests are approved
as made from the web, the desktop app and Pley's own apps; from other
publishers' apps they wait for a manager (its `access` there is `"ask"`, in
the summary and in `/api/auth/me`).

Requests are off until `requests` is on in the settings, and need a TMDB
key. Until then every endpoint here but the summary answers `503
unavailable`. Every endpoint answers in the error envelope, malformed
requests too (a body that isn't JSON or has the wrong types, an id that
isn't a number: `400 bad_request`), and checks in this order: requests on
(`503`), who asks (`403`), the query and the body (`400`), then the rest.
An app's token without the route's scope is refused before all of it
(`403 insufficient_scope`, as everywhere).

| Status | `code` | When |
|---|---|---|
| `503` | `unavailable` (`setup: false`) | requests are off |
| `503` | `tmdb_key` (`setup: true`, `retry: false`) | TMDB refuses the server's key: an administrator fixes it in Settings → Metadata, trying again won't help |
| `503` | `tmdb_down` (`setup: true`) | TMDB isn't answering: try again |
| `403` | `no_access` | the account may not ask |
| `403` | `forbidden` | a managers' route, for anyone else |
| `403` | `restricted` | the title is above the account's age limit; `message` says why |
| `409` | `in_library` | the libraries the account can open have all that was asked for |
| `409` | `declined` (`retry_at`) | asking: what is left to ask for was declined for the account in the last 30 days; `retry_at` is when all of it may be asked for again |
| `409` | `conflict` (`request`, `retry_at`) | what was asked can't be done to the request as it is now: `request` is the request as this session reads it, `retry_at` when it may be done (a declined request its maker may remove, or a follower stop following, once its 30 days are over), else `null` |
| `429` | `too_many_requests` (`retry_at`) | past the account's limits (below), with `Retry-After` when `retry_at` is set |
| `502` | `tmdb_down` | a picture: TMDB's picture server isn't answering (`Cache-Control: no-store`) |

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/requests/summary` | `any app` | `RequestSummary`: what this session may do with requests, and what there is to see |
| GET | `/api/discover/{list}?page=` | `requests` | `DiscoverPage`. `list`: `trending`, `movies`, `shows`, `upcoming` or `anime` |
| GET | `/api/discover/search?q=&page=&missing=` | `requests` | `DiscoverPage`: movies and shows matching `q` (1-200 characters); `missing=1` leaves out those whose `status` is `library` |
| GET | `/api/discover/movie/{tmdb_id}` | `requests` | `DiscoverDetail` |
| GET | `/api/discover/show/{tmdb_id}` | `requests` | `DiscoverDetail`, with `seasons` |
| GET | `/api/discover/images/{kind}/{file}?w=` | `requests` | one of TMDB's pictures (below); with `request_access` `"off"`, only the posters and backdrops of the requests the account made or follows (others: `403 no_access`) |
| GET | `/api/items/{id}/request` | `requests` | `ItemRequest`: a library's movie or show as Discover sees it, whatever the account's `request_access` |
| GET | `/api/requests?status=&attention=&kind=&user_id=&q=&order=&mine=&unseen=&changed_since=&offset=&limit=` | `requests` | `RequestList` (below) |
| POST | `/api/requests` | `requests` | `{ kind, tmdb_id, seasons? }` → `201` with the new `MediaRequest`, or `200` with the one followed when nothing was left to ask for |
| POST | `/api/requests/seen` | `requests` | `204`: what had news for this account is seen (`unseen` 0) |
| GET | `/api/requests/{id}` | `requests` | `MediaRequest` |
| DELETE | `/api/requests/{id}` | `requests` | `204`: its maker withdraws it (below); managers delete it, for everyone |
| DELETE | `/api/requests/{id}/watch` | `requests` | `204`: the account follows it no more |
| POST | `/api/requests/{id}/approve` | `approvals` | managers: `{ quality_profile?, root_folder?, seasons? }` → `MediaRequest` |
| POST | `/api/requests/{id}/decline` | `approvals` | managers: `{ reason? }` → `MediaRequest` |
| POST | `/api/requests/{id}/handled` | `approvals` | managers: → `MediaRequest`, approved as added by hand |
| GET | `/api/requests/options` | `approvals` | managers: `RequestOptions`, what approving may choose in Radarr and Sonarr |

- **The summary** answers every session and every app, so an app learns
  whether to show requests at all. `enabled` and `access` are always real.
  While requests are off, and for an app whose token hasn't `requests`,
  every number is 0, `manage` false and `changed_at` null; such an app gets
  `sign_in_again: "requests"` while requests are on and `access` isn't
  `"off"` (signing in again lets it ask). An administrator's account on one
  of Pley's own apps whose token has `requests` but not `approvals` gets
  `sign_in_again: "approvals"`.
- **Limits** (`request_limit_movies`, `request_limit_seasons`, 0 = none)
  count an account's own requests of the last 7 days (a show its seasons):
  those it made in them, and those it took over in them as their earliest
  follower (below); pending, approved and available ones count, declined
  and failed ones don't, and following costs nothing. They never apply to
  administrators. Asking for more than is left answers `429` with
  `retry_at`: when enough of what counts is older than 7 days for all that
  was asked; `null` when more was asked than the limit itself (pick
  fewer). `*_next_at` in the summary and `DiscoverDetail` is when one more
  may be asked for, once none is left.
- **Lists** (`/api/discover/…`): up to 20 titles a page in TMDB's order,
  `page` from 1 (default) to 500. `trending`: this week's movies and shows;
  `movies` and `shows`: the most popular; `upcoming`: movies coming to
  cinemas in the server's country (`country`, else `metadata_language`'s);
  `anime`: the most popular anime shows. Adult titles are left out for
  everyone (a title page and asking answer `404` to all but managers).
  TMDB's answers are reused for an hour, details for six. For an account
  with an age limit, titles above it, unrated ones and those whose details
  TMDB doesn't give are left out, as in the libraries; its `movies` and
  `upcoming` come from TMDB's own search rated at most the highest
  certification of the region within the limit, so that few are. A page
  may hold fewer titles than 20, even none, before the last: load the next
  one. The same title may show on two pages.
- **A title's `status`** for the account asking, from the libraries it can
  open only, is the first of these that holds: `library` (a library has the
  movie, or every aired season of the show but specials, whole);
  `restricted` (above the account's age limit, unrated titles included:
  only on a title page, with `restriction`); `requested` (active requests,
  pending, approved or failed, whoever made them, ask for all it lacks);
  `declined` (the last request for it that the account made or follows was
  declined in the last 30 days, or what a show lacks was); `partial`
  (shows: a library or active requests have some of it, and aired seasons
  are left to ask for); `none`. A movie matches by TMDB's or IMDb's id, a
  show by TMDB's, TheTVDB's or IMDb's (lists look up a show's other ids
  where a library show has no TMDB id). On lists, a show a library has or a
  request asks for is looked at season by season from its details (8 at a
  time); without them it is `library` where a library has it, else
  `requested`.
- **Seasons** (`DiscoverDetail.seasons`): `state` for the account, the
  first that holds: `library` (whole in a library it can open: as many
  episodes as have aired), `requested` (an active request asks for it),
  `unaired`, `partial` (some of its episodes are there), `missing`.
  `declined`: a request for it that the account made or follows was
  declined in the last 30 days. `request_id`: the active request asking for
  it, where the account made or follows it (any, for managers).
- **Pictures** (`/api/discover/images/{kind}/{file}`): every picture field
  here is such a path, so no client contacts TMDB. `kind` is `poster`,
  `backdrop`, `profile` (cast) or `still`; `file` is TMDB's name, 1-64
  letters and digits then `.jpg` or `.png` (anything else: `404`). `w`, the
  width drawn, picks the smallest of TMDB's sizes at least that wide
  (posters w92 w154 w185 w342 w500 w780, backdrops w300 w780 w1280,
  profiles w45 w185 h632, which counts as 421, stills w92 w185 w300), the
  largest above them, and TMDB's original from 2000; without `w` (or one
  that isn't a number), posters w342, backdrops w1280, profiles w185, stills
  w300. Pley fetches each once however many ask at once, 8 pictures at a
  time (past 256 being fetched or waiting, more answer `502` until some
  are done), keeps them under `cache/discover` (docs/STORAGE.md), 256 MB
  at most, and answers with `Cache-Control: private, max-age=604800,
  immutable`. TMDB's "no such picture" is `404`, believed for a day.
- **A library title's page** (`GET /api/items/{id}/request`): `404` for an
  item the account can't open, one that isn't a movie or show, or one TMDB
  doesn't know (Pley looks it up by TheTVDB's or IMDb's id where the item
  has no TMDB id; the answer is kept). It waits for TMDB 2 seconds at most
  in all: `askable` is `null` until the details come (later calls have
  them), and `503 tmdb_down` while TMDB hasn't said which title an item
  known only by those ids is (`tmdb_key` when it refuses the key).
- **Asking** (`POST /api/requests`) checks, in this order: requests on
  (`503`), the account may ask (`403 no_access`), the body (`400`: seasons
  for a movie, `seasons: []`), the title (`404` for one TMDB doesn't know,
  and for an adult one but to managers), its age limit (`403 restricted`),
  every season one TMDB lists (`400`), the libraries it can open (`409
  in_library` when they have the movie, or every season asked for whole).
  `seasons` (shows only) are TMDB's season numbers, 0 for specials. Left
  out, they are the aired seasons but specials that the libraries it can
  open lack whole, less those declined for the account in the last 30 days
  (all of them, should each have been; every aired one, where none lacks);
  before any has aired, every season TMDB lists but specials (`400` when it
  lists none). Seasons a library it can open has whole are dropped. Then:
  - the account follows each active request (pending, approved or failed),
    whoever made it, that asks for the movie or for any of the seasons
    asked for; its own change nothing; one that stops being active
    meanwhile (declined, deleted or available) is left out, as if it
    weren't there;
  - approved as it asks (`access` `"auto"`), it approves those of them
    still pending, as if it had just asked for them (`decided_by`: the
    account), and they are sent;
  - what no active request asks for yet becomes a new request, answered
    `201`: unless some of it was declined for the account in the last 30
    days (a request it made or follows), `409 declined` with `retry_at`, or
    it is past its limits, `429`;
  - with nothing left to ask for, the answer is `200` with the request for
    the movie, or for the lowest season asked for (the account's own first,
    then the newest): `watching: true`, or `mine: true` for its own.

  A refused ask changes nothing: nothing is followed or approved. Following
  costs nothing against the limits, so a title page's *Tell me too* is this
  call (for a show, with the seasons whose `state` is `requested`).
- **Following**: an account follows requests by asking (above), and
  `DELETE /api/requests/{id}/watch` stops it (`409` where it doesn't follow
  the request, its own included, and for a declined one until its 30 days
  are over, with `retry_at`: they hold for its followers as for its maker;
  `404` for one it can't read). Followers read a request as *Who sees
  what* says, and hear its news ([events](#request-events)). When its
  maker withdraws a request others follow, or the maker's account is
  deleted, the request stays: its earliest follower becomes its maker, and
  it counts toward their limits from then as if they had asked for it; the
  others keep following.
- **Withdrawing and deleting** (`DELETE /api/requests/{id}`): its maker
  withdraws a pending or failed request, and removes a declined one once
  its 30 days are over (before then `409 conflict` with `retry_at`, when it
  may; an approved or available one, `409`). A follower gets `409`: it
  stops following instead. A manager's delete, of its own requests too,
  removes the request for everyone, its followers included, and deleting a
  declined one lifts its 30 days. Nothing is removed from Radarr or Sonarr.
- **Approving** (managers) a pending, failed or declined request, or an
  approved one not sent (one added by hand too): it answers at once with
  the request `approved`, its stage `approved` while it is being sent. In
  the background, where Radarr or Sonarr is connected for its kind (its
  address, key, quality profile and root folder are all set), the title is
  added there, monitored, with the settings' quality profile and root
  folder (anime's own where set) or those given, and searched for unless
  `radarr_search` / `sonarr_search` is off. A title already there is
  monitored again, the seasons asked for too, and searched for. Should that
  fail, the request is `failed`, `reason` says why (in the language each
  manager reads, [Language](#language)) and managers hear it
  (`request_failed`); approving it again (`retry`) tries again. The request
  keeps what its approval chose while it is being sent: a send a restart
  cut short is made again when the server starts, and should how it went
  not be saved, the request is `failed` too. Without Radarr or Sonarr
  connected for its kind, it is simply approved, for an administrator to
  add by hand. The body may choose `quality_profile` (a profile's id, from
  the options below), `root_folder` (a path, 512 characters at most) and
  `seasons`, which keeps only those of the seasons asked for: the others
  leave the request, stop counting toward its maker's limits, and may be
  asked for again (`400` for an id below 1, an empty path, a season it
  doesn't ask for, none, or seasons of a movie). A request sent already,
  or being sent, is answered as it is (`200`: a second approve), and so is
  one another session approved meanwhile (a race); an available one
  answers `409`.
- **Declining** (managers) a pending or failed request, or an approved one
  not yet available (others: `409`), keeps `reason` (500 characters at
  most) for its maker to read. The title is declined for its maker and its
  followers for 30 days (`status` above), and they hear it
  (`request_decided`), followers without the reason.
- **Added by hand** (managers, `POST /api/requests/{id}/handled`): a
  pending, failed or declined request, or an approved one not sent, is
  approved as added to Radarr or Sonarr by hand. It is never sent
  afterwards (`sent_to` `null`, `note` "Added by hand", stage `approved`),
  and waits for the library like any other; approving it makes it one to
  send after all (sent at once where Radarr or Sonarr is connected). One
  added by hand already, or by another session meanwhile, is answered as
  it is; one sent, being sent or available answers `409`.
- **Options** (managers, `GET /api/requests/options`): what approving may
  choose in Radarr and in Sonarr, each `null` where it isn't connected:
  their quality profiles and root folders, and the settings' choices, which
  an approval preselects (anime's for anime). The lists are kept 5 minutes,
  then asked for again (one question at a time) and waited for 3 seconds at
  most: a service that hasn't answered by then has the lists it gave last
  (none, if it never did), and `error` says why in the manager's language
  ("Radarr isn't answering", or what went wrong).
- **Actions** (`MediaRequest.actions`): what this session may do to the
  request now, in the order clients list them. Clients offer exactly these
  and work out none themselves; one refused anyway, after a race, answers
  `409 conflict` with the request as it is now.
  - `withdraw`: its maker, unless a manager (who deletes), while pending or
    failed, or declined once its 30 days are over: `DELETE
    /api/requests/{id}` (*Remove*, on a declined one);
  - `unwatch`: a follower, but of a declined request only once its 30
    days are over: `DELETE /api/requests/{id}/watch`;
  - `approve`: managers, while pending or declined, or approved and not
    sent where Radarr or Sonarr is connected for its kind;
  - `retry`: managers, while failed: `POST /api/requests/{id}/approve`;
  - `decline`: managers, while pending, failed or approved;
  - `handled`: managers, while pending, failed or declined, or approved and
    neither sent nor added by hand;
  - `delete`: managers: `DELETE /api/requests/{id}`, for everyone;
  - `ask_again`: an account that may ask, on a `gone` request it made or
    follows, or its own declined one once its 30 days are over: `POST
    /api/requests` with its `kind`, `tmdb_id` and `seasons`.

  A request being sent offers neither `approve` nor `handled`.
- **Available**: looked at after every library scan and every 5 minutes,
  for active requests: the title in a library its maker can open, matched
  as in `status` above, with every season asked for whole there (as many
  episodes as TMDB says have aired; with fewer, the last one there and
  Sonarr saying it has them all, as files of several episodes are counted
  once). Libraries its maker can't open don't count, as it may ask for
  what only they have. `available_seasons` lists those whole so far. A
  pending request whose title arrives this way is available too.
- **Unseen**: a request has news for its maker and its followers when it
  becomes available, more of its seasons do, or it is declined; `unseen`
  counts those of the account's since it last called `POST
  /api/requests/seen`. That sends `requests_changed` (`request_id` `null`)
  to the account's other streams, not those of the session that called it,
  so its other devices clear their badges.
- **Listing** (`GET /api/requests`): the requests the account made or
  follows; a manager's has everyone's, unless `mine=1`. Each filter given
  narrows it:
  - `status`: one status, or several separated by commas
    (`pending,failed`);
  - `attention=1`: pending and failed requests: what the summary's
    `pending` and `failed` count for managers (*Needs attention* is
    `attention=1&order=oldest`);
  - `kind`: `movie` or `show`;
  - `user_id`: managers: the requests that account made (ignored for
    others);
  - `q`: titles containing it, at most 200 characters, whatever the case
    of the letters A to Z;
  - `unseen=1`: only those the account made or follows with news it
    hasn't seen, for managers too, newest news first;
  - `changed_since`: those whose `updated_at` is later than it;
  - `order`: `newest` (the default) or `oldest`, by `created_at` (with
    `unseen=1`, by when their news came);
  - `offset` (default 0) and `limit` (default 50, at most 200).

  `1`, `true` and `yes` turn a flag on; another `status`, `kind` or
  `order`, or a number that isn't one, answers `400`. `total` counts what
  the filters keep, `counts` each status of it with every filter but
  `status`, and `people`, for managers, everyone who made a request that
  every filter but `user_id` keeps, by name (the person filter, as apps
  can't list users; `[]` for others).
- **Events**: see [Request events](#request-events).
  `requests_settings_changed` says the summary may have changed.
- **`download`**: an approved request's download in Radarr or Sonarr while
  one is queued or running, from their queues as last fetched: answers
  never wait for Radarr or Sonarr. A queue is fetched again in the
  background once 10 seconds old (a minute, after it couldn't be read), and
  when the server starts.
- **`stage`**: a pending, declined or failed request's is its `status`; an
  available one whose title no library has any more is `gone` (available
  again once a library has it, without news). An approved
  one is `downloading` or `importing` while `download` says so, `partial`
  while some of the seasons asked for are ready, `searching` once sent to
  Radarr or Sonarr, and `approved` while it isn't sent: being sent, with no
  Radarr or Sonarr connected for its kind, or added by hand.
- **Who sees what**: a request's maker and the accounts following it read
  it; managers read everyone's. Followers don't see who asked or decided,
  nor why it was declined, and one who became its maker still doesn't
  for a decision made before then. What went wrong, `note`, `sent_to` and
  `watchers` are for managers. `item_id` is there only for an account that
  can open the library's title, and `actions` are this session's.

```ts
type TitleKind = "movie" | "show";
type RequestStatus = "pending" | "approved" | "declined" | "failed" | "available";
type RequestAccess = "off" | "ask" | "auto"; // may not ask; asks an administrator; approved as made

interface RequestSummary {
  enabled: boolean;                 // requests are on (and TMDB has a key)
  access: RequestAccess;            // what asking from this session does: an administrator's "auto", but
                                    // "ask" from other publishers' apps; given to apps without `requests` too
  movies_left: number | null;       // movies it may still ask for (last 7 days); null = no limit
  seasons_left: number | null;
  movies_limit: number | null;      // the limits that apply to it, per 7 days; null = none
  seasons_limit: number | null;
  movies_next_at: Timestamp | null; // with no movies left: when one more may be asked for
  seasons_next_at: Timestamp | null; // with no seasons left: likewise
  manage: boolean;                  // this session is a manager
  pending: number;                  // managers: requests waiting for a decision (others: 0)
  failed: number;                   // managers: failed requests, which wait for one (others: 0)
  unseen: number;                   // the requests it made or follows with news since it last looked
  own: number;                      // the requests it made or follows, any status
  changed_at: Timestamp | null;     // the newest updated_at of the requests this session sees (managers:
                                    // everyone's): clients without events refetch when it moves
  sign_in_again: "requests" | "approvals" | null; // the scope signing in again would give this app
}

interface DiscoverTitle {
  kind: TitleKind;
  tmdb_id: number;
  title: string;
  year: number | null;
  overview: string;
  poster_url: string | null;        // "/api/discover/images/poster/abc.jpg"
  backdrop_url: string | null;      // "/api/discover/images/backdrop/def.jpg"
  rating: number | null;            // TMDB's users', 0-10; null with too few votes
  status: "library" | "restricted" | "requested" | "declined" | "partial" | "none";
  item_id: Id | null;               // in a library this account can open: the title
  request_id: Id | null;            // an active request for it this account made or follows (any, for
                                    // managers), whatever `status` says: never work status out from it
}

interface DiscoverPage {
  page: number;
  total_pages: number;
  results: DiscoverTitle[];
}

interface DiscoverDetail extends DiscoverTitle {
  original_title: string | null;    // where it differs from `title`
  tagline: string | null;
  genres: string[];
  release_date: string | null;      // "2024-05-01": a movie's release, a show's first air date
  runtime_minutes: number | null;   // movies
  certification: string | null;     // "PG-13", "TV-MA": the server's country's
  network: string | null;           // a show's first network, a movie's first studio
  show_status: string | null;       // shows: TMDB's ("Returning Series", "Ended")
  anime: boolean;                   // TMDB's "anime" keyword, or Japanese animation: anime's folder and profile
  imdb_id: string | null;
  cast: { name: string; character: string | null; photo_url: string | null }[]; // 12 at most;
                                    // photo_url: "/api/discover/images/profile/…"
  seasons: DiscoverSeason[] | null; // shows, in order (specials, 0, first)
  declined: { reason: string | null; at: Timestamp; again_at: Timestamp } | null; // the newest request for
                                    // it that the account made or follows, declined in the last 30 days
                                    // (shows: for some seasons); reason: null for a follower, then too
                                    // once it became its maker
  restriction: string | null;       // why the account can't ask: "Rated R: above this account's age limit"
  watching: boolean;                // the account follows an active request for it
  requests: MediaRequest[];         // for it: this account's and those it follows (everyone's for managers),
                                    // newest first
  movies_left: number | null;       // as in the summary, so the page needs no other call
  seasons_left: number | null;
  movies_next_at: Timestamp | null;
  seasons_next_at: Timestamp | null;
}

interface DiscoverSeason {
  number: number;                   // 0: specials
  name: string;
  episodes: number;                 // TMDB lists
  aired: number;                    // of those, aired by now
  air_date: string | null;          // its first episode's
  poster_url: string | null;        // "/api/discover/images/poster/…"
  in_library: number;               // episodes of it in the libraries this account can open
  requested: boolean;               // an active request asks for it
  state: "library" | "requested" | "unaired" | "partial" | "missing"; // draw a season from this
  declined: boolean;                // a request for it that the account made or follows was declined in
                                    // the last 30 days
  request_id: Id | null;            // the active request asking for it, where this account made or follows
                                    // it (any, for managers)
}

interface ItemRequest {
  kind: TitleKind;
  tmdb_id: number;
  status: DiscoverTitle["status"];
  request: MediaRequest | null;     // the newest active request for it this account made or follows (any,
                                    // for managers)
  askable: number[] | null;         // the seasons the season picker would tick were there no limit: those
                                    // missing or partly there, but specials and those declined lately; [] for
                                    // movies and titles above the age limit; null without TMDB's details yet
}

type RequestStage =
  | "pending" | "declined" | "failed"
  | "approved"                      // approved, not sent: being sent, no Radarr or Sonarr connected for its
                                    // kind, or added by hand
  | "searching"                     // sent; nothing downloading yet
  | "downloading"                   // see `download`
  | "importing"                     // downloaded; going into the library
  | "partial"                       // shows: some of the seasons asked for are ready
  | "available"
  | "gone";                         // was available; no library has it any more

interface MediaRequest {
  id: Id;
  kind: TitleKind;
  tmdb_id: number;
  title: string;                    // as TMDB had it when asked
  year: number | null;
  poster_url: string | null;        // "/api/discover/images/poster/…"
  backdrop_url: string | null;
  seasons: number[] | null;         // shows: the seasons asked for; null for movies
  available_seasons: number[];      // shows: those a library has whole
  anime: boolean;
  status: RequestStatus;            // the decision
  stage: RequestStage;              // where it is: draw a request from this
  stage_at: null;                   // always null: no stage says when it ends
  reason: string | null;            // declined: the administrator's (or null), for its maker and managers;
                                    // failed: what went wrong, for managers, in their language ("Radarr
                                    // isn't answering", "Radarr refused: …" with Radarr's words as it
                                    // said them); null for others
  note: string | null;              // managers: what to know of it, in their language ("Added by hand")
  mine: boolean;                    // this account made it
  watching: boolean;                // this account follows it
  watchers: number;                 // managers: how many follow it; 0 for others
  unseen: boolean;                  // its maker's or a follower's: it became available, partly available or
                                    // declined since the account last looked
  actions: RequestAction[];         // what this session may do to it now, in the order to list them
  requested_by: RequestUser | null; // its maker and managers; null for followers
  decided_by: RequestUser | null;   // who approved or declined it, for its maker and managers: the maker where
                                    // approved as made; null for an account deleted since, for followers, and
                                    // for a maker who inherited it after the decision
  decided_at: Timestamp | null;
  created_at: Timestamp;
  updated_at: Timestamp;
  available_at: Timestamp | null;
  retry_at: null;                   // always null: a failed request waits for a manager
  sent_to: { service: "radarr" | "sonarr"; quality_profile: string | null; root_folder: string | null } | null;
                                    // managers: where it was sent (the profile's name), where known
  item_id: Id | null;               // a library's title once there, where this account may open it
  download: RequestDownload | null;
}

interface RequestUser {
  id: Id;
  name: string;
  avatar_url: string | null;
  avatar_color: string | null;
}

interface RequestDownload {
  progress: number;                 // 0-1, of everything of it queued
  state: "queued" | "downloading" | "paused" | "importing" | "warning";
  eta: Timestamp | null;            // the queue's estimate, where it has one
  episodes: number;                 // shows: episodes queued (movies: 1)
}

type RequestAction =                // see Actions above
  | "withdraw"                      // its maker: DELETE /api/requests/{id} ("Remove" on a declined one)
  | "unwatch"                       // a follower: DELETE /api/requests/{id}/watch
  | "approve"                       // managers: POST /api/requests/{id}/approve
  | "retry"                         // managers, a failed one: POST /api/requests/{id}/approve
  | "decline"                       // managers: POST /api/requests/{id}/decline
  | "handled"                       // managers: POST /api/requests/{id}/handled
  | "delete"                        // managers: DELETE /api/requests/{id}, for everyone
  | "ask_again";                    // POST /api/requests with its kind, tmdb_id and seasons

interface RequestList {
  total: number;                    // the requests the filters keep (requests: a page of them)
  counts: Record<RequestStatus, number>; // of each status, with every filter but `status`
  requests: MediaRequest[];
  people: RequestUser[];            // managers: who made requests every filter but `user_id` keeps, by
                                    // name; [] for others
}

interface RequestOptions {          // GET /api/requests/options
  radarr: ApprovalOptions | null;   // null: not connected
  sonarr: ApprovalOptions | null;
}

interface ApprovalOptions {
  quality_profiles: { id: number; name: string }[]; // [] while it has never answered
  root_folders: { path: string; free_bytes: number | null }[];
  quality_profile: number | null;   // the settings' choices: what an approval preselects
  root_folder: string | null;
  anime_quality_profile: number | null; // for anime requests; null: as above
  anime_root_folder: string | null;
  error: string | null;             // it didn't answer, in the manager's language: "Radarr isn't answering";
                                    // the lists are its last
}
```

A `409 conflict` about a request is `{ code: "conflict", message, request:
MediaRequest, retry_at: Timestamp | null }`, and a `409 declined` is
`{ code: "declined", message, retry_at: Timestamp }`. Clients show when from
`retry_at`, never from the date in `message`.

## Activity & events

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/activity` | `activity` or `server` | `{ scans: ScanStatus[], first_scans_done: ScanStatus[], sessions: SessionInfo[], analysis: AnalysisStatus \| null, seasons_pending: number, previews_pending: number, previews_running: number, library_work: LibraryWorkStatus \| null }` |
| GET | `/api/sessions` | `play` | `PlayingSession[]`: the caller's own sessions whose players are there, oldest first ([Remote control](#remote-control)) |
| DELETE | `/api/sessions/{id}` | `play` or `activity` | optional body `{ message?: string }` (at most 200 characters, else `400`; only Pley's own apps show it) → `204`: stops a playback session at once |
| POST | `/api/sessions/{id}/command` | `play` | `{ command: Control, position_ms?: number, offset_ms?: number, stream_index?: number, quality?: string, volume?: number }` → `202`: sends one of the caller's own players a command ([Remote control](#remote-control)) |
| GET | `/api/remote/devices` | `play` | `RemoteDevice[]`: the caller's own devices that take casts, one each, by name, with `?nearby=1` a home member's Google Cast and AirPlay devices (not to an app other than Pley's own), and with `?household=1` and `profiles`, for one of Pley's own apps, those of the household's other profiles that switch ([Casting](#casting)) |
| POST | `/api/remote/devices/{id}/cast` | `play` | `{ item_id?: Id, playlist_id?: Id, channel_id?: Id, start_ms?: number, shuffle?: boolean, audio_index?: number, subtitle_index?: number, profile_id?: Id, device_id?: string, pin?: string }` → `202`: sends one of the caller's own devices (`{id}`: its `receiver_id`), or with `profile_id` and `profiles`, for one of Pley's own apps, a device of another of the household's profiles, something to play; `204` once a Google Cast or AirPlay device plays it ([Casting](#casting)) |
| POST | `/api/remote/devices/{id}/pairing` | `play` | `{ pin?: string }` → `{ digits: number \| null }`: has an AirPlay device show a PIN (without `pin`), with how many digits it has where known (`4` on an Apple TV); `204`: pairs the server with it (with the 4 digits it shows) ([Casting](#casting)) |
| GET | `/api/events` | `library` | optional `?receiver=&device_name=&device_kind=&casts=` → Server-Sent Events; each `data:` is a JSON `ServerEvent` |

`/api/activity`: `scans` are the scans queued or running.
`first_scans_done` are libraries' first scans that are done while other
first scans are still queued or running, so Home can tick them off; it's
empty once the last is done. A library's scan is its first from the
moment it's added. `seasons_pending` counts seasons waiting for intro and
credits detection, `previews_pending` files waiting for seek previews
(those being made included), `previews_running` those being made now, and
`library_work` says why they wait while some do ([Library work](#library-work)).
Non-administrators see only their own sessions and the scans of libraries
they may open, with no `analysis` or `library_work`, and the counts 0; a
session's `transcode.last_error` is "the conversion failed" for them. An
app allowed `activity` gets the same, but that one of Pley's own on an
administrator's account sees everyone's sessions
([What apps see](#scopes)). A session's `age_ms` is how long ago its
player reported `position_ms`, as `GET /api/sessions` gives it: the
dashboard moves a playing session's time on from it.

`/api/events`: each stream gets the events of the libraries its user may
open, and the user's own events; an administrator's gets everyone's
`sessions_changed` too, for the dashboard, and `import_changed` while
[the Plex import](#moving-from-plex-admin) runs, as does that of one of Pley's
own apps allowed `activity` on an administrator's account. A comment line
keeps it alive every 15 s. The token is checked again every 30 s: the
stream ends once it is signed out, expired or its account disabled, and
the client connects again with a valid token; one whose account became an
administrator, or stopped being one, follows that, an app's too. One token
may keep 16 streams open; another answers `429`. A stream that names its
device as a `receiver` makes the device one the user's remotes cast to,
while it is open ([Casting](#casting)). The web app closes its stream as
its page is left (`pagehide`) and opens it again if the browser shows the
page again (`pageshow`): a page the browser keeps for Back would keep its
stream, one of the six connections a browser opens to a server over
HTTP/1.1.

### Stopping a stream

`DELETE /api/sessions/{id}` ends a playback session from somewhere other
than its player, or a Live TV viewer's session
([Remote control](#remote-control)). Administrators stop any session (the
dashboard's *Stop*), and so does one of Pley's own apps allowed `activity`
on an administrator's account; anyone else, their own (on another of their
devices), apps by other publishers allowed `activity` included. An app
needs `play` or `activity` for it. Someone else's answers `403`, an unknown
one `404`, one stopped already `204`. Its transcode and HLS end at once,
and so does the `stream.ts` an app reads for a live session. Then:

- the user's event streams get `{ type: "session_stopped", session_id,
  message, by_admin }`. `message` is the one given (trimmed) or `null`;
  `by_admin` is true when an administrator, or one of Pley's own apps
  allowed `activity` on an administrator's account, stopped another user's
  session. Only that user's streams get it; `sessions_changed` goes to
  that user's and administrators' streams, and those of Pley's own apps
  allowed `activity` on administrators' accounts, as when any session
  ends;
- for 30 minutes, the session's next requests answer `410`
  `{ code: "session_stopped", error: "session_stopped", message }`: its
  status, playlists and segments, and progress reports naming it (which
  still keep the place). So a player without the event stream stops too.
  Closing it (`DELETE /api/playback/{id}`) answers `204`. A live session's
  playlist and segments answer the same, at its keyed address too, as
  after a take-over;
- the player stops, leaves, and says "Playback was stopped by the server's
  administrator", with the message if any.

The Plex-compatible API's `GET /status/sessions/terminate?sessionId=&reason=`
(Tautulli's) does the same with an administrator's token that may `manage`,
with `reason` as the message. A Jellyfin app playing it hears of it on its
socket (`Playstate` `Stop`). A player's progress reports through either API
don't restart the stopped session.

### Remote control

A user's devices control what plays on their other devices: pause the TV
from a phone, skip a track from the browser, change the TV's subtitles,
or start a film on it. Only the session's own user controls it;
administrators, and Pley's own apps allowed `activity` on their accounts,
stop other people's sessions (above) and nothing more. A home member also
casts to the household's other profiles' devices, which switch to the
caster's profile first ([Casting](#casting)): a device plays as the
profile of the remote that sent it something.

- **Players say what they obey.** A play request's `controls` lists the
  commands its player acts on: `play`, `pause`, `seek`, `skip`, `next`,
  `previous`, `audio`, `subtitles`, `quality`. Without it, the player obeys none, and
  remotes show only *Stop*, which every player obeys. Its `device_name` is
  what remotes call it; without one the server names it from the
  User-Agent. A Plex app's session is named by `X-Plex-Device-Name` (else
  `X-Plex-Product`) and a Jellyfin app's by its `Device` (else its
  `Client`). Plex apps obey only *Stop*. A Jellyfin app obeys every
  command while it has its socket open, once it has said it takes media
  control (see [COMPATIBILITY.md](COMPATIBILITY.md)); the server passes
  them on to it as `Playstate`, and a change of track as a
  `GeneralCommand`.
- **Which device.** Each session says which device plays it (`device_id`),
  the same for everything one sign-in plays, however many tabs, titles or
  channels: `app-<grant>` for one of the user's apps, `token-<id>` for a
  Jellyfin app's sign-in or a token for another app (a Plex app's), by the
  token's id, `web-<16 hex characters>` for a browser sign-in (derived from
  its session token, never the token or its stored hash), and `session-<id>`
  when none of these is known. Remotes and dashboards key players by it, so
  a browser with three tabs is one device. Its `device_kind` is what the
  player said in its play request (`tv`, `phone`, `tablet`, `computer`,
  `browser`, `other`), else what the server makes of the app: Pley's Apple
  TV, Roku, Samsung, LG, Xbox and Kodi apps play on TVs; its iPhone and iPad app
  on a phone or a tablet, by its User-Agent; its Mac and desktop apps on
  computers; the web app is a browser. The Android app plays on TVs and
  phones alike and says which when it knows; until it does, and for Pley for
  Home Assistant (which never plays), apps by other publishers and Jellyfin
  and Plex apps, the kind is `other`. A Live TV player that reads
  `stream.ts` says its kind in the query (`device_kind=tv`).
- **`GET /api/sessions`** lists the caller's own sessions whose players
  have been heard from in the last 90 seconds, an administrator's too
  (everyone's are on `/api/activity`). `age_ms` is how long ago its
  player last reported, by the server's clock, as the answer was made:
  while a session plays, a remote shows it at `position_ms` plus `age_ms`
  plus the time since the answer came, by its own clock, so a device
  whose clock is off still shows the right place. `updated_at` is when
  that report was, in server time.
- **Tracks.** A title's session lists its file's `tracks`, the audio and
  the subtitles (sidecar and added ones included) a remote picks from, and
  says which play: `audio_index` and `subtitle_index` (`-1`: none) are
  what its player last reported (a progress report's `audio_index` and
  `subtitle_index`, a Jellyfin app's `AudioStreamIndex` and
  `SubtitleStreamIndex`), else what its play request started with: the
  audio picked, and the subtitles burned in or those the user's choices
  pick (the item's `selected_subtitle`). `null` when not known. A player
  that reports another track sends `sessions_changed`. Live TV sessions
  have no tracks: both lists are empty, both indexes `null`.
- **Quality.** A title's session lists the `qualities` its player's
  Quality menu offers for the file (`{ id, label }`, worked out as every
  app does it, [QUALITY.md](QUALITY.md), "The menu"), which `quality`
  picks from, and says which its menu has picked: `quality`, a progress
  report's `quality` (one of the menu's ids), `null` until its player
  says. A player that reports another quality sends `sessions_changed`.
  Music and Live TV have none: an empty list and `null`.
- **Volume.** A player that sets its device's volume lists `volume` and
  says the level: the session's `volume`, 0 to 100 (0 while muted). Only
  the server's casts to Cast devices do, which follow the
  device's own level, whatever sets it; a change sends `sessions_changed`.
- **Live TV.** A `POST /api/live/channels/{id}/watch` takes `controls`,
  `device_name` and `device_kind` too. Its session is listed with
  `kind: "live"`, its `channel` (with the program on, when it started
  and ends, and the next) and `item: null`, while its player is there
  (see Leaving, under [Live TV](#live-tv)); it is always `playing`, at
  `position_ms` 0 with `duration_ms` `null`. Commands go to it the same way.
  `next` and `previous` change channel, in the order the player tunes them;
  the server only passes them on. A live player lists `pause`, `seek` and
  `skip` only when it can go back in the channel, and its `seek` goes up to
  a day, as with a title whose length isn't known. A viewer starting, ending
  or changing channel sends `sessions_changed`.
- **`POST /api/sessions/{id}/command`** answers `202` and sends the
  user's event streams `{ type: "player_command", session_id, command,
  position_ms, offset_ms, stream_index, quality, volume? }`. `seek` needs `position_ms`,
  from 0 to the title's length (a day when it isn't known); `skip` needs
  `offset_ms`, up to 10 minutes either way (back when negative); `audio`
  needs `stream_index`, the index of one of the session's audio `tracks`,
  and `subtitles` one of its subtitle `tracks` or `-1` to turn them off;
  `quality` needs `quality`, the id of one of the session's `qualities`;
  `volume` needs `volume`, from 0 to 100, which only Cast devices take
  (the event has it for `volume` alone). Live TV sessions take
  none of `audio`, `subtitles` and `quality`. The other commands take
  none of these, and the event has them `null`. It answers:
  - `400` for an unknown command, or a place, offset, track, quality or
    volume missing or out of range, or a track or a quality on Live TV;
  - `403` for someone else's session, an administrator's request too;
  - `404` for a session unknown, stopped, or whose player is gone;
  - `409` `{ code: "not_controllable", message }` for a command the
    player didn't list;
  - `429` past 10 commands a second to one session.
- **The player acts on it**, if `session_id` is the session it plays now:
  `seek` stops at the start and the end, `skip` counts from where it is,
  and `next` with nothing next or `previous` on a video does nothing;
  `audio` and `subtitles` change track, and `quality` the quality, as the
  player's own menus would (a new quality is kept as its pick, as when
  picked there).
  Then it reports at once, with the tracks it plays; a `play` or `pause`
  that changes nothing reports too, so a remote that missed a change
  settles. A report whose place is more than 5 seconds from where the
  session could be by now, played at any speed from half to twice since
  the last report (a seek, a skip), sends `sessions_changed`, as a pause
  does, so remotes fetch the list again. The first report isn't compared:
  until then the session is starting.
- **Without its controls.** Whoever sent a command is on another device,
  so Pley's players don't bring up their controls for it: what it changed
  shows for a moment where the player puts its brief notices ("Paused",
  "Playing", "+30 s" or "−30 s" as far as a skip asked, "Jumped to 12:34"
  where a seek went, "Audio: …", "Subtitles: …" or "Subtitles off" and
  "Quality: …" as the menus name them), and a command that changes
  nothing shows nothing. The remote's pause doesn't keep the controls up
  as a pause there does, until someone there touches a key, the mouse or
  the screen. Kodi's skin still shows its own controls as for any pause
  ([KODI.md](KODI.md)); the Apple apps' players show no notice.

### Casting

A remote also starts something on another of the user's devices: a title,
a playlist or a Live TV channel, played there as that device's own *Play*
would.

- **Receivers.** A player that plays what it is sent (one of Pley's
  apps) opens its event stream as a receiver, with `receiver`,
  `device_name`, `device_kind` and `casts` in the query
  (`/api/events?receiver=den-tv&device_kind=tv&casts=item,live,switch`).
  `receiver` is the app's own id for the device, 1 to 128 letters, digits,
  `.`, `_`, `:` and `-` (anything else and the stream isn't a receiver).
  `device_name` and `device_kind` are what a play request's are, and
  without them the server names the device and tells its kind the same
  way. `casts` says what it plays: `item` (titles and playlists), `live`
  (channels), comma-separated; others are left out. With `switch` too, the
  app switches to the profile of a remote of another profile that casts to
  it ([below](#casting)); only such receivers are offered across profiles,
  since an app that doesn't would play the cast as the profile it is on.
  The device takes casts
  while the stream is open: several streams of one device (`device_id`,
  as sessions say it) with the same `receiver` count once, and it goes
  when the last one closes. A receiver is its device's: another device
  whose stream names the same `receiver` (a sign-in that copies a TV's id
  from the list, or the TV back with a new token while its old stream
  lingers) is a receiver of its own, listed beside it, never in its place,
  whichever came first. A user has at most 32 receivers; a stream past
  them still gets its events, but isn't one. A receiver appearing or going
  sends `sessions_changed`.
- **`GET /api/remote/devices`** lists the caller's receivers, an
  administrator's too. With `?household=1`, for a home member, it adds
  those of the household's other profiles (home members, not disabled)
  whose stream named `switch`, each with the `profile` it is on, `{ id,
  name }`, its name as "Who's watching?" says it; the caller's own have no
  `profile`. A remote that doesn't ask (an older app) gets its own alone,
  and so does an app other than Pley's own, or one not allowed `profiles`:
  a cast there switches someone's device to the caller's profile, which
  only a switch's own apps may do. One per device
  (`device_id`, as sessions say it), the one that connected last, by name;
  two devices may have the same `receiver_id` and name, which apps number
  ("Living room TV (2)").
  Remotes show them with the sessions of the same `device_id`; another
  profile's sessions stay theirs, so its devices show as on that profile,
  without what they play. An app leaves out its own receiver.
- **`POST /api/remote/devices/{id}/cast`**, `{id}` being a `receiver_id`,
  names exactly one of `item_id`, `playlist_id` and `channel_id`;
  `start_ms` (from 0 to a day) is where a title starts, and `shuffle`
  plays a playlist, an album or an artist shuffled. With a movie or an
  episode, `audio_index` and `subtitle_index` (`-1`: none) are the tracks
  the remote had picked on its page, by stream index of one of its files.
  The receiver chooses the version it plays, so of a title with several
  versions it gets a track only where that index is the same track
  (language, title, forced) in each; otherwise it starts with the tracks
  the profile's saved choice gives its version, which the remote's pick
  saved. The quality stays the receiver's own: what suits a phone's network
  doesn't suit a TV's. A receiver of another of the household's profiles
  takes that profile's id, `profile_id` (its `profile.id` in the list), the
  `device_id` the list shows for it, and the caller's `pin` when their
  profile has one: the cast goes to that device or to none, so another
  device with the same receiver id never gets it. A cast to one of the
  caller's own is checked against the device of that id that connected
  last. It answers `202` and sends the event streams of the profile the
  receiver is on `{ type: "cast",
  receiver_id, item_id, playlist_id, channel_id, start_ms, shuffle,
  audio_index, subtitle_index, from }`, `from` being the remote's device
  name or `null`: the `device_name` its device gave as a receiver, where it
  is one, else one from its User-Agent. To another profile's receiver it
  adds the caller's `profile_id` and a `switch_ticket` (below), and goes to
  that receiver's streams alone, on its device: the profile's other
  devices don't hear what someone else cast, nor the ticket. It answers,
  in this order:
  - `403` `{ code: "not_allowed" }` for `profile_id` from an app other
    than Pley's own, or one not allowed `profiles`;
  - `404` for a receiver unknown, gone, or of a profile outside the
    caller's household or without `profile_id` (an administrator's request
    too: it never says which), or not on its `device_id`; `400` for
    `profile_id` without `device_id`;
  - `400` for a body that doesn't name exactly one of the three;
  - `404` for a title the user can't see, `400` for one that isn't a
    movie, an episode, a show, a season, a track, an album or an artist;
  - `404` for a playlist that isn't the user's;
  - `403` for a channel without Live TV access, `404` for one the user
    can't see;
  - `409` `{ code: "not_castable", message }` for what the receiver's
    `casts` doesn't name (`live` for a channel, `item` otherwise);
  - `400` for a `start_ms` out of range, or a track that isn't one of the
    title's (or with something other than a movie or an episode);
  - for another profile's receiver, by a switch's rules from the profile
    it is on (without an administrator's exemption: the receiver may be an
    app): `403` `{ code: "not_allowed" }` when the caller's profile is
    freer (an administrator, a higher age limit, other libraries) and has
    no PIN, as there is no password on a TV, or has to set up two-step
    sign-in, which the server requires, or is an administrator's and the
    receiver isn't an app (`device_id` `app-…`): a browser's or the desktop
    app's sign-in would stay one with administrator rights, where an app's
    tokens never have them; then, when the caller's profile has
    a PIN, `403` `{ code: "pin_needed" }` without `pin`, `wrong_pin` for a
    wrong one, `pin_locked` once it is locked, `429` after too many wrong
    ones, counted and throttled with the switches to the caller's profile;
  - `429` past 10 casts a second to one receiver.
- **The receiver plays it**, if `receiver_id` is its own, as its own
  *Play* on that page would: a movie, an episode or a track where *Play*
  starts it (at `start_ms` when given), a show or a season its next
  episode (On Deck), an album, an artist or a playlist what it holds in
  order (shuffled with `shuffle`), a channel live. The tracks given are
  what it plays, in place of the user's saved choices for that play (a
  track its file doesn't have, of another version, leaves the choice to
  them). Its player then starts
  a session as any play does, which the remote sees in `GET /api/sessions`
  with the receiver's `device_id`.
- **Switching to the remote's profile.** A cast with `profile_id` comes
  from another profile of the household: the receiver switches to it before
  it plays, with `switch_ticket`, in place of a PIN or password. An app
  sends it as `ticket` to its switch-profile grant ([Apps (OAuth
  2.1)](#apps-oauth-21), `profile` being the cast's `profile_id`); the
  desktop app's window to `POST /api/auth/switch` (`{ user_id, ticket }`).
  A ticket is good once, for 60 seconds, for that device switching from
  the profile it is on to the caster's: shown for anything else it is
  spent, `invalid_grant` with reason `ticket_spent` from the grant and
  `403` `{ code: "ticket_spent" }` from the switch. Both profiles must
  still be home members, and the caster's enabled. The ticket stands for
  the PIN the caster gave; the rest of a switch's rules are checked again
  as it is spent, from the rights the device has: a caster's profile that
  would now take its password (its PIN removed meanwhile) or whose PIN is
  locked isn't switched to, and `POST /api/auth/switch` never switches to
  an administrator's profile with a ticket. An app switched to one plays
  as it, without the administrator's rights in apps
  ([Apps (OAuth 2.1)](#apps-oauth-21)). A device keeps its 4 newest
  tickets. A receiver that doesn't name `switch`, or whose stream comes
  from an app other than Pley's own or one not allowed `profiles`, gets no
  such cast: it isn't offered across profiles. A progress report naming
  another profile's session (one that left with this profile's token as
  its device switched) is answered `204` and kept for neither.
- **Google Cast devices.** While the administrator has them on
  (Settings → Network, `cast_devices`, off by default), Chromecasts,
  Google TVs and TVs with Cast built in that show video are listed too,
  for home members whose remote
  asks with `nearby=1` (a remote that doesn't know them leaves it out),
  through the web app or one of Pley's own apps: they are the home's, as
  its TVs are, and an app other than Pley's own gets none, nor casts or
  pairs there. They are listed with
  `receiver_id` and `device_id` `cast:<its id>`, `kind` `tv`, `casts`
  `["item", "live"]` and `protocol: "cast"`, which remotes show under the name.
  The server finds them by mDNS (`_googlecast._tcp`) on its own network,
  when the list is asked for and the last look is over 30 seconds old,
  and keeps one that stops answering for 5 minutes; a cast to, or a
  pairing with, one it doesn't keep (from a list older than that) looks
  again first, as the list would. With them turned off it lists none
  and doesn't look, and a cast to or a pairing with one answers `404`,
  as for a device it doesn't know; casts already playing go on until they
  end. It doesn't look
  while discovery is off (Settings → Network, `--no-discovery`), and then
  lists none, nor from a Docker bridge network, which the announcements
  don't reach. It lists them only while its web port listens on an
  address they reach, which a cast hands them: while Pley listens on its
  own computer alone (behind a reverse proxy there) it lists none and
  doesn't look, for a cast or a pairing either, and the log says so once
  while discovery is on.
  A Cast device at the address of a receiver
  in the same list that takes `item` is left out: it is the same TV, and
  the Pley app stands for it. One whose Pley app is on a profile the
  caller can't cast to stays listed. A cast there names a Live TV
  channel (`channel_id`, below), or a movie or an episode,
  as `item_id`, with `start_ms`, `audio_index` and `subtitle_index` as
  above (without `start_ms` it starts where Play would: the resume
  point, a rewatch's too); `profile_id`, if given, is the
  caller's own. It answers `204` once the device plays. A cast not
  playing within 3 minutes is stopped and answers `cast_failed`, so a
  client (and a reverse proxy before Pley) waits longer than that, 4
  minutes say, for the answer;
  `404` for a device the server doesn't find (one it no longer keeps is
  looked for again first, as above), a caller
  who isn't a home member, an app other than Pley's own, another
  profile's `profile_id`, a `device_id`
  or an item the caller can't see; `400` for a `start_ms` out of range or
  a track the item doesn't have; `409` `{ code: "not_castable" }` for
  anything but a movie, an episode or a channel, `409` `{ code:
  "cast_failed" }` when the device didn't play it, and `409` `{ code:
  "cast_unreachable" }` when Pley doesn't listen on an address the device
  can reach (at once, for a home member's cast to any device, while Pley
  listens on its own computer alone). The server plays it on the device
  itself: it starts a
  session of the caller's as a player would, with keyed addresses, which it
  gives to Google's own player on the device. What the stream carries goes
  by the device's model, as Cast devices don't say what they decode: every
  one plays H.264 up to 1080p with stereo AAC, as an MP4 or HLS of
  MPEG-TS; Chromecast Ultra, Chromecast with Google TV and Google TV
  Streamer also take HEVC, 4K and HDR10, Chromecast with Google TV (HD)
  HEVC at 1080p, and TVs with Google TV or Android TV HEVC up to 4K
  without HDR, in HLS of fMP4. The server tells the models apart by mDNS
  and by the device's local setup API (port 8008), asked once per device.
  A device that refuses its stream gets a new session with the basic one,
  and its model gets the basic one until the server restarts. The
  subtitles go beside the stream as
  keyed WebVTT, read whole before the device asks (it asks once), and
  picture subtitles are burned in. The session has the device's
  `device_id`, its name, and the controls `play`, `pause`, `seek`, `skip`
  and `volume` (the device's own), which the server passes on; it asks the device where it is
  every 5 seconds and keeps the place as a progress report would, the
  last one too however the cast ends. Commands sent while the cast loads
  are passed on once it plays. The session ends when the device stops or
  finishes it, when another app takes the device over, or when it is
  stopped in Pley, which stops the device too. A new cast to the device
  ends the one before once it plays: one that fails leaves it playing.
  Only a cast the server's limits on streams refused ends it first, and
  starts again, when the new stream fits with it ended but not with it
  playing, counted as the limits count (streams whose player was heard
  from in the last 90 seconds, and plays still starting): a file played
  as it is holds no stream, and a copy no video transcode. A refusal for
  any other reason (the transcoder not running) leaves it playing.
- **AirPlay devices.** Apple TVs and TVs with AirPlay 2 built in are
  listed the same way, with `receiver_id` and `device_id`
  `airplay:<its id>` and `protocol: "airplay"`. The server finds them by
  mDNS (`_airplay._tcp`) beside Cast devices; speakers, and receivers too
  old to pair as HomeKit does, aren't listed. A TV with both Google Cast
  and AirPlay is listed once, as a Cast device. Macs take AirPlay too and
  are listed with `kind` `computer` (their model says so); the machine the
  server runs on isn't listed. A cast there answers as a
  Cast device's does, and `409` `{ code: "pairing_needed" }` when the
  device wants a PIN: the remote then has the device show one, with
  `POST /api/remote/devices/{id}/pairing` and no `pin` (which answers
  `{ digits }`, the PIN's length where known: `4` on an Apple TV, `null`
  on a TV that may ask for a password set in its settings), asks for it,
  and sends it there; once that answers `204` the cast is sent again. The
  pairing is the server's, for every home member's casts, and stays
  until an administrator forgets it (`DELETE
  /api/network/airplay/{device_id}`) or the device is unpaired or reset
  (its next cast then answers `409` `pairing_needed`, and the new pairing
  replaces the old). A device open to everyone on its network needs no PIN.
  The pairing route answers `404` as a cast does (and for any device
  while Pley listens on its own computer alone, where no cast plays),
  `409` `{ code: "not_pairable" }` for a device that isn't AirPlay, `400`
  for a PIN that isn't 4 digits, `403` `{ code: "wrong_pin" }` for a wrong one
  (counted as a profile PIN's: `429` after 5 in 15 minutes), `429` when
  the device takes no other try yet or was asked for a PIN in the last
  3 seconds (each ask shows a new one), and `409` `{ code:
  "pairing_failed" }` when the device doesn't pair. The server plays the
  stream through the device's play queue (tvOS 26 and later's way):
  Apple TV 4K takes HEVC, 4K, HDR10 and HLG, AC-3 and E-AC-3 up to 5.1;
  Apple TV HD H.264 up to 1080p with AC-3 and E-AC-3; other receivers
  H.264 up to 1080p with stereo AAC, in HLS of MPEG-TS. An AirPlay player
  shows only subtitles its stream's playlist names: picture subtitles are
  burned in, and a text track goes in the playlist (the keyed
  `subtitled-{index}.m3u8`). A cast that shows a text track (the one
  picked, else the one the caster's choices pick) is therefore a stream,
  copied as it is where it can be. When the server doesn't make one,
  whatever the reason (its transcoder isn't running or fails, its limit
  on streams is reached, or video transcoding is off and the video can't
  be copied), the file plays as it is, without them, and the session says
  so. The
  session has the controls `play`, `pause`, `seek` and `skip`; the
  device keeps its volume to itself. It ends as a Cast device's does.
- **Live TV on Google Cast and AirPlay devices.** A cast of a channel
  (`channel_id`) to either kind of device starts a viewer of the
  caller's, as `POST /api/live/channels/{id}/watch` with `keyed_urls`
  would (Live TV's access and the channel's: `403` and `404` as there;
  it takes no connection over, so with every one of the source's in use
  it answers `409` `{ code: "connections_full" }`), and
  gives the device its live playlist, which every device plays as it is
  (H.264 and AAC). It answers `204` once the device plays, and fails as
  a title's cast does. The channel plays from its live edge, as in
  Pley's own players: the viewer is listed as any (`kind: "live"`, the
  device's `device_id` and name), with the controls `next` and
  `previous`, and `volume` on a Cast device, and no pause or seek. The
  server makes `next` and `previous` itself: the channel after or before
  in the channel's group, as the guide lists it, round at its ends, cast
  as a new channel to the device. The device's viewer is the device's
  own: a new channel's ends the one before as it starts, which frees its
  connection and ends its playlist, so until the new one plays the device
  has only what it loaded of the last one, and may show an error. Should
  the new one not play, the server stops the device, unless it already
  stopped on the last one. The cast ends when the device stops, another
  app takes the device over, the viewer is stopped in Pley or its
  connection taken over (the device stops then), or the device fetches
  nothing for 45 seconds.

### Watch state on other devices

`{ type: "user_state_changed", item_ids, children }` goes to the user's own
event streams (the device that made the change included) when their watch
state changes in a way their screens show:

- something marked watched or unwatched (`POST /api/items/{id}/watched`,
  `…/unwatched`, the Plex-compatible API's `/:/scrobble` and
  `/:/unscrobble`, the Jellyfin-compatible API's `/UserPlayedItems/{id}`),
  unless nothing changed (marked watched again, with no other date);
- a progress report (Pley's, a Plex player's `/:/timeline` and
  `/:/progress`, or a Jellyfin app's `/Sessions/Playing…`) that
  crosses 90 %, starts a resume point (15 s in) or
  clears one, or pauses or stops the player somewhere new (where *Play* on
  another device starts). Not the reports that only keep the place every
  ~10 s, nor late ones that change nothing (`age_ms`);
- a title taken out of Continue Watching, or back in it as it plays again.

`item_ids` is the item, then its parent and grandparent: an episode with its
season and show, a track with its album and artist, whose counts and On
Deck follow it. A show, season, album or artist marked as a whole sends one
event for itself with `children: true`: everything under the first id
changed too, unlisted.

Clients then fetch Home and the libraries' rows (Continue Watching) again,
and what shows those items: their pages, children, On Deck, and lists
holding them. A play reaching 90 % also sends `library_changed`. Pley's apps
gather both for 0.3 s and ask once, and leave alone what they fetched after
the event came (their own change).

### Request events

A [request](#requests)'s events say whom they are for: the accounts they
name (its maker, its followers) and whether managers get them. A stream gets
one when its account is named, or when it is a manager's and the event is
for managers. An app's stream gets none without `requests`, and those for
managers only on an administrator's account whose token has `approvals`
too. Whether a stream is a manager's is checked again as its session is
(an account made an administrator, or no longer one).

- `requests_changed`: a request was made, followed or no longer, approved,
  declined, added by hand, sent, failed, partly or wholly available,
  withdrawn or deleted: to its maker, its followers and managers (those it
  had before, for one withdrawn, deleted or no longer followed).
  `request_id`, `kind` and `tmdb_id` are all `null` when many changed: to
  an account's other streams after `POST /api/requests/seen` (not those of
  the session that called it), and to managers and those who inherited one
  when an account with requests is deleted.
- `request_available`: a request became available (`complete: true`), or
  more of a show's seasons did (`complete: false`); `seasons` are a show's
  newly ready ones (`null` for a movie). One event each to its maker and to
  each follower who can open the library's title, with `item_id` where that
  account may open it (`null` for a maker who can't); other followers get
  only `requests_changed`.
- `request_decided`: a pending or declined request was approved (by a
  manager, marked as added by hand too, or by an account approved as it
  asks that asked for it too), or a request was declined: to its maker
  unless they decided it, with `reason` when declined; and when declined,
  to its followers but the one who declined it, with `reason` `null`.
- `request_created`: a new request, `pending` or approved as made: to
  managers but its maker.
- `request_failed`: a request couldn't be sent to Radarr or Sonarr and
  waits for a manager: to managers (`retry_at` is always `null`), with
  `reason` in the language the stream's account sees (its own, else the
  language of the device that opened the stream, else the server
  language), as `GET /api/requests/{id}` words it.
- `requests_settings_changed` has no audience: see the union below.

Clients fetch the request summary again on each, and what shows that
request (`GET /api/requests/{id}` when only it shows). A title's badge
comes from the title (`GET /api/discover/{kind}/{tmdb_id}`), never from
one of its requests: it depends on all of them and on who asks. Nothing
is replayed, so a stream that connects again fetches the summary too.

```ts
interface AnalysisStatus {          // intro and credits detection of one season
  item_id: Id;                      // the season
  title: string;                    // "Show — Season 1"
  done: number;                     // audio fingerprints computed
  total: number;
}

interface ScanStatus {
  library_id: Id;
  library_name: string;
  phase: "queued" | "walking" | "probing" | "metadata" | "done";
  processed: number;
  total: number;
  started_at: Timestamp;
  first: boolean;                   // the library's first scan (Home shows how far it is), from when it's queued
  // About how many seconds its files have left to be read ("probing"), or
  // its titles' details to be fetched ("metadata"), told from how fast they
  // have gone since the phase began; null until that's been measured for
  // ten seconds.
  left_secs: number | null;
}

interface SessionInfo {
  session_id: string;
  kind: "item";
  user_id: Id;
  username: string;
  device: string | null;        // "Living room TV", "Firefox on macOS" (Remote control)
  device_id: string;            // which device that is: "app-12", "web-9f2c…" (Remote control)
  device_kind: DeviceKind;      // and what kind
  player: "pley" | "plex" | "jellyfin" | "cast" | "airplay";
                                // what plays it: a Pley app, another app through the Plex- or
                                // Jellyfin-compatible API, or a device the server casts to
  item: ItemSummary;
  method: "direct" | "remux" | "transcode";
  position_ms: number;
  state: "playing" | "paused" | "buffering" | "stopped";
  age_ms: number | null;        // how long ago position_ms was reported; null before the first report
  started_at: Timestamp;
  updated_at: Timestamp;
  transcode: null | TranscodeInfo;
}

type Control = "play" | "pause" | "seek" | "skip" | "next" | "previous" | "audio" | "subtitles" | "quality" | "volume";
type DeviceKind = "tv" | "phone" | "tablet" | "computer" | "browser" | "other";

interface PlayingSession {      // GET /api/sessions
  session_id: string;
  kind: "item" | "live";
  device: string | null;        // as SessionInfo's
  device_id: string;            // as SessionInfo's
  device_kind: DeviceKind;
  item: ItemSummary | null;     // kind "item"
  channel: { id: Id; name: string; number: string | null; logo: string | null; now: string | null;
             now_start: number | null; now_stop: number | null; next: string | null } | null;
                                // kind "live"; `now`: the program on, from `now_start` to
                                // `now_stop` (unix seconds); `next`: the one after it
  state: "playing" | "paused" | "buffering"; // live: "playing"
  position_ms: number;          // live: 0
  duration_ms: number | null;   // null when the length isn't known, and on live
  updated_at: Timestamp;        // its player's last report (live: its last request for the channel)
  age_ms: number;               // how long before the answer that was, by the server's clock
  controls: Control[];          // what its player obeys; Stop always works
  audio_index: number | null;   // the audio track it plays, by stream index; null when not known, and on live
  subtitle_index: number | null; // the subtitles it shows; -1: none (Remote control, "Tracks")
  tracks: { audio: TrackOption[]; subtitles: TrackOption[] }; // its file's, which `audio` and `subtitles`
                                // pick from; empty on live
  quality: string | null;       // the Quality menu's pick, by id ("auto", "8m"); null until its player says
  qualities: { id: string; label: string }[]; // what its menu offers for the file, which `quality`
                                // picks from; empty for music and on live (Remote control, "Quality")
  volume?: number;              // the device's volume, 0 to 100, for a player that takes `volume`
                                // (a Cast device's), once it says; left out otherwise
  markers: Marker[];            // the intro and credits of the file it plays, for a remote's Skip Intro
                                // and Skip Credits (a seek); empty on live
}

interface TrackOption {
  index: number;                // the stream index commands and reports name
  language: string | null;      // "eng"
  title: string | null;
  codec: string | null;         // "eac3", "subrip"
  channels: number | null;      // audio only
  default: boolean;
  forced: boolean;
}

interface RemoteDevice {        // GET /api/remote/devices
  receiver_id: string;          // the app's own id for the device: where casts go
  device_id: string;            // as PlayingSession's: what it plays has the same
  name: string | null;          // as PlayingSession's `device`
  kind: DeviceKind;
  casts: ("item" | "live")[];   // what it plays when cast to
  profile?: { id: Id; name: string }; // the household's other profile it is on (`household=1`); left out
                                // for the caller's own
  protocol?: "cast" | "airplay"; // played by the server on a Google Cast or AirPlay device
}

interface TranscodeInfo {
  job_id: string;
  state: "starting" | "running" | "idle" | "finished" | "failed";
  video: "copy" | "transcode" | "none";
  audio: "copy" | "transcode" | "none";
  video_in: string | null;      // "HEVC 3840×2160 Dolby Vision P8.1", "… Dolby Vision P7 FEL", "… HDR10+"
  video_out: string | null;     // "H.264 1920×1080"; "HEVC 3840×2160 HDR10" when HDR is kept
  audio_in: string | null;      // "EAC3 5.1"
  audio_out: string | null;     // "AAC 2.0"
  encoder: string | null;       // "h264_nvenc", "libx264"
  preset: string | null;        // the software encoder's current preset (the automatic one changes)
  decoder: string | null;       // "cuda", "vulkan", "cpu", …
  pipeline: string | null;      // "gpu" (zero-copy), "hybrid", "cpu" or "copy"
  tonemap: string | null;       // "libplacebo" | "opencl" | "tonemap_lut", "tonemapx" or "zscale" (the
                                // CPU's) | "tonemap_cuda" | "tonemap_videotoolbox" | "vpp_qsv" (Quick
                                // Sync's scaler, VAAPI's on Linux)
                                // when HDR/DV is tone-mapped to SDR
  tonemap_quality: string | null; // libplacebo's quality now: "high" | "balanced" | "fast" (it follows the GPU's load)
  dolby_vision: string | null;  // remuxes: "kept" (named in master.m3u8), "converted to 8.1" (profile 7)
  hdr10plus_stripped: boolean;  // the remux leaves out HDR10+ (Dolby Vision + HDR10+ streams)
  subtitle_burn: boolean;
  speed: number | null;         // FFmpeg speed multiplier (2.5 = 2.5× real time)
  fps: number | null;
  transcoded_ms: number;        // how far FFmpeg got (absolute media position)
  segments_ready: number;
  segments_total: number;
  bitrate_out: number | null;   // what a conversion aims for, video and audio together (bits per second);
                                // null for copied video
  last_error: string | null;    // FFmpeg's words (they name the file): "the conversion failed" but for administrators
  rendition: number;            // a stream in several sizes: the one the player takes now (0 = the largest)
  variants: number;             // how many smaller sizes it has (0: one size)
}

type ServerEvent =
  | { type: "scan_started"; library_id: Id }
  | { type: "scan_progress"; library_id: Id; phase: ScanStatus["phase"]; processed: number; total: number }
  | { type: "scan_finished"; library_id: Id; added: number; updated: number; removed: number }
  | { type: "library_changed"; library_id: Id }      // items or metadata changed: refetch
  | { type: "libraries_changed" }                    // a library created, updated or deleted, or the order
                                                     // changed. To one user's streams only: their own order,
                                                     // or what they may see (is_admin, all_libraries,
                                                     // library_ids, max_age changed)
  | { type: "sessions_changed" }                     // a session of the user's started, ended or changed (their
                                                     // streams, and administrators', whose dashboard lists all,
                                                     // and administrators' Pley apps allowed activity)
  | { type: "import_changed" }                       // the Plex import moved on or ended: fetch GET
                                                     // /api/import/plex again (the streams of the
                                                     // administrator who started it, other administrators',
                                                     // and administrators' Pley apps allowed activity)
  | { type: "watchlist_changed" }                    // the user's My List changed (their streams only)
  | { type: "user_state_changed"; item_ids: Id[]; children: boolean } // their watch state (their streams only)
  | { type: "session_stopped"; session_id: string; message: string | null; by_admin: boolean } // theirs only
  | { type: "player_command"; session_id: string; command: Control; position_ms: number | null;
      offset_ms: number | null; stream_index: number | null; quality: string | null; volume?: number }
                                                     // the user's remote sent this command to their player of
                                                     // session_id (theirs only): see Remote control
  | { type: "cast"; receiver_id: string; item_id: Id | null; playlist_id: Id | null; channel_id: Id | null;
      start_ms: number | null; shuffle: boolean; audio_index: number | null; subtitle_index: number | null;
      from: string | null; profile_id?: Id; switch_ticket?: string }
                                                     // the user's remote sent their device of receiver_id this to
                                                     // play (theirs only); with profile_id and switch_ticket,
                                                     // another profile of the household did: see Casting
  | { type: "live_channels_changed" }                // Live TV's sources, channels or guide changed: refetch
  | { type: "live_tuners_changed" }                  // a channel was tuned or let go, or its viewers changed
  | { type: "live_taken_over"; session_id: string; channel_id: Id; message: string; reason?: "recording" }
                                                     // someone took the connection of a channel watched in this
                                                     // Live TV session (theirs only): see Live TV, "Taken over"
  | { type: "live_recordings_changed" }              // the user's recordings or series changed (theirs, and
                                                     // administrators'): refetch (Live TV, Recordings)
  | { type: "requests_changed"; request_id: Id | null; kind: TitleKind | null; tmdb_id: number | null }
                                                     // a request changed; all three null: many did (Request events)
  | { type: "request_available"; request_id: Id; title: string; kind: TitleKind; tmdb_id: number;
      item_id: Id | null; poster_url: string | null; seasons: number[] | null; complete: boolean }
                                                     // ready, or more of a show's seasons are (`seasons`: those);
                                                     // item_id: where this account may open it
  | { type: "request_decided"; request_id: Id; title: string; kind: TitleKind; tmdb_id: number;
      status: "approved" | "declined"; reason: string | null } // reason: declined, to its maker only
  | { type: "request_created"; request_id: Id; title: string; kind: TitleKind; tmdb_id: number;
      seasons: number[] | null; requested_by: RequestUser; status: "pending" | "approved" } // to managers
  | { type: "request_failed"; request_id: Id; title: string; kind: TitleKind; reason: string;
      retry_at: null }                               // to managers: it waits for one
  | { type: "requests_settings_changed" };           // fetch the request summary again: requests were turned on or
                                                     // off, their limits or the TMDB key changed (every stream, apps'
                                                     // included), or one account's request_access, role, age limit
                                                     // or libraries did (its streams only)
```

## Live TV

IPTV channels and their guide, watched through the server. The server holds
the connections to the provider: a channel watched on several devices
takes one connection, read once and given to every player of it. A source's
`max_connections` is how many channels it may pull at once; a channel
nobody watches any more is let go 20 s after the last viewer left (at once
when another channel needs the connection).

**Who may watch.** Administrators always (their apps too). Others as
`LiveSettings` says: `access` is `everyone`, `home` (accounts in the
household) or `admins`; profiles with an age limit only with `age_limited`;
`allowed_users` and `denied_users` override both. Every route below but
`GET /api/live` answers `403` to an account Live TV isn't open to. Taking
Live TV from an account, disabling it or deleting it
[stops](#stopping-a-stream) what it is watching. A `stream.ts` ends within
30 seconds of its reader being signed out.

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/live` | `library` | `{ available, allowed, channels, sources, recent: Id[], can_record, has_recordings, why_not_record }`: whether to show Live TV (`allowed`: open to this account; `available`: and it has channels), the channel count, the sources set up (administrators; else 0), the 12 channels watched last, newest first, `can_record`: recording is on and this account may record, `has_recordings`: this account sees recordings, recording on or not, and `why_not_record`: why it can't, to say so: `off` (recording is turned off; administrators alone are told) or `not_allowed` (recording isn't open to this account), else null ([Recordings](#recordings)) |
| GET | `/api/live/channels` | `library` | `LiveChannel[]`, the shown channels by number, each with what's on now and next |
| GET | `/api/live/groups` | `library` | `{ total, favorites, recent, groups: LiveGroup[] }`: the groups in the order they first come in the lineup (a source with `sort_groups` has its own A to Z, in the places they take), and how many channels in all, marked and watched lately |
| GET | `/api/live/browse` | `library` | `?category=all\|favorites\|recent\|group&group=&q=&offset=&limit=&around=` → `{ total, offset, channels: LiveChannel[] }`: a page (100 by default, 500 at most) of a category's channels matching `q` as search finds them (by name, slips too, a number's beginning, or the title of what's on), the closest first as in search (`recent` keeps the order they were watched); `around` gives the page with that channel in it |
| GET | `/api/live/channels/{id}` | `library` | `LiveChannel` |
| GET | `/api/live/channels/{id}/logo` | `library` | the logo, kept a week at a time (no larger than 1 MB and 400 px; one drawn dark on a see-through background is made light, for dark screens); `?w=` resizes it, a see-through one staying see-through |
| GET | `/api/live/channels/{id}/programs/{start}/image` | `library` | a program's picture; `?w=` resizes it |
| GET | `/api/live/guide` | `library` | `?from=&to=&ids=` (unix seconds; default half an hour ago to six hours on, two days at most; `ids`: the channels wanted, with commas between, else every one) → `{ from, to, programs: { [channel_id]: LiveProgram[] } }` |
| PUT | `/api/live/channels/{id}/favorite` | `play` | `204` |
| DELETE | `/api/live/channels/{id}/favorite` | `play` | `204` |
| POST | `/api/live/channels/{id}/watch` | `play` | optional `{ client_id?, keyed_urls?, take_over?, controls?, device_name?, device_kind? }` → `{ session_id, url, kind: "hls", channel: LiveChannel }`: `url` is the channel's live HLS playlist; with `keyed_urls`, an address carrying a key of its own ([Keyed URLs](#keyed-urls)); `take_over`: see Watching, below; `controls`, `device_name` and `device_kind` as a play request's ([Remote control](#remote-control)) |
| GET | `/api/live/channels/{id}/stream.ts` | `play` | `?client_id=&take_over=&device_kind=`: the channel's MPEG-TS (`video/mp2t`) as the provider sends it (one served as HLS: its segments as one stream, see Channels served as HLS, below), for as long as it is read (VLC, Kodi, TVs that read MPEG-TS). `take_over` counts only with a token: over plain HTTP, a GET the browser's cookie signs in may be another site's link (Pley's page uses `POST …/watch`). A reader that watches by itself obeys no remote and is named from its User-Agent; `device_kind` says what it plays on ([Remote control](#remote-control)) |
| GET | `/api/live/sessions/{session}/plan` | `play` | `SessionPlan \| null`: what the channel is and what the transcoder makes of it, waited for up to 3 s; `null` when not known in time. A player that reads MPEG-TS plays from `stream.ts` (with a client id of its own) a channel whose video and audio are copied, or one it decodes as the provider sends it (Direct Play, below). Asked again, it answers at once, with the provider's bitrate as it is now, for a player's details |
| POST | `/api/live/sessions/{session}/smaller` | `play` | `{ smaller }`: the session's player can't show the channel's picture as big as it is made (a browser that can't decode 4K H.264). `true`: its playlist, read again, has a picture of at most 1080 lines from now, made for it alone (others watching keep theirs; its segments' addresses carry `?job=`, so a browser's cache can't mix the two), and its `plan` says so; `false`: its picture is no bigger already, or the channel isn't known to be bigger |
| GET | `/api/live/sessions/{session}/{file}` | `play` | `index.m3u8` or a segment of a watching session; `410 session_stopped` once the session is over, with why as `message` |
| GET | `/api/live/media/{key}/{file}` | `public` (the key) | the same, for a session watched with `keyed_urls` |
| DELETE | `/api/live/sessions/{session}` | `play` | `204`: stops watching; `404` when not yours (administrators: any) or already gone |
| GET | `/api/live/settings` | `admin` | `LiveSettings` |
| PUT | `/api/live/settings` | `admin` | `LiveSettings` → `LiveSettings`; `400` outside the ranges below; `409 recordings_folder` when recording is on and recordings can't be written in a recordings folder newly chosen (checked as below; one not there yet is made) |
| POST | `/api/live/settings/recordings/check` | `admin` | `{ path? }` → `FolderCheck`: whether recordings can be written in `path` (4,096 bytes at most), or, without it or empty, in Pley's own recordings folder, whose path it gives ([Recordings](#recordings)) |
| GET | `/api/live/sources` | `admin` | `LiveSource[]` |
| POST | `/api/live/sources` | `admin` | `LiveSourceInput` → `201 LiveSource`; its channels and guide are read in the background |
| POST | `/api/live/sources/test` | `admin` | `LiveSourceInput & { source_id? }` → `{ channels, groups, guide_url, account, device }` without saving (`account` and `device` as in `LiveSource`, else `null`); `source_id` lends a saved source's password |
| PUT | `/api/live/sources/{id}` | `admin` | `LiveSourceInput` → `LiveSource`; no `password` keeps the saved one. Its channels, listed at new addresses (a new password or domain), stay the ones they were, by their name, guide id and group: ids, favorites, what administrators set and recordings |
| DELETE | `/api/live/sources/{id}` | `admin` | `204`, with its channels |
| POST | `/api/live/sources/{id}/refresh` | `admin` | `202`: reads its channels and guide again now, or after a read under way |
| GET | `/api/live/lineup` | `admin` | `?source_id=` → `LiveLineupChannel[]`, hidden ones too |
| PATCH | `/api/live/lineup` | `admin` | `{ ids?: Id[], groups?: string[], filter?: { source_id?, group?, state?, q? }, hidden?, name?, number?, guide_id? }` → `204`: those channels, every one of `groups` and every one `filter` keeps; `""` gives back the source's own value; 20,000 ids and 5,000 groups at most. `guide_id` is a channel of the source's guide, or the `http(s)` address of an XMLTV guide of the channel's own (at most 2,048 characters), read with the source's, once however many channels name it, 500 a source at most: the channel named after `#` (`…/epg-us.xml.gz#DisneyChannel.us`, percent-encoded or not), else its only channel, else the one of the channel's id or name. Channels given the same address are one channel: when they would find different channels of the guide, none gets its programs, and the source's `guide_error` says to name each after `#`. A guide that can't be read, the source's own too, keeps the programs it had and is named in `guide_error`; the others are read all the same. |
| GET | `/api/live/lineup/page` | `admin` | `?source_id=&group=&state=all\|shown\|hidden\|no-guide\|offline&q=&offset=&limit=` → `{ total, hidden, offset, channels: LiveLineupChannel[] }`: a page of the lineup, filtered |
| GET | `/api/live/lineup/groups` | `admin` | `(LiveGroup & { hidden, offline })[]`: every group, hidden and offline channels counted |
| GET | `/api/live/tuners` | `admin` | `LiveTuner[]`: the channels being pulled and who watches them |
| DELETE | `/api/live/tuners/{channel}` | `admin` | `204`: stops pulling the channel, for everyone watching it, and the recordings of it ([Recordings](#recordings)) |
| GET | `/api/live/recordings` | `play` | `?state=scheduled\|recording\|done\|failed\|deleted\|missing` → `LiveRecording[]`: those the asker sees: theirs, and those done that others own as `recordings_seen_by` shares them (administrators: everyone's, and those nobody owns any more; a profile with an age limit: its own alone), but for those someone deleted (`removed`), which only `state=deleted` lists; those to come first by start, then the rest newest first, 1,000 at most |
| GET | `/api/live/recordings/space` | `admin` | `{ used_bytes, recordings, max_bytes, could_take_bytes, min_free_auto, min_free_bytes, keep_days, make_room, folders: { path, free_bytes, total_bytes, min_free_bytes, found, on_data_disk }[] }`: what recordings done and under way take, the most they may (`null`: Automatic), what they could take now when that's automatic (what they take, and each disk's free space beyond what it keeps, each disk once; `null`: a disk doesn't say), whether free space is automatic, what a disk of no known size keeps free, and the space on each disk recordings go to now, with what it keeps free (`null`: the disk doesn't say), whether the folder is there (`found: false`: its disk is away, and recordings fail `no_folder`), and whether it's on the data folder's disk (where Automatic takes at most half of what is free there and what recordings take there already) |
| PUT | `/api/live/recordings/{id}` | `play` | `{ keep }` → `LiveRecording`: an owner keeps it, or stops keeping it; someone who may record and sees a recording done keeps it to own it too; an administrator who doesn't own it stops it being kept, for everyone (`403 not_yours` otherwise) |
| POST | `/api/live/recordings` | `play` | `{ channel_id, start?, now?, padding_before?, padding_after? }` → `201 LiveRecording`: records the guide's program on the channel starting at `start`, or on now with `now: true`; see Recordings |
| DELETE | `/api/live/recordings/{id}` | `play` | `?state=` → `204`: the asker lets go of it: one to come is canceled, and one under way stopped, once no owner is left; one done is deleted, its file too, once its last owner lets go; one failed, deleted or missing leaves the asker's list (everyone's, once no owner is left). An administrator who doesn't own it does so for everyone. `403 not_yours` for one the asker sees but doesn't own; `409 not_deleted` when its file can't be deleted; `409 state_changed`, nothing done, when it isn't in the `state` given any more: one asked to stop that is done meanwhile isn't deleted ([Recordings](#recordings)) |
| GET | `/api/live/rules` | `play` | `LiveRecordingRule[]`: the asker's series |
| POST | `/api/live/rules` | `play` | `{ title, channel_id?, new_only?, padding_before?, padding_after?, keep_latest? }` → `201 LiveRecordingRule`: records every airing titled so (on that channel only, with `channel_id`); the asker's series of that title and channel is changed instead when there is one |
| PUT | `/api/live/rules/{id}` | `play` | `{ new_only?, padding_before?, padding_after?, keep_latest? }` → `LiveRecordingRule`; its recordings to come follow ([Recordings](#recordings)) |
| DELETE | `/api/live/rules/{id}` | `play` | `204`: its recordings to come are canceled; one under way goes on |

```ts
interface LiveChannel {
  id: Id; source_id: Id; name: string; number: string | null; group: string;
  source_uid: string;                  // the source's short id
  logo: string | null;                 // the logo's address on this server
  favorite: boolean; has_guide: boolean;
  now: LiveProgram | null; next: LiveProgram | null;
}
interface LiveGroup {
  name: string;
  region: string | null;               // "UK" of "UK| Sport", "[UK] Sport", "UK: Sport"
  label: string;                       // the name without its region: "Sport"
  count: number;
}
interface LiveProgram {
  channel_id: Id; start: number; stop: number; title: string;
  subtitle: string | null; description: string | null; categories: string[];
  image: string | null; season: number | null; episode: number | null;
  is_new: boolean; is_live: boolean; rating: string | null;
  recording: "scheduled" | "recording" | "waiting" | "conflict" | null; // the asker's recording of it; waiting: under way, but with no connection yet
  series_rule: boolean;                // one of the asker's series records its title on this channel
}
interface LiveRecording {
  id: Id; channel_id: Id | null; channel_name: string; // channel_id: null once the channel is gone
  title: string; subtitle: string | null; description: string | null; categories: string[];
  season: number | null; episode: number | null;
  start: number; stop: number;          // the program's, as the guide had it
  padding_before: number; padding_after: number; // seconds recorded before and after it
  state: "scheduled" | "recording" | "done" | "failed"
       | "deleted" | "missing";        // deleted: its file is gone (reason says why); missing: its file isn't where it was
  reason: "no_tuner" | "channel_gone" | "disk_full" | "over_limit" | "write_failed"
        | "no_folder"                  // its folder isn't there (a disk away, a share not mounted)
        | "not_moved"                  // failed for now: recorded, but not yet moved into the recordings folder
        | "interrupted" | "stopped" | "recording_off" // why it failed, or was cut short (done)
        | "expired" | "made_room" | "removed" | "series_kept" | null; // why it was deleted
  conflict: boolean;                   // the connections are taken by recordings before it
  waiting: boolean;                    // under way, but refused a connection: it waits for one (Connections, in Recordings)
  bytes: number;                       // its file's size, once done
  item_id: Id | null;                  // its item once done: it plays through /api/items/{id} and /api/playback;
                                       // /api/items/{id}/images/thumb is the guide's picture of it, or a frame of it
  position_ms: number; watched: boolean; // where the asker stopped watching it, and whether they watched it
  duration_ms: number | null;          // how long it plays, once done
  mine: boolean;                       // the asker owns it: asked for it, or keeps it
  series: boolean;                     // one of the asker's series did
  keep: boolean;                       // the asker keeps it: it isn't deleted for its age or for room
  expires_at: number | null;           // when it is deleted for its age, unless someone keeps it
  film: boolean;                       // the guide names it a film
  group: string;                       // recordings of one show share it (its title, folded)
  owners?: { user_id: Id; username: string; series: boolean; keep: boolean }[]; // administrators only
}
interface FolderCheck {
  path: string; exists: boolean;
  will_create: boolean;                // not there yet: made when saved
  writable: boolean;
  free_bytes: number | null; total_bytes: number | null;
  in_data_folder: boolean;             // in Pley's data folder: backups of it take recordings too
  problem: "not_absolute" | "too_long" | "missing" | "not_a_folder" | "system_folder" | "in_data_folder"
         | "not_mounted" | "library_folder" | "read_only" | "denied" | "no_space" | "write_failed" | null;
  hint: "docker" | "unraid" | "systemd" | "synology" | "windows" | null; // how the server runs, for a problem its setup decides
}
interface LiveRecordingRule {
  id: Id; title: string;
  channel_id: Id | null; channel_name: string | null; // null: every channel
  new_only: boolean /* true */;        // only airings the guide marks new, where it marks any
  padding_before: number; padding_after: number; // 0-3600 s; the settings' when not given
  keep_latest: number /* 0 */;         // its latest recordings done kept, 1-100; 0: all of them
  scheduled: number;                   // its recordings to come
}
interface LiveSourceInput {
  name: string; kind: "m3u" | "xtream" | "hdhomerun";
  url: string;                         // the playlist (m3u), the Xtream server, or the HDHomeRun's name or IP address on the network (hdhomerun.local, 192.168.1.20: http, no path)
  username?: string; password?: string; // Xtream
  guide_url?: string;                  // XMLTV: a web address, or a file on this computer (/…, file://…), not a share; empty: the playlist's own (an http(s) address), Xtream's, or SiliconDust's for an HDHomeRun
  user_agent?: string; max_connections?: number /* 1 */; enabled?: boolean /* true */; // an HDHomeRun's: its tuners, whatever is sent
  sort_groups?: boolean /* false */;  // its groups listed A to Z, by every app, not in the provider's order
  failover?: boolean /* false */;     // its channels play on another source with it too, when its connections are all in use (Watching, below)
}
interface LiveSource extends Omit<LiveSourceInput, "password"> {
  id: Id; uid: string;                 // uid: its short id, as in LiveChannel.source_uid
  password_set: boolean; created_at: number;
  channels_at: number | null; channels_error: string | null;
  guide_at: number | null; guide_error: string | null;
  account: { status: string;           // Xtream: "Active", "Expired", "Banned", "Disabled"
             expires_at: number | null; max_connections: number | null;
             active_connections: number | null; trial: boolean } | null;
  device: { id: string; name: string; model: string; tuners: number } | null; // an HDHomeRun's, as it says
  channel_count: number; hidden_count: number; // every channel it lists, hidden ones too, and those hidden
  guided_count: number;                // its channels not hidden with programs now or ahead
  connections_in_use: number; refreshing: boolean;
}
interface LiveSettings {                // defaults in /* */
  access: "everyone" | "home" | "admins"; /* "everyone" */
  allowed_users: Id[];                 // may watch whatever `access` says
  denied_users: Id[];                  // may not (administrators always may)
  age_limited: boolean;                // /* false */ profiles with an age limit see Live TV too
  deinterlace: boolean;                // /* true */ interlaced channels are made progressive
  max_height: number | null;           // /* null */ transcoded channels at most this many lines, 240-2160
  timeshift_minutes: number;           // /* 5 */ how much of a channel its HLS stream keeps behind live, 1-60. Pley's apps don't pause or rewind a channel, and Settings doesn't show it
  refresh_hours: number;               // /* 24 */ channels and guide read again this often, 1-168
  guide_days: number;                  // /* 7 */ days of guide kept ahead, 1-14
  hide_offline: boolean;               // /* true */ channels that don't play, and divider rows, left out
  recording: "everyone" | "home" | "admins"; /* "admins" */ // who may record, of those who may watch (administrators always)
  recording_enabled: boolean;          // /* false */ recording is on (a beta)
  recordings_folder: string | null;    // /* null */ where recordings go, an absolute path; null: Pley's own (Recordings)
  recordings_seen_by: "owners" | "home" | "everyone"; /* "home" */ // who sees recordings done that others own, of those who watch Live TV
  recordings_padding_before: number;   // /* 60 */ seconds recorded before a program unless whoever records it says otherwise, 0-3600
  recordings_padding_after: number;    // /* 180 */ and after it, 0-3600
  recordings_min_free_auto: boolean;   // /* true */ what a recording leaves free on its disk is 5 % of the disk, between 10 and 100 GB (10 when the disk doesn't say its size)
  recordings_min_free_gb: number;      // /* 10 */ otherwise, a recording doesn't start, and stops, with less free on its disk, 0-100000 (Recordings)
  recordings_max_gb: number;           // /* 0 */ the most recordings take, 0-1000000; 0: Automatic, as much as the disk has beyond what it keeps free; on the data folder's disk, at most half of what is free and what recordings take there already (GB here are 1,024³ bytes, as apps show sizes)
  recordings_keep_days: number;        // /* 0 */ recordings nobody keeps are deleted this many days after, 0-3650; 0: never
  recordings_make_room: boolean;       // /* false */ when space runs short, recordings every owner watched are deleted first, then the oldest nobody keeps
}
interface LiveLineupChannel {          // a channel as administrators see it
  id: Id; source_id: Id; source_name: string;
  name: string; number: string | null; group: string; logo: string | null;
  guide_id: string;                    // the guide channel it uses
  hidden: boolean; has_guide: boolean;
  source_number: string | null; source_guide_id: string; // as the source has them
  matched_guide_id: string | null;     // when the guide has no programs under source_guide_id: the same id written otherwise (case, dots, dashes), else the guide channel of its name (its region kept, before the name or in brackets such as (UK); a name with its bracketed words, such as BBC One (Scotland) for BBC One Scotland, taken before one without them; quality words such as HD or 1080p, bracketed tags other than a feed such as (East) or (+1), and accents left out; guide channels alike only without their bracketed words, such as ITV (London) and ITV (Granada), are a guess, unless one has none but a quality or a stream's [Backup] or (VIP)), one with programs first
  custom_name: string | null; custom_number: string | null; custom_guide_id: string | null; // as set
  offline: boolean; offline_since: number | null;
}
interface LivePlan {
  video_codec: string | null;          // the input's: "h264", "mpeg2video", "hevc"…
  width: number | null; height: number | null; frame_rate: number | null;
  interlaced: boolean;
  bit_depth: number | null;            // the input's video: 8, 10, 12
  audio_codec: string | null;          // the input's: "aac", "mp2", "ac3"…
  audio_channels: number | null;
  video: string;                       // "copy", "none", or the encoder: "h264_nvenc", "libx264"…
  audio: "copy" | "aac" | "none";
  out_height: number | null;           // a transcode's lines; null when copied
  video_kbps: number | null;           // a transcode's video bitrate; null when copied
}
interface SessionPlan extends LivePlan {
  deinterlace: boolean;                // LiveSettings.deinterlace
  kbps: number;                        // what the provider sends now, kbit/s
}
interface LiveTuner {                  // a connection in use
  channel_id: Id; channel_name: string; source_id: Id; source_name: string;
  started_at: number;
  connected: boolean;                  // the provider is sending
  error: string | null;
  bytes_in: number; kbps: number;      // what the provider sends
  viewers: { session_id: string; user_id: Id; username: string;
             kind: "hls" | "stream"; started_at: number }[];
  recordings: number;                  // recordings holding it
  idle: boolean;                       // nobody watches or records it: it goes soon
  plan: LivePlan | null;               // what the transcoder makes of it, for HLS viewers
  transcoding: boolean;                // an HLS player asked for it: the transcoder makes it now
}
```

- **Watching.** `POST …/watch` tunes the channel when nobody watches it
  yet. A `client_id` ends what that device watched before, so zapping
  doesn't hold two connections. The same holds for `stream.ts` read
  under one `client_id`, but a read of the same channel opened within
  30 s of another stays with it, each ending with its response: a TV's
  player opens the stream twice as it starts and keeps either. A read
  replaced later ends. When every connection of its source is in
  use (and none is idle), it answers `409` with
  `connections: { channel_id, channel_name, watchers: string[], people, yours, recording, can_take_over }[]`
  besides `code` and `message`. `watchers` names who watches, for
  administrators only; `yours`: only the asker watches it; `recording`: a
  recording holds it. Asking again
  with `take_over` set to a `channel_id` whose `can_take_over` is true (all
  its viewers are the asker, or the asker is an administrator and none of
  them is, and nothing records it) ends that channel's viewers and takes
  its connection. Taking over another's connection otherwise, or one a
  recording holds: `403`. A viewer only joins a
  channel someone already watches; nobody is ended for it.
- **The same channel on other sources.** When the channel's source and
  others have `failover`, the channels of those others with the same
  guide channel (the one set by hand, else the one matched, else the
  source's `tvg-id`), hidden ones too but not offline ones, are the same
  channel: a tuner already pulling any of them is joined, else the first
  with a connection free is tuned, the asked one first. Only when all are
  full does the `409` above come, with the asked channel's source's
  connections, and `take_over` takes one of those. A connection lists the
  copy it pulls (its `channel_id` and name); the viewer is still the
  asked channel's, in `/api/sessions` and `live_taken_over`, and ends
  when that channel is hidden. Feeds a provider gives one `tvg-id`
  (East and West, +1) count as one channel unless given guide channels
  of their own.
- **Taken over.** Each viewer ended by a take-over gets
  `live_taken_over` (`session_id`, `channel_id`, `message`) on their event
  streams at once, in their language, and its session answers `410` with the same `message`
  after it, at its keyed address too (the server remembers up to 500
  sessions ended so or [stopped](#stopping-a-stream), until it
  restarts). Every player of that channel on the account stops (a player
  reading `stream.ts` knows no session, so players go by `channel_id`;
  one viewer's HLS and stream sessions each send one)
  and shows the message until it is dismissed, even after the app goes
  to the background and back; it doesn't tune again by itself. The message
  says who took the connection and for which channel only to the taker's
  own devices ("Watching moved to News on another device.") and to an
  account in the home, as it is at the take-over, when the taker is in it
  too ("Sam is watching News now, on the connection this channel used.").
  Anyone else is told only that the connection was needed ("Someone else
  needed this channel's connection to watch another channel."). A
  recording that takes a connection ([Recordings](#recordings)) tells its
  viewers "A recording needed this channel's connection." with `reason:
  "recording"`, by which an app can word it itself. Where a source's
  connections are counted, the next stream opens once the one before it is
  closed (2 s later at most), so a provider that allows one never sees two.
- **The stream.** H.264 is sent as it is; other video, and interlaced
  video while `deinterlace` is on, is made H.264 by the transcoder; audio
  that isn't AAC is made AAC stereo. Every player of a channel reads the
  same HLS stream, made once, and only once a player asks for its
  playlist: the plan alone starts nothing.
- **Channels served as HLS.** The provider's variant with the most bits is
  read, with its default audio track put in when the provider keeps it
  apart. Segments may be MPEG-TS or fragmented MP4 (`#EXT-X-MAP`); the
  server repackages the latter as MPEG-TS, converting nothing, so players,
  the transcoder and recordings get the same kind of stream either way.
  That takes H.264 and HEVC, and AAC, AC-3 and E-AC-3; a variant in these
  goes before one with more bits. Without one, other sound (Opus, FLAC) is
  left out, and a channel in other video (AV1, VP9) doesn't play. Neither
  does an encrypted one. Its tuner's `error` says why.
- **Direct Play.** A player that reads MPEG-TS plays the channel from
  `stream.ts` when it decodes what the provider sends: the plan's video
  (`video_codec`, at its `bit_depth` and size) and sound (`audio_codec`),
  or either alone. An HEVC channel on a device that plays HEVC takes no
  transcode. While the server deinterlaces (`deinterlace`), interlaced
  video goes to the transcoder unless copied, and so does anything else
  the device doesn't decode. Players show which it is in their Playback
  details: Direct play from `stream.ts`, Direct stream for copied HLS,
  else Transcoding.
- **Leaving.** An HLS viewer that asked for nothing for 45 s has left,
  unless its device reads the channel's `stream.ts` for it instead (as
  `<client_id>-stream`): it stays while that is read.
  `DELETE /api/live/sessions/{session}` says so at once.
- **Large lineups.** Providers list tens of thousands of channels in
  hundreds of groups. Apps list them by group (`groups`), a page at a
  time (`browse`), and ask the guide for the channels in view (`ids`);
  `GET /api/live/channels` and a guide without `ids` give every channel,
  which is fine for a few hundred.
- **Offline channels.** A channel the provider gives nothing for, however
  often it is asked (no answer, a 404, no data; not a refusal of the
  account), is offline until it plays again; so is a provider's divider
  row ("##### UK #####"). While `hide_offline` is on they are left out of
  every list, the guide and the counts, but can still be watched by id.
  Offline channels are tried again in the background every six hours,
  one at a time, while nothing of their source is being watched. The
  lineup says `offline` and `offline_since` for each channel.
- **Hidden channels** are nobody's to watch, administrators' included,
  until shown again. Names, numbers and guide channels set in the lineup
  stay when the source is read again.
- **Guide channels set by hand.** A guide read keeps the programs of the
  guide channels the source's channels take as it reads, by guide channel
  or, when the guide lacks theirs, by name. A channel given a guide channel
  with no programs in the lineup, or renamed while its name decides its
  guide channel, has the source's guide read again in the background; a
  read under way is followed by one more when it had already listed the
  channels.

### Recordings

Live TV records programs from the guide, as a DVR does, into a folder of
its own. Recordings belong to Live TV, not to the libraries: they're
listed in Live TV's Recordings (`GET /api/live/recordings`) and play
from there. Recording is a beta, off until an administrator turns it on
(`recording_enabled`): while it's off, asking to record or to add or
change a series answers `403 recording_off`, nothing is planned or
started, and recordings under way stop (`recording_off`) with what they
had. Recordings already made stay, listed and played as before.

- **The recordings folder.** Recordings go in Pley's own folder,
  `recordings` in the data folder (`recordings_dir` in `pley.toml`,
  `--recordings-dir` or `PLEY_RECORDINGS_DIR` put it elsewhere), or in
  `recordings_folder` when an administrator chooses one. Where recordings
  would go is checked when it changes, and by
  `POST /api/live/settings/recordings/check`. A path that isn't absolute
  or is over 1,024 bytes, a system folder or a file system's root, Pley's
  data folder or transcoder folder (or one inside or above either, told
  by the file's identity, so a link doesn't hide it; Pley's own
  recordings folder aside), a folder in a container that isn't on a
  mount (one in Pley's data folder is), and a folder inside or above a
  library's folder
  (`library_folder`) are refused before anything is written. Then a
  small file is written, made safe on disk and deleted in the folder
  recordings use while they record, which goes again if the check made
  it. A folder not there yet is made when saved, when its parent takes
  files. `hint` says how the server runs (Docker, Unraid, systemd,
  Synology, Windows) when it can't write there. A library's folders
  can't be inside or above the recordings folder either
  (`409 recordings_folder`), so no recording shows in a library too.
  Changing the folder later doesn't move what was recorded: each
  recording keeps the folder it began in. A recording's path is kept
  relative to the data folder when it's in it, so a data folder moved or
  restored elsewhere keeps its recordings.
- **Playing.** Each recording done is an item of its own, in a library
  no list shows: no library, search, Home row, Continue Watching,
  collection or list, and none of the Plex- and Jellyfin-compatible
  APIs, finds it. Its `item_id` plays it through the item and playback
  routes (`/api/items/{id}`, its progress and watched state, subtitles,
  `/api/playback`, its file's previews), for those who see it, as below;
  everyone else gets `404`. Its place and watched state are in the list.
- **Who may record.** Administrators always; others who may watch, as
  `recording` says (`everyone`, `home` or `admins`, the default). Asking
  to record or to add or change a series answers `403 no_recording_access`
  to anyone else.
- **Who owns a recording.** Recordings are the server's: two people
  asking for the same airing share one recording and one file. Whoever
  asked for a recording, or keeps it, owns it. Owners see it in their
  list; recordings done are seen by others who watch Live TV as
  `recordings_seen_by` says: `owners` (no one else), `home` (the
  default: owners in Home share them with others in Home) or `everyone`.
  Administrators see every recording, with its owners, in Pley's web app;
  in the others, which have an app's token, they see their own and those
  shared with them. A profile with an age limit sees only its own.
- **Keeping.** An owner keeps a recording done
  (`PUT /api/live/recordings/{id}`): it isn't deleted for its age, for its
  series or to make room. Someone who may record keeps a recording they
  see to own it too. An administrator who doesn't own it stops it being
  kept, for everyone.
- **Deleting.** `DELETE /api/live/recordings/{id}` lets go of it. One to
  come is canceled, and one under way stopped, once no owner is left;
  what it recorded stays for its owners. One done is deleted, its file
  too, once its last owner lets go, and an administrator who doesn't own
  it deletes it for everyone; it's off every list, but remembered
  (`state=deleted`, `removed`), so a series doesn't record it again. One
  deleted for its age or for room stays listed for its owners, saying why.
  One that failed, was deleted so or is missing leaves the asker's list
  when they delete it; one that couldn't be moved into the folder
  (`not_moved`) goes with what it recorded. Someone
  who sees a recording without owning it gets `403 not_yours`, and a
  file that couldn't be deleted, or whose folder can't be read (a disk
  away), answers `409 not_deleted`. One something still reads, on
  Windows, is off the lists at once, and its file goes once it's free.
- **Series.** A series records the airings whose title folds to its own
  (letters and digits, case aside), on any channel or one. Each episode is
  recorded once: by the guide's id for it (`dd_progid`), else its season
  and episode, else its subtitle; an airing with none of these is always
  recorded. With `new_only` (the default) only airings the guide marks new
  are; where a source's guide marks none, as many do, each episode is
  recorded once, new or not. An airing the guide moves within two hours
  is followed. An episode that can't be recorded as scheduled any more,
  its channel gone or hidden or another program in its place, is recorded
  at its next airing once the guide has one. A program that ends at
  another time in the guide now is recorded to its new end, one asked for
  alone too (one under way is only made longer), and what the guide says
  of it later (its episode, its subtitle) is said of the recording. An episode
  canceled isn't scheduled again at another time; one that failed, or
  was taken off the list after it failed, is. A series stopped and asked
  for again schedules its airings again. One changed has its recordings to
  come follow: their padding (never less than others who asked for the
  same recording have), and with `new_only` the repeats let go of. With
  `keep_latest`, its owner lets go of its recordings done past the latest
  so many (by airing), except those they keep and those being watched; a
  recording nobody else owns is then deleted (`series_kept`).
- **Padding.** A recording starts `padding_before` seconds before its
  program and ends `padding_after` seconds after it, the settings'
  `recordings_padding_before` and `recordings_padding_after` (60 and 180)
  unless asked otherwise, 12 hours in all at most.
- **Connections.** A recording holds its channel's connection for as long
  as it records (failover copies on other sources count, as for
  watching). Viewers of the same channel share it. To get one, a
  recording takes over a connection only as its owner could (Watching,
  above; an administrator among its owners counts), else it waits and
  tries every 10 s (every second at first, as the one before it may just
  be ending), `waiting` in the list until it has one. Nobody takes a
  recording's connection: a `409`'s connections say `recording: true` and
  `can_take_over: false`, and `take_over` of it answers `403`. Recordings
  beyond a source's connections at the same time, or beyond 8 at once
  (padding aside), are marked `conflict`: one under way never is, one
  asked for alone goes before a series', and of the rest those asked for
  last give way (a series' are as old as the series). A program over
  gives the time left of its padding to one that is on. A hidden
  channel's recordings take no connection. A recording starts only
  once the plan has placed it, so one asked for when every connection is
  taken is a conflict, never a recording waiting. A conflict leaves the
  connections to the recordings placed before it: it starts once there is
  room for it, and fails (`no_tuner`) if there never is.
- **Recording.** What the provider sends is written as it is (MPEG-TS) to
  `.pley-recordings/<id>-<name>.ts` in the recordings folder, the name made for
  it as it starts, so that two servers writing in one folder, or a copy
  restored from a backup, never touch each other's. Only its timestamps change:
  they start near zero and run on where the broadcast's clock jumps or starts
  over, and the program clock is written once more at the end, so that a player
  seeks right and knows how long it is. A connection lost is tuned again (a
  channel that gives nothing leaves it to a copy, when the plan may use one),
  and what comes is added to the same file; such a gap of more than a few
  seconds, data the disk couldn't keep up with, a restart of the server, or a
  start a minute late or more (it waited for a connection, or the server was
  stopped) marks it `interrupted`. When the server restarts during a recording,
  it records the rest into the same file. A program recorded again after it was
  stopped or deleted, while it's still on, is a new recording of what is left.
  Before it starts, and every minute as it records, a recording needs room for
  what it writes in the next five minutes (at its own rate; 8 GB an hour before
  it has one): its disk keeps free what `recordings_min_free_auto` or
  `recordings_min_free_gb` say (`disk_full`), and recordings stay within
  `recordings_max_gb` (`over_limit`). Automatic (`0`) is as much as the disk
  has beyond what it keeps free. On the data folder's disk it is also at most
  half of what is free there and what the recordings on that disk take
  already, so recordings never crowd out Pley's database. A disk that doesn't
  say its free space is written on (within the most recordings take); one that
  fills says `disk_full`, and what was recorded is kept. An administrator
  stopping its connection
  (`DELETE /api/live/tuners/{channel}`), or every owner canceling it, stops it
  (`stopped`); what it had is kept. A recording is held only for owners who may
  record when it starts or tunes again: one whose owners have lost access, or
  were disabled, or whose channel was hidden, doesn't hold a connection
  (`stopped`, `channel_gone`). It ends at its stop by the clock too: a computer
  that slept, or a clock set, doesn't record on.
- **Into the recordings folder.** Done, the file is moved to its name:
  `Show/Season 01/Show - S01E02 - Subtitle.ts`, or
  `Show/Show - 2026-12-20 - Subtitle.ts` (the server's date, its time
  added when the name is taken) without numbers, or
  `Films/Title/Title.ts` for a program the guide calls a movie or a film;
  then it's probed and its previews made. Names from the guide are made
  safe for every file system: no `/ \ : * ? " < > |` or control
  characters, no dot first, Windows' reserved names (`CON`, `COM1`…)
  changed, 120 bytes a folder and 140 the file's name at most (an
  encrypted Synology share takes 143). Folders are made one at a time,
  none through a link, and the file never replaces one there (a name
  taken gets ` (2)`). Where a show's folder can't be written in, the
  file goes into the recordings folder itself. Its path and size are
  kept before it moves, so a stop between finds it there, done (only a
  file of that size), and a move that fails lets the name go. A
  recording whose folder isn't there fails (`no_folder`): Pley doesn't
  make it, lest it write on the disk below a mount. One that still can't
  be moved stays in its work folder, failed (`not_moved`) and counted in
  the space recordings take, and is tried again every 10 minutes.
  Folders and files take the permissions of the folder they're made in,
  whatever the server's umask. A recording that got nothing failed
  (`no_tuner`, `channel_gone`).
- **Making room.** With `recordings_make_room`, a recording short of
  room deletes recordings done to make it: first those every owner has
  watched, then the oldest, five at a time at most before it looks
  again, through 2,000 at most, and no more in all than the room that was
  missing (a disk that keeps snapshots frees nothing); never one someone
  keeps, plays or is recording, and for free space, or Automatic's limit
  on the data folder's disk, only those on the same disk.
- **Expiring.** With `recordings_keep_days`, recordings done are deleted
  that many days after they ended, unless an owner keeps them, twenty
  each time at most, passing over those that can't be deleted now. The
  files are looked over every 10 minutes, and as soon as the settings
  change: a recording whose file is gone from a disk that can be read is
  `missing`, and `done` again when it's back (a folder that can't be
  read, a disk away, changes nothing). A file a recording left in the
  folder it records in is moved to its name; this server's own files
  there that no recording needs any more are deleted after a day, and
  those it can't tell for its own are left.
- **Limits.** 200 recordings to come per account
  (`409 too_many_recordings`) and 2,000 in all
  (`409 too_many_scheduled`); 500 series per account
  (`409 too_many_series`); a series' title has 300 characters at most.
  Canceled, failed and deleted recordings are forgotten 30 days after
  they were, and no sooner than 30 days after they aired, except one not
  yet moved. A recording under way whose owners' accounts are all
  deleted goes on to its end, and one done stays, for administrators,
  until its file is deleted.
- **Only its own file.** Pley deletes only a recording's own file, for
  its last owner, an administrator, its age, its series or room alike:
  below the folder it was written in, a file, of the size it had and
  with the same checksum of its first and last 64 KiB. Anything else in
  its place is left, and the recording is `missing`.

## Users *(admin)*

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/users` | `admin` | `User[]` |
| POST | `/api/users` | `admin` | `{ username, password?, display_name?, is_admin?, managed?, home? (true), all_libraries? (true), library_ids?, max_age?, max_age_system?, birth_month?, show_labels?, hide_labels?, pin?, request_access? }` → `201` `User`; managed profiles need no password and can't be administrators (`400`) |
| PATCH | `/api/users/{id}` | `admin` | `{ password?, display_name?, is_admin?, home?, disabled?, all_libraries?, library_ids?, max_age?, max_age_system?, birth_month?, show_labels?, hide_labels?, pin?, request_access? }` (`null` clears nullable fields; `max_age` and a `birth_month` together are `400`, and a `max_age` stops a limit following a birthday; a list of labels given replaces that list, one left out stays) → `User` |
| DELETE | `/api/users/{id}` | `admin` | `204` (not yourself); their apps end with them, and each of their [requests](#requests) someone follows goes to its earliest follower (the others go with them) |
| GET | `/api/users/{id}/devices` | `admin` | `Device[]` |
| DELETE | `/api/users/{id}/devices` | `admin` | `204`: signs the user out everywhere, apps and compatibility tokens included |
| GET | `/api/users/{id}/apps` | `admin` | `AppGrant[]` ([Signed-in apps](#signed-in-apps)) |
| DELETE | `/api/users/{id}/apps/{grant}` | `admin` | `204`: signs that app out; `404` unless it acts as that user or they allowed it |
| DELETE | `/api/users/{id}/two-step` | `admin` | `204`: turns two-step sign-in off (for someone who lost their phone and recovery codes). While the server requires it, they are signed out everywhere and set it up again at their next sign-in |

`PATCH /api/users/{id}`:

- Pley always keeps one enabled administrator: taking the last one's role
  or disabling the account is `400` ("Pley needs at least one
  administrator"), as is deleting it. It is counted as the change is
  written, so two administrators taking each other's role at once leave
  one of them.
- One's own password and PIN are changed with `PUT /api/auth/password` and
  `PUT /api/me/pin`, which ask for the current password: `400` here, as is
  disabling one's own account. From one of Pley's apps, so are one's own
  `display_name` and `is_admin`, which only the web app changes.
- `max_age` is 0 to 21 (`400` otherwise).
- A new `password` signs the user out on every device (an administrator's
  own device stays) and in every app using the account or allowed by it,
  and ends their tokens for other apps.
- A change to `is_admin`, `all_libraries`, `library_ids` or `max_age` sends
  `libraries_changed` to the user's streams, so their devices fetch what
  they may see again; a change to those or to `request_access`,
  `requests_settings_changed`, so they fetch the request summary again.
- An age limit added to an account whose `request_access` is `"ask"` makes
  it `"off"`, unless the same change sets `request_access`.
- A change is written whole or not at all.

From one of Pley's apps allowed `server`, the routes above answer `403`
on another administrator's account, but for the `GET`s
([What apps see](#scopes)).

## Invitations

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/invites` | `admin` | `Invite[]`: `{ code, created_at, expires_at, uses_left, all_libraries, library_ids, max_age, max_age_system, show_labels, hide_labels, note }` |
| POST | `/api/invites` | `admin` | `{ expires_in_days? (7; 0 = never), uses? (1, at most 1000), all_libraries? (true), library_ids?, max_age?, max_age_system?, show_labels?, hide_labels?, note? (200 characters kept) }` → `201` `Invite`; share `/invite/{code}` |
| DELETE | `/api/invites/{code}` | `admin` | `204` |
| GET | `/api/invites/{code}` | `public` | `{ server_name, expires_at }`; `404` when invalid, used up or expired |
| POST | `/api/invites/{code}/accept` | `public` | `{ username, password, display_name? }` → `{ user, token? }` (as `/api/auth/login`): a new (non-home) account with the invitation's access, signed in; with an age limit, its `request_access` is `"off"`; `404` when the invitation is invalid, used up or expired, `409` for a username taken. While the server requires two-step sign-in, the account is made but not signed in: `401 two_step_setup` with the secret, and the client goes on with `POST /api/auth/login` and its first code |

## System *(admin)*

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/system` | `admin` | `SystemInfo` |
| PUT | `/api/system/transcode-dir` | `admin` | `{ path: string \| null }` → `SystemInfo.transcode_dir` as it now is: the folder for the next start |
| GET | `/api/system/resources?since=` | `admin` | CPU, memory and network use, sampled every 2 s for the last five minutes, and who Pley is sending to |
| GET | `/api/system/library-work` | `admin` | `WatchingHours`: when [library work](#library-work) runs |
| GET | `/api/system/storage` | `admin` | `{ blobs, blob_bytes, media_folders, media_bytes, cache_bytes }` |
| POST | `/api/system/storage/clean` | `admin` | `{ blobs_removed, media_folders_removed, subtitles_removed, bytes_freed, cache_files_removed, cache_bytes_freed }` |
| GET | `/api/system/backups` | `admin` | `{ health: { ok, problem?, checked_at }, backups: { name, path, bytes, created_at }[] }`, newest first (`ok` and `checked_at` `null` until checked) |
| POST | `/api/system/backups` | `admin` | the new backup: a checked `VACUUM INTO` copy; the last 3 are kept |
| GET, POST | `/api/system/diagnostics` | `admin` | `Diagnostics`: what is wrong with the server ([Troubleshooting](#troubleshooting)) |
| GET | `/api/system/plays` | `admin` | `Play[]`: the last 30 plays asked for, newest first |
| GET | `/api/system/logs?level=&q=&before=&limit=` | `admin` | `LogPage`: the server's log, newest first |
| GET | `/api/system/logs/{n}` | `admin` | a log file as it is (`text/plain`): 0 is the one written now, 3 the oldest; `404` for one there isn't |
| PUT | `/api/system/logs/debug` | `admin` | `{ on }` → `{ available, until }`: the debug log for 30 minutes; `503` when the server writes no log file |
| GET | `/api/system/report?log=1` | `admin` | `{ text }`: the server in a page of Markdown, for someone who can help |
| GET | `/api/transcoder` | `admin` | `TranscoderStatus`: the transcoder's live metrics (all jobs, Live TV's channels among them, counters) |
| GET | `/api/settings` | `admin` | `Settings` (never with `opensubtitles_password`, `radarr_api_key` or `sonarr_api_key`) |
| PUT | `/api/settings` | `admin` | partial `Settings` → `Settings` |
| POST | `/api/settings/test` | `admin` | `{ service, api_key?, pin?, username?, password? }` → `{ ok, message, refused, ms }` |
| POST | `/api/settings/arr` | `admin` | `{ service: "radarr" \| "sonarr", url?, api_key? }` → `ArrOptions`: what Radarr or Sonarr offers requests |
| POST | `/api/fs` | `admin` | `{ path? }` → `{ path: string \| null, parent: string \| null, entries: { name, path }[] }`: directories only (`path` left out: roots and drives, with `container`, whether Pley runs in one, and `mounts`, the folders mounted into it, which are among the roots). A POST, as a GET over plain HTTP could be another site's link ([SECURITY.md](../SECURITY.md#sessions)) |
| GET | `/api/network` | `admin` | `Network`: where Pley listens, and could |
| PUT | `/api/network` | `admin` | `{ web, plex, plex_on_web?, jellyfin, jellyfin_on_web?, discovery, bonjour?, bonjour_adapters?, bonjour_host_name? }` → `Network` |
| GET | `/api/network/airplay` | `admin` | `{ device_id, name, paired_by: string \| null, paired_at }[]`: the AirPlay devices the server paired with, by name; `paired_by` is the name of who typed the PIN, while their account exists |
| DELETE | `/api/network/airplay/{device_id}` | `admin` | `204`: forgets a pairing (`404` for none); the device wants a PIN again at the next cast |

- **`transcode-dir`** is saved in the config file for the next start
  (`null`, or the default folder, removes `transcode_dir`). `400` for a
  relative path, a whole drive, the data folder itself, a folder Pley can't
  write in, and when the command line or the environment sets it.
- **`resources`** answers
  `{ available, interval_ms, cpus, memory_total, samples: [{ at, cpu, pley_cpu, memory, pley_memory, net_in, net_out, pley_out }], clients: [{ user, device, address, sent }] }`,
  samples oldest first:
  - `since` (unix ms) keeps only later samples; `at` is unix ms too;
  - `cpu` and `pley_cpu`: shares of all processors' time, 0–100;
  - `memory`: bytes in use on the machine, without what only caches files;
    `pley_memory`: its processes' resident memory; `memory_total`: the
    machine's; `cpus`: its logical processors;
  - `net_in` and `net_out`: bytes a second the machine's hardware network
    adapters received and sent since the sample before (in a container,
    its own adapters, loopback aside); `pley_out`: what Pley sent its
    clients, response bodies on every port (the web app's, Plex's and
    Jellyfin's);
  - `pley_cpu`, `pley_memory`, `net_in` and `net_out` are read with every
    sample for 30 s after someone asks, and for 30 s after one of Pley's
    processes began or ended; otherwise every 10 s, and the samples in
    between take the averages over those 10 s (and Pley's memory at their
    end). A sample still waiting for them isn't answered: it comes with a
    later answer, once they are read;
  - `clients`: who Pley is sending to now, the busiest first (50 at most),
    `sent` in bytes a second over the last 10 seconds. `user` and `device`
    are the account and device a request signed in as ("Chrome on
    Windows"; an app of the compatibility APIs by its token's account and
    the device it names, as Now playing shows it), `null` for what came
    with no sign-in Pley read (the web app's files), which then counts for
    the signed-in client at the same `address` if there is one. An
    account's requests from one address count as one client, named after
    its busiest device that has a name (a TV's app and its player).
    `address` is the client's, through proxies on this computer or
    network. Every field is `null` for the count past 512 clients, which
    they share;
  - "Pley" is the server and every process it started (a managed
    transcoder and its FFmpegs);
  - `available` is false where the system can't be sampled (Windows, Linux
    and macOS can).
- **`storage`**: space used by stored pictures, generated media files and
  the cache ([STORAGE.md](STORAGE.md)). **`clean`** removes what nothing
  uses any more, and old cache files; `subtitles_removed` counts added
  subtitles whose media file is gone.
- **`PUT /api/settings`** answers `400` for a `hwaccel` or `tonemapping`
  that can't work here, when changed from what is saved:
  - VAAPI or Rockchip MPP off Linux, VideoToolbox off macOS, NVENC, Quick
    Sync or AMF on macOS (for a managed transcoder, which runs on Pley's
    system);
  - one the transcoder found no working encoder or tone mapper for
    (`transcoder.accels`, `transcoder.tonemapping`; not checked while it
    isn't running);
  - on any hardware, `"vulkan"` with a `tonemapping` other than `"auto"` or
    `"libplacebo"`, or with `hardware_decoding` off. Its pipeline decodes on Vulkan and tone
    maps with libplacebo; the transcoder encodes everything else in
    software.

  A value saved before stays and saves with the rest; the transcoder does
  without it (software encoding, Automatic's tone mapper). Changing
  `hwaccel` to `"vulkan"` resets a saved incompatible `tonemapping` to
  `"auto"` and turns `hardware_decoding` on; a combination saved before
  stays.
- **`settings/test`** makes one request to `service` (`"tmdb"`, `"tvdb"`,
  `"tvmaze"`, `"musicbrainz"`, `"fanart"` (fanart.tv), `"audiobooks"`
  (Open Library and Audnexus), `"transcoder"` or `"opensubtitles"`) with the
  key and PIN given (not saved), else the saved ones; TheTVDB without a key
  is tested with Pley's. OpenSubtitles: its
  key, or with a `username`, a sign-in of that account (`password` left
  out: the saved one, for the saved username). `message` says what
  happened, for people; `refused` is `true` when the service answered and
  refused the key or account, `false` when it wasn't reached.
- **`settings/arr`** asks Radarr or Sonarr at `url` with `api_key` (not
  saved), else the saved ones, for what [requests](#requests) can be sent
  with. The saved key goes only to the saved address: a new `url` needs its
  `api_key` (`400`). Where it can't be reached or refuses the key, `400`
  with what went wrong in `message`, for people. An error answer without
  Radarr's or Sonarr's own JSON message (`{ message }`, or validation
  errors) is reported by its HTTP status only (`HTTP 502`), as when sending
  requests.
- **`PUT /api/settings`** keeps `radarr_url` and `sonarr_url` as URLs are
  written (`HTTP://Box:7878/` is `http://box:7878`), less a trailing `/`
  (`""` = none): http or https, with a host and no password, not a
  link-local address (`169.254.0.0/16`, `fe80::/10`), else `400`; a name
  is never connected to at a link-local address it resolves to either. A new address needs its `radarr_api_key` or `sonarr_api_key` too
  (`400`: the saved key goes to the saved address only), and `""` forgets
  the key with the address. `requests` on without a TMDB key (turning them
  on, or removing the key while they are), a limit above 1000, and a
  `radarr_minimum_availability` other than those below answer `400`. A
  change to `requests`, `request_limit_movies`, `request_limit_seasons` or
  `tmdb_api_key` sends `requests_settings_changed` to every event stream.
- **`PUT /api/network`** answers once the new listeners listen or have
  tried for a moment (3 s at most). Saved in the config file for the next
  start (`plex_bind` and `jellyfin_bind`: `"web"`, `"off"` or the
  addresses). `400` for addresses Pley can't listen on together (the two
  APIs on one port among them), `plex_on_web` with `plex` addresses too or
  `jellyfin_on_web` with `jellyfin` addresses, more than 32 addresses of a
  kind, and a change to what the command line or the environment sets;
  `503` when the change can't be made. A field left out of the body is off:
  send both APIs' fields.

```ts
interface Network {
  web: string[];          // the web app and API: "127.0.0.1:7539", "192.168.1.10:7539", "0.0.0.0:7539"
  plex: string[];         // the Plex-compatible API on addresses of its own ("0.0.0.0:32400");
                          // [] = on Pley's port (plex_on_web, the default) or off
  plex_on_web: boolean;   // the Plex-compatible API answers its clients on Pley's port;
                          // never with addresses in `plex`
  jellyfin: string[];     // the Jellyfin-compatible API on addresses of its own ("0.0.0.0:8096");
                          // [] = on Pley's port (jellyfin_on_web, the default) or off
  jellyfin_on_web: boolean; // the Jellyfin-compatible API answers its apps on Pley's port;
                          // never with addresses in `jellyfin`
  discovery: boolean;     // answer Pley's apps on the networks (never on loopback addresses)
  bonjour: boolean;       // announce Pley by Bonjour (off when a change leaves it out)
  bonjour_adapters: string[]; // the adapters it is announced on, by name: [] = every one
                          // Pley listens on but 100.64.0.0/10's; 32 at most
  bonjour_host_name: string; // the host name before .local, one DNS label (letters, digits,
                          // hyphens; "Media.local" is kept as "media"): "" = bonjour_host_default
  bonjour_host_default: string; // read only: pley- and the server id's start
  container_network: boolean; // read only: in a container (Docker's or Podman's) with only 172.16.0.0/12
                          // addresses, as on a Docker bridge network, which the apps' search and Bonjour
                          // don't reach from the home network. A guess, so only shown: it turns nothing off
                          // A PUT that leaves out bonjour, bonjour_adapters or
                          // bonjour_host_name sets it to off, [] or "".
  fixed: { web: boolean; plex: boolean; jellyfin: boolean; discovery: boolean; bonjour: boolean }; // set by
                          // --bind/PLEY_BIND, --plex-bind/PLEY_PLEX_BIND,
                          // --jellyfin-bind/PLEY_JELLYFIN_BIND, --no-discovery,
                          // --no-bonjour (or --no-discovery)
  listeners: { kind: "web" | "plex" | "jellyfin" | "discovery"; address: string; error: string | null }[];
                          // error: why not (yet); tried again every 30 s
  adapters: { name: string; description: string | null; up: boolean; addresses: string[]; // IPv4, no loopback
              network: { name: string; kind: "public" | "private" | "domain" } | null }[]; // as Windows knows it
  config_file: string;    // where a change is saved
  windows: boolean;       // Windows Firewall decides which kinds of network reach Pley
}

interface Settings {
  server_name: string;
  language: "" | "en" | "fr" | "es" | "de" | "pl" | "tr" | "zh-CN" | "zh-TW" | "ja" | "ko"; // the server language (see Language); "" = not chosen, English
  date_format: "" | "dmy" | "mdy" | "dmy-dots" | "dmy-slashes" | "mdy-slashes" | "ymd"; // every device's while its own
                                    // is Automatic (GET /api/server's date_format); "" (or "auto") = each device's own
  time_format: "" | "24" | "12";    // the same for the clock
  tmdb_api_key: string;             // "" = movies only from file names and local artwork
  metadata_language: string;        // "en-US" (TMDB and TheTVDB; TVmaze is English). Episodes TMDB hasn't
                                    // translated into it take their summary, and their name for TMDB's
                                    // made-up "Épisode 3", in English
  country: string;                  // "NZ" (ISO 3166-1 alpha-2): whose ratings are read, and the systems
                                    // age limits are chosen from; "" = metadata_language's country ("US" without one)
  tv_metadata: "auto" | "tmdb" | "tvdb" | "tvmaze"; // TV source. "auto" (default): TMDB if it has a key,
                                    // else TheTVDB. TVmaze (no key needed) only when chosen.
                                    // "tmdb" without its key: 400. A new source refetches every show
  tvdb_api_key: string;             // the administrator's own TheTVDB v4 key; "" = Pley's
  tvdb_pin: string;                 // TheTVDB subscriber PIN, sent with either key; a user-supported key needs one
  music_metadata: boolean;          // MusicBrainz + Cover Art Archive for music libraries (default true)
  fanart_api_key: string;           // fanart.tv personal key, for artists' pictures; "" = not set (the
                                    // default: fanart.tv isn't asked). Up to 128 ASCII characters, no
                                    // spaces. A new key looks up again the artists MusicBrainz knows
                                    // that miss a picture or background
  book_metadata: boolean;           // Open Library and Audnexus for audiobook libraries (default true)
  read_nfo: boolean;                // read NFO files next to movies, shows, seasons and episodes (default
                                    // true; see docs/guide/libraries/metadata.md). A change scans every library
  strm_files: boolean;              // movie and TV libraries list and play .strm files (default false; see
                                    // .strm files). A change scans those libraries
  strm_probe: boolean;              // after a scan, find what each .strm file's media is before anyone opens
                                    // it (default false; see .strm files). Of no use while strm_files is off.
                                    // Turned on, the files listed are looked at at once
  hwaccel: "auto" | "none" | "nvenc" | "qsv" | "amf" | "vaapi" | "videotoolbox" | "rkmpp" | "vulkan";
  hardware_decoding: boolean;       // decode on the GPU when possible
  tonemapping: "auto" | "libplacebo" | "opencl" | "zscale" | "none"; // HDR10/HLG/Dolby Vision to SDR;
                                    // "zscale" is the CPU's (tonemap_lut, tonemapx or zimg's)
  transcode_video: boolean;         // transcode video for players that can't play a file's as it is, or
                                    // that ask for a lower quality (default true, but false on a new
                                    // server from the Synology package for ARM). Off: video is only
                                    // copied (see "A server that converts no video")
  max_video_transcodes: number;     // streams that transcode video, at once (1 to 64, default 4): counted
                                    // within max_transcodes and never more than it (one saved above it
                                    // comes down to it; a server from before it has what max_transcodes was)
  max_transcodes: number;           // streams the transcoder makes at once, of every kind (1 to 64,
                                    // default 4)
  transcode_preset: "auto" | "ultrafast" | "superfast" | "veryfast" | "faster" | "fast" | "medium"; // software
                                    // encoding's; "auto" (default) goes by the load
  throttle_transcodes: boolean;     // real time once a 120 s buffer is built; paused 90 s ahead of the player
  transcode_in_memory: boolean;     // keep throttled transcodes' segments in RAM where the transcoder can
                                    // (Linux's /dev/shm, within a budget), else on disk (default true).
                                    // Turning it on where `transcoder.memory.available` is false: 400;
                                    // saved on before, it stays
  scan_interval_minutes: number;    // default 360; 0 disables periodic scans. At most a week: more is kept as 10080
  watch_libraries: boolean;         // pick up file changes automatically, scanning again only the folders they are in
  detect_markers: boolean;          // find intros and credits in the background (default true, but false on
                                    // a new server from the Synology package for ARM)
  introdb: boolean;                 // ask TheIntroDB, after chapters and before any fingerprint work (default false)
  introdb_api_key: string;          // optional: reading needs none, and a key raises the requests from 30 in 10 s and
                                    // 5,000 a day to 120 and 100,000
  seek_previews: boolean;           // make seek-bar thumbnails when an item is first opened (default true,
                                    // but false on a new server from the Synology package for ARM)
  previews_in_background: boolean;  // also for whole libraries after scans (default true)
  library_work: "auto" | "hours" | "idle"; // when those and intro detection run (see Library work; default "auto")
  library_work_from: number;        // hours of the day 0-23, server time, for "hours" (default 1 to 7);
  library_work_to: number;          // past midnight when `to` comes first. Above 23: 400
  library_work_max_cpu: number;     // library work waits while other programs use more of the processors
                                    // (%, 10-100, default 50; 100: never). Outside: 400
  third_party_apps: boolean;        // apps by other publishers may sign in (default false); turning it off
                                    // signs them out. Pley's own apps always may
  require_two_step: boolean;        // every account with a password uses two-step sign-in (default false):
                                    // turning it on signs out everyone without it, who sets it up at their
                                    // next sign-in. Only an administrator who uses it may turn it on (else
                                    // 400), and only while the server can use its secret.key (else 400)
  cast_devices: boolean;            // Google Cast and AirPlay devices are listed and cast to (default false):
                                    // off, the server doesn't look for them ([Casting](#casting))
  proxy_addresses: string[];        // addresses with a port Pley is reached at through a reverse proxy that
                                    // drops the port from `Host` ("https://media.example.com:9999"; see
                                    // Discovery). http or https with a port and no path, one per scheme and
                                    // host, 16 at most; empty strings are dropped. Anything else: 400
  opensubtitles_api_key: string;    // OpenSubtitles.com API key; "" = subtitle search is off. Each server's
                                    // administrator gets one from opensubtitles.com (Consumers)
  opensubtitles_username: string;   // an opensubtitles.com account, for its daily download quota; "" = the
                                    // API key's own (smaller) quota. A new username forgets the saved password
  opensubtitles_password?: string;  // PUT only, never sent back. Left out: the saved one stays; "" = none
  opensubtitles_password_set: boolean; // GET: a password is saved
  // Requests (see Requests):
  requests: boolean;                // people may ask for movies and shows (default false); needs a TMDB key
  request_limit_movies: number;     // requests an account may make in 7 days, 0-1000 (administrators:
  request_limit_seasons: number;    // no limit); 0 (default) = no limit. A show counts its seasons
  radarr_url: string;               // "http://localhost:7878"; "" = no Radarr: movies approved are added by hand
  radarr_api_key?: string;          // PUT only, never sent back. Left out: the saved one stays; "" = none
  radarr_api_key_set: boolean;      // GET: a key is saved
  radarr_quality_profile: number;   // Radarr's id; 0 = not chosen (approving fails until one is)
  radarr_root_folder: string;       // "" = not chosen (approving fails until one is)
  radarr_anime_quality_profile: number; // for anime; 0 = radarr_quality_profile
  radarr_anime_root_folder: string; // for anime; "" = radarr_root_folder
  radarr_minimum_availability: "announced" | "in_cinemas" | "released"; // when Radarr may take a release
                                    // (default "released")
  radarr_search: boolean;           // search as soon as a movie is added (default true)
  sonarr_url: string;               // "http://localhost:8989"; "" = no Sonarr
  sonarr_api_key?: string;          // as radarr_api_key
  sonarr_api_key_set: boolean;
  sonarr_quality_profile: number;
  sonarr_root_folder: string;
  sonarr_language_profile: number;  // Sonarr 3's language profile; 0 = its first (Sonarr 4 has none)
  sonarr_anime_quality_profile: number;
  sonarr_anime_root_folder: string;
  sonarr_season_folders: boolean;   // a folder for each season (default true)
  sonarr_search: boolean;           // search for the seasons asked for as soon as they're added (default true)
}

interface ArrOptions {
  version: string;                  // "5.14.0.9383"
  quality_profiles: { id: number; name: string }[];
  root_folders: { path: string; free_bytes: number | null }[];
  language_profiles: { id: number; name: string }[]; // Sonarr 3 only; [] otherwise
}

interface SystemInfo {
  name: string;
  version: string;
  commit: string;                   // the build's short hash; "unknown" without the repository
  os: string;
  arch: string;
  uptime_secs: number;
  data_dir: string;
  database: { ok: boolean | null; problem?: string; checked_at: Timestamp | null }; // integrity check at start
  secret_key_ok: boolean;           // the server can use its secret.key: without it, authenticator apps can't
                                    // be set up or checked (the log says why)
  tmdb_key: boolean;                // a TMDB key is set; without one, only NFO files give movies a rating,
                                    // and an age limit hides unrated ones
  transcode_dir: {                  // the transcoder's work folder
    in_use: string;
    next: string | null;            // the one the next start uses, when another
    default: string;                // `transcode` in the data folder
    problem: { folder: string; reason: string } | null; // the chosen one couldn't be used at start
    fixed: boolean;                 // set by the command line or the environment
  };
  transcoder: {
    available: boolean;
    managed: boolean;               // started and supervised by Pley (vs. an external URL)
    url: string | null;
    version: string | null;
    commit: string | null;
    license: string | null;         // the transcoder's, as SPDX: "AGPL-3.0-only"
    ffmpeg_version: string | null;
    encoders: string[];             // working video encoders: ["h264_nvenc", "libx264"]
    active_encoder: string | null;  // encoder new transcodes use with the current settings
    hwaccels: string[];             // FFmpeg's decoding hwaccels (`ffmpeg -hwaccels`: built in, not tried)
    accels: ("nvenc" | "qsv" | "amf" | "vaapi" | "videotoolbox" | "rkmpp")[]; // with a working H.264 encoder, best
                                    // first: the first is the one "auto" uses ([] while unavailable)
    hardware_decoding: boolean;     // some video is decoded on a GPU, so the setting changes something
    with_accel: { [hwaccel: string]: {   // what each `hwaccel` choice does here, all nine ({} while unavailable)
      hardware_decoding: boolean;   // some video is decoded on a GPU with it (software encoding gets CUDA's
                                    // decoder where an NVIDIA card encodes, VideoToolbox's on a Mac)
      software: ("h264" | "hevc" | "hdr")[]; // what it leaves to software encoders, where one works
                                    // ("hdr": HEVC Main 10, for transcodes that keep HDR)
      hdr_to_sdr: boolean;          // HDR converted for playback is tone mapped with it, though the
                                    // transcoder could keep it: only software encodes HEVC Main 10,
                                    // a GPU encodes H.264 and a tone mapper works (HDR transcodes);
                                    // not with tone mapping turned off; downloads keep it
      tonemappers: string[] | null; // the tone mappers that work with it, where the transcoder tried them
                                    // (a VAAPI encoder's, whose frames reached it, and zscale);
                                    // null: every one in `tonemapping`
    } };
    tonemapping: string[];          // available tone mappers, by the setting's names: ["libplacebo", "opencl",
                                    // "zscale"] ("zscale": the CPU's, tonemap_lut, tonemapx or zimg's)
    dolby_vision: boolean;          // Dolby Vision profile 5 can be tone-mapped correctly
    chromaprint: boolean;           // audio fingerprints find intros and credits; without, only chapters and TheIntroDB
    throttling: boolean;            // FFmpeg can throttle transcodes (6.1 and newer)
    rockchip_chip_unknown: boolean; // Rockchip's MPP can't read the device tree it tells the chip by (a
                                    // container that hides it): H.264 only, no HEVC, VP9 or AV1
    memory: { available: boolean; reason?: string; path?: string; budget_bytes: number } | null;
                                    // segments can be kept in RAM (`transcode_in_memory`), and at most how
                                    // much; reason: why not ("works on Linux only"); null while unavailable
    max_jobs: number;
    active_jobs: number;
    error: string | null;
  };
  counts: {
    libraries: number; movies: number; shows: number; episodes: number;
    artists: number; albums: number; tracks: number; files: number; users: number;
  };
}

interface TranscoderStatus {
  available: boolean;
  version: string | null;
  uptime_secs: number;
  max_jobs: number;
  running_processes: number;        // FFmpeg processes running now
  hw_processes: number;
  max_hw_jobs: number;
  work_dir_bytes: number;           // disk used by segments
  counters: {
    jobs_created: number; jobs_failed: number; processes_started: number; process_failures: number;
    segments_produced: number; segments_served: number; bytes_served: number;
    probes: number; probe_failures: number; probe_ms_total: number;
    thumbnails: number; subtitle_extractions: number; keyframe_scans: number;
  };
  jobs: {
    id: string;
    label: string | null;
    owner: string | null;
    state: "starting" | "running" | "idle" | "finished" | "failed";
    created_at_ms: number;
    last_access_ms: number;
    info: TranscodeInfo;
    restarts: number;
    served_bytes: number;
    warnings: string[];
  }[];
}
```

### Troubleshooting

Settings → Troubleshooting in the web app. None of it goes to apps, Pley's
own included, and nothing here runs until it is asked for.

- **`diagnostics`** answers
  `{ checked_at, folders_checked, checks: [{ id, status, reason, values, detail }], server }`:
  - `status` is `"error"`, `"warning"`, `"note"` (worth knowing, nothing
    wrong), `"unknown"` (it didn't answer in time, or isn't known yet) or
    `"ok"`; `checks` has the worst first;
  - `id` and `reason` say what was found (`"libraries"` `"offline"`), and
    `values` what it names (`{ library, folder, at }`); `detail` is the
    error itself, in English;
  - `GET` answers what was found within the last 30 seconds and touches no
    library folder, whose drives may sleep: it tells what the last scan
    couldn't reach. `POST` looks again now, into each library folder too
    (`folders_checked`), for 5 seconds at most. A folder that hangs isn't
    asked again until it answers. A look opens the folder itself: what the
    last scan couldn't read within it stays until the next one. What scans
    found is forgotten when Pley restarts, and the libraries are
    `"unknown"` `"unseen"` until one of all of them, or a look;
  - a `"disk"` is the data folder's (`values.place` `"data"`), and the
    transcode folder's (`"transcodes"`) when that is another;
  - a [drive within a library folder](#drives-in-a-library-folder) that the
    last scan of the whole library found away is listed as a library folder
    is, with the library's id (`values.library_id`) when it can be forgotten;
  - `server`: `{ version, commit, os, arch, container, uptime_secs, transcoder_managed, transcoder_version, ffmpeg_version }`.
- **`plays`** are kept in memory only, since Pley started:
  `{ id, at, item_id, title, user, device, device_kind, api, media, method, reasons, encoder, decoder, max_bitrate, answered_ms, failure, after, player_error, speed, transcode_error }`.
  `method` is `null` for one that didn't begin, whose `failure` is
  `{ code, message }` (`"left"`: the player went away before it was
  answered). `after` and `player_error` are the `fallback_reason` and
  `player_error` the player asked again with. `encoder`, `speed` (1 is as
  fast as it plays) and `transcode_error` are its transcode's now, or as
  they were when the play ended; `transcode_error` is `null` for one that
  went on after a failure, and `speed` for a play that ended within 10
  seconds. Music played as it is isn't listed, nor is a file that an app
  of the compatibility APIs reads by its own address, without asking how
  to play it.
- **`logs`** reads the log's files as one:
  `{ entries: [{ at, level, message }], before, restarted, files: [{ index, name, bytes, modified_at }], debug: { available, until } }`:
  - `level` (`error`, `warn`, `info`, `debug`, `trace`) keeps entries that
    serious or more, `q` (200 characters at most) those whose message has
    this text, in any case; `limit` is 100, 200 at most;
  - `before` is where the next page goes on; `null` at the log's start. A
    request reads 10 MB at most, so a page of a rare word can be empty and
    still have a `before`;
  - `restarted` is `true` when what `before` named is gone: the page is the
    newest again;
  - one request reads at a time, and the next waits for it, for 10 seconds
    at most (`503`).
- **`logs/debug`** adds Pley's own debug lines to the log file, not to the
  console, and not the transcoder's; it goes off by itself after 30 minutes
  and when Pley restarts.
- **`report`** has the versions, the checks, the settings that change how
  Pley plays and scans, the graphics hardware, the libraries' kinds and
  sizes, the last plays and, with `log=1`, the log's last warnings and
  errors. All but the log names no title, folder, library, device or
  account. Out of the log go the keys and names the server knows, and
  every address and path; it stays out when the database can't tell what
  those are, and can still name a title
  ([SECURITY.md](../SECURITY.md#the-log-and-reports)).

## Moving from Plex *(admin)*

[Move from Plex](guide/moving-from-plex.md) is for someone moving a server.
The Plex import reads a Plex Media Server through Plex's own API, never its
database, and brings over its libraries, its Home users as profiles with
their restrictions, the titles' labels and dates added, and each person's
watched titles, resume points, ratings and plays. Pley's scan makes the
titles; the import finds which of them each of Plex's is, by its file
(through the folders' mapping, with the same size), then by its TMDB, IMDb
or TheTVDB id (an episode by its show's and its numbers), never by its
title. Music is matched by file only. Movies, shows and episodes found take
Plex's title, year and summary where Pley hasn't fetched its own (or found
none); posters and other artwork come from Pley's own fetch, never from
Plex. None of these routes are open to apps.

| Method | Path | Who | What |
|---|---|---|---|
| POST | `/api/import/plex/pin` | `admin` | `{ forward_url? }` → `{ code, auth_url }`: starts Plex's sign-in; the person allows Pley at `auth_url`, which goes on to `forward_url` (http or https) |
| GET | `/api/import/plex/pin` | `admin` | `{ signed_in }`, asked every few seconds until `true`; `409 plex_pin_expired` once the PIN has expired, then `409 plex_signed_out` (sign in again) |
| POST | `/api/import/plex/token` | `admin` | `{ token }` → `204`: signs in with a Plex token instead |
| GET | `/api/import/plex/servers` | `admin` | `{ id, name, owned, version }[]`: the servers the account owns, then those shared with it (only an owner can read everyone's history and the Home's restrictions, so only one it owns can be chosen) |
| POST | `/api/import/plex/server` | `admin` | `{ id }`, or `{ address }` for a server Pley can't reach through plex.tv's addresses → `{ name }`: connected; `409 plex_not_owned` for a server plex.tv doesn't list as the account's own |
| GET | `/api/import/plex/plan` | `admin` | `ImportPlan` |
| POST | `/api/import/plex/folder` | `admin` | `{ library, plex, pley }`: a library's key from the plan, one of its Plex folders and where Pley sees it → `{ state }`: `found` (a file Plex has there is there, the same size), `none_found`, `missing` (Pley can't open the folder) or `untold` (none of the files the plan sampled are in that Plex folder) |
| GET | `/api/import/plex/users/{id}/picture` | `admin` | A Home user's picture as the last plan found it, made as a profile's is (a 256-pixel JPEG); `404` when it had none |
| POST | `/api/import/plex/start` | `admin` | `ImportChoices` → `202`; `409 import_running` while one runs. The run forgets the Plex sign-in when it ends |
| GET | `/api/import/plex` | `admin` | `ImportProgress`: the import running, or the last one's report |
| DELETE | `/api/import/plex` | `admin` | `204`: stops the import, and forgets the Plex sign-in |

Before signing in, the routes that need it answer `409 plex_signed_out`,
and before a server is chosen `409 plex_no_server`. Plex refusing the
token is `409 plex_refused`; Plex out of reach, `503`.

```ts
interface ImportPlan {
  server: string;
  libraries: {
    key: string; title: string;
    kind: "movies" | "shows" | "music";   // Plex's photo libraries are left out
    locations: string[];                  // Plex's folders
    items: number;                        // movies, episodes or tracks
    groups: number | null;                // shows or artists; null for movies
    pairing: {
      status: "matched" | "unsure" | "not_in_pley";
      library_id: Id | null;              // the Pley library most of its files are in
      folders: { plex: string; pley: string }[];  // read off the files found
      folders_here: string[];             // Plex's folders this server can open
      folders_found: { plex: string; pley: string }[];  // the others, found by their path's end and a file in them
    };
  }[];
  users: {
    id: number; title: string;            // Plex's
    admin: boolean;                       // the account signed in, which comes as the administrator
    restricted: boolean;                  // Plex limits what they see: their sharing filters have a rule
    protected: boolean;
    profile_id: Id | null;                // the profile an earlier import made
    limits: { max_age: number | null; max_age_system: string | null;
              show_labels: string[]; hide_labels: string[];
              left_over: string[];        // labels past the 50 a profile keeps
              not_kept: string[] };       // parts of Plex's rules Pley can't keep
    picture: boolean;                     // their picture is at /api/import/plex/users/{id}/picture
    color: string | null;                 // the color of Plex's picture for them, which their profile takes
  }[];
}

interface ImportChoices {
  // A Plex library goes to a Pley library, or to one made for it with
  // `new`; one not listed is left out.
  libraries: { key: string; library_id?: Id; new?: { name: string; paths: string[] } }[];
  folders?: { plex: string; pley: string }[];   // where Plex's folders are for Pley
  users?: { id: number; pin?: string }[];       // Home users; a PIN Plex accepts becomes a new or PIN-less profile's
  // What comes besides the libraries and people; each true when left out.
  bring?: { watch_history?: boolean; collections?: boolean; edits?: boolean };
}

interface ImportProgress {
  // "interrupted": the server restarted while an import ran, which stopped
  // it with no report; until the next import starts.
  state: "idle" | "running" | "done" | "failed" | "cancelled" | "interrupted";
  started_at: number;   // when the last import started; 0 before one has since the server started (but for "interrupted")
  step: "scanning" | "profiles" | "matching" | "labels" | "edits" | "collections" | "watch_state"
      | "history" | "playlists" | "fetching" | "matching_again" | null;
  done: number; total: number;
  // During "fetching": about how many seconds it has left, once every
  // library's count is in and the pace can be told; null otherwise.
  left_secs: number | null;
  error: string | null;
  // What was found by file has come over (watched titles, resume points,
  // labels…); "fetching" the libraries' metadata and "matching_again" (the
  // titles found only by their ids, then what they bring) follow.
  first_pass_done: boolean;
  // During "scanning" (whose done and total count libraries): the library
  // scanned now, or next in line, with its files read of those found. A
  // library is matched as soon as its files are in, while the others are
  // scanned; "matching" is for those left once none is.
  scan: { library: string; phase: "queued" | "walking" | "probing"; done: number; total: number } | null;
  // Every step it goes through, in order, as chosen on "What to bring":
  // "profiles", "scanning" (with "matching" in it), "labels", "edits",
  // "collections", "watch_state", "history", "playlists", "fetching",
  // "matching_again" (with the steps it brings again in it; left out once
  // every title was found by its file). `count`, once done: profiles made,
  // titles found, labels added, edits, collections made, titles watched,
  // plays or playlists; null for the others.
  steps: { step: string; state: "to_come" | "running" | "done"; count: number | null }[];
  // From "scanning" on, each library it brings: its files found
  // ("walking") then read ("probing", `done` of `total`, with about how
  // many seconds that has left once the pace can be told), then Plex's
  // titles looked for ("matching"); `found`, once done, the titles found.
  libraries: { library: string; phase: "queued" | "walking" | "probing" | "matching" | "done";
               done: number; total: number; left_secs: number | null; found: number | null }[];
  report: {
    finished_at: number;
    outcome: "done" | "failed" | "cancelled";   // kept with the report, so it's known after a restart
    error: string | null;
    libraries: { title: string; library_id: Id | null; created: boolean;
                 matched: number; missed: number; missed_titles: string[];
                 labels_pending: boolean }[];   // still waiting for Plex's labels, as it is now
    profiles: { title: string; user_id: Id | null; created: boolean;
                skipped: "pin_needed" | "refused" | "no_access" | null;
                max_age: number | null; show_labels: string[]; hide_labels: string[];
                left_over: string[]; not_kept: string[];
                watched: number; resumed: number; rated: number; plays: number;
                playlists: number;         // their playlists, made or added to
                incomplete: boolean;       // Plex refused some of their watch history
                playlists_incomplete: boolean;       // Plex refused some of their playlists
                kept_limit: boolean;       // found again, it kept its own age limit: not_kept made nothing stricter
                closed: string[];          // libraries already in Pley, by name, not opened: they hold more than Plex shared
                pin: "kept" | "none" | null }[];   // a PIN on Plex: the profile took the one typed, or has none in Pley
    labels_added: number;
    dates_moved: number;
    matches_fixed: number;                // titles matched again to Plex's TMDB entry
    edits: Record<string, number>;        // locked fields brought as edits, by field ("title", "content_rating")
    collections_made: number;
    collection_items: number;             // titles put in collections, new or found again
    smart_left: number;                   // smart collections and playlists not brought: a filter Pley can't apply, a collection of that title that isn't smart, a smart playlist
    bring: { watch_history: boolean; collections: boolean; edits: boolean };   // as chosen
    started_at: number;                   // with finished_at, how long it took; 0 in reports from before
    // How long each step that ran took, in order; the one it stopped in,
    // until it stopped. Finding Plex's titles counts in "scanning".
    steps: { step: string; secs: number }[];
  } | null;
}
```

- **Libraries.** `pairing` looks for a few of each Plex library's files
  among Pley's, by name and size. Every choice is checked before anything
  is made. Libraries made with `new` are scanned for their files a
  library at a time; each library's titles are looked for as soon as its
  files are in, while the others are scanned, and the import waits for
  them all. A Plex library's titles are looked for only in the Pley
  library it's paired with.
- **People.** The Plex account comes as the administrator who starts the
  import. Each Home user listed becomes a managed profile of the home
  with their name, or the one an earlier import made for them, before
  anything else is brought. Pley switches to them as the Home's
  administrator, without a PIN first; one whose PIN Plex asks for and
  `users` doesn't give is skipped (`pin_needed`). A new profile opens all
  of Pley's libraries only when Plex let them open all of its own and
  every Pley library is one of those brought; otherwise just the ones
  they could open. A library already in Pley that holds more than that
  (folders beyond theirs, or another Plex library brought to it) stays
  closed to a new profile, and is named in its `closed`. Plex refusing one person's lists marks theirs
  `incomplete` (`playlists_incomplete` for playlists) and the import goes
  on.
- **Restrictions.** The profile of a Home user Plex limits (a managed
  user, or a member with sharing filters of their own) is made with them,
  in one go: an age limit from Plex's ratings (the lower of the movie and
  TV rules', in the system most of them are in; ratings Plex disallows,
  `contentRating!=`, limit it to the oldest rating below the youngest of
  them, and the rule is noted in `not_kept` when that hides a rating Plex
  showed; a rating written with its
  country is read with that country's ratings only, and left out when
  Pley doesn't know it there), "always show" labels from `label=` (only
  those every rule with ratings has) and "never show" labels from
  `label!=`. A rule allowing only some labels, which Pley can't keep,
  becomes the strictest it can: rated for all ages, or with those
  labels. A profile found again keeps its own age limit and gets Plex's
  labels added to its own.
- **Matches and edits** (`bring.edits`). A movie or show Plex matched to
  another TMDB entry than Pley did is matched again to Plex's, as Fix
  Match does (with a TMDB key). One Pley hasn't matched yet is matched to
  Plex's too, or without a key takes its id for the next refresh; a show
  found on TheTVDB or TVmaze only takes the id. A title whose match was
  settled in Pley (with Fix Match, locked, or named by its NFO file) is
  left. The fields locked on Plex's movies, shows and seasons (title, sort
  title, original title, summary, tagline, year, release date, content
  rating, studio, genres; a season's title and summary) become edits, a
  rating with Plex's country ("nz/R") read as that country's, unless Pley has one for that field; each
  title's own page is read for them, a few at a time. Tools such as
  Kometa lock what they set, so `edits` counts them by field.
- **Collections and playlists** (`bring.collections`). Collections of
  movie and show libraries, with their titles found in Pley, their order
  and labels; everyone's playlists of video or music, as their own. One
  Pley has by the same title (and library, or person and kind) gets the
  titles it lacks; nothing is reordered or removed. Pley's own TMDB
  collections aren't found again this way. A person's `playlists` counts
  those made or added to. A collection's group label puts it under a
  category, as Kometa's do through the Plex API
  ([COMPATIBILITY.md](COMPATIBILITY.md)).
  - A smart collection brings its filter: Plex's query, with the tags it
    names by Plex's id (labels, genres, people…) named, and without what
    only shapes Plex's answer. It goes to the smart collection Pley has by
    that title, or a new one; one Pley has by that title that isn't smart
    is left as it is, and the smart one counted in `smart_left`. A filter
    Pley can't apply (on episodes of shows, say, or a field Pley doesn't
    read) isn't brought, and is counted in `smart_left` with smart
    playlists, which aren't brought. A label filter finds the titles
    Plex's labels were brought to.
  - Plex's arrangement of each library's rows carries over to the
    collections brought and to Pley's own (Recently Added, Recently
    Released, Top Rated, Top Unwatched, where Plex has them): which are
    on Recommended and on Home (on either of Plex's two Homes is on
    Pley's one), and their order. Home is in Plex's order, library after
    library, before the rows Plex didn't show; two Plex libraries brought
    into one keep a row either shows. Plex's rows Pley doesn't have are
    left out.
- **Watch history** (`bring.watch_history`): watched, resume points,
  ratings and plays, merged as below.
- **What's merged.** Labels are added to titles, never removed. A date
  added only moves earlier. Watched is never taken away, and the play
  count and last played are the larger, but a title only marked watched in
  Pley (by hand, or by a sync tool that gave no date) takes the last played
  Plex has, or its latest play in Pley when that is later; a resume point
  comes when Plex's is newer than Pley's (on a watched title too, as a
  rewatch), and one Pley has from after Plex's watch stays; a rating when
  Pley has none, rounded as Pley keeps them; a play once (by person, title
  and time), with its device's name.
- `import_changed` goes to administrators' event streams as it moves on;
  they fetch `GET /api/import/plex` again.
