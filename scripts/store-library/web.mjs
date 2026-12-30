// The web app's pictures: the guide's, as docs/images/guide/<name>.webp, and large ones for the website, as
// <dir>/site/<name>.png, or in another folder with --site.
// Usage: bun web.mjs <server> <dir> [--site folder] [name …]   (site/ alone takes all of the website's)
// <server> runs on a copy of <dir>'s data (README.md).
import { mkdirSync, readFileSync, rmSync, statSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { parseArgs } from "node:util";
import { DISCOVER, HEALTH, INVITED, LIVE, MATCHES, PLEX, QUARTER_PAST, RADARR, SERVER, SHELF, TVS, WATCHED } from "./answers.mjs";
import { ffmpeg } from "./ffmpeg.mjs";
import { drawPosters } from "./posters.mjs";
import { browser } from "./tab.mjs";

const { values: options, positionals } = parseArgs({ options: { site: { type: "string" } }, allowPositionals: true });
const [address, folder, ...only] = positionals;
if (!folder) throw new Error("Usage: bun web.mjs <server> <dir> [--site folder] [name …]");
const base = address.replace(/\/$/, "");
const dir = resolve(folder);
const guide = join(import.meta.dir, "../../docs/images/guide");
const site = resolve(options.site ?? join(dir, "site"));
const ids = JSON.parse(readFileSync(join(dir, "ids.json"), "utf8"));
const accounts = JSON.parse(readFileSync(join(dir, "admin.json"), "utf8"));

/** The id of a title in the library, and its page. */
const id = (title) => {
  const found = [...ids.movies, ...ids.shows, ...ids.albums, ...ids.books].find((t) => t.title === title) ?? ids.artists.find((a) => a.name === title);
  if (!found) throw new Error(`The library has no ${title}`);
  return found.id;
};
const page = (title) => `/item/${id(title)}`;

// ---------------------------------------------------------------- how a picture is cut

/** The guide's window, and the website's. */
const WINDOW = [1040, 650];
const WIDE = [1440, 900];
/** A 16:9 video fills its window. */
const VIDEO = [1280, 720];
/** A phone's. */
const PHONE = { size: [390, 844], scale: 3, phone: true };
/** A part of a page is as wide as the guide shows it, so every part has the same size of type. */
const PART = 760;

/** From the top of [first] to the bottom of [last], as wide as a part, with [room] above and below. */
const part = (first, { last = first, room = 24, width = PART } = {}) => async (p) => {
  const [a, b] = [await p.box(first), await p.box(last)];
  const [left, right] = [Math.min(a.x, b.x), Math.max(a.x + a.width, b.x + b.width)];
  const [w, h] = await p.js("[innerWidth, innerHeight]");
  const x = Math.max(0, Math.min((left + right - width) / 2, w - width));
  const y = Math.max(0, a.y - room);
  return { x, y, width, height: Math.min(h, b.y + b.height + room) - y };
};
const DIALOG = "css:[role=dialog]";
/** The card of a page that is one: setup, signing in. */
const CARD = "css:.animate-pop-in";
/** Room for all of it. */
const TALL = [1040, 1300];
/** A settings page's window, where the page is as wide as a part. */
const SETTINGS = [1280, 900];
/** The player's bottom right corner, with its menus. */
const corner = () => ({ x: VIDEO[0] - PART, y: VIDEO[1] - 500, width: PART, height: 500 });

/** The video at [seconds], with the controls over it. */
const playing = async (p, seconds) => {
  await p.playing(seconds);
  await p.hover([500, 300]);
};
// The player's controls stay: they'd hide after three seconds.
const CONTROLS_STAY = "{const later=window.setTimeout;window.setTimeout=(f,ms,...a)=>ms===3000?0:later(f,ms,...a)}";
// A browser without HEVC, as many are: 4K films are converted for it.
const NO_HEVC = `{const hevc=/hvc1|hev1/;const can=HTMLMediaElement.prototype.canPlayType;HTMLMediaElement.prototype.canPlayType=function(t){return hevc.test(t)?"":can.call(this,t)};
const mse=MediaSource.isTypeSupported.bind(MediaSource);MediaSource.isTypeSupported=(t)=>!hevc.test(t)&&mse(t);
const info=navigator.mediaCapabilities.decodingInfo.bind(navigator.mediaCapabilities);navigator.mediaCapabilities.decodingInfo=async(c)=>hevc.test(c.video?.contentType??"")?{supported:false,smooth:false,powerEfficient:false}:info(c)}`;

// A converted video comes in one size, rather than starting small and growing sharp.
const ONE_SIZE = `{const ask=window.fetch;window.fetch=(url,o)=>ask(url,o?.body&&/api\\/playback$/.test(url)?{...o,body:o.body.replace('"variants":true','"variants":false')}:o)}`;

// Nobody else is on the server: two pictures are taken at once, and one doesn't show what the other plays.
const ALONE = { "GET /api/sessions": [], "GET /api/remote/devices": [] };

// The graphics card has nothing else to do, as this computer may.
const AT_LEISURE = {
  "GET /api/playback/*": (s) => ({ ...s, transcode: s.transcode && { ...s.transcode, encoder: "h264_qsv", decoder: "qsv", pipeline: "gpu", speed: 5.8, fps: 139 } }),
};

// The guide from 8 on, not from a few minutes before now.
const FROM_EIGHT = `{const grid=[...document.querySelectorAll("div")].find((e)=>e.scrollWidth>e.clientWidth+5000);const start=Math.floor(Date.now()/18e5)*18e5-36e5;grid.scrollLeft=(new Date().setHours(20,0,0,0)-start)/6e4*5.5}`;

/** Home with [title] first on its banner. */
const first = (title) => ({
  "GET /api/hubs/home": ({ hubs }) => ({ hubs: hubs.map((h) => (h.key.startsWith("recently_added") ? { ...h, items: [...h.items.filter((i) => i.title === title), ...h.items.filter((i) => i.title !== title)] } : h)) }),
});

/** [title], an audiobook, left at [seconds]. */
const leftAt = (title, seconds) => ({
  [`GET /api/items/${id(title)}/children`]: ({ items }) => ({ items: items.map((part, i) => ({ ...part, user_state: { ...part.user_state, watched: false, position_ms: i ? 0 : seconds * 1000 } })) }),
  [`GET /api/items/${id(title)}`]: (book) => ({ ...book, viewed_leaf_count: 0, user_state: { ...book.user_state, watched: false } }),
});

/** Everyone at home: Alex's profile has a PIN, and Leo's has no password. */
const HOUSEHOLD = {
  "GET /api/auth/profiles": (list) => [...list.map((u) => (u.name === "Alex" ? { ...u, has_pin: true } : u)), { ...list[2], id: 4, username: "leo", name: "Leo", display_name: "Leo", avatar_color: "#34d399" }],
};

/** What the server answers Alex at [path]. */
const get = async (path) => await (await fetch(base + path, { headers: { authorization: `Bearer ${accounts.token}` } })).json();
/** A title as lists have it. */
const summaryOf = (item) => get(`/api/items/${item}`);
const watched = WATCHED(await summaryOf(id("Orbit")), await summaryOf(id("The Night Train")));

// ---------------------------------------------------------------- the pictures

// Each is of [open] after [steps], as Alex, the administrator, sees it, in a window of [size], cut by [cut]. [on] is
// the guide's page it is on. The rest is as tab.mjs's open has it.
const shots = [
  // ---------------- Starting
  { name: "setup-libraries", on: "quick-start", open: "/setup/library", size: TALL, answers: { "GET /api/libraries": [] }, async steps(p) {
    await p.fill("Folder for Movies", "D:\\Movies");
    await p.fill("Folder for TV Shows", "D:\\TV Shows");
    await p.blur();
  }, cut: part(CARD) },
  { name: "invitation", on: "join-a-server", open: "/invite/made-up", signedIn: false, size: TALL, answers: INVITED, async steps(p) {
    await p.fill("Username", "riley");
    await p.fill("Your name", "Riley");
    await p.fill("Password", "correct horse battery");
    await p.blur();
  }, cut: part(CARD) },
  // The code of the TV in tv-sign-in.webp, which the guide shows above it.
  { name: "link", on: "apps", open: "/link?code=CJXLDTCF", cut: part(CARD) },
  { name: "plex-libraries", on: "moving-from-plex", open: "/setup/plex", size: TALL, answers: PLEX, cut: part(CARD) },
  { name: "plex-people", on: "moving-from-plex", open: "/setup/plex", size: TALL, answers: PLEX, async steps(p) {
    await p.click("Continue");
    await p.fill("Plex PIN", "4821");
    await p.blur();
  }, cut: part(CARD) },

  // ---------------- Watching
  { name: "home", on: "watch/home-and-search", open: "/", size: [1100, 800], answers: first("Orbit") },
  { name: "library-filters", on: "watch/home-and-search", open: "/library/1?tab=library", size: [1190, 600], storage: { "pley.sidebar.collapsed": "true" }, async steps(p) {
    await p.fill("Watched", "Unwatched");
    await p.fill("Resolution", "4K");
  } },
  { name: "search", on: "watch/home-and-search", open: "/search?q=lihgt", size: [1040, 760] },
  { name: "playback-details", on: "watch/playback", open: `/play/${id("Orbit")}?t=4210000&audio=1`, size: VIDEO, before: CONTROLS_STAY + NO_HEVC + ONE_SIZE, storage: { "pley.quality": '"20m"' }, answers: AT_LEISURE, async steps(p) {
    await playing(p, 4210);
    await p.click("Playback settings");
    await p.click("Playback details");
    await p.until("/real time/.test(document.body.innerText)", "the speed");
  }, cut: corner },
  { name: "subtitles-menu", on: "watch/subtitles-and-audio", open: `/play/${id("Northern Lights")}?t=1890000`, size: [1360, 765], before: CONTROLS_STAY, async steps(p) {
    // While one is said.
    await playing(p, 1893);
    await p.click("Playback settings");
    await p.click("Subtitles");
    await p.click("English (SRT)");
    await p.click("Playback settings");
    await p.click("Subtitles");
  }, cut: () => ({ x: 360, y: 125, width: 1000, height: 640 }) },
  { name: "player-menu", on: "apps/web", open: `/play/${id("Orbit")}?t=4210000`, size: [1040, 585], before: CONTROLS_STAY, async steps(p) {
    await playing(p, 4210);
    await p.click("Playback settings");
  } },
  { name: "smart-playlist", on: "watch/lists", open: "/library/1?tab=library", async steps(p) {
    await p.fill("Watched", "Unwatched");
    await p.fill("Resolution", "4K");
    await p.click("Save as…");
    await p.fill("Title", "4K movies to watch");
    await p.blur();
  }, cut: part(DIALOG) },
  { name: "album", on: "watch/music-and-audiobooks", open: page("Glass Weather"), async steps(p) {
    await p.click("Play");
    await p.playing(59, true);
  } },
  { name: "audiobook", on: "watch/music-and-audiobooks", open: page("The Salt Road"), size: [1040, 900], answers: leftAt("The Salt Road", 8520), async steps(p) {
    await p.click("Resume");
    await p.playing(8522);
    await p.click("Pause");
  } },
  { name: "play-on", on: "watch/casting-and-remote", open: page("Neon Rain"), size: [1140, 640], storage: { "pley.sidebar.collapsed": "true" }, answers: TVS, async steps(p) {
    await p.click("Play on…");
  } },
  { name: "discover", on: "watch/requests", open: "/discover", size: [1100, 872], answers: DISCOVER, steps: (p) => p.scrollTo("See all", 90) },
  { name: "approve", on: "watch/requests", open: "/requests", answers: DISCOVER, async steps(p) {
    await p.click("More for Station North");
    await p.click("Approve…");
    await p.blur();
  }, cut: part(DIALOG) },
  { name: "themes", on: "watch/your-account", open: "/account/appearance", size: [1280, 1200], cut: part("card:Theme", { last: "card:Accent", room: 12 }) },

  // ---------------- Libraries
  { name: "add-library", on: "libraries", open: "/settings/libraries", size: [1040, 900], async steps(p) {
    await p.click("Add library");
    await p.click("Movies");
    await p.fill("Name", "Movies");
    await p.fill("Folder path", "D:\\Movies");
    await p.click("Add", DIALOG);
    await p.blur();
  }, cut: part(DIALOG) },
  { name: "versions", on: "libraries/naming", open: page("The Night Train"), size: [1040, 618], storage: { "pley.sidebar.collapsed": "true" } },
  { name: "fix-match", on: "libraries/metadata", open: page("Saltwater"), size: [1040, 800], answers: { ...MATCHES, ["GET /api/items/" + id("Saltwater")]: (item) => ({ ...item, tmdb_id: 910022 }) }, async steps(p) {
    await p.click("More actions");
    await p.click("Fix match…");
    await p.until('document.body.innerText.includes("beach house")', "the matches");
  }, cut: part(DIALOG) },
  { name: "edit-details", on: "libraries/metadata", open: page("Orbit"), size: [1040, 800], answers: { ["GET /api/items/" + id("Orbit")]: (item) => ({ ...item, labels: ["Family night"], nfo_fields: [], locked_fields: ["genres"], genres: [...item.genres, "Family"] }) }, async steps(p) {
    await p.click("More actions");
    await p.click("Edit details…");
    await p.blur();
    await p.scrollTo("css:#edit-labels", 500);
  }, cut: part(DIALOG) },
  { name: "collections", on: "libraries/collections", open: "/library/1?tab=collections", size: [1040, 760] },
  { name: "home-rows", on: "libraries/collections", open: "/", async steps(p) {
    await p.click("Arrange Home");
  }, cut: part(DIALOG) },

  // ---------------- Live TV
  { name: "guide", on: "live-tv/watch", open: "/live", size: [1190, 722], storage: { "pley.sidebar.collapsed": "true" }, before: QUARTER_PAST, answers: LIVE, async steps(p) {
    await p.click("Hide categories");
    await p.js(FROM_EIGHT);
  } },
  { name: "record-program", on: "live-tv/recordings", open: "/live", before: QUARTER_PAST, answers: { ...LIVE, "GET /api/live/rules": [], "GET /api/live/recordings": [] }, async steps(p) {
    await p.click("Wild Coast");
  }, cut: part(DIALOG) },
  { name: "recordings", on: "live-tv/recordings", open: "/live?view=recordings", size: [1040, 1020], before: QUARTER_PAST, answers: { ...LIVE, "GET /api/live/recordings": LIVE["GET /api/live/recordings"].filter((r) => [1, 2, 3, 6, 7].includes(r.id)), "GET /api/live/rules": LIVE["GET /api/live/rules"].slice(0, 1) } },
  { name: "add-source", on: "live-tv", open: "/settings/livetv", size: [1040, 1150], answers: LIVE, async steps(p) {
    await p.click("Add source");
    await p.fill("Name", "Home TV");
    await p.fill("Playlist address", "https://tv.example.com/playlist.m3u");
    await p.click("Test");
    await p.until('document.body.innerText.includes("248 channels")', "the test");
    await p.blur();
  }, cut: part(DIALOG) },
  { name: "channel-editor", on: "live-tv", open: "/settings/livetv?tab=channels", async steps(p) {
    await p.click("Edit Tideline");
    await p.fill("Guide channel", "tideline.example");
    await p.blur();
  }, cut: part(DIALOG) },

  // ---------------- The server
  { name: "add-user", on: "server/people", open: "/settings/users", size: [1280, 1100], answers: SERVER, async steps(p) {
    await p.click("Add user");
    await p.click("Managed profile");
    await p.fill("Username", "leo");
    await p.click("Access");
    await p.click("Only some");
    await p.click("Movies", DIALOG);
    await p.click("TV Shows", DIALOG);
    await p.fill("Age limit", "By rating");
    await p.fill("Rating", "PG, TV-PG (age 10)");
    await p.blur();
  }, cut: part(DIALOG) },
  { name: "whos-watching", on: "server/people", open: "/profiles", answers: HOUSEHOLD, cut: () => ({ x: 140, y: 100, width: PART, height: 440 }) },
  { name: "age-limit", on: "server/age-limits", open: "/settings/users", size: [1280, 1200], answers: { ...SERVER, "GET /api/labels": [{ label: "Family night", items: 6, rules: 1 }, { label: "Scary", items: 3, rules: 1 }], "GET /api/users": (list) => list.map((u) => (u.name === "Mia" ? { ...u, show_labels: ["Family night"], hide_labels: ["Scary"] } : u)) }, async steps(p) {
    await p.click("Mia");
    await p.click("Access");
    await p.click("Change");
    await p.blur();
  }, cut: part(DIALOG) },
  { name: "now-playing", on: "server/monitoring", open: "/settings/dashboard", size: WIDE, answers: watched, cut: part("Now playing", { last: "card:CPU", width: 940, room: 14 }) },
  { name: "health", on: "server/monitoring", open: "/settings/troubleshooting", size: SETTINGS, answers: HEALTH, cut: part("Create report", { last: "card:Harbor Town" }) },
  { name: "backups", on: "server/backups", open: "/settings/dashboard", size: SETTINGS, answers: watched, steps: (p) => p.scrollTo("Storage", 100), cut: part("Storage", { last: "card:Database backups" }) },
  { name: "listen-on", on: "server/remote-access", open: "/settings/network", size: SETTINGS, answers: SERVER, steps: (p) => p.click("Every network"), cut: part("card:Listen on", { room: 12 }) },
  { name: "transcoder", on: "server/transcoding", open: "/settings/transcoder", size: SETTINGS, answers: SERVER, cut: part("card:Connection", { last: "card:Hardware decoding", room: 12 }) },
  { name: "proxy-warning", on: "server/reverse-proxy", open: "/settings/network", size: SETTINGS, answers: { ...SERVER, "GET /.well-known/oauth-authorization-server": (a) => ({ ...a, issuer: new URL(base).origin.replace(/:\d+$/, "") }) }, async steps(p) {
    await p.scrollTo("card:Reached through a reverse proxy", 100);
    await p.say(new URL(base).origin, "https://media.example.com:9999");
    await p.say(new URL(base).origin.replace(/:\d+$/, ""), "https://media.example.com");
  }, cut: part("card:Reached through a reverse proxy", { room: 12 }) },

  // ---------------- Other tools
  { name: "token", on: "integrations", open: "/account", size: SETTINGS, async steps(p) {
    await p.click("New token");
    await p.fill("Name", "Kometa");
    await p.click("See everyone's activity");
    await p.click("Manage libraries");
    await p.click("This computer and home network");
    await p.blur();
  }, cut: part("card:Tokens for other apps", { room: 12 }) },
  { name: "radarr", on: "integrations/radarr-sonarr", open: "/settings/requests", size: [1280, 1500], answers: { ...SERVER, ...RADARR }, async steps(p) {
    await p.fill("Address", "http://192.168.1.10:7878");
    await p.fill("API key", "0123456789abcdef0123456789abcdef");
    await p.click("Connect");
    await p.fill("Quality profile", "Ultra-HD");
    await p.fill("Root folder", "/media/movies");
    await p.blur();
  }, cut: part("card:Radarr", { room: 12 }) },
  { name: "consent", on: "develop/api", open: "/oauth/authorize?client_id=https%3A%2F%2Fapps.example.com%2Fshelf%2Fclient.json", size: TALL, before: "document.hasFocus=()=>true", answers: SHELF, steps: (p) => p.blur(), cut: part(CARD) },

  // ---------------- The website's
  { name: "site/home", open: "/", answers: first("Neon Rain") },
  { name: "site/movies", open: "/library/1?tab=library" },
  { name: "site/movie", open: page("Orbit") },
  { name: "site/show", open: `/item/${(await get(`/api/items/${id("Harbor Town")}/children`)).items[0].id}`, steps: (p) => p.scrollTo("Episodes", 474) },
  { name: "site/player", open: `/play/${id("Deep Blue")}?t=2400000`, size: [1440, 810], before: CONTROLS_STAY, steps: (p) => playing(p, 2400) },
  { name: "site/requests", open: "/discover", answers: DISCOVER, steps: (p) => p.scrollTo("See all", 90) },
  { name: "site/music", open: page("Copper Sun"), async steps(p) {
    await p.click("Play");
    await p.playing(74, true);
  } },
  { name: "site/audiobook", open: page("The Salt Road"), answers: leftAt("The Salt Road", 8520), async steps(p) {
    await p.click("Resume");
    await p.playing(8522);
    await p.click("Pause");
  } },
  { name: "site/profiles", open: "/profiles", answers: HOUSEHOLD },
  { name: "site/users", open: "/settings/users", answers: SERVER, async steps(p) {
    await p.click("Mia");
    await p.click("Access");
  } },
  { name: "site/collections", open: "/library/1?tab=collections" },
  { name: "site/search", open: "/search?q=lihgt" },
  ...["midnight", "midday", "nightshade", "sunshine"].map((theme) => ({ name: `site/theme-${theme}`, open: "/", answers: first("Northern Lights"), storage: { "pley.theme": theme, "pley.theme.1": theme } })),
  { name: "site/phone-home", open: "/", answers: first("Neon Rain"), ...PHONE },
  { name: "site/phone-movie", open: page("Northern Lights"), ...PHONE },
  { name: "site/phone-guide", open: "/live", before: QUARTER_PAST, answers: LIVE, ...PHONE },
  { name: "site/dashboard", open: "/settings/dashboard", answers: watched },
  { name: "site/guide", open: "/live", before: QUARTER_PAST, answers: LIVE, async steps(p) {
    await p.click("Hide categories");
    await p.js(FROM_EIGHT);
  } },
  { name: "site/recordings", open: "/live?view=recordings", before: QUARTER_PAST, answers: LIVE },
];

// ---------------------------------------------------------------- taking them

const asked = (name) => shots.filter((s) => s.name === name || (name.endsWith("/") && s.name.startsWith(name)));
const unknown = only.filter((name) => asked(name).length === 0);
if (unknown.length) throw new Error(`No picture is called ${unknown.join(" or ")}: there are ${shots.map((s) => s.name).join(", ")}`);
const wanted = only.length ? [...new Set(only.flatMap(asked))] : shots;

const start = performance.now();
// What Discover offers has posters made of the library's artwork.
if (wanted.some((s) => s.answers?.["GET /api/discover/trending"])) await drawPosters(join(dir, "art"), join(dir, "posters"));
const chrome = await browser(base, { media: join(dir, "media"), art: [join(dir, "art"), join(dir, "posters")], data: (await get("/api/system")).data_dir });
const alex = await chrome.session("alex", (call) => call("POST", "/api/auth/login", { username: accounts.username, password: accounts.password }));

mkdirSync(guide, { recursive: true });
mkdirSync(site, { recursive: true });
let bytes = 0;
async function take({ name, open, signedIn = true, size, steps, cut, answers, ...rest }) {
  const large = name.startsWith("site/");
  const p = await chrome.open({ size: size ?? (large ? WIDE : WINDOW), cookies: signedIn ? alex : [], answers: { ...ALONE, ...answers }, ...rest });
  try {
    await p.go(open);
    await steps?.(p);
    await p.settled();
    const picture = await p.picture(await cut?.(p));
    const file = large ? join(site, `${name.slice(5)}.png`) : join(guide, `${name}.webp`);
    if (large) writeFileSync(file, picture);
    else {
      const png = join(dir, `${name}.part.png`);
      writeFileSync(png, picture);
      await ffmpeg(["-i", png, "-c:v", "libwebp", "-quality", 78, "-compression_level", 6, "-preset", "text", file]);
      rmSync(png);
    }
    const { size: taken } = statSync(file);
    bytes += taken;
    console.log(`${name}: ${Math.round(taken / 1024)} KB${p.problems.length ? ` (${p.problems.join("; ")})` : ""}`);
  } catch (e) {
    const saw = join(dir, `${name.replace("/", "-")}.failed.png`);
    writeFileSync(saw, await p.shown());
    throw new Error(`${name}: ${[e.message, ...p.problems].join("; ")}. ${saw} shows it.`);
  } finally {
    await p.close();
  }
}

const failed = [];
try {
  // Two at once: more, and the videos stutter.
  const queue = [...wanted];
  await Promise.all([0, 1].map(async () => {
    for (let shot = queue.shift(); shot; shot = queue.shift()) await take(shot).catch((e) => failed.push(e.message));
  }));
} finally {
  await chrome.close();
}
console.log(`${wanted.length - failed.length} pictures, ${(bytes / 1e6).toFixed(1)} MB, in ${Math.round((performance.now() - start) / 1000)} seconds`);
if (failed.length) {
  console.error(failed.join("\n"));
  process.exit(1);
}
process.exit(0);
