// What web.mjs has the web app told instead of the server's own answer, in the shape the server gives it: what depends
// on the hour or on this computer, and what comes from a service this server can't reach. Names, addresses and codes
// are made up; the pictures are the library's (/api/art/<name>, tab.mjs).
import { channels } from "./channels.mjs";
import { elsewhere } from "./posters.mjs";
import { AHEAD } from "./tab.mjs";

const HOUR = 3600;
const GB = 1e9;
/** Midnight before this evening, by the pictures' clock. */
const midnight = Math.floor((Date.now() / 1000 + AHEAD * HOUR) / (24 * HOUR)) * 24 * HOUR - AHEAD * HOUR;
/** The time [hour] o'clock (20.5 is half past eight) in [days] days. */
const at = (days, hour) => midnight + (days * 24 + hour) * HOUR;

/** Runs ahead of the app: its clock says a quarter past, whatever the minute. */
export const QUARTER_PAST = "{const Real=Date;const ahead=(15-new Real().getMinutes())*6e4;window.Date=class extends Real{constructor(...a){a.length?super(...a):super(Real.now()+ahead)}static now(){return Real.now()+ahead}}}";

// ---------------------------------------------------------------- Live TV

// When a channel's first program starts tonight: the others follow it, and come before it, over and over.
const FIRST = { Matinee: 20, "Midnight Reel": 19.5, Sideline: 19.5, Summit: 19, "Paper Boat": 20.5, Tumble: 20, "Needle Drop": 20, "Night Frequency": 19, Tideline: 21, Wildwood: 19.5, "Star Field": 20.5 };

const programs = (c, id, from, to) => {
  const cycle = c.programs.reduce((sum, [, minutes]) => sum + minutes * 60, 0);
  const list = [];
  let start = at(0, FIRST[c.name] ?? 19);
  start -= Math.ceil((start - from) / cycle) * cycle;
  for (let i = 0; start < to; i++) {
    const [title, minutes, description, d = {}] = c.programs[i % c.programs.length];
    const stop = start + minutes * 60;
    if (stop > from)
      list.push({
        channel_id: id, start, stop, title, subtitle: d.sub ?? null, description, categories: [d.film ? "Movie" : c.group], image: d.art ? `/api/art/${d.art}` : null,
        season: d.at?.[0] ?? null, episode: d.at?.[1] ?? null, is_new: Boolean(d.new), is_live: Boolean(d.live), rating: null,
        recording: null, series_rule: false,
      });
    start = stop;
  }
  return list;
};

/** The [n]th time [title] is on, from [after] on. */
const airing = (title, after, n = 0) => {
  const i = channels.findIndex((c) => c.programs.some(([t]) => t === title));
  const program = programs(channels[i], i + 1, after, after + 14 * 24 * HOUR).filter((p) => p.title === title && p.start >= after)[n];
  return { ...program, channel_name: channels[i].name };
};

const recording = (id, state, { title, subtitle, description, categories, season, episode, start, stop, channel_id, channel_name }, more = {}) => ({
  id, channel_id, channel_name, title, subtitle, description, categories, season, episode, start, stop, padding_before: 60, padding_after: 180,
  state, reason: null, conflict: false, waiting: false, bytes: state === "done" ? ((stop - start) / HOUR) * 3.4 * GB : 0,
  item_id: state === "done" ? 1000 + id : null, position_ms: 0, watched: false, duration_ms: state === "done" ? (stop - start + 240) * 1000 : null,
  mine: true, series: false, keep: false, expires_at: null, film: categories[0] === "Movie", group: title.toLowerCase().replace(/\W/g, ""), owners: [{ user_id: 1, username: "alex", series: Boolean(more.series), keep: Boolean(more.keep) }],
  ...more,
});
const RULES = [
  { id: 1, title: "Wild Coast", channel_id: 12, channel_name: "Tideline", new_only: true, padding_before: 60, padding_after: 180, keep_latest: 5, scheduled: 2 },
  { id: 2, title: "Night Shift", channel_id: 2, channel_name: "City Desk", new_only: true, padding_before: 60, padding_after: 180, keep_latest: 0, scheduled: 1 },
];
const RECORDINGS = [
  recording(1, "recording", airing("Desert Rally: Stage Nine", at(0, 19)), { bytes: 5.2 * GB }),
  recording(2, "scheduled", airing("Wild Coast", at(0, 20)), { series: true }),
  recording(3, "scheduled", airing("The Whale Listeners", at(1, 0))),
  recording(4, "scheduled", airing("Night Shift", at(1, 6)), { series: true }),
  recording(5, "scheduled", airing("The Seed Vault", at(1, 18)), { mine: false, owners: [{ user_id: 2, username: "sam", series: false, keep: false }] }),
  recording(6, "done", airing("Deep Blue", at(-1, 12)), { position_ms: 41 * 60e3 }),
  recording(7, "done", airing("Night Shift", at(-2, 6)), { series: true, keep: true, episode: 3, subtitle: "Bread Before Dawn" }),
  recording(8, "done", airing("Owl Hours", at(-3, 12))),
  recording(9, "done", airing("Meteor Year", at(-4, 12)), { watched: true }),
];

/** Channels and a guide with the same evening on at any hour, and what is recorded of it. */
export const LIVE = {
  "GET /api/live/browse": (list) => ({ ...list, channels: list.channels.map(onNow) }),
  "GET /api/live/channels/*": (channel) => onNow(channel),
  "GET /api/live/guide": (guide, { query }) => ({
    ...guide,
    programs: Object.fromEntries(query.get("ids").split(",").map((id) => [id, programs(channels[id - 1], Number(id), Number(query.get("from")), Number(query.get("to"))).map(marked)])),
  }),
  "GET /api/live/recordings": RECORDINGS,
  "GET /api/live/rules": RULES,
  "GET /api/live/recordings/space": {
    used_bytes: RECORDINGS.reduce((sum, r) => sum + r.bytes, 0), recordings: 5, max_bytes: null, could_take_bytes: 1200 * GB, min_free_auto: true, min_free_bytes: 10 * GB, keep_days: 30, make_room: false,
    folders: [{ path: "/recordings", free_bytes: 1300 * GB, total_bytes: 4000 * GB, min_free_bytes: 100 * GB, found: true, on_data_disk: false }],
  },
  "GET /api/live/tuners": [],
  "POST /api/live/sources/test": { channels: 248, groups: 12, guide_url: "https://tv.example.com/guide.xml.gz", account: null, device: null },
};
function onNow(channel) {
  const [on, next] = programs(channels[channel.id - 1], channel.id, at(0, 20.25), at(1, 20)).map(marked);
  return { ...channel, now: on, next };
}
function marked(p) {
  const r = RECORDINGS.find((r) => r.channel_id === p.channel_id && r.start === p.start && r.state !== "done");
  return { ...p, recording: r?.state ?? null, series_rule: RULES.some((rule) => rule.title === p.title && rule.channel_id === p.channel_id) };
}

// ---------------------------------------------------------------- libraries

const match = (tmdb_id, title, year, overview, art) => ({ tmdb_id, title, original_title: null, year, overview, poster_url: art ? `/api/art/${art}` : null });

/** What Fix match finds for Saltwater. */
export const MATCHES = {
  "GET /api/items/*/matches": [
    match(910021, "Saltwater", 2022, "Two estranged brothers spend one last season at sea on their mother's fishing boat.", "saltwater-poster"),
    match(910022, "Salt Water", 1998, "A lifeguard and a marine biologist disagree about everything except the tide.", "wild-coast-s1e2"),
    match(910023, "The Saltwater Season", 2011, "Four friends rent a leaking beach house for one summer, and stay for six.", "harbor-town-s1e3"),
  ],
};

// ---------------------------------------------------------------- the server

/** A key of a service, as no service gives it. */
const KEY = "0123456789abcdef0123456789abcdef";

// A small home server with Intel graphics, in Docker.
const ENCODERS = ["h264_qsv", "hevc_qsv", "h264_vaapi", "hevc_vaapi", "libx264", "libx265"];
const ago = (hours) => Math.floor(Date.now() / 1000) - Math.round(hours * HOUR);

/** The server as a small one at home, whatever computer the pictures are taken on. */
export const SERVER = {
  "GET /api/system": (s) => ({
    ...s, os: "linux", arch: "x86_64", uptime_secs: 12.2 * 24 * HOUR, data_dir: "/config", tmdb_key: true, transcode_dir: { default: "/config/transcode", fixed: false, in_use: "/config/transcode", next: null, problem: null },
    transcoder: {
      ...s.transcoder, accels: ["qsv", "vaapi"], active_encoder: "h264_qsv", encoders: ENCODERS, hwaccels: ["qsv", "vaapi", "vulkan", "opencl"], ffmpeg_version: "9.0.2", active_jobs: 1, max_jobs: 8, url: "",
      memory: { available: true, budget_bytes: 2 * GB, reason: null }, with_accel: { ...s.transcoder.with_accel, auto: { ...s.transcoder.with_accel.auto, hdr_to_sdr: false } },
    },
  }),
  "GET /api/settings": (s) => ({ ...s, tmdb_api_key: KEY }),
  "GET /api/system/storage": { blobs: 214, blob_bytes: 0.31 * GB, media_folders: 94, media_bytes: 2.6 * GB, cache_bytes: 0.74 * GB },
  "GET /api/system/backups": {
    health: { ok: true, checked_at: ago(5) },
    backups: [5, 29, 53].map((h) => {
      const name = `pley-${new Date((ago(h)) * 1000).toISOString().replace(/T(\d\d):(\d\d).*/, "-$1$2")}.db`;
      return { name, path: `/config/backups/${name}`, bytes: 18.4e6 - h * 9e3, created_at: ago(h) };
    }),
  },
  "GET /api/network": {
    web: ["192.168.1.10:7539", "100.64.0.10:7539"], plex: [], plex_on_web: true, jellyfin: [], jellyfin_on_web: true, discovery: true, bonjour: false, bonjour_adapters: [], bonjour_host_name: "",
    fixed: { web: false, plex: false, jellyfin: false, discovery: false, bonjour: false },
    listeners: [["web", "192.168.1.10:7539"], ["web", "100.64.0.10:7539"], ["discovery", "192.168.1.10:7539"]].map(([kind, address]) => ({ kind, address, error: null })),
    adapters: [
      { name: "Ethernet", description: null, up: true, addresses: ["192.168.1.10"], network: { name: "Home network", kind: "private" } },
      { name: "Tailscale", description: null, up: true, addresses: ["100.64.0.10"], network: null },
      { name: "Wi-Fi", description: null, up: true, addresses: ["192.168.1.11"], network: { name: "Home network", kind: "private" } },
    ],
    bonjour_host_default: "pley-home", container_network: false, config_file: "/config/pley.toml", windows: false,
  },
};

const CONVERTED = {
  job_id: "f4c1", state: "running", video: "transcode", audio: "transcode", video_in: "HEVC 4K HDR10", video_out: "H.264 1080p", audio_in: "E-AC3 5.1", audio_out: "AAC 2.0",
  encoder: "h264_qsv", decoder: "qsv", pipeline: "gpu", tonemap: "vpp_qsv", tonemap_quality: null, subtitle_burn: false, speed: 5.8, fps: 139, transcoded_ms: 2.6e6, segments_ready: 652, segments_total: 1725, bitrate_out: 12e6, last_error: null,
};
/** Two people watch: [direct], as it is, and [converted], which the graphics card converts. */
export const WATCHED = (direct, converted) => {
  const session = (n, user_id, username, device, item, position_ms, more) => ({
    session_id: `made-up-${n}`, kind: "item", user_id, username, device, player: "pley", item, position_ms, state: "playing", age_ms: 0, started_at: ago(1), updated_at: ago(0), method: "direct", transcode: null, ...more,
  });
  // Five minutes of a server with something to do, the same each time.
  const wave = (i, size) => (Math.sin(i / 7) + Math.sin(i / 3.1) / 2 + Math.sin(i * 1.7) / 3) * size;
  return {
    ...SERVER,
    "GET /api/activity": {
      scans: [], first_scans_done: [], analysis: null, seasons_pending: 0, previews_pending: 0, previews_running: 0, library_work: null,
      sessions: [
        session(1, 1, "alex", "Living room TV", direct, 0.52 * direct.duration_ms),
        session(2, 2, "sam", "Firefox on macOS", converted, 0.34 * converted.duration_ms, { method: "transcode", transcode: CONVERTED }),
      ],
    },
    "GET /api/transcoder": {
      available: true, version: "0.2.0", uptime_secs: 12.2 * 24 * HOUR, max_jobs: 8, running_processes: 1, hw_processes: 1, max_hw_jobs: 8, work_dir_bytes: 1.9 * GB,
      counters: { jobs_created: 61, jobs_failed: 0, processes_started: 74, process_failures: 0, segments_produced: 41218, segments_served: 40406, bytes_served: 212 * GB, probes: 388, probe_failures: 0, probe_ms_total: 41000, thumbnails: 94, subtitle_extractions: 37, keyframe_scans: 58 },
      jobs: [{ id: "f4c1", label: `${converted.title} (${converted.year})`, owner: "sam", state: "running", created_at_ms: Date.now() - 2.4e6, last_access_ms: Date.now(), restarts: 0, served_bytes: 3.1 * GB, warnings: [], info: CONVERTED }],
    },
    "GET /api/system/resources": {
      available: true, interval_ms: 2000, cpus: 8, memory_total: 16 * 2 ** 30,
      samples: Array.from({ length: 151 }, (_, i) => ({
        at: Date.now() - (150 - i) * 2000, cpu: 21 + wave(i, 4), pley_cpu: 13 + wave(i + 4, 3), memory: 6.1 * 2 ** 30 + wave(i, 4e7), pley_memory: 0.24 * 2 ** 30 + wave(i, 6e6),
        net_in: 0.4e6 + wave(i, 5e4), net_out: 8.4e6 + wave(i, 9e5), pley_out: 7.9e6 + wave(i, 9e5),
      })),
      clients: [
        { user: "alex", device: "Living room TV", address: "192.168.1.31", sent: 6.2e6 },
        { user: "sam", device: "Firefox on macOS", address: "192.168.1.24", sent: 1.6e6 },
      ],
    },
  };
};

const check = (id, status, values = {}, reason = "ok") => ({ id, status, reason, values, detail: null });
export const HEALTH = {
  ...SERVER,
  "GET /api/system/diagnostics": {
    checked_at: ago(0), folders_checked: true,
    checks: [
      check("libraries", "warning", { library: "TV Shows", library_id: 2, folder: "/media/tv" }, "stuck"),
      check("database", "ok"), check("transcoder", "ok", { version: "0.2.0" }), check("hardware", "ok", { name: "Intel Quick Sync" }), check("disk", "ok", { free: 212 * GB, total: 500 * GB, path: "/config", place: "data" }),
      check("watching", "ok"), check("live_tv", "ok", { count: 1 }), check("backups", "ok", { at: ago(5) }), check("network", "ok"), check("memory", "ok", { percent: 38 }), check("secret_key", "ok"),
    ],
    server: { version: "0.2.0", commit: "cc328ecb1", os: "linux", arch: "x86_64", container: true, uptime_secs: 12.2 * 24 * HOUR, transcoder_managed: true, transcoder_version: "0.2.0", ffmpeg_version: "9.0.2" },
  },
  "GET /api/system/logs": { entries: [], before: null, restarted: false, files: [], debug: { available: true, until: null } },
  "GET /api/system/plays": [
    { title: "The Night Train (2024)", item_id: 12, user: "sam", device: "Firefox on macOS", device_kind: "browser", media: "MKV · HEVC 3840×2160 HDR10 · E-AC3 5.1", method: "transcode", reasons: ["HEVC video not supported."], encoder: "h264_qsv", decoder: "qsv", speed: 5.8 },
    { title: "Orbit (2025)", item_id: 6, user: "alex", device: "Living room TV", device_kind: "tv", media: "MKV · HEVC 3840×2160 HDR10 · FLAC 7.1", method: "direct", reasons: [], encoder: null, decoder: null, speed: null },
    { title: "Harbor Town · S1 E3 · The Pier", item_id: 15, user: "mia", device: "Tablet", device_kind: "tablet", media: "MKV · H.264 1920×1080 · E-AC3 5.1", method: "direct", reasons: [], encoder: null, decoder: null, speed: null },
  ].map((play, i) => ({ id: 30 - i, at: ago(0.7 + i * 0.9), api: "pley", max_bitrate: null, answered_ms: 40 + i * 12, failure: null, after: null, player_error: null, transcode_error: null, ...play })),
};

// ---------------------------------------------------------------- Discover and requests

const PEOPLE = { alex: { id: 1, name: "Alex", avatar_url: null, avatar_color: "#38bdf8" }, sam: { id: 2, name: "Sam", avatar_url: null, avatar_color: "#f472b6" }, leo: { id: 4, name: "Leo", avatar_url: null, avatar_color: "#34d399" } };
const day = (days) => new Date((midnight + days * 24 * HOUR) * 1000).toISOString().slice(0, 10);
const named = (title) => elsewhere.find((t) => t.title === title);

/** What of [elsewhere] was asked for, and how it is going. */
const request = (id, title, by, stage, status, more = {}) => {
  const t = named(title);
  return {
    id, kind: t.kind, tmdb_id: t.tmdb_id, title, year: t.year, poster_url: `/api/art/${t.poster}`, backdrop_url: `/api/art/${t.art}`, seasons: t.kind === "show" ? [1] : null, available_seasons: [], anime: false,
    status, stage, stage_at: null, reason: null, note: null, mine: by === "alex", watching: false, watchers: 0, unseen: false, actions: status === "pending" ? ["approve", "decline"] : ["delete"],
    requested_by: PEOPLE[by], decided_by: status === "pending" ? null : PEOPLE.alex, decided_at: status === "pending" ? null : ago(2), created_at: ago(3 + id), updated_at: ago(2), available_at: status === "available" ? ago(1) : null, retry_at: null,
    sent_to: status === "pending" ? null : { service: t.kind === "movie" ? "radarr" : "sonarr", quality_profile: "Ultra-HD", root_folder: t.kind === "movie" ? "/media/movies" : "/media/tv" }, item_id: null, download: null, ...more,
  };
};
const REQUESTS = [
  request(1, "Rain on Lantern Row", "sam", "pending", "pending"),
  request(2, "Station North", "leo", "pending", "pending", { seasons: [1, 2] }),
  request(3, "Perigee", "sam", "downloading", "approved", { download: { progress: 0.64, state: "downloading", eta: ago(-0.4), episodes: 1 } }),
  request(4, "The Fern House", "alex", "available", "available", { available_seasons: [1] }),
];
const STATUS = { "Rain on Lantern Row": "requested", "Station North": "requested", Perigee: "requested", "The Fern House": "library" };

const found = (t) => ({
  kind: t.kind, tmdb_id: t.tmdb_id, title: t.title, year: t.year, overview: t.overview, poster_url: `/api/art/${t.poster}`, backdrop_url: `/api/art/${t.art}`, rating: t.rating,
  status: STATUS[t.title] ?? "none", item_id: null, request_id: REQUESTS.find((r) => r.title === t.title)?.id ?? null,
});
const list = (titles) => ({ page: 1, total_pages: 1, results: titles.map(found) });
const waits = (query) => REQUESTS.filter((r) => (query.get("attention") ? r.status === "pending" : true) && (query.get("mine") ? r.mine : true));

const SUMMARY = { enabled: true, access: "auto", movies_left: null, seasons_left: null, movies_limit: null, seasons_limit: null, movies_next_at: null, seasons_next_at: null, manage: true, pending: 2, failed: 0, unseen: 0, own: 1, changed_at: null, sign_in_again: null };
const PROFILES = [{ id: 4, name: "HD-1080p" }, { id: 5, name: "Ultra-HD" }];

/** Discover and Requests for the administrator, with [elsewhere]'s titles to ask for. */
export const DISCOVER = {
  "GET /api/requests/summary": SUMMARY,
  "GET /api/discover/trending": list(elsewhere),
  "GET /api/discover/movies": list(elsewhere.filter((t) => t.kind === "movie").reverse()),
  "GET /api/discover/shows": list(elsewhere.filter((t) => t.kind === "show").reverse()),
  "GET /api/discover/upcoming": list(elsewhere.filter((t) => t.year === 2026)),
  "GET /api/discover/anime": list([]),
  ...Object.fromEntries(elsewhere.map((t) => [`GET /api/discover/${t.kind}/${t.tmdb_id}`, {
    ...found(t), original_title: null, tagline: null, genres: ["Drama"], release_date: day(-200), runtime_minutes: 112, certification: "PG-13", network: null, show_status: null, anime: false, cast: [],
    seasons: t.kind === "show" ? [{ number: 1, name: "Season 1", episodes: 8, aired: 8, air_date: day(-200), poster_url: null, in_library: 0, requested: false, state: "missing", declined: false, request_id: null }] : null,
    imdb_id: null, declined: null, restriction: null, watching: false, requests: [], movies_left: null, seasons_left: null, movies_next_at: null, seasons_next_at: null,
  }])),
  "GET /api/requests": (_, { query }) => {
    const requests = waits(query);
    return { total: requests.length, counts: Object.fromEntries(["pending", "approved", "declined", "failed", "available"].map((s) => [s, REQUESTS.filter((r) => r.status === s).length])), requests, people: [PEOPLE.alex, PEOPLE.leo, PEOPLE.sam] };
  },
  "GET /api/requests/options": Object.fromEntries([["radarr", "/media/movies"], ["sonarr", "/media/tv"]].map(([service, path]) => [service, {
    quality_profiles: PROFILES, root_folders: [{ path, free_bytes: 1300 * GB }], quality_profile: 5, root_folder: path, anime_quality_profile: null, anime_root_folder: null, error: null,
  }])),
};

/** Settings → Requests with a Radarr that answers. */
export const RADARR = {
  "GET /api/settings": (s) => ({ ...s, tmdb_api_key: KEY, requests: true, radarr_url: "", radarr_api_key_set: false }),
  "POST /api/settings/arr": { version: "6.0.4", quality_profiles: PROFILES, root_folders: [{ path: "/media/movies", free_bytes: 1300 * GB }], language_profiles: [] },
  "GET /api/requests/summary": SUMMARY,
};

// ---------------------------------------------------------------- Import from Plex

const plexLibrary = (key, title, kind, items, groups, folder) => ({
  key, title, kind, items, groups, locations: [folder], pairing: { status: "not_in_pley", library_id: null, folders: [], folders_here: [], folders_found: [{ plex: folder, pley: folder.replace("/data", "/media") }] },
});
const home = (id, title, color, more = {}) => ({
  id, title, admin: false, restricted: false, protected: false, profile_id: null, limits: { max_age: null, max_age_system: null, show_labels: [], hide_labels: [], left_over: [], not_kept: [] }, picture: false, color, ...more,
});
/** A Plex server with three libraries and a household of four, and no library in Pley yet. */
export const PLEX = {
  ...SERVER,
  "GET /api/libraries": [],
  "GET /api/import/plex": { state: "idle", started_at: 0, step: null, done: 0, total: 0, left_secs: null, error: null, report: null, first_pass_done: false, scan: null, steps: [], libraries: [] },
  "GET /api/import/plex/pin": { signed_in: true },
  "GET /api/import/plex/servers": [{ id: "made-up", name: "Living room", owned: true, version: "1.43.0" }],
  "POST /api/import/plex/server": { name: "Living room" },
  "POST /api/import/plex/folder": { state: "found" },
  "GET /api/import/plex/plan": {
    server: "Living room",
    libraries: [plexLibrary("1", "Movies", "movies", 812, null, "/data/movies"), plexLibrary("2", "TV Shows", "shows", 6509, 64, "/data/tv"), plexLibrary("3", "Music", "music", 9241, 318, "/data/music")],
    users: [
      home(1, "Alex", "#38bdf8", { admin: true }), home(2, "Sam", "#f472b6", { protected: true }), home(3, "Mia", "#fbbf24", { restricted: true, limits: { max_age: 11, max_age_system: null, show_labels: [], hide_labels: [], left_over: [], not_kept: [] } }), home(4, "Leo", "#34d399"),
    ],
  },
};

// ---------------------------------------------------------------- devices, tools and apps

const device = (n, name, kind, more = {}) => ({ receiver_id: `made-up-${n}`, device_id: `made-up-${n}`, name, kind, casts: ["item", "live"], ...more });
/** The devices this account can play on. */
export const TVS = { "GET /api/remote/devices": [device(1, "Living room TV", "tv"), device(2, "Bedroom TV", "tv"), device(3, "Tablet", "tablet", { profile: { id: 3, name: "Mia" } })] };

/** An app by another publisher that asks to use an account. */
export const SHELF = {
  "POST /api/oauth/requests": {
    status: "consent", id: "made-up", expires_at: ago(-0.1), client: { id: "https://apps.example.com/shelf/client.json", host: "apps.example.com", name: "Shelf", first_party: false }, redirect: { kind: "app", to: "com.example.apps" }, scopes: ["library", "play"], optional: [],
  },
};

/** An invitation nobody has used. */
export const INVITED = { "GET /api/invites/*": { server_name: "Alex’s Pley", expires_at: ago(-6 * 24) } };
