# Store listings

What Google Play, the Amazon Appstore and the Microsoft Store ask for
besides the app itself: pictures, screenshots and the listing's text. The
Android app's come first, then [Xbox's](#xbox).

## Pictures

`bun scripts/render-icons.mjs` renders these from the logo
(`apps/web/public/favicon.svg`), along with every other icon.

| File | Size | For |
|---|---|---|
| `icon-512.png` | 512 × 512 | Google Play's app icon (Play rounds its corners), the Amazon Appstore's large icon |
| `icon-114.png` | 114 × 114 | The Amazon Appstore's small icon |
| `feature-graphic-1024x500.png` | 1024 × 500 | Google Play's feature graphic |
| `tv-banner-1280x720.png` | 1280 × 720 | Google Play's Android TV banner, the Amazon Appstore's Fire TV icon (the app's tile on Fire TV) |
| `fire-tv-background-1920x1080.jpg` | 1920 × 1080 | The Amazon Appstore's Fire TV background (the mark top right, clear of the store's text) |

## Screenshots

`screenshots/` holds JPEGs as Google Play takes them: phones at
1080 × 1920 (the player at 1920 × 1080), TVs at 1920 × 1080. They show a
made-up library, which [scripts/store-library](../../scripts/store-library/README.md)
recreates.

| Phone | TV |
|---|---|
| `phone-1-home` Home: the banner, Continue Watching | `tv-1-home` Home: Continue Watching, My List |
| `phone-2-movie` A film's page | `tv-2-library` The Movies library |
| `phone-3-library` The Movies library | `tv-3-movie` A film's page |
| `phone-4-show` A show's page | `tv-4-episodes` A season's episodes |
| `phone-5-episodes` A season's episodes, with downloads | `tv-5-player` The player |
| `phone-6-player` The player | |
| `phone-7-downloads` Downloads, for watching offline | |

## The app

- **Package**: `com.formandelement.pley`, for both Google Play and the Amazon
  Appstore. The Appstore takes Fire TV and Fire tablets only, no other Android
  phones and tablets.
- **Upload**: the release's bundle, `pley-android-<version>-play.aab`
  ([ANDROID.md](../../docs/ANDROID.md#releases)).
- **Version code**: derived from the version
  ([RELEASING.md](../../docs/RELEASING.md#androids-version-code)). The stores
  take each code once. To upload the same version again, build it with
  `PLEY_BUILD` set (1 to 99; `PLEY_BUILD=1` makes 10000101) and the release
  key: `./gradlew :app:bundleStoreRelease` in `apps/android`.
- **Category**: Video Players & Editors.
- **Name**: Pley
- **Privacy policy**: https://github.com/pley-media-server/pley/blob/master/PRIVACY.md
  ([PRIVACY.md](../../PRIVACY.md)), for both stores.

**Short description** (80 characters at most):

> Your own movies, shows and music, from your Pley server, on phones and TVs.

**Full description**:

> Pley plays the movies, shows and music on your own Pley media server, at
> home or away.
>
> - Continue Watching, My List and every library, with posters, plots and
>   episode stills.
> - Plays files as they are whenever the device can, in its own player;
>   your server converts the rest.
> - HDR and Dolby Vision on the TVs that show them.
> - Skip Intro and Up Next.
> - Downloads for watching offline, which report what you watched when
>   you're back.
> - One app for phones, tablets, Android TV, Google TV and Fire TV.
> - Signs in with a code shown on the TV, typed on your phone or computer.
>
> Pley needs a Pley server, which runs on Windows, macOS, Linux and Docker.
>
> Pley is free software under the GNU AGPL. Its source code:
> https://github.com/pley-media-server/pley

The last paragraph is what the license's app-store permission asks of a
listing: it says where the source is ([LICENSING.md](../../LICENSING.md#app-stores)).

## Xbox

What Partner Center asks for, for the Microsoft Store. How the app gets
there is in [XBOX.md](../../docs/XBOX.md#publishing).

### Pictures

`bun scripts/render-icons.mjs` renders these into `xbox/`. The Store may
write over the lower third of its pictures, so the mark and the name keep to
the upper two.

| File | In Partner Center |
|---|---|
| `poster-720x1080.png` | 2:3 poster art |
| `box-art-1080x1080.png` | 1:1 box art |
| `tile-300x300.png` | 1:1 app tile icon |
| `hero-1920x1080.png` | 16:9 super hero art, which takes no words |
| `titled-hero-1920x1080.png` | Titled hero art |
| `square-1080x1080.png` | Featured promotional square art, which takes no name |

Branded key art (584 × 800) has Microsoft's Xbox branding bar on it, so it
isn't here.

### Screenshots

`screenshots/xbox-1-home.png` to `xbox-5-player.png`, 1920 × 1080: Home, the
Movies library, a film's page, a season's episodes and the player, from the
same [made-up library](../../scripts/store-library/README.md). The Store
takes PNGs only, up to eight, and shows the captions under them.

### Text

`xbox/listing/<language>.md` has the short description, the description, the
features and the screenshots' captions in each of the app's languages, one
paragraph to a line as Partner Center's fields take them. `bun test
./scripts` holds them to the Store's limits: 270 characters for the short
description and 200 for a feature or a caption. The Store takes no web
addresses in the description, so its last paragraph names the repository
that holds the source, which the license's app store permission asks for.

- **Name**: Pley
- **Category**: Entertainment
- **Website**: https://github.com/pley-media-server/pley
- **Support**: https://github.com/pley-media-server/pley/issues
- **Privacy policy**: https://github.com/pley-media-server/pley/blob/master/PRIVACY.md
- **Copyright**: Copyright (c) 2026 the Pley authors
- **License terms**: GNU AGPL, version 3 only, with an additional permission
  for app stores:
  https://github.com/pley-media-server/pley/blob/master/LICENSE

**Why the app asks for `hevcPlayback`** (Submission options):

> Pley plays its user's own videos, many of which are HEVC. It decodes them
> with the console's own decoder, for 4K, HDR10 and Dolby Vision.

**Notes for certification**, with a server that stays up meanwhile, and an
account on it made for the testers:

> Pley plays the library of a Pley server, which its user runs. Please use
> this one: ADDRESS
>
> 1. Start Pley. Under "Choose your server", choose "Enter an address", and
>    enter the address above.
> 2. The app shows a code. On a phone or computer, open the page it names,
>    sign in as NAME with the password PASSWORD, and enter the code.
> 3. Pley opens on Home. Choose a movie or an episode, then Play.
>
> B goes back. On Home it opens the menu, and again leaves the app. The
> source code is at https://github.com/pley-media-server/pley.
