# Connect other tools to Pley

Many tools made for Plex or Jellyfin work with Pley too. Give the tool your
server's address and a token you make in Pley.

To watch in an app made for Jellyfin, see which [Jellyfin
apps](apps/jellyfin-apps.md) work.

## What each tool needs

| Tool | Connects as | Tick on its token |
|---|---|---|
| [Kometa](integrations/kometa.md) | Plex | **See everyone's activity**, **Manage libraries** |
| [Tautulli](integrations/tautulli.md) | Plex | **See everyone's activity** |
| Autoscan | Plex | **See everyone's activity**, **Manage libraries** |
| [python-plexapi](develop/compatibility.md#try-the-plex-compatible-api) | Plex | **Manage libraries**, only to edit or scan |
| [Radarr and Sonarr](integrations/radarr-sonarr.md) | Jellyfin | **Manage libraries** |
| [Tracearr](#tracearr) | Jellyfin | **See everyone's activity** |
| LatestArr | Plex or Jellyfin | **See everyone's activity** |
| [CrossWatch](integrations/crosswatch.md) | Jellyfin | No token: a Pley username and password |
| [Home Assistant](integrations/home-assistant.md) | Pley | No token: a code |

Tools that sign in at plex.tv can't connect. Overseerr, Ombi, PlexTraktSync and
Plex Auto Languages are among them. Jellyseerr and Seerr can't either. For
requests, use [Pley's own](watch/requests.md).

## Make a token

Make one for each tool, so that you can end one without the others. Only
administrators can tick more than **Watch**.

1. In a browser or the desktop app, open **Account → Profile and Security →
   Tokens for other apps** and choose **New token**.
2. In **Name**, type the tool's name.
3. Under **What it may do**, tick what the table lists for your tool.
4. Under **Only from**, tick **This computer and home network** if the tool runs
   at home, also in Docker. For a tool elsewhere, type its public address.

   ![The New token form](../images/guide/token.webp)

5. Choose **Make token**, then **Copy**, and paste it into the tool. Pley shows
   it only once.

No token can change accounts, passwords or the server's settings. A token ends
when you choose **Revoke**, when nothing uses it for 90 days, and when its
account's password changes.

## Which address to use

Use the address you open Pley at, like `http://192.168.1.10:7539` or
`https://media.example.com`. For a tool in Docker, `localhost` doesn't work.

## Give an API its own port

Do this only if a tool insists on Plex's port, 32400, or Jellyfin's, 8096. Every
tool that uses that API then needs the new port.

<!-- tabs -->

#### In Pley's settings

1. Open **Settings → Network**.
2. Under **Plex-compatible API** or **Jellyfin-compatible API**, choose **On a
   port of its own**.
3. Check the number in **Plex port** or **Jellyfin port**, then choose **Save**.
4. If the server has a firewall, allow the port. On Windows, Pley's installer
   has already done that.

#### In Docker

In `compose.yaml`, add one line to `environment` and one to `ports`, then run
`docker compose up -d`. For Jellyfin, use `PLEY_JELLYFIN_BIND` and 8096.

```yaml title="compose.yaml"
    environment:
      PLEY_PLEX_BIND: 0.0.0.0:32400
    ports:
      - "7539:7539"
      - "32400:32400"
```

With `docker run`, add `-e PLEY_PLEX_BIND=0.0.0.0:32400 -p 32400:32400` to your
command. On Unraid, add the same variable and port to the container's template.

<!-- /tabs -->

The port has no HTTPS, so don't open it to the internet.

To turn an API off, use the switch beside its name in **Settings → Network**.

## Tracearr

In Tracearr, add Pley as a Jellyfin server, with the token as the API key. It
can't stop a stream or show where someone watches from.

## If it doesn't work

- **The token is refused.** It ended, or the tool runs at an address that **Only
  from** leaves out. Try a token with **Only from** empty.
- **The tool connects but can't change or scan anything.** Its token lacks a
  permission. Tokens can't be edited, so make another and revoke the first.
- **The tool can't reach the API's own port.** Look under **Listening now** in
  **Settings → Network**. A Plex server on the same computer may have the port.
