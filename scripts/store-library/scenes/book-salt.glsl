// The Salt Road: a caravan crossing a white salt pan toward a sun too big for the sky, on a paved road the
// salt has buried and the wind is uncovering.

const float HIGH = 4.6;
const vec3 SUN = vec3(0.0, 0.112, 1.0);

// Where the road runs at a distance: a bend that keeps its size on the picture until it nears the sun.
float road(float z) { return z * 0.175 * sin(2.45 * log(z) - 2.35) * smoothstep(120.0, 24.0, z); }

vec2 cells(vec2 x, float salt) {
  vec2 i = floor(x);
  float d1 = 9.0, d2 = 9.0, id = 0.0;
  for (int a = -1; a <= 1; a++) for (int b = -1; b <= 1; b++) {
    vec2 g = i + vec2(a, b), o = g + 0.5 + 0.86 * (vec2(hash2(g + salt), hash2(g + salt + 41.0)) - 0.5) - x;
    float d = dot(o, o);
    if (d < d1) { d2 = d1; d1 = d; id = hash2(g + 7.0); } else d2 = min(d2, d);
  }
  return vec2(sqrt(d2) - sqrt(d1), id);
}
// The old road's paving: how far a point is from its stone's edge, which stone it is, and how bare the wind
// has left it.
vec3 paving(vec2 x) {
  float u = x.x - road(x.y) + 0.10 * (noise(x * 0.8) - 0.5), v = x.y / 0.62, row = floor(v);
  float w = u / 0.46 + 0.5 * mod(row, 2.0) + 0.3 * (hash1(row * 1.7) - 0.5), id = floor(w);
  vec2 q = vec2(0.5 - abs(fract(w) - 0.5), 0.5 - abs(fract(v) - 0.5)) * vec2(0.46, 0.62);
  float one = hash2(vec2(id, row) + 9.0), side = abs(u) + 0.35 * (noise(x * 1.9 + 4.0) - 0.5);
  float bare = smoothstep(1.35, 0.95, side) * smoothstep(0.62, 0.42, fbm(x * vec2(0.8, 0.45) + 13.0, 4) + 0.18 * (one - 0.5));
  return vec3(min(q.x, q.y) - 0.02 * noise(x * 7.0), one, bare);
}
// Salt pushed up where the plates of the crust meet.
float crust(vec2 x) {
  vec2 w = x + 0.5 * vec2(noise(x * 0.9), noise(x * 0.9 + 11.0));
  vec2 c = cells(w * 0.52, 0.0);
  float on = smoothstep(1.0, 1.7, abs(x.x - road(x.y)));
  float h = 0.105 * exp(-c.x * c.x * 150.0) * (0.45 + 0.9 * noise(x * 2.3)) * mix(0.04, 1.0, on);
  h += 0.022 * noise(x * 1.3) + 0.004 * noise(x * 11.0) + 0.010 * c.y * on;
  if (on > 0.99) return h;
  vec3 s = paving(x);
  float stone = 0.045 * smoothstep(0.0, 0.05, s.x) + 0.020 * s.y + 0.006 * noise(x * 14.0) - 0.045;
  return mix(h - 0.03, stone, s.z) - 0.06 * (1.0 - on);
}
vec3 sky(vec3 rd) {
  vec2 a = rd.xy / rd.z;
  float y = max(a.y, 0.0);
  vec3 c = mix(srgb(0xf7b87d), srgb(0xdc6a3a), smoothstep(0.0, 0.20, y));
  c = mix(c, srgb(0xa33225), smoothstep(0.14, 0.46, y));
  c = mix(c, srgb(0x4a1420), smoothstep(0.40, 0.86, y));
  c *= 0.62;
  float d = length(a - SUN.xy) ;
  c += srgb(0xffb070) * 0.42 * exp(-4.2 * max(d - 0.160, 0.0));
  // Dust hangs in long bands and cuts across the sun.
  float band = fbm(vec2(a.x * 1.3 + uTime * 0.004, a.y * 17.0) + 2.0, 5);
  float dim = smoothstep(0.44, 0.70, band) * smoothstep(0.42, 0.02, y);
  vec3 face = mix(srgb(0xff9a4a) * 1.5, srgb(0xffe0a2) * 2.1, smoothstep(-0.14, 0.12, a.y - SUN.y));
  c = mix(c, face, smoothstep(0.1615, 0.1595, d) * (1.0 - 0.62 * dim));
  return mix(c, srgb(0xc95a35) * 0.55, dim * 0.45);
}
// Table mountains at the pan's far edge, parted round the sun: a flat top [w] wide each way, cliffs broken
// into ledges, and a long slope of fallen rock.
float table(float x, float at, float w, float h) {
  float s = at * 91.0;
  // The cliff line wanders, and leans back as it climbs.
  x += 0.10 * h * (noise(vec2(x * 38.0, s)) - 0.5) + 0.05 * h * (noise(vec2(x * 130.0, s + 3.0)) - 0.5);
  float d = (abs(x - at) - w) / h;
  float top = 1.0 - 0.10 * noise(vec2(x * 24.0, s + 7.0)) - 0.05 * noise(vec2(x * 90.0, s)) - 0.10 * smoothstep(-0.25, 0.0, d);
  float ledge = 0.72 + 0.05 * noise(vec2(x * 70.0, s + 5.0)), foot = 0.46 + 0.08 * noise(vec2(x * 50.0, s + 9.0));
  float cliff = mix(ledge, top, smoothstep(0.02, -0.05, d));
  cliff = mix(foot, cliff, smoothstep(0.17, 0.07, d));
  float fall = foot * pow(clamp(1.0 - (d - 0.12) / 1.7, 0.0, 1.0), 1.7) * (0.94 + 0.12 * noise(vec2(x * 110.0, s)));
  return h * (d < 0.12 ? cliff : fall);
}
// Where each stands, how wide and how high: four in the farthest range, four before them, three near.
const int ROCKS = 11;
const vec3 ROCK[ROCKS] = vec3[](vec3(-0.405, 0.050, 0.108), vec3(-0.285, 0.007, 0.070), vec3(0.322, 0.016, 0.096), vec3(0.585, 0.080, 0.088),
  vec3(-0.545, 0.085, 0.080), vec3(0.455, 0.036, 0.080), vec3(0.252, 0.003, 0.046), vec3(-0.325, 0.022, 0.046),
  vec3(-0.445, 0.030, 0.040), vec3(0.565, 0.035, 0.050), vec3(0.385, 0.012, 0.026));
float skyline(float e, int k) {
  float t = 0.004 + 0.007 * fbm(vec2(e * 11.0 + 7.0 * float(k), 2.0), 4);
  // Loops that count to a uniform are kept as loops, which compiles far faster than one long shader.
  int from = k * 4, to = min(from + 4, ROCKS) + int(min(uTime, 0.0));
  for (int i = from; i < to; i++) { vec3 r = ROCK[i]; if (abs(e - r.x) < r.y + 2.0 * r.z) t = max(t, table(e, r.x, r.y, r.z)); }
  return t;
}
vec3 mesas(vec3 rd, vec3 c) {
  vec2 a = rd.xy / rd.z;
  if (a.y > 0.13) return c;
  for (int k = 0; k < 3 + int(min(uTime, 0.0)); k++) {
    float f = float(k), top = skyline(a.x, k), high = clamp(a.y / max(top, 0.01), 0.0, 1.0);
    // Cliffs fluted by rain and banded by the ages; gullies fanning out down the slope.
    float lean = a.x + 0.006 * noise(vec2(a.x * 40.0, a.y * 60.0)), flute = noise(vec2(lean * 260.0, f + a.y * 45.0)) * 0.6 + noise(vec2(lean * 95.0 + 4.0, f + a.y * 14.0)) * 0.7, fan = noise(vec2(a.x * 150.0 + a.y * 260.0 * sin(a.x * 30.0), a.y * 60.0 + f));
    float cliff = smoothstep(0.44, 0.52, high) * step(0.02, top);
    float band = noise(vec2(a.x * 9.0, a.y * 520.0 + 2.0 * noise(vec2(a.x * 30.0, 1.0))));
    float tone = mix(0.60 + 0.45 * fan, 0.42 + 0.50 * flute + 0.20 * band, cliff);
    vec3 m = mix(srgb(0xa8442c), srgb(0x4a141d), f / 2.0) * 0.50 * tone;
    // The sun behind reaches a little way round the edges that face it.
    float toward = -sign(a.x), rim = smoothstep(-0.0012, 0.0012, a.y - skyline(a.x + toward * 0.0022, k));
    m += srgb(0xffa45c) * 0.30 * rim * smoothstep(0.60, 0.16, abs(a.x));
    // Dust in the air, thickest on the ground.
    m = mix(srgb(0xf3a56c) * 0.66, m, (1.0 - 0.13 * (2.0 - f)) * smoothstep(-0.006, 0.050, a.y + 0.003 * f));
    c = mix(c, m, smoothstep(0.0009, -0.0009, a.y - top));
  }
  return c;
}
float limb(vec2 p, vec2 a, vec2 b, float ra, float rb) { vec2 q = p - a, d = b - a; float h = clamp(dot(q, d) / dot(d, d), 0.0, 1.0); return length(q - d * h) - mix(ra, rb, h); }
float oval(vec2 p, vec2 at, vec2 r) { return (length((p - at) / r) - 1.0) * min(r.x, r.y); }
// A camel from the side, 2.3 m to the head, walking: loaded, or ridden ([who] 1).
float camel(vec2 p, float id, int who) {
  float t = uTime * 1.6 + id * 9.0, d;
  // The barrel, the hump, the deep chest and the high rump.
  d = oval(p, vec2(0.0, 1.40), vec2(0.70, 0.34));
  d = smin(d, oval(p, vec2(0.46, 1.34), vec2(0.30, 0.36)), 0.16);
  d = smin(d, oval(p, vec2(-0.55, 1.46), vec2(0.26, 0.28)), 0.14);
  d = smin(d, oval(p, vec2(-0.06, 1.76), vec2(0.30, 0.26)), 0.22);
  // The neck dips, then climbs; a long head held level.
  d = smin(d, limb(p, vec2(0.66, 1.38), vec2(1.00, 1.24), 0.20, 0.135), 0.12);
  d = smin(d, limb(p, vec2(1.00, 1.24), vec2(1.24, 1.50), 0.130, 0.105), 0.10);
  d = smin(d, limb(p, vec2(1.24, 1.50), vec2(1.34, 2.00), 0.100, 0.078), 0.10);
  d = smin(d, limb(p, vec2(1.36, 2.06), vec2(1.62, 1.99), 0.088, 0.058), 0.05);
  d = min(d, limb(p, vec2(1.60, 1.97), vec2(1.71, 1.93), 0.058, 0.046));
  d = min(d, limb(p, vec2(1.32, 2.10), vec2(1.27, 2.19), 0.034, 0.012));
  // Four legs in the camel's own gait, both of a side together.
  for (int k = 0; k < 4 + int(min(uTime, 0.0)); k++) {
    bool front = k < 2;
    float s = 0.21 * sin(t + (k % 2 == 0 ? 0.0 : 3.1416) + (front ? 0.5 : 0.0)), x = front ? 0.48 : -0.56;
    vec2 hip = vec2(x, front ? 1.18 : 1.34), knee = vec2(x + 0.55 * s + (front ? 0.03 : 0.07), 0.66), hock = vec2(x + s - (front ? 0.0 : 0.05), 0.08);
    d = smin(d, limb(p, hip, knee, front ? 0.125 : 0.185, 0.064), 0.08);
    d = smin(d, limb(p, knee, hock, 0.056, 0.036), 0.03);
    d = min(d, limb(p, hock + vec2(-0.01, -0.03), hock + vec2(0.075, -0.045), 0.040, 0.030));
  }
  d = min(d, limb(p, vec2(-0.78, 1.52), vec2(-0.86, 1.06), 0.030, 0.018));
  d = min(d, limb(p, vec2(-0.86, 1.06), vec2(-0.85, 0.92), 0.030, 0.012));
  if (who == 1) {
    // A rider wrapped against the dust, on a saddle cloth.
    d = smin(d, limb(p, vec2(0.02, 1.98), vec2(0.06, 2.42), 0.25, 0.155), 0.10);
    d = smin(d, limb(p, vec2(0.10, 2.36), vec2(0.42, 2.06), 0.085, 0.050), 0.05);
    d = smin(d, limb(p, vec2(0.08, 2.60), vec2(0.09, 2.70), 0.120, 0.125), 0.07);
    d = smin(d, limb(p, vec2(0.02, 2.64), vec2(-0.20, 2.34), 0.070, 0.030), 0.05);
    d = min(d, max(oval(p, vec2(0.02, 1.62), vec2(0.42, 0.62)), 1.18 - p.y));
  } else {
    // Bales slung on either side, tied over, and a roll of tents on top.
    d = min(d, oval(p, vec2(0.30, 1.50), vec2(0.29, 0.35)));
    d = min(d, oval(p, vec2(-0.30, 1.52), vec2(0.30, 0.37)));
    d = smin(d, limb(p, vec2(-0.34, 1.98), vec2(0.30, 2.00), 0.135, 0.130), 0.06);
    d = min(d, limb(p, vec2(-0.12, 2.12), vec2(0.18, 2.13), 0.085, 0.080));
  }
  // The rope to the one ahead.
  float u = clamp((p.x - 1.70) / 0.45, 0.0, 1.0);
  return min(d, max(abs(p.y - mix(1.90, 1.55, u) + 0.35 * u * (1.0 - u)) - 0.014, max(1.70 - p.x, p.x - 2.15)));
}
// Somebody on foot in a long robe, with a staff.
float walker(vec2 m, float id) {
  float t = uTime * 1.6 + id * 5.0, w = limb(m, vec2(0.0, 0.34), vec2(0.03, 1.28), 0.25, 0.145);
  w = smin(w, limb(m, vec2(0.05, 1.52), vec2(0.06, 1.62), 0.105, 0.112), 0.07);
  w = smin(w, limb(m, vec2(0.0, 1.56), vec2(-0.20, 1.20), 0.065, 0.030), 0.05);
  w = smin(w, limb(m, vec2(0.05, 1.28), vec2(0.36, 1.06), 0.070, 0.045), 0.05);
  w = min(w, limb(m, vec2(0.02, 0.3), vec2(0.17 * sin(t), 0.03), 0.085, 0.045));
  w = min(w, limb(m, vec2(0.0, 0.3), vec2(-0.17 * sin(t), 0.03), 0.085, 0.045));
  return min(w, limb(m, vec2(0.40, 0.0), vec2(0.36, 1.84), 0.022, 0.018));
}
// The train follows the road, a camel's length between them, until it winds back toward the sun.
const int CAMELS = 11;
const int TRAIN = 14;
const float ALONG[TRAIN] = float[](23.7, 32.2, 38.2, 44.1, 51.7, 62.5, 71.2, 77.0, 82.1, 87.6, 93.9, 35.6, 25.2, 49.0);
float caravan(vec3 q, vec3 rd, float far, out float at) {
  // Every one of them stands on its own upright plane across the view.
  at = 1e9;
  float d = 1e9;
  for (int i = 0; i < TRAIN + int(min(uTime, 0.0)); i++) {
    float z = ALONG[i], t = (z - q.z) / rd.z, k;
    if (t < 0.0 || t > far) continue;
    vec3 x = q + rd * t;
    if (x.y < -0.2 || x.y > 3.0 || abs(x.x - road(z)) > 3.6) continue;
    if (i < CAMELS) k = camel(vec2((x.x - road(z)) * sign(road(z + 0.5) - road(z - 0.5)), x.y) / 0.92, float(i), i % 4 == 1 ? 1 : 0) * 0.92;
    else k = walker(vec2(x.x - road(z) - (i == 11 ? 0.55 : i == 12 ? -2.7 : 1.7), x.y), float(i));
    if (k < 0.0 && t < at) at = t;
    d = min(d, k);
  }
  return d;
}
vec3 scene(vec2 p, vec2 uv) {
  vec3 ro = vec3(0.0, HIGH, 0.0), rd = normalize(vec3(p.x, p.y + 0.30, 1.75));
  vec3 back = mesas(rd, sky(rd)), c = back, l = normalize(vec3(0.0, 0.215, 1.0) + vec3(0.09, 0.11, 0.0) * (vec3(rand(), rand(), 0.0) - 0.5));
  float far = 1e9;
  if (rd.y < -0.001) {
    float t = (0.26 - HIGH) / rd.y, dt = max(0.36 / -rd.y / 34.0, 0.004 * t);
    vec3 q = ro + rd * t;
    for (int i = 0; i < 34; i++) { q = ro + rd * t; if (q.y < crust(q.xz)) break; t += dt; }
    float a = t - dt, b = t;
    for (int i = 0; i < 5; i++) { float m = 0.5 * (a + b); q = ro + rd * m; if (q.y < crust(q.xz)) b = m; else a = m; }
    t = b; q = ro + rd * t; far = t;
    float e = 0.012 + 0.0012 * t;
    vec3 n = normalize(vec3(crust(q.xz - vec2(e, 0)) - crust(q.xz + vec2(e, 0)), 2.0 * e, crust(q.xz - vec2(0, e)) - crust(q.xz + vec2(0, e))));
    n = normalize(n + 0.10 * vec3(noise(q.xz * 9.0) - 0.5, 0.0, noise(q.xz * 9.0 + 40.0) - 0.5));
    float lit = 1.0, s = 0.03 + 0.05 * rand();
    for (int i = 0; i < 18; i++) { vec3 x = q + l * s; if (x.y < crust(x.xz)) { lit = 0.0; break; } s += 0.07 + 0.012 * float(i); }
    float none;
    lit *= smoothstep(-0.03, 0.04, caravan(q, normalize(vec3(l.x * 0.4, 0.215 + 0.3 * (l.y - 0.21), 1.0)), 60.0, none));
    vec3 pave = paving(q.xz);
    float way = smoothstep(1.7, 1.0, abs(q.x - road(q.z))) * pave.z * smoothstep(0.0, 0.03, pave.x);
    vec3 salt = mix(srgb(0xf3e2d4), srgb(0xfffaf2), noise(q.xz * 1.7)) * (0.84 + 0.3 * noise(q.xz * 26.0));
    salt = mix(salt, mix(srgb(0x8a4a3a), srgb(0xb87a58), pave.y) * (0.55 + 0.6 * fbm(q.xz * 5.0, 4)), 0.86 * way);
    vec3 r = reflect(rd, normalize(n + 0.10 * randSphere()));
    r.y = abs(r.y);
    float f = 0.03 + 0.6 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0);
    c = salt * (srgb(0xffbc84) * 2.7 * lit * min(max(dot(n, l), 0.0), 0.42) + srgb(0xc06a80) * 0.40 * (0.4 + 0.6 * n.y) + srgb(0xffa878) * 0.08);
    c += sky(r) * f * mix(1.0, 0.45, way) * mix(0.35, 1.0, lit);
    c = mix(c, srgb(0xf3a56c) * 0.66, 1.0 - exp(-0.000085 * t * t));
  }
  float at, d = caravan(ro, rd, far + 1.5, at);
  if (at < 1e8) {
    c = mix(srgb(0x2a0d10) * 0.55, srgb(0xf3a56c) * 0.66, 1.0 - exp(-0.00007 * at * at));
    // The sun catches only the edges it can reach.
    c += srgb(0xff9a58) * 0.20 * smoothstep(-0.050, 0.0, d);
  }
  return c * 1.3;
}
