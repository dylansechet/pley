// Lays out <out>/media from <out>/art and catalog.mjs: Movies and Shows, with their pictures and NFO files, Music
// and Audiobooks. The videos hold their picture for their length. What is there already is kept, unless its picture
// or its details changed. Usage: bun media.mjs <out>
import { spawnSync } from "node:child_process";
import { closeSync, copyFileSync, existsSync, ftruncateSync, mkdirSync, openSync, readSync, statSync, writeSync } from "node:fs";
import { join } from "node:path";
import { artists, books, movies, shows, slug } from "./catalog.mjs";
import { maker, write } from "./ffmpeg.mjs";
import { tones } from "./tones.mjs";

const out = process.argv[2];
if (!out) throw new Error("Usage: bun media.mjs <out>");
const started = performance.now();
const art = (n) => join(out, "art", n);
const work = join(out, "work");
const folder = (...parts) => {
  const dir = join(out, "media", ...parts);
  mkdirSync(dir, { recursive: true });
  return dir;
};
const { make, count } = maker(work);
const two = (n) => String(n).padStart(2, "0");
/** A number from 0 to 1, always the same for [text]. */
const chance = (text) => (Bun.hash.crc32(text) % 1000) / 1000;

const copyArt = (name, to) => {
  if (!existsSync(to) || statSync(to).mtimeMs < statSync(art(name)).mtimeMs) copyFileSync(art(name), to);
};

// ---------------------------------------------------------------- pieces: a few seconds of each picture and sound

const FPS = "24000/1001";
// How long a piece is: shorter ones are made sooner, but take more room in the files, where each starts with a keyframe.
const HD_FRAMES = 240;
const UHD_FRAMES = 120;
/** One frame, held. */
const HELD = `loop=-1:1,setpts=N/(${FPS})/TB,fps=${FPS}`;
const X265 = [
  "log-level=error", `keyint=${UHD_FRAMES}`, `min-keyint=${UHD_FRAMES}`, "scenecut=0", "bframes=0", "open-gop=0", "repeat-headers=1", "hdr10=1", "hdr10-opt=1",
  "colorprim=bt2020", "transfer=smpte2084", "colormatrix=bt2020nc", "range=limited",
  "master-display=G(13250,34500)B(7500,3000)R(34000,16000)WP(15635,16450)L(10000000,50)", "max-cll=1000,400",
].join(":");

/** The picture [name] as 1080p H.264, or as 4K HEVC in HDR10 with its white at 203 cd/m². */
const picture = (name, uhd) =>
  uhd
    ? make(join(work, `${name}.uhd.mkv`), [
        "-i", art(name),
        "-vf", `format=gbrp,setparams=range=pc:color_primaries=bt709:color_trc=iec61966-2-1:colorspace=gbr,zscale=w=3840:h=2160:f=lanczos,zscale=t=linear:npl=203,format=gbrpf32le,zscale=p=bt2020:t=smpte2084:m=bt2020nc:r=limited:npl=203,format=yuv420p10le,${HELD}`,
        "-frames:v", UHD_FRAMES, "-c:v", "libx265", "-preset", "superfast", "-crf", "20", "-x265-params", X265,
        "-color_primaries", "bt2020", "-color_trc", "smpte2084", "-colorspace", "bt2020nc",
      ], [art(name)])
    : make(join(work, `${name}.hd.mkv`), [
        "-i", art(name), "-vf", `scale=1920:1080:out_color_matrix=bt709:out_range=limited,format=yuv420p,${HELD}`,
        "-frames:v", HD_FRAMES, "-c:v", "libx264", "-preset", "veryfast", "-tune", "stillimage", "-crf", "20", "-g", HD_FRAMES, "-bf", "0",
        "-color_primaries", "bt709", "-color_trc", "bt709", "-colorspace", "bt709",
      ], [art(name)]);

/** Silence, in [layout]. */
const silence = (name, layout, ...codec) =>
  make(join(work, `${name}.mka`), ["-f", "lavfi", "-i", `anullsrc=cl=${layout}:r=48000`, "-t", "10.24", ...codec], []);
const [flac71, eac351, aac51, aac20] = await Promise.all([
  silence("flac-7.1", "7.1", "-c:a", "flac", "-sample_fmt", "s32", "-bits_per_raw_sample", "24"),
  silence("eac3-5.1", "5.1(side)", "-c:a", "eac3", "-b:a", "256k"),
  silence("aac-5.1", "5.1", "-c:a", "aac", "-b:a", "384k"),
  silence("aac-2.0", "stereo", "-c:a", "aac", "-b:a", "128k"),
]);

// ---------------------------------------------------------------- videos

/** Chapters called [names] over [from] to [to] seconds, of uneven lengths. */
function spread(names, from, to) {
  const weights = names.map((n) => 0.7 + 0.6 * chance(n));
  const total = weights.reduce((a, b) => a + b);
  let at = from;
  return names.map((title, i) => ({ title, start: at, end: (at = i === names.length - 1 ? to : at + ((to - from) * weights[i]) / total) }));
}
const escaped = (s) => String(s).replace(/[=;#\\\n]/g, "\\$&");
/** Tags and chapters, in ffmpeg's own format. */
const ffmetadata = (name, chapters, tags = {}) =>
  write(join(work, `${name}.ffmeta`), [
    ";FFMETADATA1",
    ...Object.entries(tags).map(([k, v]) => `${k}=${escaped(v)}`),
    ...chapters.flatMap((c) => ["[CHAPTER]", "TIMEBASE=1/1000", `START=${Math.round(c.start * 1000)}`, `END=${Math.round(c.end * 1000)}`, `title=${escaped(c.title)}`]),
    "",
  ].join("\n"));

const clock = (s) => `${two(Math.floor(s / 3600))}:${two(Math.floor(s / 60) % 60)}:${two(Math.floor(s) % 60)},${String(Math.round((s % 1) * 1000)).padStart(3, "0")}`;
const SOUNDS = ["[wind]", "[door closes]", "[soft music]", "[footsteps]"];
/** Subtitles: [lines] over and over for [seconds]; with [sounds], what is heard between them too. */
function subtitles(name, lines, seconds, sounds = false) {
  const cues = [];
  for (let at = 4; at + 8 < seconds; at += 8) {
    cues.push([at, at + 3.8, lines[cues.length % lines.length]]);
  }
  const said = sounds ? cues.flatMap(([a, b, line], i) => (i % 3 ? [[a, b, line]] : [[a, b, line], [b + 0.6, b + 2.4, SOUNDS[(i / 3) % SOUNDS.length]]])) : cues;
  return write(join(work, `${name}.srt`), said.map(([a, b, line], i) => `${i + 1}\n${clock(a)} --> ${clock(b)}\n${line}\n`).join("\n"));
}

/**
 * Makes the Matroska file [file] as large as a real one of [mbps]: empty elements after its last one, which take no
 * room on the disk (a sparse file). Players skip them. Each is under 2 GB, the most ffmpeg skips at once.
 */
function pad(file, seconds, mbps) {
  if (process.platform === "win32" && spawnSync("fsutil", ["sparse", "setflag", file.replaceAll("/", "\\")]).status !== 0) return;
  const { size } = statSync(file);
  const room = Math.round((mbps * 1e6 * seconds) / 8) - size;
  if (room < 2 ** 20) return;
  const step = 2 ** 30;
  const target = size + room + (room % step < 9 ? 9 : 0);
  const length = (n) => {
    const b = Buffer.alloc(8);
    b.writeBigUInt64BE((1n << 56n) | BigInt(n));
    return b;
  };
  const fd = openSync(file, "r+");
  const head = Buffer.alloc(4096);
  readSync(fd, head, 0, head.length, 0);
  // The segment, which holds everything, ends where the file does.
  const segment = head.indexOf(Buffer.from([0x18, 0x53, 0x80, 0x67])) + 4;
  writeSync(fd, length(target - segment - 8), 0, 8, segment);
  ftruncateSync(fd, target);
  for (let at = size; at < target; at += step) {
    const empty = Buffer.concat([Buffer.from([0xec]), length(Math.min(step, target - at) - 9)]);
    writeSync(fd, empty, 0, empty.length, at);
  }
  closeSync(fd);
}

const LANGUAGES = { eng: "English", fra: "Français", spa: "Español" };

/** A video of [image] for [seconds]: its sound, subtitles and chapters are [t]'s, as catalog.mjs says. */
async function video(file, image, seconds, t, { uhd, chapters, name, episode = false }) {
  const audio = [
    ...(t.sound === 7.1 ? [[flac71, "eng", "Surround 7.1"]] : []),
    [episode ? aac51 : eac351, "eng", "Surround 5.1"],
    ...(t.dub ? [[eac351, "fra", "Surround 5.1"]] : []),
    ...(t.commentary ? [[aac20, "eng", "Director's Commentary"]] : []),
  ];
  const texts = Object.entries(t.lines).flatMap(([language, lines]) => [
    [subtitles(`${name}.${language}`, lines, seconds), language, LANGUAGES[language], "0"],
    ...(language === "eng" && !episode ? [[subtitles(`${name}.sdh`, lines, seconds, true), language, "English (SDH)", "hearing_impaired"]] : []),
  ]);
  const picked = await picture(image, uhd);
  const inputs = [picked, ...audio.map(([f]) => f)];
  const details = ffmetadata(name, chapters);
  const from = [...inputs, ...texts.map(([f]) => f), details];
  const last = from.length - 1;
  const mbps = uhd ? (episode ? 14 : 46) + 12 * chance(name) : (episode ? 4.5 : 8) + 3 * chance(name);
  await make(file, [
    ...inputs.flatMap((f) => ["-stream_loop", "-1", "-i", f]),
    ...texts.flatMap(([f]) => ["-i", f]),
    "-i", details,
    ...from.slice(0, -1).flatMap((_, i) => ["-map", i]),
    "-map_metadata", last, "-map_chapters", last, "-t", seconds, "-c", "copy",
    ...audio.flatMap(([, language, title], i) => [`-metadata:s:a:${i}`, `language=${language}`, `-metadata:s:a:${i}`, `title=${title}`, `-disposition:a:${i}`, i ? "0" : "default"]),
    ...texts.flatMap(([, language, title, disposition], i) => [`-metadata:s:s:${i}`, `language=${language}`, `-metadata:s:s:${i}`, `title=${title}`, `-disposition:s:${i}`, disposition]),
  ], from, (made) => pad(made, seconds, mbps));
}

const STUDIOS = ["Lantern Pictures", "Northlight Films", "Tidewater Studios", "Blue Hour Media"];
const day = (y, i) => `${y}-${two(1 + ((i * 5) % 12))}-${two(3 + ((i * 7) % 25))}`;
const xml = (s) => String(s).replace(/[&<>]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;" })[c]);
/** An NFO file, which Pley reads the title's details from. Locked, so nothing is looked up online. */
const nfo = (file, kind, fields) =>
  write(file, `<?xml version="1.0" encoding="UTF-8"?>\n<${kind}>\n${Object.entries({ ...fields, lockdata: true }).flatMap(([k, v]) => (v === undefined ? [] : [v].flat().map((one) => `  <${k}>${xml(one)}</${k}>\n`))).join("")}</${kind}>\n`);

const jobs = [];
for (const [i, m] of movies.entries()) {
  const full = `${m.title} (${m.year})`;
  const dir = folder("Movies", full);
  const name = slug(m.title);
  copyArt(`${name}-poster.jpg`, join(dir, "poster.jpg"));
  copyArt(`${name}-fanart.jpg`, join(dir, "fanart.jpg"));
  nfo(join(dir, "movie.nfo"), "movie", {
    title: m.title, year: m.year, premiered: day(m.year, i), plot: m.summary, tagline: m.tagline, mpaa: m.rating, genre: m.genres, studio: STUDIOS[i % 4], rating: m.score,
  });
  const seconds = m.minutes * 60;
  const chapters = [...spread(m.chapters, 0, seconds - 300), { title: "End Credits", start: seconds - 300, end: seconds }];
  const image = `${name}-fanart.jpg`;
  if (m.versions) {
    for (const uhd of [true, false]) {
      const quality = uhd ? "2160p" : "1080p";
      jobs.push(video(join(dir, `${full} - ${quality}.mkv`), image, seconds, m, { uhd, chapters, name: `${name}-${quality}` }));
    }
  } else jobs.push(video(join(dir, `${full}.mkv`), image, seconds, m, { uhd: m.uhd, chapters, name }));
}
for (const [i, s] of shows.entries()) {
  const full = `${s.title} (${s.year})`;
  const dir = folder("Shows", full);
  const name = slug(s.title);
  copyArt(`${name}-poster.jpg`, join(dir, "poster.jpg"));
  copyArt(`${name}-fanart.jpg`, join(dir, "fanart.jpg"));
  nfo(join(dir, "tvshow.nfo"), "tvshow", {
    title: s.title, year: s.year, premiered: day(s.year, i), plot: s.summary, mpaa: s.rating, genre: s.genres, studio: STUDIOS[(i + 2) % 4], rating: s.score,
  });
  for (const [n, episodes] of s.seasons.entries()) {
    const season = folder("Shows", full, `Season ${two(n + 1)}`);
    copyArt(`${name}-season${n + 1}.jpg`, join(dir, `season${two(n + 1)}-poster.jpg`));
    nfo(join(season, "season.nfo"), "season", { title: `Season ${n + 1}`, seasonnumber: n + 1 });
    for (const [e, [title, plot]] of episodes.entries()) {
      const file = join(season, `${s.title} - S${two(n + 1)}E${two(e + 1)} - ${title}`);
      nfo(`${file}.nfo`, "episodedetails", { title, season: n + 1, episode: e + 1, plot, aired: day(s.year + n, e), rating: (s.score - 0.4 + 0.8 * chance(title)).toFixed(1) });
      const still = `${name}-s${n + 1}e${e + 1}`;
      copyArt(`${still}.jpg`, `${file}-thumb.jpg`);
      const seconds = (42 + ((e * 7 + n * 3) % 12)) * 60;
      const intro = 70 + Math.round(60 * chance(title));
      const chapters = [
        { title: "Cold Open", start: 0, end: intro },
        { title: "Intro", start: intro, end: intro + 48 },
        ...spread(["Part One", "Part Two", "Part Three"], intro + 48, seconds - 55),
        { title: "Credits", start: seconds - 55, end: seconds },
      ];
      jobs.push(video(`${file}.mkv`, `${still}.jpg`, seconds, s, { uhd: s.uhd, chapters, name: still, episode: true }));
    }
  }
}

// ---------------------------------------------------------------- music and audiobooks

/** One of twelve loops of quiet chords. */
const loops = new Map();
function loop(n) {
  const file = join(work, `tones-${n % 12}.wav`);
  if (!loops.has(file)) loops.set(file, existsSync(file) ? file : write(file, tones(n % 12)));
  return file;
}
const COVER = ["-c:v", "copy", "-disposition:v", "attached_pic", "-metadata:s:v", "title=Album cover", "-metadata:s:v", "comment=Cover (front)"];

for (const [a, artist] of artists.entries()) {
  copyArt(`${slug(artist.name)}.jpg`, join(folder("Music", artist.name), "artist.jpg"));
  for (const [b, album] of artist.albums.entries()) {
    const dir = folder("Music", artist.name, `${album.title} (${album.year})`);
    const cover = art(`${slug(album.title)}-cover.jpg`);
    copyArt(`${slug(album.title)}-cover.jpg`, join(dir, "cover.jpg"));
    for (const [t, [title, seconds]] of album.tracks.entries()) {
      const tags = { title, artist: artist.name, album_artist: artist.name, album: album.title, date: album.year, genre: album.genre, track: `${t + 1}/${album.tracks.length}` };
      const file = join(dir, `${two(t + 1)} - ${title}.${album.format}`);
      const sound = loop(a * 5 + b * 3 + t);
      jobs.push(make(file, [
        "-stream_loop", "-1", "-i", sound, "-i", cover, "-map", "0:a", "-map", "1:v", "-t", seconds,
        "-af", `afade=in:d=2,afade=out:st=${seconds - 6}:d=6`,
        ...(album.format === "flac" ? ["-c:a", "flac"] : ["-c:a", "aac", "-b:a", "256k", "-aac_coder", "fast"]),
        ...COVER, ...Object.entries(tags).flatMap(([k, v]) => ["-metadata", `${k}=${v}`]),
      ], [sound, cover]));
    }
  }
}

const reading = make(join(work, "reading.mka"), ["-i", loop(0), "-af", "volume=-14dB", "-ac", "1", "-c:a", "aac", "-b:a", "64k", "-aac_coder", "fast"], [loop(0)]);
for (const b of books) {
  const dir = folder("Audiobooks", b.author, ...(b.series ? [b.series, `${b.index} - ${b.title}`] : [b.title]));
  const cover = art(`${slug(b.title)}-cover.jpg`);
  copyArt(`${slug(b.title)}-cover.jpg`, join(dir, "cover.jpg"));
  const seconds = b.minutes * 60;
  const details = ffmetadata(slug(b.title), spread(b.chapters, 0, seconds), {
    title: b.title, album: b.title, artist: b.author, album_artist: b.author, composer: b.narrators.join(" & "), genre: b.genre, date: b.year, description: b.summary,
    ...(b.series ? { grouping: `${b.series} #${b.index}` } : {}),
  });
  jobs.push(
    reading.then((sound) =>
      make(join(dir, `${b.title}.m4b`), [
        "-stream_loop", "-1", "-i", sound, "-i", cover, "-i", details, "-map", "0:a", "-map", "1:v", "-map_metadata", "2", "-map_chapters", "2", "-t", seconds,
        "-c:a", "copy", ...COVER,
      ], [sound, cover, details]),
    ),
  );
}

await Promise.all(jobs);
console.log(`${count()} files made in ${Math.round((performance.now() - started) / 1000)} s`);
