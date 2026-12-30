// The screenshot library's television: a playlist, a guide and channels that play, made from the library's art and
// channels.mjs and served to this computer alone. The guide runs from six hours ago to two days ahead of when it is
// asked for. Usage: bun live.mjs <out> [port]   (17571)
import { existsSync, mkdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { channels } from "./channels.mjs";
import { renderer } from "./chrome.mjs";
import { maker, write } from "./ffmpeg.mjs";
import { page } from "./shade.mjs";
import { tones } from "./tones.mjs";

const [out, port = "17571"] = process.argv.slice(2);
if (!out) throw new Error("Usage: bun live.mjs <out> [port]");
const base = `http://127.0.0.1:${port}`;
const dir = join(out, "live");
mkdirSync(dir, { recursive: true });
const art = (name) => join(out, "art", `${name}.jpg`);
const xml = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);

// ---------------------------------------------------------------- pictures

// Each channel's mark, in a square of 100.
const GLYPHS = {
  sunrise: `<path d="M22 62a28 28 0 0 1 56 0z"/><path d="M10 74h80M50 12v12M18 30l8 8M82 30l-8 8" fill="none" stroke-width="8" stroke-linecap="round"/>`,
  bars: `<path d="M12 88V46h20v42zM40 88V12h20v76zM68 88V32h20v56z"/>`,
  chart: `<path d="M12 74l24-26 18 14 32-40" fill="none" stroke-width="11" stroke-linecap="round" stroke-linejoin="round"/><circle cx="86" cy="22" r="9"/>`,
  ticket: `<path d="M10 26h80v16a9 9 0 0 0 0 18v16H10V60a9 9 0 0 0 0-18z"/>`,
  moon: `<path d="M62 10a42 42 0 1 0 28 58A36 36 0 0 1 62 10z"/>`,
  flag: `<path d="M22 8h11v84H22z"/><path d="M39 12l46 20-46 20z"/>`,
  peak: `<path d="M6 84l32-60 16 28 10-14 30 46z"/>`,
  boat: `<path d="M8 58h84L76 84H26zM50 12l26 38H24z"/>`,
  blocks: `<path d="M12 52h34v34H12zM54 52h34v34H54zM33 12h34v34H33z"/>`,
  record: `<path fill-rule="evenodd" d="M50 8a42 42 0 1 0 0 84 42 42 0 0 0 0-84zm0 26a16 16 0 1 1 0 32 16 16 0 0 1 0-32z"/>`,
  wave: `<path d="M10 40v20M26 26v48M42 12v76M58 30v40M74 20v60M90 40v20" fill="none" stroke-width="9" stroke-linecap="round"/>`,
  fish: `<path d="M8 50c18-28 46-28 64-4l20-16v40L72 54C54 78 26 78 8 50z"/>`,
  leaf: `<path d="M86 12C40 12 14 34 14 62c0 8 2 14 6 20 4-22 18-38 42-48-18 14-30 32-34 54 34 6 58-20 58-76z"/>`,
  star: `<path d="M50 6l12 32 32 12-32 12-12 32-12-32L6 50l32-12z"/>`,
};
const glyph = (c, size, color) =>
  `<svg width="${size}" height="${size}" viewBox="0 0 100 100"><linearGradient id="${c.id}" x1="0" y1="0" x2="1" y2="1"><stop stop-color="${color ?? c.colors[1]}"/><stop offset="1" stop-color="${color ?? c.colors[0]}"/></linearGradient><g fill="url(#${c.id})" stroke="url(#${c.id})" stroke-width="0">${GLYPHS[c.glyph]}</g></svg>`;

const FONTS = ["Outfit:wght@500;700;800"];
const LOGO = `html,body{background:none}body{font-family:Outfit,"Segoe UI",sans-serif}.logo{width:400px;height:240px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:14px;color:#fff}.logo b{font-weight:800;font-size:52px;line-height:1;letter-spacing:-.01em;white-space:nowrap}`;
const logo = (c) => page(`<div class="logo">${glyph(c, 132)}<b>${c.name}</b></div>`, LOGO, FONTS);

const FRAME = `body{font-family:Outfit,"Segoe UI",sans-serif;color:#fff}
.frame{position:relative;width:1920px;height:1080px;overflow:hidden;background-size:cover}
.bug{position:absolute;right:72px;top:56px;display:flex;align-items:center;gap:16px;font-weight:700;font-size:34px;opacity:.82;filter:drop-shadow(0 2px 10px rgba(0,0,0,.5))}
.low{position:absolute;left:0;right:0;bottom:0;height:420px;background:linear-gradient(transparent,rgba(0,0,0,.72))}
.news{position:absolute;left:96px;right:96px;bottom:84px;display:flex;box-shadow:0 20px 60px rgba(0,0,0,.45)}
.news i{font-style:normal;font-weight:800;font-size:38px;letter-spacing:.06em;padding:0 40px;display:flex;align-items:center}
.news div{flex:1;background:rgba(248,250,252,.96);color:#0f172a;padding:24px 36px 26px}
.news b{display:block;font-weight:700;font-size:52px;line-height:1.15}
.news span{font-weight:500;font-size:32px;color:#475569}
.score{position:absolute;left:72px;top:56px;display:flex;font-weight:700;font-size:38px;border-radius:12px;overflow:hidden;box-shadow:0 12px 40px rgba(0,0,0,.4)}
.score span{padding:14px 24px;background:rgba(15,23,42,.9)}
.playing{position:absolute;left:96px;bottom:92px;border-left:8px solid;padding-left:32px;text-shadow:0 2px 18px rgba(0,0,0,.6)}
.playing b{display:block;font-weight:700;font-size:64px;line-height:1.1}
.playing span{font-weight:500;font-size:38px;opacity:.85}`;
/** A channel's picture as it goes out: the art, and what the channel lays over it. */
function frame(c, name) {
  const over = c.says
    ? `<div class="low"></div><div class="news"><i style="background:${c.colors[0]}">LIVE</i><div><b>${c.says[0]}</b><span>${c.says[1]}</span></div></div>`
    : c.score
      ? `<div class="score">${c.score.filter(Boolean).map((s, i) => `<span${i % 2 ? ` style="background:${c.colors[0]}"` : ""}>${s}</span>`).join("")}</div>`
      : c.playing
        ? `<div class="low"></div><div class="playing" style="border-color:${c.colors[1]}"><b>${c.playing[0]}</b><span>${c.playing[1]}</span></div>`
        : "";
  const picture = `data:image/jpeg;base64,${readFileSync(art(name)).toString("base64")}`;
  return page(`<div class="frame" style="background-image:url(${picture})">${over}<div class="bug">${glyph(c, 46, "#fff")}${c.name}</div></div>`, FRAME, FONTS);
}

const HERE = import.meta.dir;
const stale = (file, ...from) => !existsSync(file) || from.some((f) => statSync(f).mtimeMs > statSync(file).mtimeMs);
const logoOf = (c) => join(dir, `${c.id}.png`);
const framesOf = (c) => c.art.map((name, i) => [name, join(dir, `${c.id}-${i + 1}.jpg`)]);
const code = [join(HERE, "channels.mjs"), join(HERE, "live.mjs")];
const draw = [
  ...channels.filter((c) => stale(logoOf(c), ...code)).map((c) => (r) => r.png(logo(c), 400, 240, logoOf(c))),
  ...channels.flatMap((c) => framesOf(c).filter(([name, file]) => stale(file, art(name), ...code)).map(([name, file]) => (r) => r.jpeg(frame(c, name), 1920, 1080, file))),
];
if (draw.length) {
  const r = await renderer();
  try {
    for (const one of draw) await one(r);
  } finally {
    await r.close();
  }
}

// ---------------------------------------------------------------- streams

const SHOWN = 8;
const FPS = 25;
const { make } = maker(join(dir, "work"));
const streamOf = (c) => join(dir, `${c.id}.ts`);
await Promise.all(
  channels.map((c, n) => {
    const frames = framesOf(c).map(([, file]) => file);
    const seconds = frames.length * SHOWN;
    const wav = join(dir, "work", `tones-${n % 12}.wav`);
    const sound = existsSync(wav) ? wav : write(wav, tones(n % 12));
    return make(streamOf(c), [
      ...frames.flatMap((f) => ["-loop", 1, "-framerate", FPS, "-t", SHOWN, "-i", f]),
      "-stream_loop", -1, "-i", sound,
      "-filter_complex", `${frames.map((_, i) => `[${i}:v]`).join("")}concat=n=${frames.length},scale=out_color_matrix=bt709:out_range=limited,format=yuv420p[v]`,
      "-map", "[v]", "-map", `${frames.length}:a`, "-t", seconds, "-af", `afade=in:d=1,afade=out:st=${seconds - 1}:d=1`,
      "-c:v", "libx264", "-preset", "veryfast", "-crf", 21, "-maxrate", "5M", "-bufsize", "5M", "-g", FPS * 2, "-bf", 0,
      "-color_primaries", "bt709", "-color_trc", "bt709", "-colorspace", "bt709", "-c:a", "aac", "-b:a", "160k", "-ar", 48000,
    ], [...frames, sound]);
  }),
);

const playing = new Set();
/** The channel's loop as a broadcaster sends it: at the speed it plays, at a constant 8 Mbit/s, without an end. */
function stream(c, signal) {
  const p = Bun.spawn(["ffmpeg",
    "-v", "error", "-nostdin", "-readrate", "1", "-readrate_initial_burst", "4", "-stream_loop", "-1", "-i", streamOf(c),
    "-map", "0", "-c", "copy", "-f", "mpegts", "-muxrate", "8M", "-metadata", "service_provider=Pley", "-metadata", `service_name=${c.name}`, "pipe:1",
  ], { stdin: "ignore", stdout: "pipe", stderr: "ignore" });
  playing.add(p);
  p.exited.then(() => playing.delete(p));
  signal.addEventListener("abort", () => p.kill());
  return new Response(p.stdout, { headers: { "content-type": "video/mp2t", "cache-control": "no-store" } });
}

// ---------------------------------------------------------------- playlist and guide

const playlist = () =>
  [
    `#EXTM3U url-tvg="${base}/guide.xml"`,
    ...channels.flatMap((c) => [`#EXTINF:-1 tvg-id="${c.id}" tvg-chno="${c.number}" tvg-logo="${base}/logo/${c.id}.png" group-title="${c.group}",${c.name}`, `${base}/stream/${c.id}.ts`]),
    "",
  ].join("\n");

const HOUR = 3600e3;
const stamp = (ms) => `${new Date(ms).toISOString().replace(/[-:T]/g, "").slice(0, 14)} +0000`;
/** The channel's programs between [from] and [to]: the same at any time it is asked. */
function* schedule(c, from, to) {
  const cycle = c.programs.reduce((sum, [, minutes]) => sum + minutes, 0) * 60e3;
  for (let at = Math.floor(from / cycle) * cycle, i = 0; at < to; i++) {
    const program = c.programs[i % c.programs.length];
    const stop = at + program[1] * 60e3;
    if (stop > from) yield { start: at, stop, program };
    at = stop;
  }
}
function guide() {
  const now = Date.now();
  const shown = channels.map((c) => `<channel id="${c.id}"><display-name>${xml(c.name)}</display-name><icon src="${base}/logo/${c.id}.png"/></channel>`);
  const programs = channels.flatMap((c) =>
    [...schedule(c, now - 6 * HOUR, now + 48 * HOUR)].map(({ start, stop, program: [title, , about, { sub, at, art: picture, live, film, new: fresh } = {}] }) =>
      [
        `<programme start="${stamp(start)}" stop="${stamp(stop)}" channel="${c.id}">`,
        `<title>${xml(title)}</title>`,
        sub ? `<sub-title>${xml(sub)}</sub-title>` : "",
        `<desc>${xml(about)}</desc><category>${film ? "Movie" : c.group}</category>`,
        picture ? `<icon src="${base}/art/${picture}.jpg"/>` : "",
        at ? `<episode-num system="xmltv_ns">${at[0] - 1}.${at[1] - 1}.</episode-num>` : "",
        live ? "<live/>" : "",
        fresh ? "<new/>" : "",
        "</programme>",
      ].join(""),
    ),
  );
  return `<?xml version="1.0" encoding="UTF-8"?>\n<tv generator-info-name="pley screenshot library">\n${[...shown, ...programs].join("\n")}\n</tv>\n`;
}

// Only what the guide names is served.
const pictures = new Set(channels.flatMap((c) => c.programs.map((p) => p[3]?.art).filter(Boolean)));
const server = Bun.serve({
  hostname: "127.0.0.1",
  port: Number(port),
  idleTimeout: 0,
  fetch(req) {
    const [, kind, name = ""] = new URL(req.url).pathname.split("/");
    const id = name.replace(/\.\w+$/, "");
    const channel = channels.find((c) => c.id === id);
    if (kind === "playlist.m3u") return new Response(playlist(), { headers: { "content-type": "audio/x-mpegurl" } });
    if (kind === "guide.xml") return new Response(guide(), { headers: { "content-type": "application/xml" } });
    if (kind === "logo" && channel) return new Response(Bun.file(logoOf(channel)));
    if (kind === "stream" && channel) return stream(channel, req.signal);
    if (kind === "art" && pictures.has(id)) return new Response(Bun.file(art(id)));
    return new Response("Not found", { status: 404 });
  },
});
const stop = () => {
  for (const p of playing) p.kill();
  server.stop(true);
  process.exit(0);
};
process.on("SIGINT", stop);
process.on("SIGTERM", stop);
console.log(`${channels.length} channels: ${base}/playlist.m3u`);
