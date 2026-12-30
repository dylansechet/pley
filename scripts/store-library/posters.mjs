// Movies and shows the library doesn't have, for Discover and Requests: made-up titles, as TMDB would list them. Their
// posters are the library's own stills (art.mjs) with a title set over them.
// [art] is the still and [x] where of it, in percent; [type] is the title's font, size and place.
import { mkdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { renderer } from "./chrome.mjs";
import { slug } from "./catalog.mjs";
import { page } from "./shade.mjs";

const title = (kind, title, year, rating, art, x, type, overview) => ({ kind, title, year, rating, art, x, type, overview, poster: `discover-${slug(title)}` });

export const elsewhere = [
  title("show", "The Night Markets", 2026, 7.8, "starfall-s1e3", 55, { font: "Righteous", size: 80 }, "On a moon with one road, the shops open when the planet rises."),
  title("movie", "The Day It Came Down", 2026, 8.1, "starfall-s2e4", 60, { font: "Oswald:wght@600", size: 74, top: true, upper: true }, "A dead satellite falls out of the sky in front of eleven people on a beach. Only ten of them remember it."),
  title("show", "The Fern House", 2026, 7.9, "the-glasshouse-s1e2", 40, { font: "Abril Fatface", size: 88 }, "Three sisters inherit a botanical garden and the rare plant that somebody wants back."),
  title("movie", "Rain on Lantern Row", 2025, 7.8, "harbor-town-s1e2", 47, { font: "Cormorant Garamond:ital,wght@1,600", size: 84 }, "Two strangers share an umbrella for one street, and then for the rest of the night."),
  title("show", "Station North", 2026, 8.6, "starfall-s2e3", 72, { font: "Josefin Sans:wght@600", size: 76, upper: true, space: 0.16 }, "Four people keep a radio mast alive through a winter that doesn't end when it should."),
  title("movie", "Airlock Nine", 2026, 7.4, "starfall-s2e2", 50, { font: "Michroma", size: 46, upper: true, space: 0.08 }, "The ship was built for eight crews. Someone is living in the ninth section."),
  title("movie", "The Swimming Lesson", 2025, 7.6, "ada-vale", 45, { font: "Yeseva One", size: 70, top: true }, "At sixty-eight, Ines learns to swim, from the least patient teenager on the coast."),
  title("show", "Checksum", 2026, 8.3, "starfall-s1e4", 50, { font: "Space Mono:wght@700", size: 74 }, "An auditor finds a rounding error in a city where every light is counted."),
  title("movie", "Marigold Day", 2025, 7.2, "the-marigolds", 50, { font: "Limelight", size: 78, color: "#fff" }, "The one day a year when nobody in the valley is allowed to be on time."),
  title("show", "Two Suns, One Shadow", 2025, 8.0, "starfall-s2e1", 82, { font: "Cinzel:wght@600", size: 64, upper: true }, "A mapmaker crosses a desert that is a different size each morning."),
  title("movie", "The Fourth Stranger", 2026, 7.7, "low-harbor", 50, { font: "Playfair Display:wght@700", size: 82, top: true }, "Four people answer the same advertisement. It was only ever sent to three."),
  title("movie", "Fog Season", 2025, 6.9, "harbor-town-s1e4", 18, { font: "Poiret One", size: 104, space: 0.04 }, "A ferry pilot retires on the morning the fog comes in, and doesn't leave."),
  title("show", "Kittiwake", 2025, 7.5, "wild-coast-s1e2", 62, { font: "Bebas Neue", size: 142, space: 0.03 }, "A year on one cliff, with forty thousand neighbors and a great deal of noise."),
  title("movie", "City of Small Lights", 2025, 7.3, "harbor-town-s1e6", 52, { font: "DM Serif Display", size: 80 }, "The power fails on an island, and everyone has to say what they were doing."),
  title("movie", "Paper Evidence", 2026, 7.1, "the-glasshouse-s1e3", 45, { font: "Special Elite", size: 80 }, "A retired judge reads the diary she once ruled couldn't exist."),
  title("movie", "Perigee", 2026, 8.0, "starfall-s1e5", 55, { font: "Jura:wght@700", size: 92, upper: true, space: 0.12, top: true }, "The last repair crew in orbit has one part left, and two things to fix."),
  title("movie", "The Long Pier", 2025, 7.0, "harbor-town-s1e3", 92, { font: "Fjalla One", size: 100, upper: true }, "Every summer the pier gets one plank longer. This year somebody walks to the end of it."),
  title("show", "The Ninth Sleeper", 2025, 7.7, "starfall-s1e1", 55, { font: "Rajdhani:wght@700", size: 86, upper: true, space: 0.06 }, "Eight people wake up aboard a ship with nine beds, all of them warm."),
].map((t, i) => ({ ...t, tmdb_id: 910100 + i }));

/** Draws their posters into [to] from the library's artwork, in [art]. */
export async function drawPosters(art, to) {
  mkdirSync(to, { recursive: true });
  const r = await renderer();
  try {
    for (const t of elsewhere) {
      const { font, size, top, upper, space = 0, color = "#fff" } = t.type;
      const [family] = font.split(":");
      const still = `data:image/jpeg;base64,${readFileSync(join(art, `${t.art}.jpg`)).toString("base64")}`;
      const shade = color === "#fff" ? `linear-gradient(${top ? "to bottom" : "to top"},rgba(4,6,14,.82),rgba(4,6,14,.3) 34%,transparent 55%)` : "none";
      const style = `.poster{position:relative;width:600px;height:900px;background:${shade},url(${still}) ${t.x}% 50%/cover;overflow:hidden}
.poster b{position:absolute;left:36px;right:36px;${top ? "top:64px" : "bottom:72px"};text-align:center;text-wrap:balance;color:${color};font:${/ital/.test(font) ? "italic " : ""}${font.match(/(\d{3})$/)?.[1] ?? 400} ${size}px/1.04 "${family}";letter-spacing:${space}em;${upper ? "text-transform:uppercase;" : ""}text-shadow:0 2px 24px rgba(0,0,0,${color === "#fff" ? 0.45 : 0})}`;
      await r.jpeg(page(`<div class="poster"><b>${t.title}</b></div>`, style, [font]), 600, 900, join(to, `${t.poster}.jpg`));
    }
  } finally {
    await r.close();
  }
}
