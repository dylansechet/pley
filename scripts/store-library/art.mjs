// Draws the screenshot library's artwork into <out>/art/ from its scenes (scenes/<scene>.glsl): a film's or show's
// backdrop, its episodes' stills and its poster, an album's or audiobook's cover, and an artist's picture. Posters
// and covers have their title set over the scene by scenes/<scene>.mjs.
// Usage: bun art.mjs <out> [scene …]   with scenes named, only their titles are drawn
import { existsSync, mkdirSync } from "node:fs";
import { join } from "node:path";
import { artists, books, movies, shows, slug } from "./catalog.mjs";
import { renderer } from "./chrome.mjs";
import { hasScene, page, sceneHtml } from "./shade.mjs";

const [out, ...only] = process.argv.slice(2);
if (!out) throw new Error("Usage: bun art.mjs <out> [scene …]");
mkdirSync(join(out, "art"), { recursive: true });
const art = (name) => join(out, "art", name);

const r = await renderer();
const picture = (scene, v, w, h, file) => r.jpeg(page(sceneHtml({ scene, w, h, v })), w, h, art(file));
/** The scene with [words] (title, tagline, artist…) set over it, or alone when it has no type of its own. */
async function titled(scene, words, w, h, file, v = 0) {
  const type = join(import.meta.dir, "scenes", `${scene}.mjs`);
  if (!existsSync(type)) return picture(scene, v, w, h, file);
  const { fonts, style, body } = (await import(type)).default(words);
  const over = `.poster{position:absolute;inset:0;width:${w}px;height:${h}px;overflow:hidden;color:#fff}${style}`;
  await r.jpeg(page(sceneHtml({ scene, w, h, v }) + `<div class="poster">${body}</div>`, over, fonts), w, h, art(file), 92);
}
const poster = (t, file, label, v) =>
  titled(t.scene, { title: t.title, tagline: label ? "" : (t.tagline ?? ""), year: t.year, label: label ?? "" }, 1000, 1500, file, v);

/** Everything to draw: its name, the scene it is drawn from, and how. */
const drawings = [
  ...[...movies, ...shows].map((t) => ({
    name: t.title,
    scene: t.scene,
    async draw() {
      const name = slug(t.title);
      await poster(t, `${name}-poster.jpg`);
      await picture(t.scene, 0, 1920, 1080, `${name}-fanart.jpg`);
      for (const [n, episodes] of (t.seasons ?? []).entries()) {
        await poster(t, `${name}-season${n + 1}.jpg`, `Season ${n + 1}`, n * 20 + 1);
        for (const e of episodes.keys()) await picture(t.scene, 1 + n * 20 + e, 1280, 720, `${name}-s${n + 1}e${e + 1}.jpg`);
      }
    },
  })),
  ...artists.map(({ name, albums: [first] }) => ({ name, scene: first.scene, draw: () => picture(first.scene, 1, 1000, 1000, `${slug(name)}.jpg`) })),
  ...artists.flatMap((a) =>
    a.albums.map(({ title, scene }) => ({ name: `${title}, ${a.name}`, scene, draw: () => titled(scene, { title, artist: a.name }, 1000, 1000, `${slug(title)}-cover.jpg`) })),
  ),
  ...books.map(({ title, author, series, scene }) => ({ name: `${title}, ${author}`, scene, draw: () => titled(scene, { title, author, series }, 1000, 1000, `${slug(title)}-cover.jpg`) })),
];

let failed = false;
try {
  for (const { name, scene, draw } of drawings.filter((d) => only.length === 0 || only.includes(d.scene))) {
    if (!hasScene(scene)) {
      console.warn(`${name}: no scenes/${scene}.glsl, not drawn`);
      failed = true;
      continue;
    }
    const start = performance.now();
    await draw();
    console.log(`${name}: ${((performance.now() - start) / 1000).toFixed(1)} s`);
  }
} catch (e) {
  console.error(e);
  failed = true;
} finally {
  await r.close();
}
process.exit(failed ? 1 : 0);
