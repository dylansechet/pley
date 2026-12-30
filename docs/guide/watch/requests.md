# Request movies and shows

Ask for a movie or show your server doesn't have, and Pley tells you when it's
ready to watch.

## Ask for a title

1. Open **Discover** in the menu, or search for the title. On an Android phone,
   **Discover** is in **Me**. In Kodi, it's under your picture.
2. Open the title and choose **Request**.
3. For a show, pick the seasons you want.

![Discover, with posters to choose from](../../images/guide/discover.webp)

If you don't see **Discover**, ask the person who runs your server to let you
make requests.

If someone already asked for it, choose **Tell me too** to hear when it's ready.

## Follow your requests

**Your requests**, beside **Discover**, shows how each one is going. Pley tells
you in the app when it's approved, declined or ready. TVs only tell you when it's
ready. There are no emails, and no notifications while Pley is closed.

**Withdraw** takes back a request that's still waiting. If one was declined, you
can ask again after 30 days.

## Turn on requests

You need to be an administrator.

1. Add a free [TMDB API key](../libraries/metadata.md#add-a-tmdb-api-key) if you
   haven't yet.
2. Open **Settings → Requests**, turn on **Take requests** and save.
3. To download what you approve, connect
   [Radarr and Sonarr](../integrations/radarr-sonarr.md#send-approved-requests).

**Movies per 7 days** and **Seasons per 7 days** limit how much each person can
ask for.

### Choose who may ask

Open the person in **Settings → Users**, then the **Access** tab. Under
**Requests**, choose one:

| Choice | What happens |
|---|---|
| **May ask, for an administrator to approve** | Each request waits for you |
| **May ask, approved as asked** | Requests go straight through |
| **May not ask** | They don't see Discover |

Most people start with the first. Managed profiles, people with an age limit and
people you brought over from Plex start with **May not ask**.

### Approve or decline

1. Open **Requests** in the menu. **Needs attention** has the ones that wait for
   you.
2. Choose **Approve** or **Decline**. If you give a reason, the person sees it.

To change the quality or the folder first, open the **…** menu beside the request
and choose **Approve**. TVs don't have this.

![Approving a request, with a quality and a folder](../../images/guide/approve.webp)

Without Radarr and Sonarr, add the title to a library yourself. Pley notices, and
tells the person it's ready.

## If it doesn't work

| What you see | What to do |
|---|---|
| **You've asked for all the movies you can for now** | Wait a few days, or ask the person who runs your server to raise the limit |
| **Couldn't send** | Fix the reason shown, often a missing quality profile or root folder in **Settings → Requests**. Then choose **Try again** |
| **TMDB refused this server's key** | Check the key in **Settings → Metadata** |
| It downloaded, but isn't ready | [It isn't in a library yet](../troubleshooting/library.md) |
