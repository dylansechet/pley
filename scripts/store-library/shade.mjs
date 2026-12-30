// Draws a scene of the screenshot library: scenes/<name>.glsl, a shader that answers a color for each point,
// averaged over many samples, then given a lens's glow, a film curve and a little grain.
//
// To try one: bun shade.mjs <scene> <file.jpg> [--size 960x540] [--v 0] [--time 0] [--samples 48]
import { existsSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { renderer } from "./chrome.mjs";

const HERE = dirname(fileURLToPath(import.meta.url));
const scenes = (name) => join(HERE, "scenes", name);

/** Whether scenes/<name>.glsl exists. */
export const hasScene = (name) => existsSync(scenes(`${name}.glsl`));

const VERTEX = `#version 300 es
void main() { gl_Position = vec4(vec2((gl_VertexID << 1) & 2, gl_VertexID & 2) * 2.0 - 1.0, 0.0, 1.0); }`;

const FINISH = `#version 300 es
precision highp float;
uniform sampler2D uSum;
uniform vec2 uRes;
uniform float uCount;
out vec4 color;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec3 film(vec3 x) { return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }
vec3 at(vec2 uv, float lod) {
  // Four taps, so the coarse levels of the glow don't show their squares.
  vec2 o = 0.5 * exp2(lod) / uRes;
  return 0.25 * (textureLod(uSum, uv + o, lod).rgb + textureLod(uSum, uv - o, lod).rgb
    + textureLod(uSum, uv + vec2(o.x, -o.y), lod).rgb + textureLod(uSum, uv + vec2(-o.x, o.y), lod).rgb);
}
void main() {
  vec2 uv = gl_FragCoord.xy / uRes;
  vec3 c = textureLod(uSum, uv, 0.0).rgb;
  vec3 glow = vec3(0.0);
  for (int i = 2; i < 8; i++) glow += at(uv, float(i)) / 6.0;
  c = mix(c, glow, 0.12) / uCount;
  vec2 q = uv - 0.5;
  c *= 1.0 - 0.55 * smoothstep(0.35, 0.95, length(q * vec2(1.05, 1.15)) * 1.25);
  c = pow(film(c), vec3(1.0 / 2.2));
  c += (hash(gl_FragCoord.xy) - 0.5) * 0.022;
  color = vec4(c, 1.0);
}`;

/** The canvas and script that draw a scene, for a page of their own or under a poster's title. */
export function sceneHtml({ scene, w, h, v = 0, time = 0, samples = 48 }) {
  const fragment = `#version 300 es
precision highp float;
precision highp int;
uniform vec2 uRes;      // the picture's size, in pixels
uniform float uSample;  // which sample this is, from 0
uniform float uV;       // the variation: 0 the key art, 1 and up an episode's still
uniform float uTime;    // seconds, for a scene that moves
uniform float uPoster;  // 1 for a poster (taller than wide), 0 for a wide picture
out vec4 color;
${readFileSync(scenes("lib.glsl"), "utf8")}
${readFileSync(scenes(`${scene}.glsl`), "utf8")}
void main() {
  seed(gl_FragCoord.xy, uSample);
  vec2 px = gl_FragCoord.xy + rand2() - 0.5;
  vec2 uv = px / uRes;
  vec2 p = (2.0 * px - uRes) / uRes.y;
  vec3 c = scene(p, uv);
  color = vec4(any(isnan(c)) || any(isinf(c)) ? vec3(0.0) : clamp(c, 0.0, 60.0), 1.0);
}`;
  return `<canvas id="c" width="${w}" height="${h}" style="display:block;position:absolute;inset:0"></canvas><script>
window.done = (async () => {
  const canvas = document.getElementById("c");
  const gl = canvas.getContext("webgl2", { preserveDrawingBuffer: true, antialias: false, powerPreference: "high-performance" });
  if (!gl.getExtension("EXT_color_buffer_float") || !gl.getExtension("EXT_float_blend")) throw new Error("no float targets");
  gl.getExtension("OES_texture_float_linear");
  const shader = (type, text) => {
    const s = gl.createShader(type);
    gl.shaderSource(s, text);
    gl.compileShader(s);
    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error("GLSL: " + gl.getShaderInfoLog(s));
    return s;
  };
  const program = (fragment) => {
    const p = gl.createProgram();
    gl.attachShader(p, shader(gl.VERTEX_SHADER, ${JSON.stringify(VERTEX)}));
    gl.attachShader(p, shader(gl.FRAGMENT_SHADER, fragment));
    gl.linkProgram(p);
    if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error("link: " + gl.getProgramInfoLog(p));
    return p;
  };
  const w = ${w}, h = ${h}, samples = ${samples};
  const sum = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, sum);
  gl.texStorage2D(gl.TEXTURE_2D, Math.floor(Math.log2(Math.max(w, h))) + 1, gl.RGBA32F, w, h);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  const target = gl.createFramebuffer();
  gl.bindFramebuffer(gl.FRAMEBUFFER, target);
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, sum, 0);
  gl.viewport(0, 0, w, h);
  gl.clearColor(0, 0, 0, 0);
  gl.clear(gl.COLOR_BUFFER_BIT);
  gl.enable(gl.BLEND);
  gl.blendFunc(gl.ONE, gl.ONE);
  gl.enable(gl.SCISSOR_TEST);
  const draw = program(${JSON.stringify(fragment)});
  gl.useProgram(draw);
  gl.uniform2f(gl.getUniformLocation(draw, "uRes"), w, h);
  gl.uniform1f(gl.getUniformLocation(draw, "uV"), ${v});
  gl.uniform1f(gl.getUniformLocation(draw, "uTime"), ${time});
  gl.uniform1f(gl.getUniformLocation(draw, "uPoster"), ${h > w ? 1 : 0});
  const at = gl.getUniformLocation(draw, "uSample");
  const tile = 256, one = new Float32Array(4);
  for (let s = 0; s < samples; s++) {
    gl.uniform1f(at, s);
    // In tiles, each waited for, so a slow scene never holds the graphics card past what its driver allows.
    for (let y = 0; y < h; y += tile) for (let x = 0; x < w; x += tile) {
      gl.scissor(x, y, tile, tile);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
      if (((x + y) / tile) % 4 === 0) gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.FLOAT, one);
    }
    if (s % 8 === 0) await new Promise((r) => setTimeout(r));
  }
  if (gl.isContextLost()) throw new Error("the graphics card gave up: make the scene cheaper");
  gl.disable(gl.BLEND);
  gl.disable(gl.SCISSOR_TEST);
  gl.generateMipmap(gl.TEXTURE_2D);
  gl.bindFramebuffer(gl.FRAMEBUFFER, null);
  const finish = program(${JSON.stringify(FINISH)});
  gl.useProgram(finish);
  gl.uniform2f(gl.getUniformLocation(finish, "uRes"), w, h);
  gl.uniform1f(gl.getUniformLocation(finish, "uCount"), samples);
  gl.drawArrays(gl.TRIANGLES, 0, 3);
  gl.finish();
  await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)));
})();
</script>`;
}

/** A whole page; [fonts] are Google Fonts families as its css2 address writes them, "Inter:wght@500". */
export const page = (body, style = "", fonts = []) => `<!doctype html><meta charset="utf-8">${fonts.length ? `<link rel="stylesheet" href="https://fonts.googleapis.com/css2?${fonts.map((f) => `family=${f.replaceAll(" ", "+")}`).join("&")}&display=block">` : ""}<style>html,body{margin:0;background:#000}${style}</style>${body}`;

if (import.meta.main) {
  const [scene, file, ...rest] = process.argv.slice(2);
  const option = (name, or) => (rest.includes(`--${name}`) ? rest[rest.indexOf(`--${name}`) + 1] : or);
  const [w, h] = option("size", "1920x1080").split("x").map(Number);
  const r = await renderer();
  let failed = false;
  try {
    const start = performance.now();
    const html = sceneHtml({ scene, w, h, v: Number(option("v", 0)), time: Number(option("time", 0)), samples: Number(option("samples", 48)) });
    await r.jpeg(page(html), w, h, file);
    console.log(`${file}: ${((performance.now() - start) / 1000).toFixed(1)} s`);
  } catch (e) {
    console.error(String(e.message ?? e).slice(0, 4000));
    failed = true;
  } finally {
    await r.close();
  }
  process.exit(failed ? 1 : 0);
}
