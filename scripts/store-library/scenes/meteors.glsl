// Starfall: a colony on a world with two moons, the night the sky falls. Each episode is another shot:
// 0 the settlement under the meteors, 1 the sleepers' corridor, 2 the landing at dawn, 3 the welcome,
// 4 the archive, 5 the ship in orbit; 21 the second sun, 22 the two captains, 23 the mast, 24 the landfall.

int S;                       // the shot
int none;                    // 0, but the compiler can't know it, so it leaves the loops alone
vec3 eye, aim; float zoom;   // the camera
vec3 sun, sunlight;          // where the light comes from, and its color
vec3 high, middle, low;      // the sky, from overhead down to the horizon
vec3 ambient, mist; float thick;
vec4 moonA, moonB;           // where in the picture, how big, how bright
float starry, veiled, falling;
bool wet;                    // whether water lies at height 0
vec3 town; float townlight;
vec4 lampA, lampB, lampC; vec3 hueA, hueB, hueC;   // what glows in the air: where, how wide, its color

mat2 turn(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }
float soft(vec2 p, int n) { float a = 0.5, s = 0.0; for (int i = none; i < n; i++) { s += a * noise(p); p = TURN * p * 2.03; a *= 0.5; } return s; }
float rough(vec2 p, int n) { float a = 0.5, s = 0.0, w = 1.0; for (int i = none; i < n; i++) { float k = 1.0 - abs(2.0 * noise(p) - 1.0); k *= k * w; s += a * k; w = clamp(k * 2.0, 0.0, 1.0); p = TURN * p * 2.07; a *= 0.5; } return s; }
float box(vec3 p, vec3 b) { vec3 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0); }
float rod(vec3 p, vec3 a, vec3 b, float r) { vec3 q = p - a, d = b - a; return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0)) - r; }
float drum(vec3 p, float h, float r) { vec2 q = abs(vec2(length(p.xz), p.y)) - vec2(r, h); return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)); }
vec2 near2(vec2 a, vec2 b) { return a.x < b.x ? a : b; }

// Someone standing, 0.18 tall, turned a little, some of them in a long coat.
float person(vec3 p, float a) {
  float far = length(p - vec3(0, 0.09, 0)) - 0.12;
  if (far > 0.08) return far;
  p.xz = turn(a) * p.xz; p /= 0.18;
  float lean = 0.018 * sin(a * 7.0), fore = p.x > 0.0 ? 0.035 : -0.030;
  vec3 q = vec3(abs(p.x - lean * p.y), p.y, p.z);
  float d = smin(rod(q, vec3(0.040, 0.50, 0), vec3(0.048, 0.27, fore * 0.5 - 0.012), 0.040), rod(q, vec3(0.048, 0.27, fore * 0.5 - 0.012), vec3(0.052, 0.035, fore), 0.026), 0.03);
  d = min(d, rod(q, vec3(0.052, 0.018, fore), vec3(0.060, 0.012, fore - 0.055), 0.017));
  float trunk = length((q - vec3(0, 0.69, 0)) * vec3(1.0, 0.60, 1.45)) - 0.098;
  trunk = smin(trunk, rod(q, vec3(0, 0.785, 0), vec3(0.078, 0.782, 0), 0.036), 0.05);
  trunk = smin(trunk, length((q - vec3(0, 0.52, 0)) * vec3(1, 1, 1.25)) - 0.076, 0.05);
  if (fract(a * 3.7) > 0.45) { float w = mix(0.118, 0.080, clamp((q.y - 0.30) / 0.45, 0.0, 1.0)); trunk = smin(trunk, max(length(q.xz * vec2(1.0, 1.35)) - w, abs(q.y - 0.53) - 0.24) * 0.8, 0.02); }
  d = smin(d, trunk, 0.03);
  d = smin(d, rod(q, vec3(0.104, 0.765, 0), vec3(0.124, 0.615, 0.012), 0.029), 0.015);
  d = min(d, rod(q, vec3(0.124, 0.615, 0.012), vec3(0.112, 0.475, -0.026), 0.023));
  d = smin(d, rod(q, vec3(0, 0.82, 0), vec3(0, 0.88, -0.004), 0.027), 0.02);
  d = min(d, length((q - vec3(0, 0.935, -0.008)) * vec3(1.18, 0.92, 1.0)) - 0.058);
  return d * 0.18;
}

// ---- The settlement: domes and towers around a spire, on a grid of plots.
const float PLOT = 0.62;
vec2 plot;
float building(vec2 id, out float kind, out float tall, out float wide) {
  float r = length(id * PLOT), h = hash2(id + 3.7), k = hash2(id + 11.3);
  kind = k < mix(0.16, 0.75, smoothstep(1.0, 4.4, r)) ? 1.0 : 2.0;
  tall = (0.22 + 2.3 * exp(-r * r * 0.16)) * (0.35 + 0.95 * h);
  wide = mix(0.085, 0.17, hash2(id + 23.1));
  if (kind == 1.0) { wide = mix(0.16, 0.27, h); tall = wide; }
  if (r < 0.45) { kind = 3.0; tall = 4.6; wide = 0.16; }
  return smoothstep(5.8, 4.6, r + 1.6 * hash2(id + 31.0));
}
const mat2 GRID = mat2(0.891, -0.454, 0.454, 0.891);   // the streets run askew, never straight away from the eye
float city(vec3 p) {
  p.xz = GRID * p.xz;
  float r = length(p.xz), top = 0.6 + 3.2 * exp(-r * r * 0.13) + 2.2 * smoothstep(1.2, 0.2, r);
  if (r > 7.0) return r - 6.4;
  if (p.y > top + 0.3) return p.y - top;
  plot = floor(p.xz / PLOT + 0.5);
  float kind, tall, wide, there = building(plot, kind, tall, wide);
  vec2 q = p.xz - plot * PLOT;
  float edge = 0.5 * PLOT - max(abs(q.x), abs(q.y)) + 0.05;
  if (there < 0.5) return edge;
  float d;
  if (kind == 1.0) d = max(length(vec3(q.x, p.y * 1.15, q.y)) - wide, -p.y);
  else if (kind == 2.0) {
    float l = hash2(plot + 5.5) < 0.5 ? length(q) : max(abs(q.x), abs(q.y)) * 1.1;
    d = max(l - wide * (1.0 - 0.36 * smoothstep(0.60, 0.62, p.y / tall)), p.y - tall);
    d = min(d, max(l - wide * 1.12, abs(p.y - tall * 0.61) - 0.012));
    d = min(d, max(length(q) - 0.006, p.y - tall * 1.22));
  } else {
    d = max(length(q) - wide * mix(1.25, 0.12, pow(clamp(p.y / tall, 0.0, 1.0), 0.7)), p.y - tall);
    d = min(d, max(abs(length(q) - 0.21) - 0.02, abs(p.y - 2.2) - 0.05));
    d = min(d, max(abs(length(q) - 0.15) - 0.015, abs(p.y - 3.05) - 0.035));
  }
  return min(d, edge);
}
// Its light, at a point on a wall: whole floors lit here and there, a wash from the street, a bright crown.
vec3 windows(vec3 p, vec2 id) {
  float kind, tall, wide; building(id, kind, tall, wide);
  p.xz = GRID * p.xz;
  vec2 q = p.xz - id * PLOT; float an = atan(q.y, q.x), y = p.y / tall;
  vec3 warm = mix(srgb(0xff8f3c), srgb(0xffd9a0), hash2(id + 7.0));
  if (kind == 1.0) return warm * (0.10 + 0.95 * smoothstep(0.20, 0.10, abs(p.y / wide - 0.30)) * step(0.22, fract(an * 2.2)) + 0.5 * smoothstep(0.86, 0.95, p.y / wide));
  vec2 g = vec2(an * 3.4, p.y * 15.0), c = floor(g), f = fract(g);
  float band = step(0.80, hash2(vec2(c.y, 3.0) + id * 17.0)), cell = step(kind == 3.0 ? 0.62 : 0.80, hash2(c + id * 5.0));
  float on = max(band * step(0.25, hash2(c + 9.0)), cell) * smoothstep(0.15, 0.30, f.y) * smoothstep(0.90, 0.75, f.y) * (0.35 + 1.1 * hash2(c + 4.0));
  bool bright = kind == 3.0 || hash2(id + 41.0) < 0.30;
  vec3 hue = kind == 3.0 || hash2(id + 2.9) < 0.22 ? srgb(0xa9d4ff) : warm;
  float fin = smoothstep(0.09, 0.03, abs(fract(an * 0.6366 + 0.15) - 0.5));   // light running up the edges of some
  return hue * (on + 0.28 * exp(-p.y * 4.0) + (bright ? 1.1 * fin * (0.25 + 0.75 * y) : 0.0) + (bright ? 2.2 : 0.7) * smoothstep(0.965, 0.985, y) * step(y, 1.01));
}

// ---- The land.
float valley(vec2 x, float f, float rock) {
  vec2 c = x - town.xz;
  float open = max(smoothstep(0.40, 0.85, abs(x.x) / (x.y + 7.0)), smoothstep(34.0, 50.0, x.y)) * smoothstep(6.5, 13.0, length(c));
  float mesa = 5.5 * smoothstep(0.38, 0.50, f) + 4.0 * smoothstep(0.52, 0.62, f);
  float h = open * (mesa * (0.80 + 0.25 * rock) + 1.6 * rock);
  h += 0.10 * noise(x * 0.6) + 0.03 * noise(x * 3.0) - 0.035;
  return h - 0.22 * smoothstep(4.6, 5.8, length(c * vec2(0.8, 1.0))) * smoothstep(0.0, 3.0, -c.y) * (1.0 - open);  // the lake
}
float ledge(vec2 x, float rock) {
  vec2 k = x - vec2(mix(-0.66, 0.08, uPoster), 2.28);   // level where people stand
  // It falls away beside them, so the lake shows.
  float e = mix(2.75, 1.05, uPoster > 0.5 ? smoothstep(0.30, 0.75, abs(k.x - 0.02)) : smoothstep(0.42, 1.25, k.x)) + 0.45 * exp(-3.0 * k.x * k.x) + 0.9 * (noise(vec2(x.x * 0.9, 3.0)) - 0.5) + 0.25 * (noise(vec2(x.x * 4.0, 8.0)) - 0.5);
  float l = 2.52 + 0.16 * rock + 0.03 * noise(x * 9.0) - 0.05 * x.y;
  l = mix(l, 2.555 + 0.012 * noise(x * 14.0), exp(-9.0 * dot(k * vec2(0.55, 1.0), k * vec2(0.55, 1.0))));
  return mix(l, -0.5, smoothstep(e, e + 0.5, x.y));
}
float snow(vec2 x, float rock) {
  float hill = 1.05 * exp(-dot(x - vec2(2.0, 8.0), x - vec2(2.0, 8.0)) * 0.075);
  float far = smoothstep(14.0, 34.0, x.y);
  return hill + 0.16 * noise(x * 0.55 + 3.0) + 0.05 * noise(x * vec2(1.6, 3.2)) + 0.012 * noise(x * vec2(9.0, 17.0)) + far * (5.5 * rock - 0.4);
}

const vec3 WALKER = vec3(0.62, 0.42, 4.4);

// ---- The ship Meridian, along x, 2 long, its engines at -x: 3 hull, 4 what shines.
float around(vec3 p, float h, float r) { return drum(p.yxz, h, r); }
vec2 meridian(vec3 p) {
  float far = length(p - vec3(clamp(p.x, -0.9, 0.9), 0, 0)) - 0.62;
  if (far > 0.25) return vec2(far, 3.0);
  vec3 a = abs(p);
  float d = max(box(p, vec3(0.92, 0.030, 0.045)), -box(vec3(fract(p.x * 9.0) / 9.0 - 0.055, p.yz), vec3(0.036, 0.018, 0.1)));
  // The shield at the bow, and the drums people live in.
  d = min(d, max(length(p - vec3(0.62, 0, 0)) - 0.42, 0.93 - p.x));
  d = min(d, around(p - vec3(0.70, 0, 0), 0.10, 0.15) - 0.012);
  d = min(d, around(p - vec3(0.49, 0, 0), 0.07, 0.17) - 0.012);
  d = min(d, around(p - vec3(0.32, 0, 0), 0.06, 0.13) - 0.012);
  d = min(d, max(length(p.yz) - mix(0.165, 0.278, clamp((p.x - 0.80) / 0.13, 0.0, 1.0)), abs(p.x - 0.865) - 0.066) * 0.75);
  // Rows of holds along the spine.
  if (p.x > -0.50 && p.x < 0.27) {
    float c = (fract((p.x + 0.5) / 0.128) - 0.5) * 0.128;
    d = min(d, box(vec3(c, a.y - 0.085, a.z - 0.085), vec3(0.052, 0.048, 0.062)) - 0.004);
    d = min(d, box(vec3(c, a.y - 0.145, a.z - 0.085), vec3(0.012, 0.012, 0.05)));
  }
  // Radiators, the engine block and four bells.
  d = min(d, box(vec3(p.x + 0.62, a.y - 0.34, p.z), vec3(0.085, 0.23, 0.004 + 0.003 * step(0.4, abs(fract(a.y * 24.0) - 0.5)))));
  d = min(d, around(p + vec3(0.80, 0, 0), 0.085, 0.12) - 0.012);
  d = min(d, around(p + vec3(0.69, 0, 0), 0.012, 0.19));
  float bell = mix(0.022, 0.062, pow(clamp((-0.89 - p.x) / 0.12, 0.0, 1.0), 0.6));
  d = min(d, max(abs(length(a.yz - 0.068) - bell) - 0.004, abs(p.x + 0.95) - 0.06));
  float jet = max(length(a.yz - 0.068) - bell + 0.006, abs(p.x + 0.93) - 0.03);
  return near2(vec2(d, 3.0), vec2(jet, 4.0));
}
vec3 portholes(vec3 p) {
  float r = length(p.yz);
  if (p.x < 0.24 || p.x > 0.82 || r < 0.12) return vec3(0.0);
  vec2 g = vec2(atan(p.z, p.y) * 14.0, p.x * 62.0), c = floor(g), f = fract(g);
  return mix(srgb(0xffc27a), srgb(0xfff0d0), hash2(c)) * step(0.55, hash2(c + 3.0)) * step(0.3, f.x) * step(0.4, f.y) * 1.6;
}
// How the ship lies in this shot, and how big it is.
vec3 berth; float berthSize; mat3 berthTurn;
vec3 aboard(vec3 p) { return (p - berth) * berthTurn / berthSize; }

// The shuttle, nose at +x: a flat body, swept wings, two engines.
vec2 shuttle(vec3 p) {
  float far = length(p) - 1.3;
  if (far > 0.4) return vec2(far, 3.0);
  vec3 a = vec3(p.x, p.y, abs(p.z));
  float w = mix(0.20, 0.03, smoothstep(0.1, 0.95, p.x));
  float d = (length(vec2(max(abs(p.z) - w * 0.45, 0.0), p.y * 1.25)) - w * 0.85);
  d = max(d, abs(p.x) - 0.92) * 0.8;
  float edge = a.z - 0.75 + 0.62 * max(p.x + 0.55, 0.0) * 1.5;
  d = min(d, max(max(abs(p.y + 0.05 - 0.12 * a.z) - 0.018, edge), max(p.x - 0.55, -p.x - 0.72)) * 0.8);
  d = min(d, max(abs(a.z - 0.30 - (p.y - 0.1) * 0.2) - 0.012, max(abs(p.y - 0.16) - 0.17, abs(p.x + 0.62 + 0.4 * (p.y - 0.1)) - 0.14)) * 0.8);
  vec3 e = a - vec3(-0.78, 0.02, 0.19);
  d = min(d, around(e, 0.20, 0.085) - 0.01);
  return near2(vec2(d, 3.0), vec2(around(e + vec3(0.19, 0, 0), 0.02, 0.058), 4.0));
}

// Second in the answer, the material: 0 rock, 1 building, 2 person, 3 hull, 4 what shines, 5 snow,
// 6 polished floor, 7 a sleeper's glass, 8 the archive's shelves, 9 paving.
vec3 man; float manTurn, manFar;
void someone(vec3 q, float a) { float l = dot(q - vec3(0, 0.09, 0), q - vec3(0, 0.09, 0)); if (l < manFar) { manFar = l; man = q; manTurn = a; } }
vec2 world(vec3 p) {
  vec2 d = vec2(1e3, 0.0);
  bool settled = S == 0 || S == 2 || S == 3, ship = S == 5;
  // One fold of the noise for every land, so the shader stays small enough to build quickly.
  vec2 x = p.xz, sx = x * 0.050 + (S == 2 ? 31.0 : 8.2), rx = x * 0.24 + 3.0; int sn = 0, rn = 0;
  vec2 stack = vec2(0.0), lean = vec2(0.0); float k21 = 0.0, tall = 0.0;
  if (S == 0 || S == 2) { if (S == 0 && p.z < 4.6) { rx = x * 0.8 + 4.0; rn = 5; } else if (p.y < 11.0) { sn = 5; rn = 8; } }
  if (S == 23 && p.y < 7.5) { rx = x * 0.055 + 1.7; rn = 6; }
  if (S == 21) {
    sx = x * vec2(0.20, 0.55) + 2.0; sn = 6;
    if (p.z > 15.0) {
      stack = floor(x / 7.0); k21 = hash2(stack + 9.0); tall = k21 > 0.60 ? 1.6 + 8.5 * k21 * k21 * hash2(stack + 21.0) : -1.0;
      lean = x - (stack + 0.5 + 0.3 * (vec2(hash2(stack), hash2(stack + 5.0)) - 0.5)) * 7.0;
      if (tall > 0.0 && p.y > 0.12) { sx = vec2(abs(atan(lean.y, lean.x)) * 2.8 + k21 * 9.0, p.y * 0.35 + lean.x * 0.2); sn = 5; }
    }
  }
  float folds = soft(sx, sn), ridges = rough(rx, rn);
  manFar = 1e6; man = vec3(1e3); manTurn = 0.0; float reach = 1e3;   // how far anyone else may be
  if (S == 0 || S == 2) {
    float h = p.y > 11.0 ? 10.0 : S == 0 && p.z < 4.6 ? max(valley(x, 0.0, 0.0), ledge(x, ridges)) : valley(x, folds, ridges);
    d = vec2((p.y - h) * 0.30, 0.0);
    if (S == 0) {
      vec3 q = p - mix(vec3(-0.80, 2.56, 2.25), vec3(-0.05, 2.565, 2.25), uPoster);
      someone(q, 1.05); someone(q - vec3(0.10, 0.0, 0.10), -0.35); someone(q - vec3(0.29, 0.0, -0.02), 0.62);
    }
    if (S == 2) { vec2 s = shuttle(aboard(p)); d = near2(d, vec2(s.x * berthSize, s.y)); }
  } else if (S == 1) {
    // Ribs, pipes and pods on both sides, a round door at the end.
    float cell = floor(p.z / 0.3), z = p.z - (cell + 0.5) * 0.3;
    vec2 q = abs(p.xy - vec2(0.0, 0.25));
    float wall = min(min(0.37 - q.x, 0.25 - q.y), (0.50 - q.x - q.y) * 0.7071);
    d = vec2(min(wall, max(wall - 0.030, abs(abs(z) - 0.15) - 0.013)), 3.0);
    d.x = min(d.x, length(vec2(abs(abs(p.x) - 0.13) - 0.016, p.y - 0.475)) - 0.011);
    if (p.y < 0.004) d.y = 6.0;
    d = near2(d, vec2(rod(vec3(abs(p.x), p.y, z), vec3(0.295, 0.08, 0), vec3(0.325, 0.23, 0), 0.066), 7.0));
    d = near2(d, vec2(box(vec3(abs(p.x) - 0.30, p.y - 0.012, z), vec3(0.075, 0.018, 0.085)), 3.0));
    d = near2(d, vec2(5.4 - p.z, 4.0));
    d = near2(d, vec2(max(5.3 - p.z, 0.150 - length(p.xy - vec2(0, 0.215))), 3.0));
    someone(p - vec3(mix(-0.054, -0.0155, uPoster), 0.0, 1.45), 0.15);
  } else if (S == 3) {
    // Domed houses and lamps along the way, the people on both sides of it.
    d = vec2(p.y, 9.0);
    vec3 a = vec3(abs(p.x), p.yz);
    float cell = floor(p.z / 1.15), z = p.z - (cell + 0.5) * 1.15, side = p.x > 0.0 ? 1.0 : 0.0, big = 0.40 + 0.16 * hash2(vec2(cell, side));
    vec3 h = vec3(a.x - 1.12, p.y, z);
    if (p.z < 8.5) {
      float house = max(length(vec3(h.x, max(h.y - 0.16, 0.0) * 1.1, h.z)) - big, -h.y);
      house += 0.010 * smoothstep(0.42, 0.5, abs(fract(h.y * 7.0) - 0.5));
      house = min(house, max(length(vec2(h.z, max(h.y - 0.12, 0.0))) - 0.105, max(abs(h.x + big - 0.02) - 0.05, -h.y)));
      d = near2(d, vec2(house, 3.0));
      float lz = p.z - (floor(p.z / 0.62) + 0.5) * 0.62;
      d = near2(d, vec2(rod(vec3(a.x, p.y, lz), vec3(0.47, 0, 0), vec3(0.47, 0.34, 0), 0.006), 3.0));
      d = near2(d, vec2(length(vec3(a.x - 0.47, p.y - 0.355, lz)) - 0.016, 4.0));
      // Strings of small lights, hung from lamp to lamp.
      if (a.x < 0.47 && p.z > 1.24) {
        float hang = p.y - 0.335 + 0.075 * (1.0 - a.x * a.x / 0.2209), bulb = (fract(p.x * 13.0) - 0.5) / 13.0;
        d = near2(d, vec2(length(vec2(hang, lz)) - 0.0012, 3.0));
        d = near2(d, vec2(length(vec3(bulb, hang + 0.008, lz)) - 0.0062, 4.0));
      }
    }
    float pc = clamp(floor(p.z / 0.115), 12.0, 48.0), k = hash2(vec2(pc, side) + 4.0);
    vec3 w = vec3(a.x - 0.24 - 0.10 * k, p.y, p.z - (pc + 0.5) * 0.115);
    someone(w, k * 3.0); reach = min(p.z < 7.0 ? 0.05 + abs(w.x) * 0.3 : 1.0, p.z < 8.5 ? 0.600 - abs(z) : 1.0);
    vec3 q = p - vec3(-0.02, 0, 1.55);
    someone(q, 0.1); someone(q - vec3(0.10, 0, 0.09), -0.2); someone(q - vec3(-0.09, 0, 0.13), 0.3);
  } else if (S == 4) {
    // Stacks as high as towers, a bridge between them.
    d = vec2(p.y, 6.0);
    vec2 cell = floor(p.xz / vec2(1.3, 0.86)), c = p.xz - (cell + 0.5) * vec2(1.3, 0.86);
    float tall = 3.2 + 2.6 * hash2(cell + 2.0);
    float s = box(vec3(c.x, p.y - tall * 0.5, c.y), vec3(0.32, tall * 0.5, 0.30));
    float shelf = abs(fract(p.y * 5.0) - 0.5) / 5.0;
    s = max(s, -max(0.012 - shelf, 0.307 - abs(c.x)));
    d = near2(d, vec2(s, 8.0));
    d = near2(d, vec2(box(vec3(c.x, p.y - 0.02, c.y), vec3(0.34, 0.03, 0.32)), 3.0));
    float deck = box(p - vec3(0, 1.30, 5.6), vec3(0.6, 0.014, 0.075));
    deck = min(deck, max(abs(abs(p.z - 5.6) - 0.07) - 0.003, max(abs(p.y - 1.40) - 0.003, abs(p.x) - 0.6)));
    deck = min(deck, max(length(vec2(fract(p.x * 14.0) / 14.0 - 0.035, abs(p.z - 5.6) - 0.07)) - 0.0025, max(abs(p.y - 1.35) - 0.05, abs(p.x) - 0.6)));
    d = near2(d, vec2(deck, 3.0));
    someone(p - vec3(-0.05, 0, 2.2), 0.2); someone(p - vec3(0.12, 1.314, 5.6), 1.2);
  } else if (S == 21) {
    // Bars of sand in still water, and far stacks of rock.
    d = vec2((p.y - (p.z > 15.0 ? 0.012 : 0.16 * (folds - 0.52))) * 0.7, 0.0);
    if (p.z > 15.0) {
      // Leaning stacks, thin at the waist, layered by old water.
      vec2 c = stack, q = lean; float y = clamp(p.y / max(tall, 0.1), 0.0, 1.0);
      // A slope of fallen rock at the foot, fluted walls, thin beds that stand out.
      float r = (0.35 + 1.25 * hash2(c + 2.0)) * (1.0 - 0.22 * y) + 0.95 * exp(-p.y * 1.5);
      float l = length(q * vec2(1.0, 1.3)) - r - 0.62 * min(r, 1.2) * ((p.y > 0.12 ? folds : 0.45) - 0.45) - 0.07 * smoothstep(0.55, 0.75, noise(vec2(p.y * 3.4, k21 * 9.0)));
      d = near2(d, vec2(tall > 0.0 ? max(l, p.y - tall - 0.5 * noise(q * 1.9 + k21)) * 0.42 : 2.0, 0.0));
      d.x = min(d.x, 3.5 - max(abs(p.x - (c.x + 0.5) * 7.0), abs(p.z - (c.y + 0.5) * 7.0)) + 0.3);
    } else {
      d.x = min(d.x, max(15.2 - p.z, 0.05));
      someone(p - mix(vec3(0.42, 0.0, 3.3), vec3(0.0, 0.0, 3.0), uPoster), 0.2);
    }
  } else if (S == 22) {
    // A round hall, its great window, and two who stand before it.
    float l = length(p.xy - vec2(0.0, 0.62));
    float z = (fract(p.z / 0.52) - 0.5) * 0.52;
    d = vec2(max(min(1.16 - l, max(1.09 - l, abs(z) - 0.035)), p.z - 3.05), 3.0);
    d = near2(d, vec2(max(p.y, p.z - 3.05), 6.0));
    float frame = max(max(abs(p.z - 3.0) - 0.05, 0.93 - l), l - 1.2);
    frame = min(frame, max(abs(p.z - 3.0) - 0.012, abs(abs(p.x) - 0.31) - 0.006));
    d = near2(d, vec2(frame, 3.0));
    someone(p - vec3(-0.115, 0, 1.30), 1.5); someone(p - vec3(0.115, 0, 1.30), -1.5);
  } else if (S == 23) {
    d = vec2(p.y > 7.5 ? p.y - 7.0 : (p.y - snow(x, ridges)) * 0.55, 5.0);
    // The mast: a tapering lattice, its dishes, the hut at its foot.
    vec3 q = p - vec3(2.0, 1.12, 8.0);
    if (max(abs(q.x), abs(q.z)) < 1.2) {
      float w = mix(0.17, 0.035, clamp(q.y / 3.4, 0.0, 1.0)), y = fract(q.y * 3.2) / 3.2;
      vec3 a = vec3(abs(q.x), q.y, abs(q.z));
      float m = length(a.xz - w) - 0.012;
      m = min(m, max(abs(y - 0.156) - 0.006, max(abs(max(a.x, a.z) - w) - 0.006, min(a.x, a.z) - w)));
      float z = abs(y / 0.3125 * 2.0 - 1.0) * w;
      m = min(m, max(abs(max(a.x, a.z) - w) - 0.005, abs(min(a.x, a.z) - z) * 0.8 - 0.005));
      m = max(m, abs(q.y - 1.55) - 1.85);
      m = min(m, max(length(q.xz) - 0.007, abs(q.y - 3.6) - 0.35));
      vec3 b = q - vec3(-0.20, 2.35, -0.10); m = min(m, max(abs(length(b - vec3(-0.12, 0.05, -0.10)) - 0.21) - 0.006, dot(b, normalize(vec3(-1.0, 0.35, -0.8))) - 0.02));
      m = min(m, box(q - vec3(-0.62, 0.02, 0.05), vec3(0.24, 0.17, 0.17)));
      m = min(m, box(q - vec3(-0.62, 0.20, 0.05), vec3(0.27, 0.015, 0.20)));
      d = near2(d, vec2(m, 3.0));
      d = near2(d, vec2(box(q - vec3(-0.66, 0.05, -0.125), vec3(0.055, 0.045, 0.006)), 4.0));
    } else d.x = min(d.x, max(abs(q.x), abs(q.z)) - 1.1);
    someone(p - WALKER, 0.4);
  } else if (S == 24) {
    // The shore, the ones who came to watch, and what comes down.
    float h = 0.075 - 0.35 * smoothstep(1.9, 3.0, p.z + 0.35 * noise(vec2(p.x * 0.8, 2.0))) + 0.022 * noise(p.xz * 2.0) + 0.010 * noise(p.xz * 13.0);
    d = vec2((p.y - h) * 0.6, 0.0);
    // They stand in ones and twos, some nearer than others.
    float c = clamp(floor(p.x / 0.30), -3.0, 2.0), k = hash1(c + 5.0), l = hash1(c + 11.0), x0 = p.x - c * 0.30;
    vec3 w = vec3(x0 - 0.054 - 0.066 * k, p.y - 0.078, p.z - 1.22 - 0.36 * l);
    someone(w, k * 5.0);
    if (hash1(c + 23.0) > 0.35) someone(w - vec3(0.060 + 0.040 * l, 0.0, 0.10 * (k - 0.6)), l * 4.0 + 2.0);
    reach = max(min(abs(x0), abs(0.30 - x0)) + 0.012, max(abs(p.z - 1.42) - 0.30, p.y - 0.4));
  }
  if (settled) d = near2(d, vec2(city(p - town), 1.0));
  if (ship) { vec2 s = meridian(aboard(p)); d = near2(d, vec2(s.x * berthSize, s.y)); }
  if (manFar < 1e5) d = near2(d, vec2(person(man, manTurn), 2.0));
  d.x = min(d.x, max(reach, 0.02));
  return d;
}

// ---- The sky.
vec4 moon(vec2 p, vec4 m, vec3 light) {
  vec2 x = (p - m.xy) / max(m.z, 1e-3);
  float l = dot(x, x);
  if (l > 1.02 || m.z < 0.001) return vec4(0.0);
  vec3 n = vec3(x, -sqrt(max(1.0 - l, 0.0)));
  float h = 0.0;
  // Craters of four sizes, over patchy plains.
  for (int i = none; i < 32; i++) {
    int j = i & 7; float s = 2.6 * exp2(float(i >> 3) * 0.95);
    vec3 g = n * s + m.x * 7.0 + float(i >> 3) * 3.3, o = floor(g) + vec3(j & 1, (j >> 1) & 1, (j >> 2) & 1);
    vec3 v = (g - o - 0.7 * vec3(hash3(o), hash3(o + 7.0), hash3(o + 13.0)) + 0.35) / (0.12 + 0.42 * pow(hash3(o + 3.0), 2.0));
    float d = length(v);
    if (d < 1.4) h += dot(v / max(d, 0.01), light) * smoothstep(1.4, 1.05, d) * smoothstep(0.45, 1.0, d) * 0.35 * (d < 1.0 ? 1.0 : -0.8);
  }
  float k = soft(n.xy * 1.9 + m.y * 5.0 + 1.7 + 0.4 * noise(n.xy * 4.0), 6), day = dot(n, light);
  day = max(day + 0.17 * h * (0.5 + noise(n.xy * 5.0)) * min(m.z * 5.0, 1.0) * smoothstep(-0.1, 0.4, day), 0.0);
  return vec4(vec3(0.30 + 1.15 * smoothstep(0.36, 0.60, k)) * day * m.w, smoothstep(1.0, 0.985, l));
}
// Falling stars, all out of one place in the sky.
vec3 meteors(vec2 p, vec2 from, vec2 lead) {
  vec3 c = vec3(0.0);
  for (int i = none; i < 40; i++) {
    float n = float(i); if (n >= falling) break;
    float a = 3.1415927 * (0.98 + 1.05 * fract(n * 0.618034 + 0.1)), go = fract(hash1(n * 3.1 + 2.0) + uTime * 0.045 * (0.7 + hash1(n)));
    float power = (pow(hash1(n + 17.0), 3.0) + 0.09) * smoothstep(0.0, 0.06, go) * smoothstep(1.0, 0.92, go);
    vec2 d = vec2(cos(a), sin(a)), q = p - from - d * (0.25 + 2.3 * go);
    if (i == 0) { d = normalize(vec2(-1.0, -0.58)); go = 0.62; power = 1.0; q = p - lead - d * uTime * 0.02; }  // the one that lights the valley
    float len = (0.12 + 0.70 * power) * (0.35 + go), u = -dot(q, d) / len, v = dot(q, vec2(-d.y, d.x)), k = clamp(u, 0.0, 1.0);
    float w = (0.0010 + 0.0026 * power) * (0.25 + 0.75 * smoothstep(0.0, 0.14, k)) * (1.0 - 0.80 * k);
    float fade = pow(1.0 - k, 1.7) * smoothstep(0.0, 0.05, u) * step(u, 1.0);
    vec3 hue = mix(mix(srgb(0xd8fff0), srgb(0xffe9cc), smoothstep(0.0, 0.12, u)), srgb(0xa678ff), smoothstep(0.10, 0.60, u));
    c += hue * fade * power * (5.0 * exp(-v * v / (w * w)) + 0.30 * exp(-v * v / (w * w * 60.0)));
    float off = length(q + d * k * len);
    c += srgb(0xc9a0ff) * power * power * (0.055 * exp(-off * 9.0) * (1.0 - 0.7 * k) + 0.00006 / (dot(q, q) + 0.0006));
  }
  return c;
}
vec3 specks(vec2 p) {
  vec3 c = vec3(0.0);
  for (int k = none; k < 5; k++) {
    float s = 9.0 + 17.0 * float(k) + 6.0 * float(k * k);
    vec2 g = turn(0.4 + float(k)) * p * s, i = floor(g);
    float h = hash2(i + float(k) * 37.0 + 5.0);
    vec2 o = 0.2 + 0.6 * vec2(hash2(i + 5.3), hash2(i + 9.1));
    float d = length(fract(g) - o) / s, m = pow(max(h - 0.80, 0.0) / 0.20, 20.0);
    float size = 0.00055 + 0.0009 * m;
    c += mix(srgb(0xffd0b0), srgb(0xb9c8ff), hash2(i + 2.2)) * exp(-d * d / (size * size)) * (0.05 + 3.2 * m) * step(0.80, h);
  }
  return c;
}
vec3 air(vec3 rd) {
  float y = max(rd.y, 0.0), s = max(dot(rd, sun), 0.0);
  vec3 c = mix(low, middle, smoothstep(0.0, 0.30, y));
  return mix(c, high, smoothstep(0.10, 0.85, y)) + sunlight * (0.30 * pow(s, 6.0) * exp(-5.0 * y) + 0.4 * pow(s, 60.0));
}
// The world from orbit: its night side with the settlements' lights, the air at its edge.
vec3 orbit(vec3 rd, vec2 p, float points) {
  vec3 c = specks(p) * starry * points;
  vec3 at = S == 5 ? vec3(-6.0, -31.0, 21.0) : vec3(0.0, -29.5, 23.0); float R = 30.0;
  float b = dot(rd, at), miss = sqrt(max(dot(at, at) - b * b, 0.0)), dd = R * R - miss * miss;
  vec3 edge = normalize(rd * b - at);
  float day = smoothstep(-0.35, 0.55, dot(edge, sun));
  if (dd > 0.0) {
    vec3 q = rd * (b - sqrt(dd)), n = (q - at) / R; vec2 m = vec2(atan(n.x, n.y), n.z) * vec2(9.0, 9.0) + 3.0;
    // Four folds of noise: what stirs the clouds, the clouds, the shores, the towns.
    vec4 f = vec4(0.0);
    for (int i = none; i < 4; i++) {
      float v = soft(i == 0 ? m * 1.4 + uTime * 0.01 : i == 1 ? m * vec2(1.0, 1.6) + 1.3 * f.x : i == 2 ? m * 0.8 + 9.0 : m * 2.6 + 17.0, i == 1 ? 8 : i == 2 ? 7 : 5);
      f = i == 0 ? vec4(v, 0.0, 0.0, 0.0) : i == 1 ? vec4(f.x, v, 0.0, 0.0) : i == 2 ? vec4(f.xy, v, 0.0) : vec4(f.xyz, v);
    }
    float mu = max(dot(n, -rd), 0.0), cloud = smoothstep(0.42, 0.75, f.y);
    float shore = smoothstep(0.46, 0.50, f.z), lit = smoothstep(-0.12, 0.35, dot(n, sun));
    c = mix(srgb(0x0c1230), srgb(0x3a2f55), shore) * 0.10 + mix(mix(srgb(0x24345f), srgb(0x8d6a78), shore), srgb(0xe9dcf2), cloud) * lit * sunlight * 0.75;
    c = mix(c, srgb(0x59508f) * 0.09, cloud * 0.8 * (1.0 - lit));
    // Lights, in towns along the shores.
    float where = smoothstep(0.52, 0.66, f.w) * shore;
    vec2 g = turn(0.6) * m * 58.0, i = floor(g); float glow = 0.0;
    for (int k = none; k < 4; k++) { vec2 o = i + vec2(k & 1, k >> 1) - 0.5, h = vec2(hash2(o + 1.3), hash2(o + 6.1)); glow += pow(hash2(o + 3.7), 5.0) * exp(-22.0 * dot(g - o - h, g - o - h)); }
    c += srgb(0xffb566) * where * (1.0 - lit) * (1.0 - 0.85 * cloud) * (glow * 3.2 + 0.05 + 0.10 * where);
    c += mix(srgb(0x4a3fd0), srgb(0xc79cff), day) * pow(1.0 - mu, 4.0) * (0.12 + 1.3 * day);
  } else {
    if (S == 22) { vec2 v = p - vec2(0.0, -0.118); float r = length(v); c += srgb(0xfff0dc) * (24.0 * exp(-r * r / 0.00022) + 0.022 / (r + 0.010) * exp(-r * 9.0) + 0.0016 / (abs(v.y) + 0.003) * exp(-abs(v.x) * 7.0)); }
    float h = miss - R;
    c += (srgb(0x8f7bff) * exp(-h * 1.7) * 0.8 + srgb(0xffb9c4) * exp(-h * 6.0)) * (0.06 + 1.5 * day);
  }
  return c;
}
vec3 sky(vec3 rd, vec2 p, float points) {
  if (S == 5 || S == 22) return orbit(rd, p, points);
  if (S == 1 || S == 4) return srgb(0x8fe0cc) * 0.10 * smoothstep(0.1, 0.9, rd.y) + mist;
  vec3 c = air(rd);
  vec3 light = normalize(vec3(0.62 + 0.4 * sun.x, -0.50, -0.20));
  // The moons stand behind the air.
  bool great = length(p - moonA.xy) < moonA.z * 1.05;
  vec4 a = moon(p, great ? moonA : moonB, light);
  c = mix(c, c * 0.92 + a.rgb * (great ? srgb(0xffd9d2) : srgb(0xd5dcff)), a.a) + specks(p) * smoothstep(0.02, 0.45, rd.y) * starry * points * (1.0 - a.a);
  // Cloud, lit from under.
  vec2 q = rd.xz / (rd.y + 0.12);
  float n = 0.0;
  for (int i = none; i < 2; i++) n = soft(i == 0 ? q * 0.9 + 5.0 : q * vec2(0.55, 1.5) + vec2(uTime * 0.01, 3.0) + 0.9 * n, i == 0 ? 5 : 8);
  float veil = smoothstep(0.62 - 0.36 * veiled, 0.92 - 0.30 * veiled, n) * smoothstep(0.0, 0.12, rd.y) * smoothstep(0.75 + veiled, 0.15, rd.y);
  float under = pow(max(dot(rd, sun), 0.0), 3.0);
  c = mix(c, middle * (0.45 + 0.6 * n) + sunlight * 0.14 * (0.3 + under) * (1.5 - n), min(veil * (0.6 + 0.6 * veiled), 1.0));
  if (S == 2) {
    // The sun, just clear of the pass.
    float s = max(dot(rd, sun), 0.0);
    c += srgb(0xffd9a0) * (22.0 * smoothstep(0.99978, 0.99984, s) + 0.9 * pow(s, 1800.0) + 0.45 * pow(s, 160.0));
  }
  if (S == 21) {
    // Two suns: the old one, and the drive of a ship that wasn't there yesterday.
    vec2 u = p - mix(vec2(1.02, 0.60), vec2(0.24, 0.44), uPoster), v = p - mix(vec2(0.42, 0.24), vec2(0.0, 0.17), uPoster);
    float r = length(u), s = length(v);
    c += srgb(0xffe9c4) * (40.0 * exp(-r * r / 0.0009) + 1.5 * exp(-r * 11.0) + 0.45 * exp(-r * 3.6));
    c += srgb(0xd9ecff) * (22.0 * exp(-s * s / 0.00010) + 0.020 / (s + 0.012) + 0.0022 / (abs(v.y) + 0.0035) * exp(-abs(v.x) * 5.0) + 0.0010 / (abs(v.x) + 0.0035) * exp(-abs(v.y) * 9.0));
  }
  if (falling > 0.0) c += meteors(p, mix(vec2(0.80, 1.25), vec2(0.50, 1.35), uPoster), mix(vec2(-0.34, 0.37), vec2(-0.36, 0.34), uPoster)) * smoothstep(-0.02, 0.05, rd.y);
  return c;
}

// ---- The shots.
mat3 facing(vec3 nose, vec3 top) { nose = normalize(nose); vec3 side = normalize(cross(nose, top)); return mat3(nose, cross(side, nose), side); }
void setup() {
  S = int(uV + 0.5);
  none = min(int(uSample), 0);
  bool tall = uPoster > 0.5;
  town = vec3(0.0, 0.0, S == 0 ? 21.0 : 24.0); townlight = 1.0; wet = true;
  moonA = moonB = vec4(0.0); starry = 1.0; veiled = 0.3; falling = 0.0;
  lampA = lampB = lampC = vec4(0.0); hueA = hueB = hueC = vec3(0.0);
  berth = vec3(0.0, -50.0, 0.0); berthSize = 1.0; berthTurn = mat3(1.0);
  if (S == 0) {
    eye = vec3(0.0, 3.0, 0.0); aim = eye + (tall ? vec3(0.0, 0.085, 1.0) : vec3(-0.27, 0.02, 1.0)); zoom = tall ? 1.0 : 1.12;
    sun = vec3(0.30, -0.02, 1.0); sunlight = srgb(0xff9a7a) * 0.70;
    high = srgb(0x140c3a) * 0.35; middle = srgb(0x54349c) * 0.55; low = srgb(0xe07aa0) * 0.75;
    ambient = srgb(0x6a55b8) * 0.32; mist = srgb(0x9a5f9e) * 0.40; thick = 0.012; falling = 25.0;
    starry = 0.5; moonA = tall ? vec4(0.23, 0.36, 0.30, 0.62) : vec4(1.02, 0.56, 0.30, 0.62); moonB = tall ? vec4(-0.45, 0.80, 0.055, 0.9) : vec4(0.02, 0.84, 0.055, 0.9);
  } else if (S == 1) {
    eye = vec3(tall ? -0.02 : -0.07, 0.14, 0.40); aim = eye + vec3(tall ? 0.010 : -0.10, tall ? 0.03 : 0.045, 1.0); zoom = tall ? 1.05 : 0.95;
    sun = vec3(0, 0, 1); sunlight = vec3(0.0); ambient = srgb(0x35507a) * 0.10; mist = srgb(0x6f86c8) * 0.07; thick = 0.10; wet = false;
    lampA = vec4(0.0, 0.215, 5.2, 0.16); hueA = srgb(0xa9c2ff) * 0.028; lampB = vec4(0.23, 0.16, 1.35, 0.05); hueB = srgb(0xff9a3c) * 0.0016;
  } else if (S == 2) {
    eye = vec3(-1.6, 2.15, 6.0); aim = vec3(0.1, 3.05, 24.0); zoom = 1.35; town = vec3(2.2, 0.0, 24.0);
    sun = vec3(0.272, 0.100, 1.0); sunlight = srgb(0xffb070) * 2.2;
    high = srgb(0x1d5c86) * 0.42; middle = srgb(0x6fb3b4) * 0.52; low = srgb(0xffc48c) * 0.95;
    ambient = srgb(0x5f8fc4) * 0.30; mist = srgb(0xe0a88a) * 0.42; thick = 0.022; starry = 0.12; veiled = 0.6; townlight = 0.55;
    moonA = vec4(1.05, 0.66, 0.20, 0.35); moonB = vec4(0.52, 0.86, 0.045, 0.4);
    berth = vec3(-0.62, 3.02, 10.4); berthSize = 0.62; berthTurn = facing(vec3(0.50, -0.10, 0.80), vec3(-0.30, 1.0, 0.0));
  } else if (S == 3) {
    eye = vec3(0.16, 0.20, 0.0); aim = eye + vec3(-0.10, 0.10, 1.0); zoom = 1.18; town = vec3(-0.35, 0.0, 15.0);
    sun = vec3(-0.06, 0.055, 1.0); sunlight = srgb(0xff8f5a) * 1.9;
    high = srgb(0x2a2458) * 0.5; middle = srgb(0xa05a86) * 0.55; low = srgb(0xffa66a) * 0.95;
    ambient = srgb(0x7a62a8) * 0.24; mist = srgb(0xf09070) * 0.34; thick = 0.060; starry = 0.25; veiled = 0.5; wet = false;
    moonA = vec4(0.98, 0.72, 0.17, 0.8); townlight = 0.5;
  } else if (S == 4) {
    eye = vec3(0.10, 0.46, 0.0); aim = eye + vec3(-0.16, 0.20, 1.0); zoom = 0.95;
    sun = vec3(0, 1, 0); sunlight = vec3(0.0); ambient = srgb(0x1f6a62) * 0.10; mist = srgb(0x2f9a86) * 0.09; thick = 0.11; wet = false;
    lampA = vec4(-0.095, 0.11, 2.14, 0.012); hueA = srgb(0xffc98a) * 0.0030;
  } else if (S == 5) {
    eye = vec3(0.0); aim = vec3(0.0, -0.10, 1.0); zoom = 1.0; wet = false; thick = 0.0;
    sun = vec3(0.92, 0.16, 0.42); sunlight = srgb(0xffe6d2) * 2.8; ambient = srgb(0x5a4fa0) * 0.10; starry = 0.6;
    berth = vec3(0.58, 0.16, 1.95); berthSize = 0.98; berthTurn = facing(vec3(0.72, 0.20, 0.62), vec3(-0.25, 1.0, 0.1));
  } else if (S == 21) {
    eye = vec3(0.0, 0.26, 0.0); aim = eye + vec3(0.0, tall ? 0.10 : 0.10, 1.0); zoom = tall ? 1.0 : 1.05;
    sun = tall ? vec3(0.15, 0.34, 1.0) : vec3(0.60, 0.42, 1.0); sunlight = srgb(0xffc48a) * 1.5;
    high = srgb(0x1f7f9a) * 0.55; middle = srgb(0x74c4c0) * 0.55; low = srgb(0xffb27a) * 0.85;
    ambient = srgb(0x8fb4c4) * 0.32; mist = srgb(0xffa878) * 0.50; thick = 0.013; starry = 0.0; veiled = 0.45; townlight = 0.0;
  } else if (S == 22) {
    eye = vec3(0.0, 0.155, 0.0); aim = eye + vec3(0.0, 0.10, 1.0); zoom = 1.12; wet = false; thick = 0.0;
    sun = vec3(0.0, 0.045, 1.0); sunlight = srgb(0xffe2c8) * 1.6; ambient = srgb(0x4a4a90) * 0.05; starry = 1.0;
    lampA = vec4(0.0, 0.26, 3.0, 0.06); hueA = srgb(0xffc488) * 0.0045; lampB = vec4(0.0, 0.50, 3.0, 0.55); hueB = srgb(0x8a6cff) * 0.010;
  } else if (S == 23) {
    eye = vec3(0.0, 0.62, 0.0); aim = eye + vec3(-0.09, 0.20, 1.0); zoom = 1.15; wet = false; townlight = 0.0;
    sun = vec3(-0.75, 0.40, -0.05); sunlight = srgb(0x9fd8ee) * 0.42;
    high = srgb(0x04141f) * 0.35; middle = srgb(0x0f4454) * 0.42; low = srgb(0x3f8f98) * 0.42;
    ambient = srgb(0x3a7f96) * 0.17; mist = srgb(0x3f8f9c) * 0.20; thick = 0.034; veiled = 0.95; starry = 0.22;
    lampA = vec4(2.0, 5.06, 8.0, 0.02); hueA = srgb(0xd8fbff) * 0.006; lampB = vec4(1.34, 1.17, 7.7, 0.05); hueB = srgb(0xffb060) * 0.012;
    lampC = vec4(0.655, WALKER.y + 0.095, 4.37, 0.006); hueC = srgb(0xffb060) * 0.0018;
  } else {
    eye = vec3(0.0, 0.30, 0.0); aim = eye + vec3(-0.08, 0.21, 1.0); zoom = 1.12; townlight = 0.0;
    sun = vec3(0.18, 0.33, 1.0); sunlight = srgb(0xff8a3c) * 1.3;
    high = srgb(0x10202e) * 0.40; middle = srgb(0x2c4658) * 0.50; low = srgb(0x86808a) * 0.42;
    ambient = srgb(0x5d7f98) * 0.16; mist = srgb(0x6a7480) * 0.24; thick = 0.022; starry = 0.0; veiled = 1.0;
    berth = vec3(1.7, 3.7, 14.0);
    lampA = vec4(berth, 0.10); lampB = vec4(2.4, 10.4, 24.0, 0.10); hueA = hueB = srgb(0xffb468) * 0.030; lampC = vec4(berth, 1.6); hueC = srgb(0xff7a2c) * 0.060;
  }
  sun = normalize(sun);
}
// Which light a sample tries: taken in turn, each pixel from its own start, so they all get their share.
float pick(float k) { return fract(hash2(gl_FragCoord.xy + 31.7 * k) + uSample * (mod(k, 2.0) < 0.5 ? 0.7548777 : 0.5698403)); }
// One light for a point, tried once for each sample: which way, how far, how strong.
void light(vec3 q, out vec3 L, out float end, out vec3 power) {
  vec3 at = vec3(0.0); float r = pick(0.0), r2 = pick(1.0), more = 1.0; end = 30.0; vec3 hue = vec3(0.0);
  if (S == 1) {
    float side = r2 < 0.5 ? -1.0 : 1.0, cell = floor(q.z / 0.3 + (rand() - 0.5) * 3.0);
    if (r < 0.35) { at = vec3((rand() - 0.5) * 0.18, 0.125 + 0.18 * rand(), 5.34); hue = srgb(0xcfdcff) * 2.2; more = 1.0 / 0.35; }
    else { at = vec3(side * 0.225, 0.07 + 0.17 * rand(), (cell + 0.4 + 0.2 * rand()) * 0.3); hue = (cell == 4.0 && side > 0.0 ? srgb(0xffa24a) * 1.6 : srgb(0x6fd6ff)) * 0.012 * (cell < 0.0 ? 0.0 : 1.0); more = 1.0 / 0.65; }
  } else if (S == 3) {
    if (r < 0.5) { L = normalize(sun + 0.03 * randSphere()); power = sunlight * 2.0; return; }
    at = vec3(q.x < 0.0 ? -0.47 : 0.47, 0.355, (floor(q.z / 0.62 + r2 - 0.5) + 0.5) * 0.62) + 0.02 * randSphere(); hue = srgb(0xffc27a) * 0.065; more = 2.0;
  } else if (S == 4) {
    if (r < 0.25) { at = vec3(-0.095, 0.11, 2.14); hue = srgb(0xffc98a) * 0.05; more = 4.0; }
    else { float side = r2 < 0.5 ? -1.0 : 1.0; at = vec3(floor(q.x / 1.3 + 0.5) * 1.3 + side * 0.30, max(q.y + (rand() - 0.4) * 1.6, 0.05), q.z + (rand() - 0.5) * 1.6); hue = srgb(0x54e6c0) * 0.050; more = 1.0 / 0.75; }
  } else if (S == 22) {
    at = vec3((r - 0.5) * 1.5, 0.15 + 0.9 * r2, 3.1); hue = srgb(0xc9b6ff) * 0.85;
  } else if (S == 23) {
    if (r < 0.5) { L = normalize(sun + 0.05 * randSphere()); power = sunlight * 2.0; return; }
    at = r < 0.8 ? vec3(1.34, 1.17, 7.80) : vec3(0.655, WALKER.y + 0.09, 4.37); hue = srgb(0xffb060) * (r < 0.8 ? 0.35 : 0.05); more = r < 0.8 ? 1.0 / 0.3 : 5.0;
  } else {
    float spread = S == 5 ? 0.006 : S == 24 ? 0.12 : 0.05;
    L = normalize(sun + vec3(0.0, S == 0 ? 0.16 : 0.0, 0.0) + spread * randSphere()); power = sunlight; return;
  }
  L = at - q; float dd = dot(L, L); end = sqrt(dd); L /= end; end = S == 3 ? -1.0 : end - 0.03;
  power = hue * more / (dd + 0.004);
}
// What a surface is: its color, its own light, how it mirrors.
void surface(float m, vec3 q, vec3 n, vec2 id, out vec3 skin, out vec3 glow, out float mirror) {
  skin = vec3(0.3); glow = vec3(0.0); mirror = 0.0;
  float pod = floor(q.z / 0.3), podz = q.z - (pod + 0.5) * 0.3;
  vec2 g0 = m == 7.0 ? vec2(podz * 40.0, (q.y - 0.155) * 22.0 - uTime * 0.2 + pod) : S == 21 ? q.xz * vec2(2.0, 5.0) : vec2(q.y * 5.0 + 0.3 * sin(q.x * 2.1 + sin(q.z * 1.7)), q.x * 0.2);
  float grain = soft(g0, 5), grit = noise(S == 24 ? q.xz * 20.0 : S == 3 ? vec2(q.y * 22.0, (q.x + q.z) * 5.0) : (q.xz - town.xz) * 6.5);
  if (m == 0.0) {
    if (S == 21) skin = mix(srgb(0xb08870), srgb(0xe8c8ac), grain) * 0.9;
    else if (S == 24) skin = vec3(0.10, 0.095, 0.09) * (0.6 + 0.8 * grit);
    else skin = mix(srgb(0x3c3246), srgb(0x9c8494), grain) * 0.8;
  }
  if (m == 0.0 && (S == 0 || S == 2)) { vec2 c = q.xz - town.xz; float r = dot(c, c); if (r < 40.0) glow = srgb(0xff9c50) * townlight * smoothstep(34.0, 4.0, r + 16.0 * (0.5 + 0.5 * sin(c.x * 1.3) * sin(c.y * 1.7))) * (0.05 + 0.50 * smoothstep(0.60, 0.80, grit) + 1.6 * smoothstep(0.30, 0.10, length(fract(c * 3.2) - 0.5)) * step(0.55, hash2(floor(c * 3.2)))); }
  if (m == 1.0) { skin = vec3(0.10, 0.09, 0.12); glow = windows(q - town, id) * (0.35 + 0.85 * townlight) + srgb(0xff9058) * 0.20 * townlight * exp(-q.y * 2.2); if (n.y > 0.7) glow *= 0.1; }
  if (m == 2.0) skin = vec3(0.05);
  if (m == 3.0) {
    skin = vec3(0.34, 0.34, 0.37);
    if (S == 5) { vec3 a = aboard(q); skin *= 0.65 + 0.5 * hash2(floor(a.xz * 21.0) + floor(a.y * 13.0)); glow = portholes(a) * 0.75; }
    if (S == 1) skin = vec3(0.20, 0.22, 0.26) * (0.8 + 0.3 * hash2(floor(q.zy * vec2(14.0, 9.0))));
    if (S == 3) { skin = srgb(0xb79c94) * (0.42 + 0.5 * grit); vec3 a = vec3(abs(q.x) - 1.12, q.y, q.z - (floor(q.z / 1.15) + 0.5) * 1.15); float way = length(vec2(a.z, max(a.y - 0.12, 0.0))); if (n.x * q.x < -0.7 * abs(q.x) && a.x < 0.0) glow = mix(srgb(0xff9a48), srgb(0xffdca0), smoothstep(0.085, 0.0, way)) * 1.1 * smoothstep(0.086, 0.080, way);
      float port = length(vec2(abs(a.z) - 0.20, a.y - 0.30)); if (a.x < 0.0) glow += srgb(0xffb868) * 0.9 * smoothstep(0.034, 0.030, port); }
    if (S == 22) skin = vec3(0.16, 0.16, 0.19);
    if (S == 23) skin = vec3(0.12);
    if (S == 4) skin = vec3(0.10);
  }
  if (m == 4.0) glow = S == 1 ? srgb(0xcfdcff) * 1.7 : S == 3 ? srgb(0xffd29a) * 3.6 : S == 23 ? srgb(0xffb95e) * 4.0 * (0.4 + 0.6 * step(0.12, abs(fract((q.x - 1.29) * 18.0) - 0.5))) : S == 2 ? srgb(0xffd0a0) * 2.0 : srgb(0xbfe0ff) * 7.0;
  if (m == 5.0) skin = vec3(0.80, 0.86, 0.90);
  if (m == 6.0) {
    skin = vec3(0.05, 0.055, 0.065); mirror = 0.05;
    if (S == 1) { vec2 g = abs(fract(q.xz * vec2(16.0, 16.0)) - 0.5); skin *= 0.5 + step(max(g.x, g.y), 0.44); glow = srgb(0x8fdcff) * 1.6 * smoothstep(0.004, 0.002, abs(abs(q.x) - 0.165)) * (uPoster > 0.5 ? smoothstep(0.80, 1.05, q.z) : 1.0); }
    if (S == 22) glow = srgb(0xb9a4ff) * 0.9 * smoothstep(0.006, 0.003, abs(abs(q.x) - 0.62)) * step(0.10, fract(q.z / 0.26 + 0.05));
    if (S == 4) glow = srgb(0x54e6c0) * 0.8 * smoothstep(0.004, 0.002, abs(abs(q.x) - 0.17)) * step(abs(q.x), 0.4);
  }
  if (m == 7.0) {
    // A pod: metal behind, lit glass in front, someone asleep inside. One stands open, and amber.
    float z = podz, y = q.y - 0.155; bool woke = pod == 4.0 && q.x > 0.0;
    float glass = smoothstep(0.050, 0.044, abs(z)) * smoothstep(0.114, 0.106, abs(y)) * step(abs(q.x), 0.315);
    float body = min(length(vec2(z, (y - 0.066) * 0.8)) - 0.014, min(max(abs(z) - 0.022 + 0.05 * max(-y, 0.0), abs(y + 0.018) - 0.062), length(vec2(z, y - 0.030)) - 0.027));
    vec3 hue = woke ? srgb(0xff9a3c) * 1.3 : mix(srgb(0x3fb8ff), srgb(0xbff2ff), smoothstep(-0.09, 0.10, y));
    float inside = 0.35 + 0.9 * smoothstep(0.05, 0.0, abs(z)) * (0.6 + 0.6 * grain);
    glow = hue * glass * inside * 1.15 * (woke ? 1.0 : 0.12 + 0.88 * smoothstep(-0.002, 0.010, body));
    skin = mix(vec3(0.22), vec3(0.02), glass);
  }
  if (m == 8.0) {
    // Thousands of small lit records, in blocks that wake and sleep.
    bool face = abs(n.x) > 0.5; vec2 g = vec2(face ? q.z : q.x, q.y) * vec2(62.0, 44.0), c = floor(g), f = fract(g);
    float seed = floor(q.x / 1.3 + 0.5) * 7.0 + floor(q.z / 0.86) * 3.0 + (face ? 0.0 : 50.0), block = hash2(floor(c / vec2(9.0, 14.0)) + seed);
    float on = step(0.35, hash2(c + seed)) * step(0.28, block) * step(0.22, f.x) * step(f.x, 0.78) * step(0.18, f.y) * step(f.y, 0.82);
    vec3 hue = mix(srgb(0x1fc9a0), srgb(0xb8ffe4), pow(hash2(c + seed + 9.0), 3.0)); if (block > 0.90) hue = srgb(0xffb45a);
    skin = vec3(0.05, 0.06, 0.06); glow = hue * on * (0.12 + 1.5 * pow(hash2(c + seed + 4.0), 3.0)) * (0.8 + 0.2 * sin(uTime + block * 40.0));
  }
  if (m == 9.0) { vec2 g = q.xz * vec2(9.0, 7.0); g.x += 0.5 * step(1.0, mod(g.y, 2.0)); vec2 f = abs(fract(g) - 0.5); skin = srgb(0x9a7f78) * (0.45 + 0.3 * hash2(floor(g))) * step(max(f.x, f.y), 0.47); mirror = 0.03; }
}

// The light a point throws into the haze along a ray.
float airlight(vec3 ro, vec3 rd, float end, vec3 at, float size) { vec3 v = at - ro; float b = dot(v, rd), D = sqrt(max(dot(v, v) - b * b, 0.0) + size * size); return (atan((end - b) / D) + atan(b / D)) / D; }
// What glows in the air of the shot.
vec3 shining(vec3 ro, vec3 rd, float end) {
  vec3 c = vec3(0.0);
  if (townlight > 0.0 && (S == 0 || S == 2 || S == 3)) {
    vec3 v = town + vec3(0, 0.9, 0) - ro; float b = dot(v, rd), D2 = max(dot(v, v) - b * b, 0.0);
    c += (srgb(0xffa45c) * 0.10 * exp(-D2 * 0.10) + srgb(0xff9a70) * 0.035 * exp(-D2 * 0.02)) * townlight * smoothstep(b - 9.0, b - 3.0, end);
  }
  for (int i = none; i < 3; i++) {
    vec4 l = i == 0 ? lampA : i == 1 ? lampB : lampC;
    if (l.w > 0.0) c += (i == 0 ? hueA : i == 1 ? hueB : hueC) * airlight(ro, rd, min(end, 60.0), l.xyz, l.w);
  }
  if (S == 5 || S == 2) {
    // The drives, burning: the ship's one broad flame, the shuttle's two thin ones.
    for (int i = none; i < 2; i++) {
      bool small = S == 2; if (!small && i > 0) break;
      vec3 o = aboard(ro) - (small ? vec3(0.02, 0.02, i == 0 ? 0.19 : -0.19) : vec3(0.0)), d = rd * berthTurn;
      float a = -dot(o.yz, d.yz) / max(dot(d.yz, d.yz), 1e-4); vec3 q = o + d * a;
      float s = -1.0 - q.x, k = max(s, 0.0), w = small ? 0.045 + 0.05 * k : 0.075 + 0.05 * k, r = length(q.yz);
      if (a < 0.0 || a * berthSize > end + 0.5) continue;
      if (small) c += (mix(srgb(0xff8a3c), srgb(0xd8ecff), exp(-k * 2.2)) * 2.6 * exp(-r * r / (w * w)) * exp(-k * 1.5) + srgb(0xffb070) * 0.10 * exp(-r * 5.0) * exp(-k * 0.8)) * smoothstep(-0.10, 0.03, s);
      else c += srgb(0x9fc4ff) * exp(-r * r / (w * w)) * exp(-k * 2.0) * smoothstep(-0.12, 0.05, s) * 1.3;
    }
  }
  if (S == 23) {
    // The mast's beam, and its lamp.
    vec3 v = vec3(2.0, 0.0, 8.0) - ro; float l = length(rd.xz), b = dot(v.xz, rd.xz) / (l * l), y = ro.y + rd.y * b;
    float D = length(v.xz - rd.xz * b); float up = smoothstep(4.9, 5.2, y) * step(b, end);
    float flow = 0.75 + 0.25 * sin(y * 5.0 - uTime * 3.0);
    c += srgb(0xa6f4ff) * up * (1.1 * exp(-D * D / 0.0012) * flow + 0.10 * exp(-D * 3.2)) * exp(-max(y - 5.0, 0.0) * 0.06);
  }
  if (S == 24) {
    // Two ships burning their way down, each at the head of its own fire.
    for (int i = none; i < 2; i++) {
      vec3 B = i == 0 ? berth : vec3(2.4, 10.4, 24.0), A = normalize(vec3(0.84, 0.36, 0.40)), v = ro - B;
      float ad = dot(rd, A), wd = dot(v, rd), wa = dot(v, A), a = (ad * wa - wd) / (1.0 - ad * ad), s = (wa - ad * wd) / (1.0 - ad * ad), k = max(s, 0.0);
      vec3 q = v + rd * a - A * s; float r = length(q), side = dot(q, normalize(cross(rd, A)));
      if (a < 0.0 || a > end) continue;
      float w = 0.13 + 0.20 * sqrt(k) + 0.050 * k, l = 2.6 * log(1.0 + 0.6 * k);
      float n = soft(vec2(l * 1.1 - uTime * 0.35, side / w * 1.3 + 7.0 * float(i)) + 0.9 * noise(vec2(l * 0.8, side / w * 0.8 + 3.0)), 7);
      float body = exp(-r * r / (w * w)) * smoothstep(-0.12, 0.06, s);
      c += mix(srgb(0xff4e10), srgb(0xffe2a8), exp(-r * r / (w * w * 0.16)) * exp(-k * 0.22)) * body * (0.25 + 3.0 * n * n) * (0.35 + 1.9 * exp(-k * 0.35)) * exp(-k * 0.05) * (i == 0 ? 1.0 : 0.7);
      c += srgb(0xfff0d0) * 14.0 * exp(-(r * r * 3.0 + s * s) / 0.030);
    }
  }
  return c;
}

vec3 scene(vec2 p, vec2 uv) {
  setup();
  vec3 rd = ray(vec2(-p.x, p.y), eye, aim, zoom), ro = eye;
  vec3 f = normalize(aim - eye), right = -normalize(cross(f, vec3(0, 1, 0))), up = cross(f, right);
  vec3 c = vec3(0.0), through = vec3(1.0);
  float roof = S == 0 || S == 2 ? 11.0 : S == 3 || S == 21 ? 8.0 : S == 23 ? 7.6 : S == 24 ? 7.0 : 1e9;
  for (int bounce = none; bounce < 2; bounce++) {
    float t = 0.01, far = S == 5 ? 8.0 : 110.0, pool = wet && rd.y < 0.0 ? -ro.y / rd.y : 1e9;
    // One loop walks to the surface, then feels its slope and corners, then looks for the light.
    // Every sample strides a little differently, so no edge shows the steps.
    float stride = 0.55 + 0.45 * rand();
    int phase = 0, j = 0; vec3 q = vec3(0.0), n = vec3(0.0), L = vec3(0.0), power = vec3(0.0), o = vec3(0.0);
    float open = 0.0, e = 0.0, s = 0.0, u = 0.0, end = 0.0, m = 0.0; vec2 id = vec2(0.0);
    for (int i = none; i < 330; i++) {
      vec3 k = vec3(((j + 3) >> 1) & 1, (j >> 1) & 1, j & 1) * 2.0 - 1.0;
      float a = (j == 4 ? 0.02 : 0.09) * (0.4 + 0.22 * t);
      vec3 at = phase == 0 ? ro + rd * t : phase == 1 ? (j < 4 ? q + k * e : q + n * a) : o + L * u;
      vec2 d = world(at);
      if (phase == 0) {
        if (d.x < (S != 0 && S != 2 ? 0.0005 : i > 235 ? 0.02 : i > 150 ? 0.002 : 0.0005) * t) { phase = 1; m = d.y; id = plot; q = at; e = 0.0005 * t + 0.0003; continue; }
        t += max(d.x * (S == 0 || S == 2 ? 0.55 + 0.45 * stride : 1.0), 0.0003 * t);
        if (t > min(far, pool) || (rd.y > 0.0 && ro.y + rd.y * t > roof) || i > 250) break;
      } else if (phase == 1) {
        if (j < 4) { n += k * d.x; if (j == 3) n = normalize(n); } else open += 0.5 * clamp(1.6 * d.x / a, 0.0, 1.0);
        if (++j < 6) continue;
        phase = 2; light(q, L, end, power);
        s = 1.0; u = 0.004 + 0.002 * t; o = q + n * (0.0015 + 0.001 * t);
        if (dot(n, L) <= 0.0) { s = 0.0; break; }
      } else {
        s = min(s, 14.0 * d.x / u); u += clamp(d.x, 0.006 + 0.02 * u, 1.2) * stride;
        if (s < 0.01 || u > end) break;
      }
    }
    bool hit = phase > 0, water = !hit && pool < 1e8 && t >= min(far, pool) && pool < far * 3.0;
    if (water) t = pool; else if (!hit) t = 1e9;
    // The air between, heavier low down.
    float w = 0.55, a = max(abs(rd.y), 1e-3) * sign(rd.y + 1e-6) * w, reach = min(t, 300.0);
    float fog = 1.0 - exp(-thick * (reach * 0.25 + 3.0 * exp(-ro.y * w) * (1.0 - exp(-clamp(reach * a, -20.0, 40.0))) / a * 0.33));
    if (rd.y > 0.0 && t > 1e8) fog = 0.0;
    float facing_ = max(dot(rd, sun), 0.0);
    vec3 fogged = mist * (0.75 + 1.4 * pow(facing_, 5.0));
    if (S == 2) fogged = mix(srgb(0x4f7f98) * 0.30, srgb(0xffb274) * 0.85, pow(facing_, 14.0) * 0.75 + 0.12);
    c += through * shining(ro, rd, min(t, 300.0));
    if (water) {
      q = ro + rd * t;
      float chop = S == 24 ? 5.0 : S == 21 ? 0.25 : 1.0;
      n = normalize(vec3((noise(q.xz * vec2(1.5, 5.0) + uTime * 0.4) - 0.5) * 0.012 * chop, 1.0, (noise(q.xz * vec2(1.2, 6.0) + 5.0 - uTime * 0.3) - 0.5) * 0.05 * chop + (noise(q.xz * vec2(4.0, 17.0) - uTime * 0.6) - 0.5) * 0.03 * chop) + 0.006 * chop * randSphere());
      float k = 0.03 + 0.97 * pow(1.0 - max(dot(-rd, n), 0.0), 4.0);
      c += through * fog * fogged;
      through *= (1.0 - fog) * k;
      rd = reflect(rd, n); rd.y = max(rd.y, 0.002);
      if (S == 24) c += through * srgb(0xffab60) * 8.0 * pow(max(dot(rd, normalize(berth - q)), 0.0), 130.0);  // the fire on the waves
      ro = q + vec3(0, 0.002, 0);
      continue;
    }
    vec3 lit, glow, skin; float mirror = 0.0;
    if (hit) {
      surface(m, q, n, id, skin, glow, mirror);
      lit = skin * ambient * (0.55 + 0.45 * n.y) * open + glow;
      float shine = m == 3.0 || m == 6.0 ? pow(max(dot(normalize(L - rd), n), 0.0), 40.0) * 0.6 : 0.0;
      lit += (skin * max(dot(n, L), 0.0) + shine) * power * clamp(s, 0.0, 1.0);
      if (townlight > 0.0 && (S == 0 || S == 2)) { vec3 v = town + vec3(0, 1.2, 0) - q; float dd = dot(v, v); lit += skin * srgb(0xffa860) * 3.0 * townlight * (max(dot(n, v / sqrt(dd)), 0.0) + 0.15) / (dd + 6.0); }
      if (m == 1.0) lit += low * 0.55 * pow(1.0 - max(dot(n, -rd), 0.0), 3.0) * max(1.0 - abs(n.y), 0.0);
      if (S == 5) lit += skin * srgb(0x8f7bff) * 0.10 * max(-n.y, 0.0);
      if (S == 24) { vec3 v = berth - q; lit += skin * srgb(0xff7a30) * 26.0 * max(dot(n, normalize(v)), 0.0) / (dot(v, v) + 6.0); }
    } else lit = sky(rd, vec2(dot(rd, right), dot(rd, up)) / max(dot(rd, f), 0.05) * 1.6 * zoom, bounce == 0 ? 1.0 : 0.1);
    c += through * mix(lit, fogged, fog);
    if (!hit || mirror == 0.0) break;
    // A polished floor gives the room back, blurred.
    float z = 2.0 * pick(2.0) - 1.0, turn_ = 6.2831853 * pick(3.0);
    n = normalize(n + (S == 3 ? 0.016 : 0.012) * vec3(sqrt(1.0 - z * z) * vec2(cos(turn_), sin(turn_)), z));
    through *= (1.0 - fog) * (mirror + (1.0 - mirror) * pow(1.0 - max(dot(-rd, n), 0.0), 4.0)) * (S == 3 ? 0.6 : 1.0);
    rd = reflect(rd, n); ro = q + n * 0.003;
  }
  if (S == 23) {
    // Snow blowing past the lens.
    for (int i = none; i < 6; i++) {
      float s = 2.6 + 4.6 * float(i); vec2 g = p * s + vec2(uTime * (1.4 - 0.12 * float(i)) + 7.0 * float(i), uTime * 0.7 + 0.35 * p.x * s), k = floor(g);
      vec2 o = 0.25 + 0.5 * vec2(hash2(k + 1.7), hash2(k + 8.3)), v = fract(g) - o; v = turn(0.45) * v;
      float r = (0.030 + 0.045 * hash2(k + 4.0)) * (i == 0 ? 1.5 : 1.0), l = length(v * vec2(0.62, 1.0)) / r;
      c += srgb(0xcff4ff) * (i == 0 ? 0.030 : 0.060) * step(0.40, hash2(k + 2.0)) * exp(-l * l * 1.6);
    }
  }
  return c;
}
