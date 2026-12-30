# Sync Pley with Trakt and SIMKL using CrossWatch

CrossWatch copies watch history, progress and My List between Pley and services
like Trakt and SIMKL, or another media server.

Ratings and repeat plays don't sync. CrossWatch also skips titles that Pley
[hasn't matched](../libraries/metadata.md).

## Connect Pley

You add Pley as a Jellyfin server, with a Pley username and password.

1. In CrossWatch (port 8787), open **Settings → Connections**, click **Add media
   server** and choose **Jellyfin**.
2. In **Server URL**, type Pley's address, like `http://192.168.1.10:7539`. Don't
   use `localhost` if CrossWatch runs in Docker.
3. Choose **Username and Password**. **Quick Connect** doesn't work with Pley.
4. Type the username and password of your Pley account, and click **Sign in with
   password**.
5. Click **Save changes**.

Then connect Plex, Trakt, SIMKL or the other service.

A connection syncs one person. For someone else, click **New instance** and sign
in with their Pley account. To leave some libraries out, open **Whitelisting**,
click **Load libraries** and choose the ones to sync.

## Sync the first time

1. In **Settings → Sync pairs**, choose Pley's connection (Jellyfin) as the
   source and the other service as the target.
2. Choose **One-way**.
3. For **History**, turn on **Enable** and **Add**. Do the same for **Progress**
   and **Watchlist** (My List) if you want them. Leave Watchlist's mode on
   **Favorites**.
4. Leave **Remove** off for now. It deletes from the target what isn't in the
   source.
5. Under **General**, turn on **Dry run** and click **Save**.
6. On the **Main** tab, click **Synchronize** and look at what it would change.
7. Turn **Dry run** off, save, and click **Synchronize** again.

To repeat it on a schedule, open **Settings → Scheduling**. To bring history into
Pley too, choose **Two-way** once the first sync looks right. Watched dates are
kept both ways.

> [!NOTE]
> Pley takes a movie off My List once you've watched it. With **Remove** on for
> the Watchlist, it leaves the other service's list too.

## Scrobble while you watch

CrossWatch's Watcher sends a play within about half a minute. It needs a token that
only a Pley administrator can make.

1. In Pley, sign in with the administrator account that CrossWatch uses.
   [Make a token](../integrations.md#make-a-token) with **See everyone's
   activity**.
2. Give it to CrossWatch, here in a container named `crosswatch`:

   ```sh
   docker exec -it crosswatch cw auth token create --local
   docker exec -it crosswatch cw config set jellyfin.access_token YOUR_TOKEN
   ```

3. In CrossWatch, open **Settings → Scrobbler** and click **Add watcher**.
   Choose Jellyfin as the **Source** and your service as the **Destination**.
4. Type your Pley username in **Username whitelist**. Without it, everyone's
   plays go to your account.
5. Click **Save changes**, then **Start**. Turn on **Autostart** to keep it
   running.

If you sign in again on CrossWatch's page, enter the token again, because the
sign-in replaces it.

## If it doesn't work

- **The sign-in is refused.** The Pley account needs a password. If it uses
  two-step sign-in, it needs a token instead: enter it with the
  [commands for the Watcher](#scrobble-while-you-watch), and Pley's address the
  same way, as `jellyfin.server`. Then click **Auto-Fetch** on the connection's
  **Settings** tab.
- **It worked and then stopped.** Sign in again. The sign-in ends when the
  account's password changes, or after 90 days without use.
- **Pley doesn't connect as a Plex server.** Add it as Jellyfin.
