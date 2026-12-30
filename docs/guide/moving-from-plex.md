# Moving from Plex to Pley

Bring over your libraries, the people in your Plex Home and what everyone has
watched. Nothing changes on Plex, and both can use the same files.

## What comes over

- **Libraries** of movies, TV shows and music.
- **People** in your Plex Home, as profiles without a password. They keep their
  libraries, age limit, label rules and picture.
- **Watch history** for each person, with resume points and ratings.
- **Collections** of movies and shows, and each person's **playlists**.
- **Your changes** in Plex: matches, edited fields, labels, dates added, and the
  rows on Home and Recommended.

These stay behind:

- friends outside your Plex Home, and what they watched:
  [invite them](server/people.md#invite-a-friend)
- posters and backgrounds, which Pley fetches itself
- photo libraries, smart playlists and music collections
- smart collections with a rule Pley doesn't have
- your Plex Watchlist: add its titles to [My List](watch/lists.md)
- Live TV and DVR: [set up your channels](live-tv.md) in Pley

## What Pley doesn't have

Pley has no sleep timer, theme songs, clips before a movie or emails. You can't
pause live TV, and people in different homes can't watch together.

## Before you start

- [Install Pley](quick-start.md) where it can read the files Plex uses. In Docker,
  add the same folders. You don't have to rename anything.
- Keep Plex running until the import is done.
- [Get a free TMDB key](libraries/metadata.md#add-a-tmdb-api-key), which Pley needs
  to keep Plex's matches. Add it on **Your server** during setup, or in
  **Settings → Metadata → TMDB API key**.
- You'll need to sign in with the Plex account that owns the server, and to know the
  PINs of the people in your Plex Home.

## Import from Plex

You need to be an administrator, in Pley's web app.

1. During setup, choose **Bring over my Plex server**. Later, open **Settings →
   Libraries** and choose **Import from Plex**.
2. Choose **Sign in with Plex** and allow Pley in the window that opens.
3. If you have several servers, choose one at **Which server?** first. If Pley can't
   reach it, type its address, like `http://192.168.1.10:32400`.
4. Turn off the libraries you don't want. The others should say **Plex's files are
   here**. Where they don't, choose the folder that has the same files.

   ![Choosing the Plex libraries to bring](../images/guide/plex-libraries.webp)

5. Turn off anyone you don't want, and type each person's **Plex PIN**. Without it,
   Plex may refuse, and that person is left out.

   ![Choosing who comes over from Plex](../images/guide/plex-people.webp)

6. Under **What to bring**, turn off what you'd rather start over.
7. Choose **Start the import**.

A big server takes a while, and you can close the page. Afterwards, **Settings →
Libraries → See what came over** shows what Pley brought and what it didn't find.

## After the import

- **Give people a password** in **Settings → Users** if they have a device of their
  own. Without one, they can only use Pley on a device you signed in.
- **Check the [age limits](server/age-limits.md).** Plex's Little kid, Older kid and
  Teen become 5, 11 and 14 years. If Pley can't copy a limit exactly, it picks a
  stricter one.
- **[Get Pley's apps](apps.md)** for your TVs and phones. Plex's own apps can't
  connect to Pley.
- **To watch away from home,** [set up a VPN or your own web
  address](server/remote-access.md).
- **Connect your tools.** [Kometa](integrations/kometa.md) and
  [Tautulli](integrations/tautulli.md) work with Pley. Overseerr, Jellyseerr and
  Seerr don't, but Pley [takes requests](watch/requests.md#choose-who-may-ask) once
  you allow people to ask.

## Use both for a while

What you watch in one doesn't show in the other. To catch up, import again. It
brings what's new and removes nothing, and what's watched on Plex becomes watched in
Pley. To keep one person's history in step all the time, use
[CrossWatch](integrations/crosswatch.md).

## If it doesn't work

| What you see | What to do |
|---|---|
| **This Plex account doesn't own a Plex server** | Sign in with the account that owns it. You may have to switch accounts on Plex's page first |
| Plex's sign-in doesn't work | Choose **Use a Plex token instead**, with one from the account that owns the server |
| The import stopped | Choose **Import again**. What came over stays |
| **None of Plex's files are here** | Choose the folder above or below, with the same files that Plex sees |
| **Pley can't open this folder** | [Let Pley read it](troubleshooting/library.md#let-pley-read-a-folder) |
| **Not brought: Plex asked for their PIN** | Import again and type that person's PIN |
| A library **stays closed to this profile** | It has more than Plex shared with them. Open it for them in **Settings → Users** |
| Someone with hidden labels doesn't see a library | It's waiting for Plex's labels. Import it again, or choose **Show it now** in **Settings → Libraries** |
| Titles weren't found | Check that the files are in the library, then import again. Pley doesn't match by name alone |
