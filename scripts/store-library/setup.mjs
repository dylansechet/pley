// Sets up a new server for screenshots: its account and profiles, the libraries and Live TV, collections and
// playlists, and what everyone is in the middle of. A server set up already is left alone.
// Usage: bun setup.mjs <base url> <setup code> <out> [playlist url]   (live.mjs's, http://127.0.0.1:17571/playlist.m3u)
import { randomBytes } from "node:crypto";
import { writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { artists, books, collections, movies, playlists, profiles, shows } from "./catalog.mjs";

const [address, code, folder, tv = "http://127.0.0.1:17571/playlist.m3u"] = process.argv.slice(2);
if (!folder) throw new Error("Usage: bun setup.mjs <base url> <setup code> <out> [playlist url]");
const base = address.replace(/\/$/, "");
const out = resolve(folder);

// What the history and the devices list name this by.
const CHROME = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36";

async function call(token, method, path, body) {
  const res = await fetch(base + path, {
    method,
    headers: { "content-type": "application/json", "user-agent": CHROME, ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
    signal: AbortSignal.timeout(60_000),
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`${method} ${path}: ${res.status} ${text}`);
  return text ? JSON.parse(text) : null;
}
/** Asks [check] every second until it answers something true. */
async function until(what, seconds, check) {
  for (const end = Date.now() + seconds * 1000; ; await Bun.sleep(1000)) {
    const found = await check();
    if (found) return found;
    if (Date.now() > end) throw new Error(`${what} took over ${seconds} seconds`);
  }
}

if (!(await call("", "GET", "/api/server")).setup_required) {
  console.error(`${base} is set up already: start a server with a new data folder for this.`);
  process.exit(1);
}

// ---------------------------------------------------------------- the account and the server's settings

const password = () => randomBytes(18).toString("base64url");
const alex = { username: "alex", password: password() };
alex.token = (await call("", "POST", "/api/setup", { username: alex.username, password: alex.password, setup_code: code })).token;
writeFileSync(join(out, "admin.json"), JSON.stringify(alex, null, 1));
const api = (method, path, body) => call(alex.token, method, path, body);
await api("PATCH", "/api/me", { display_name: profiles.alex.name, avatar_color: profiles.alex.color });
await api("PUT", "/api/settings", { server_name: "Home", music_metadata: false, book_metadata: false });

// ---------------------------------------------------------------- libraries

const libraries = {};
for (const [kind, name, dir] of [["movies", "Movies", "Movies"], ["shows", "TV Shows", "Shows"], ["music", "Music", "Music"], ["audiobooks", "Audiobooks", "Audiobooks"]]) {
  libraries[kind] = await api("POST", "/api/libraries", { name, kind, paths: [join(out, "media", dir)] });
}
await until("The scan", 600, async () => (await api("GET", "/api/libraries")).every((l) => !l.scanning && l.scanned_at));
const items = async (kind, query = "") => (await api("GET", `/api/libraries/${libraries[kind].id}/items?limit=500${query}`)).items;
const children = async (id) => (await api("GET", `/api/items/${id}/children`)).items;
/** Everything found, by title: its id and length. */
const found = {};
const keep = (item, name = item.title) => (found[name] = { id: item.id, ms: item.duration_ms });
/** The item of [list] called [title], or an error that says what is missing. */
const named = (list, title) => {
  const item = list.find((i) => i.title === title);
  if (!item) throw new Error(`The scan didn't find ${title}: it found ${list.map((i) => i.title).join(", ") || "nothing"}`);
  return item;
};

const films = await items("movies");
for (const m of movies) keep(named(films, m.title));
const series = await items("shows");
for (const s of shows) {
  s.id = keep(named(series, s.title)).id;
  const seasons = await children(s.id);
  s.episodes = [];
  for (const [n, episodes] of s.seasons.entries()) {
    const list = await children(seasons[n].id);
    for (const [title] of episodes) {
      const episode = named(list, title);
      keep(episode, `${s.title}: ${title}`);
      s.episodes.push(episode);
    }
  }
}
// Skip Intro and Skip Credits: asked for, as otherwise their detection waits for a computer with nothing to do.
for (const s of shows) await api("POST", `/api/items/${s.id}/analyze`);
const bands = await items("music");
const albums = await items("music", "&kind=album");
for (const a of artists) {
  await api("PATCH", `/api/items/${named(bands, a.name).id}`, { summary: a.summary });
  for (const { title, summary, tracks } of a.albums) {
    const album = named(albums, title);
    await api("PATCH", `/api/items/${album.id}`, { summary });
    const list = await children(album.id);
    // An album and its song may share a name: the song is what a playlist plays.
    for (const [track] of tracks) keep(named(list, track));
  }
}
const shelf = await items("audiobooks");
for (const b of books) {
  b.id = named(shelf, b.title).id;
  [b.part] = await children(b.id);
}

// ---------------------------------------------------------------- collections and playlists

const categories = {};
for (const [kind, list] of Object.entries(collections)) {
  for (const { title, summary, titles, filter, category, home, icon, color } of list) {
    if (category) categories[category] ??= (await api("POST", "/api/collection-categories", { title: category })).id;
    const { id } = await api("POST", `/api/libraries/${libraries[kind].id}/collections`, {
      title, summary, category_id: category && categories[category], ...(filter ? { smart_filter: filter } : { item_ids: titles.map((t) => found[t].id) }),
    });
    if (titles) await api("PUT", `/api/collections/${id}/order`, { item_ids: titles.map((t) => found[t].id) });
    await api("PATCH", `/api/collections/${id}`, { on_recommended: true, ...(home ? { on_home: true } : {}), ...(icon ? { icon, icon_color: color } : {}) });
  }
}
for (const { title, kind, items } of playlists) await api("POST", "/api/playlists", { title, kind, item_ids: items.map((t) => found[t].id) });

// ---------------------------------------------------------------- what Alex watches and listens to

/** [who] played [item] up to a [part] of its length: all of it marks it watched. */
const played = (who, { id, ms, duration_ms = ms }, part = 1) =>
  call(who, "POST", `/api/items/${id}/progress`, { position_ms: Math.round(duration_ms * part), duration_ms, state: "stopped" });
const show = (title) => shows.find((s) => s.title === title);
const book = (title) => books.find((b) => b.title === title);

for (const title of ["Saltwater", "Red Desert", "Deep Blue"]) await played(alex.token, found[title]);
for (const e of show("Starfall").episodes.slice(0, 5)) await played(alex.token, e);
for (const e of show("Harbor Town").episodes.slice(0, 2)) await played(alex.token, e);
await played(alex.token, book("The Salt Road").part);
// The last one played comes first in Continue Watching and Continue Listening. The server keeps the time in seconds.
for (const [item, part] of [
  [found["Paper Moons"], 0.18],
  [show("Starfall").episodes[5], 0.3],
  [found["Northern Lights"], 0.68],
  [show("Harbor Town").episodes[2], 0.55],
  [found["Neon Rain"], 0.42],
  [book("Small Hours").part, 0.12],
  [book("The Glass Harbor").part, 0.41],
  ...["Copper Sun", "Low Orbit", "Hail on the Greenhouse", "Slack Water", "Night Swim"].map((title) => [found[title], 1]),
]) {
  await played(alex.token, item, part);
  await Bun.sleep(1100);
}
for (const [title, rating] of [["Deep Blue", 10], ["Red Desert", 7], ["Harbor Town", 9]]) await api("PUT", `/api/items/${found[title].id}/rating`, { rating });
for (const title of ["Orbit", "The Night Train", "The Glasshouse", "Golden Hour", "Signal Lost"]) await api("PUT", `/api/watchlist/${found[title].id}`);

// ---------------------------------------------------------------- the other profiles

const sam = { username: "sam", password: password() };
await api("POST", "/api/users", { ...sam, display_name: profiles.sam.name });
const mia = await api("POST", "/api/users", { username: "mia", display_name: profiles.mia.name, managed: true, max_age: profiles.mia.max_age });
writeFileSync(join(out, "admin.json"), JSON.stringify({ ...alex, sam }, null, 1));

const asSam = (await call("", "POST", "/api/auth/login", sam)).token;
await call(asSam, "PATCH", "/api/me", { avatar_color: profiles.sam.color });
for (const e of show("The Glasshouse").episodes.slice(0, 3)) await played(asSam, e);
await played(asSam, book("A Field Guide to Falling Stars").part, 0.27);
await played(asSam, found["The Last Lighthouse"], 0.35);
await call(asSam, "POST", "/api/auth/logout");

// A profile without a password is switched to, which ends the session that switches: one of its own.
const switching = (await call("", "POST", "/api/auth/login", { username: alex.username, password: alex.password })).token;
const asMia = (await call(switching, "POST", "/api/auth/switch", { user_id: mia.id })).token;
await call(asMia, "PATCH", "/api/me", { avatar_color: profiles.mia.color });
await played(asMia, found["Paper Moons"]);
await played(asMia, show("Wild Coast").episodes[0]);
await played(asMia, found["Wildflower"], 0.4);
await call(asMia, "POST", "/api/auth/logout");

// ---------------------------------------------------------------- Live TV

const answers = await fetch(tv, { signal: AbortSignal.timeout(5000) }).then((r) => r.ok, () => false);
if (answers) {
  const { id } = await api("POST", "/api/live/sources", { name: "Aerial", kind: "m3u", url: tv, max_connections: 4 });
  const source = await until("The channels and guide", 120, async () => {
    const one = (await api("GET", "/api/live/sources")).find((s) => s.id === id);
    if (one.channels_error || one.guide_error) throw new Error(`Live TV: ${one.channels_error ?? one.guide_error}`);
    return one.channels_at && one.guide_at && !one.refreshing && one;
  });
  const channels = await api("GET", "/api/live/channels");
  const channel = (name) => channels.find((c) => c.name === name);
  for (const name of ["Daybreak News", "Midnight Reel", "Summit", "Tideline"]) await api("PUT", `/api/live/channels/${channel(name).id}/favorite`);
  // A program to record tomorrow, long after the screenshots are taken.
  await api("PUT", "/api/live/settings", { ...(await api("GET", "/api/live/settings")), recording_enabled: true });
  const reef = channel("Tideline").id;
  const day = Math.floor(Date.now() / 1000) + 20 * 3600;
  const guide = await api("GET", `/api/live/guide?from=${day}&to=${day + 20 * 3600}&ids=${reef}`);
  await api("POST", "/api/live/recordings", { channel_id: reef, start: named(guide.programs[reef].filter((p) => p.start > day), "The Whale Listeners").start });
  console.log(`Live TV: ${source.channel_count} channels, ${source.guided_count} with a guide`);
} else console.warn(`Nothing answers at ${tv}: no Live TV. Start live.mjs, then add it in Settings.`);

writeFileSync(
  join(out, "ids.json"),
  JSON.stringify(
    {
      libraries: Object.fromEntries(Object.entries(libraries).map(([kind, { id }]) => [kind, id])),
      movies: movies.map(({ title }) => ({ title, id: found[title].id })),
      shows: shows.map(({ title, id, episodes }) => ({ title, id, episodeIds: episodes.map((e) => e.id) })),
      artists: artists.map(({ name }) => ({ name, id: named(bands, name).id })),
      albums: albums.map(({ title, id }) => ({ title, id })),
      books: books.map(({ title, id }) => ({ title, id })),
    },
    null,
    1,
  ),
);
console.log(`Set up ${movies.length} films, ${shows.length} shows, ${albums.length} albums and ${books.length} audiobooks`);
