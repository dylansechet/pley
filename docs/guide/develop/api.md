# Use Pley's API

Your own script or app can use the HTTP API that Pley's apps use. The
[API reference](https://pley.media/docs/api/reference/) has every request and
answer, and an OpenAPI file to make a client from. Tools made for Plex or Jellyfin
use [other APIs](compatibility.md).

## Choose how to sign in

| What you make | How it signs in | What it may do |
|---|---|---|
| A script for your own server | Username and password | Everything the account may |
| [An app for other people](#make-an-app-for-other-people) | Pley's sign-in page (OAuth 2.1) | What the person allows |

The commands are for a Unix shell with curl and OpenSSL. They read your server's
address from `PLEY`:

```sh
PLEY=http://192.168.1.10:7539
```

## Sign in from your own script

```sh
curl "$PLEY/api/auth/login" \
  -H 'Content-Type: application/json' \
  -d '{"username": "sam", "password": "PASSWORD"}'
```

For an account with two-step sign-in, also send the six digits as `code`. The
answer has the account in `user` and a `token`. Put the token in `ACCESS_TOKEN`,
which the next commands read.

The token works until it goes 90 days without being used.
`POST /api/auth/logout` ends it sooner. The **Tokens for other apps** in **Account**
don't work here.

> [!TIP]
> Give a script an account of its own that isn't an administrator's. The token
> can do whatever its account can.

## Make the first request

```sh
curl "$PLEY/api/libraries" -H "Authorization: Bearer $ACCESS_TOKEN"
```

```json
[
  {
    "id": 1,
    "name": "Movies",
    "kind": "movies",
    "paths": [],
    "mixed": false,
    "item_count": 3,
    "created_at": 1798258108,
    "scanned_at": 1798258108,
    "scanning": false,
    "tmdb_collections": true
  }
]
```

Send an app's token only in the `Authorization` header. A page on a website can't
call the API from its visitor's browser: call it from your server.

| To | Send |
|---|---|
| Get the rows of Home | `GET /api/hubs/home` |
| Get a library's titles | `GET /api/libraries/{id}/items` |
| Get one title with its files | `GET /api/items/{id}` |
| Pick the version a profile plays | `PUT /api/items/{id}/version` with `{"file_id": 78}` |
| As an administrator, set a movie's default version | `PUT /api/items/{id}/default-version`, with the same |
| As an administrator, name a version's edition | `PUT /api/items/{id}/files/{file_id}/edition` |
| Get a show's seasons, or a season's episodes | `GET /api/items/{id}/children` |
| Find titles by a word | `GET /api/search?q=orbit` |
| Play a title | `POST /api/playback`. [API.md](../../API.md#playback) explains what a player has to do |
| Save the profile's rating, 0 to 10 | `PUT /api/items/{id}/rating` with `{"rating": 8}` |

A picture's address, like `poster_url`, needs the token too. Audiobooks are left out
unless your app sends the header `X-Pley-Features: audiobooks`.

## Page through long lists

`GET /api/libraries/{id}/items` and `GET /api/history` take `offset` and `limit`.
`total` counts everything that matches:

```sh
curl "$PLEY/api/libraries/1/items?offset=0&limit=50" \
  -H "Authorization: Bearer $ACCESS_TOKEN"
```

Without `limit`, a library returns all its titles, and the history returns 50 (200 at
most). A library's answer has an `ETag`: send it back in
`If-None-Match`, and the server answers `304` while nothing has changed.

## Handle errors

An error has an HTTP status and usually a JSON body. Go by the status and `code`.
`message` is for people, and its words change.

```json
{ "code": "not_found", "message": "item 999 not found" }
```

| Status | `code` | What to do |
|---|---|---|
| 401 | `unauthorized` | Refresh the token. If that fails, sign in again |
| 403 | `insufficient_scope` | Ask for the scope that the `WWW-Authenticate` header names. Without a name there, no scope opens it to your app |
| 404 | `not_found` | It doesn't exist, or this profile may not see it |
| 409 | `conflict` | Read what is there and try again |
| 409 | `video_not_converted` | The server doesn't convert video, and this device can't play the file as it is |
| 410 | `session_stopped` | Someone stopped the playback. Show `message` if there is one, and don't start it again |
| 429 | `too_many_requests` | Wait. Five wrong passwords or codes in 15 minutes are one cause |
| 503 | `unavailable` | The server is busy: try again later |

A request that isn't written as the reference describes can answer 400, 413, 415
or 422 in plain text. The token endpoint returns OAuth's own errors, like
`{"error": "invalid_grant"}`.

## Follow live events

`GET /api/events` stays open and sends what changes, as server-sent events:

```sh
curl -N "$PLEY/api/events" -H "Authorization: Bearer $ACCESS_TOKEN"
```

```text
data: {"type":"scan_started","library_id":1}

data: {"type":"library_changed","library_id":1}

data: {"type":"user_state_changed","item_ids":[2],"children":false}
```

An app gets the events of its own profile and the libraries that profile can
open. What you miss while disconnected isn't sent later, so read your data again
after you reconnect. The stream ends when the access token does. One token can keep
16 streams open.

## Allow for changes

- A newer server can add fields, values, events and error codes. Skip those your
  app doesn't know.
- An `id` is never used again, even after a title is deleted.
- Times are Unix seconds. Fields that end in `_ms` are milliseconds.

## Make an app for other people

The person signs in on their server's own page and allows what your app asks for.
Your app never sees the password.

### Allow apps by other publishers

An administrator first has to turn on **Settings → Server → Apps → Apps by other
publishers**. Then anyone with an account can allow an app for their own profile, and
sign it out in **Account → Profile and Security → Apps**. Turning the setting off
signs out every app by another publisher.

### Describe your app

You don't register an app with Pley, and there is no client secret. Put a JSON
file on a website you control. Its address is your app's client ID.

```json title="https://apps.example.com/shelf/client.json"
{
  "client_id": "https://apps.example.com/shelf/client.json",
  "client_name": "Shelf",
  "redirect_uris": [
    "http://127.0.0.1/callback",
    "com.example.apps:/callback"
  ],
  "grant_types": ["authorization_code", "refresh_token"],
  "response_types": ["code"],
  "token_endpoint_auth_method": "none",
  "scope": "library play"
}
```

| Part | Rule |
|---|---|
| The address | `https`, a domain that isn't the Pley server's, and a path. No port, query or fragment |
| The answer | Status 200 without a redirect, as `application/json`, 5,120 bytes at most |
| `client_id` | The file's own address, letter for letter |
| `client_name` | Cut after 64 characters. The sign-in page shows the file's host first, then this name |
| `redirect_uris` | 1 to 10 return addresses |
| `grant_types` | Leave out `refresh_token`, and people sign in again every hour |
| `scope` | The most your app may [ask for](#ask-for-scopes) |

A return address is one of these:

- **An app on a computer**: `http://127.0.0.1/…` or `http://[::1]/…`. Add any
  port when you sign someone in. `localhost` is refused.
- **An app on a phone**: a scheme that is your host backwards, like
  `com.example.apps:/callback` for `apps.example.com`.
- **A website**: an `https` address on the same host as the file.

The file has to be on the public internet: a server doesn't read it from a home or
private network. It keeps the file for as long as its `Cache-Control` says, between 5
minutes and 24 hours.

### Sign someone in

1. Make a secret for this sign-in, its SHA-256 challenge, and a random `state`:

   ```sh
   CLIENT_ID=https://apps.example.com/shelf/client.json
   REDIRECT=http://127.0.0.1:8123/callback
   VERIFIER=$(openssl rand -hex 32)
   CHALLENGE=$(printf %s "$VERIFIER" | openssl dgst -sha256 -binary |
     base64 | tr '+/' '-_' | tr -d '=')
   STATE=$(openssl rand -hex 16)
   ```

2. Open Pley's sign-in page in the person's browser:

   ```sh
   echo "$PLEY/oauth/authorize?response_type=code&client_id=$CLIENT_ID&redirect_uri=$REDIRECT&code_challenge=$CHALLENGE&code_challenge_method=S256&scope=library%20play&state=$STATE"
   ```

   There the person signs in to Pley, and allows or refuses your app.

   ![Pley's page asking whether to allow the app Shelf from apps.example.com to see libraries and play titles](../../images/guide/consent.webp)

3. Read the answer from the address the browser returns to. If you try this by
   hand, the browser shows an error there. Copy `code` from its address bar.

   ```text
   http://127.0.0.1:8123/callback?code=5AWgmFj4…&state=1ba13b70…&iss=http%3A%2F%2F192.168.1.10%3A7539
   ```

   Stop if `state` isn't the one you made, or `iss` isn't the server you asked.
   If the person refuses, `error=access_denied` comes instead of `code`.

4. Within 60 seconds, exchange the code, instead of `CODE`. It works once.

   ```sh
   curl "$PLEY/api/oauth/token" \
     -d grant_type=authorization_code \
     -d client_id="$CLIENT_ID" \
     -d code_verifier="$VERIFIER" \
     -d code=CODE
   ```

The answer has the tokens:

```json
{
  "access_token": "pley_at_Ht0KHZFP…",
  "token_type": "Bearer",
  "expires_in": 3600,
  "refresh_token": "pley_rt_8zFRyCkL…",
  "scope": "library play",
  "server_id": "526805b05d304ded85395c656b280fad41280e66",
  "proof_id": "1",
  "proof_key": "HwfhKqU5…"
}
```

Put the two tokens in `ACCESS_TOKEN` and `REFRESH_TOKEN`. `server_id` stays the same
when the server's address changes. `proof_id` and `proof_key` are optional: they let
an app check that an address still leads to the same server. An OAuth library finds
the sign-in page and the token endpoint at
`GET /.well-known/oauth-authorization-server`.

Only Pley's own TV apps can sign in with a code at `/link`. Yours always needs a
browser.

### Keep someone signed in

An access token lasts an hour. Exchange the refresh token for a new pair:

```sh
curl "$PLEY/api/oauth/token" \
  -d grant_type=refresh_token \
  -d client_id="$CLIENT_ID" \
  -d refresh_token="$REFRESH_TOKEN"
```

Save the new refresh token before you use the new access token. Each refresh token
works once. Using an old one again signs the app out, so never refresh twice at the
same time.

The person has to sign in again after 90 days without a refresh, a year after they
allowed the app, and when they change their password or sign out everywhere.

To sign out, send either token to `/api/oauth/revoke`:

```sh
curl "$PLEY/api/oauth/revoke" \
  -d client_id="$CLIENT_ID" \
  -d token="$REFRESH_TOKEN"
```

### Ask for scopes

Ask only for what your app needs, separated by spaces. The person allows all of it
or nothing. Without `scope`, an app gets `library`.

| Scope | What it allows |
|---|---|
| `library` | See the profile's libraries, playlists and watch history; search, Home, live events, and Live TV's channels and guide |
| `play` | Play titles and channels; save the place, watched marks, ratings, track choices and My List; add subtitles; record; control the profile's other players |
| `playlists` | Make, change and delete the profile's playlists |
| `requests` | Ask for movies and shows, and follow those requests |
| `activity` | See the profile's own streams, and stop them |

The scopes `profiles`, `approvals` and `server` are only for Pley's own apps. Yours
never gets administrator rights, whoever signs in.

### Act for a profile

An app sees and changes what belongs to the profile that allowed it: its
libraries, history and playlists, within its age limit. `GET /api/auth/me` says which
profile that is. For another profile, sign in again and keep its tokens apart.
