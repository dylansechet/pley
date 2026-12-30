# Connect Radarr and Sonarr to Pley

Have new movies and episodes show up in Pley as soon as Radarr or Sonarr imports
them, and send them the [requests](../watch/requests.md) you approve. You can
set up either one alone.

## Scan when a file is imported

You need this mostly when your media is on a network drive, where Pley can take
a while to notice new files.

1. In Pley, [make a token](../integrations.md#make-a-token) with **Manage
   libraries**.
2. In Radarr or Sonarr, open **Settings → Connect**, click the plus sign and
   choose **Emby / Jellyfin**. The **Plex Media Server** connection doesn't work
   with Pley.
3. Leave the triggers for import, upgrade, rename and delete on.
4. Fill in the fields:

   | Field | Value |
   |---|---|
   | **Host** | Pley's address without `http://`, like `192.168.1.10` |
   | **Port** | `7539` |
   | **Use SSL** | Off. For an `https://` address, on, with port 443 |
   | **API Key** | The token |
   | **Send Notifications** | Off |
   | **Update Library** | On |

5. Click **Test**, then **Save**.

HolyArrs connects the same way, as a Jellyfin server.

### When the folders have different paths

In Docker, Radarr and Pley often see one folder under different paths. Pley then
scans every library, which takes longer. To scan only the right folder, fill in
two more fields. If you don't see them, click **Show Advanced** at the top of
the **Connect** page first.

| Field | Value | Example |
|---|---|---|
| **Map Paths From** | The folder as Radarr or Sonarr sees it | `/data` |
| **Map Paths To** | The same folder as Pley sees it | `/media` |

## Send approved requests

[Turn on requests](../watch/requests.md#turn-on-requests) first.

1. In Pley, open **Settings → Requests**. Under **Radarr**, type its
   **Address**, like `http://192.168.1.10:7878`, and its **API key**. Radarr
   shows the key in **Settings → General**, under **Security**.
2. Choose **Connect**.
3. Choose a **Quality profile** and a **Root folder**. The menu shows folders as
   Radarr sees them. Pick one whose files are in a Pley library.

   ![Pley's request settings with Radarr connected](../../images/guide/radarr.webp)

4. Do the same under **Sonarr**, usually on port 8989.
5. Choose **Save**.

If you connect only one of them, add the other kind of title by hand once you
approve it.

Requests go to one Radarr and one Sonarr, version 3 or newer, without tags.
[Every setting](../reference/settings.md#requests) has the choices for anime.

## If it doesn't work

- **Test passes, but nothing is scanned.** The test accepts any token. Check
  that yours has **Manage libraries**, and that **Update Library** is on.
- **"API Key is invalid".** The token ended, or the tool runs at an address that
  the token's **Only from** leaves out.
- **Pley says Radarr or Sonarr couldn't be reached.** If Pley runs in Docker,
  type the computer's address instead of `localhost`.
- **Pley says it answered with a redirect.** Add the tool's URL base to the
  address, like `http://192.168.1.10:7878/radarr`.
- **Approving fails.** Choose a **Quality profile** and a **Root folder** for
  both. If Pley can't find a show's TheTVDB id, add the show to Sonarr by hand.
- **Subtitles from Bazarr don't show.** Pley finds them at the next scan. Their
  [names](../libraries/naming.md#subtitles) have to match the video's.
