# Use Kometa with Pley

[Kometa](https://kometa.wiki) makes collections in Pley and draws overlays on
its posters. You need to be an administrator.

## Set it up

1. In Pley, [make a token](../integrations.md#make-a-token) with **See
   everyone's activity** and **Manage libraries**.
2. In Kometa's `config.yml`, put Pley's address and the token under `plex`, and
   your libraries' names exactly as Pley shows them:

   ```yaml title="config.yml"
   plex:
     url: http://192.168.1.10:7539
     token: YOUR_TOKEN

   tmdb:
     apikey: YOUR_TMDB_KEY

   libraries:
     Movies:
       collection_files:
         - default: imdb
   ```

   Kometa needs the TMDB key here too. It can be the same one as Pley's.
3. Run Kometa once for one library. With Docker, replace `/srv/kometa` with the
   folder that has `config.yml`:

   ```sh
   docker run --rm -it -v /srv/kometa:/config kometateam/kometa --run-libraries "Movies"
   ```

   The new collections are on the library's **Collections** tab in Pley.
4. To have Kometa update Pley every day at 5:00, start it without
   `--run-libraries`, and with `-d` instead of `--rm -it`.

[Kometa's wiki](https://kometa.wiki) lists the other collections and overlays
you can add.

### If you use Kometa with Plex already

1. Copy the folder with your `config.yml`. In the copy, change `url`, `token` and any
   library name that differs.
2. Set `clean_bundles` and `optimize` to `false`, or Kometa reports errors.

Overlays don't come with the [import from Plex](../moving-from-plex.md). Kometa
draws them again the next time it runs.

## Franchise collections

Pley and Kometa's `franchise` file both make collections of movie series, so
with both you get two of each. Keep one:

- **Kometa's**: [turn off Pley's](../libraries/collections.md#turn-off-collections-from-tmdb).
  This deletes the ones Pley made, with your changes to them.
- **Pley's**: leave `franchise` out of `collection_files`.

## Limits

Kometa skips what Pley can't do, reports an error for it, and goes on:

- collections and overlays by audio or subtitle language, HDR, Dolby Vision,
  country or network
- collections of shows by resolution
- changes to critic and audience ratings, cast, countries and dates added
- collection modes, like hiding a collection's titles
- `sync_to_users`, `plex_watchlist` and anything that needs Plex Pass

## If it doesn't work

- **"Plex Token is read only".** Make a new token that has **Manage libraries**
  too.
- **"Plex token is invalid".** The token was revoked or ended, or its **Only
  from** leaves out the computer Kometa runs on.
- **"Plex Library … not found".** Copy the library's name from Pley. The message
  lists the names Kometa found.
- **"Pley can't filter by …".** Remove that collection or overlay from your
  files.
