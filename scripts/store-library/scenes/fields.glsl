// Golden Hour: two people hand in hand under a lone oak hung with lights, a field of seeding grass, the sun going down behind them.
// x runs to the right of the picture, z away from it, in meters.

const float TREE = 21.0, BIG = 1.42;
const int ROWS = 66;
float treeX() { return mix(3.7, 0.35, uPoster); }
vec3 sunDir() { float az = (treeX() - 2.62) / TREE, el = mix(0.066, 0.066, uPoster); return normalize(vec3(tan(az), tan(el), 1.0)); }

float ground(vec2 x) { return 0.85 * smoothstep(5.0, 21.0, x.y) - 2.4 * smoothstep(23.0, 60.0, x.y) + 0.35 * (noise(x * 0.09 + 5.0) - 0.5) * smoothstep(1.0, 9.0, x.y); }
float meadow(vec2 x) { return 0.40 + 0.34 * noise(x * vec2(0.55, 0.35) + 11.0); }
/** The wind, as a lean of the grass at x. */
float wind(vec2 x) { return 0.026 * sin(uTime * 0.7 + x.x * 0.8 + x.y * 0.5) + 0.010 * sin(uTime * 1.3 + x.x * 2.3); }

vec3 sky(vec3 rd) {
  vec3 l = sunDir();
  float y = max(rd.y, 0.0), mu = max(dot(rd, l), 0.0);
  vec3 c = mix(srgb(0xffc870), srgb(0xf4a066), smoothstep(0.0, 0.14, y));
  c = mix(c, srgb(0xd8908c), smoothstep(0.08, 0.27, y));
  c = mix(c, srgb(0x5f7cb0), smoothstep(0.16, 0.56, y)) * 0.72;
  // High broken cloud, lit from underneath: combed streaks, and a shoal of small ones across them.
  vec2 q = rd.xz / (y + 0.11) + vec2(uTime * 0.006, 0.0);
  q += 0.5 * vec2(fbm(q * 0.7 + 4.0, 3), fbm(q * 0.7 + 9.0, 3));
  vec2 m = q * vec2(0.42, 1.15) + vec2(0.3, 5.2), tow = l.xz * vec2(0.42, 0.30);
  float a = fbm(m, 7), b = fbm(m - tow, 6);
  float shoal = smoothstep(0.35, 0.75, noise(q * vec2(2.6, 5.5))) * smoothstep(0.42, 0.62, noise(q * 0.45 + 20.0));
  float d = smoothstep(0.47, 0.72, a + 0.10 * shoal);
  vec3 lit = mix(srgb(0x8c5f80), srgb(0xffc07c) * 1.45, clamp(0.42 + 3.4 * (a - b), 0.0, 1.0));
  c = mix(c, lit, d * 0.88 * smoothstep(0.02, 0.12, y));
  c += srgb(0xffb050) * (0.30 * pow(mu, 9.0) + 0.55 * pow(mu, 90.0)) + srgb(0xffd890) * 0.7 * pow(mu, 900.0);
  c += srgb(0xffbe5c) * 3.6 * smoothstep(0.0425, 0.0408, acos(min(mu, 1.0)));
  return c;
}
/** Hills behind the field, paler the further off they are. */
vec3 hills(vec3 rd) {
  vec3 c = sky(rd);
  float a = rd.x / rd.z, e = rd.y / rd.z;
  float mu = max(dot(rd, sunDir()), 0.0);
  for (int i = 3; i >= 0; i--) {
    float n = float(i), far = 140.0 * pow(2.3, n), x = a * far;
    float h = (0.012 + 0.016 * n) * far * (0.35 + 1.1 * fbm(vec2(x * 0.9 / far * 3.2 + n * 9.1, n), 4)) - 2.0;
    // Woods and hedges along the ridge.
    h += (2.0 + 1.6 * n) * smoothstep(0.42, 0.62, noise(vec2(x * 0.02 / (1.0 + 0.4 * n), n * 5.0))) * (0.55 + 0.9 * fbm(vec2(x * 0.30 / (1.0 + n), n), 4));
    float y = e * far;
    if (y < h) {
      vec3 near = mix(srgb(0x4a3a1c), srgb(0x8a6a30), smoothstep(-12.0, h, y) * 0.6);
      vec3 air = mix(srgb(0xd9a070), srgb(0xffc983), pow(mu, 12.0)) * 0.8;
      c = mix(near * 0.55, air, 1.0 - exp(-0.55 - 0.62 * n)) + srgb(0xffb050) * 0.45 * pow(mu, 60.0);
    }
  }
  return c;
}

float seg(vec2 p, vec2 a, vec2 b, float r0, float r1) { vec2 ab = b - a; float h = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0); return length(p - a - ab * h) - mix(r0, r1, h); }

// The oak grows from its numbers: limbs off the trunk, boughs off the limbs, sprays of leaves along the boughs.
const int LIMBS = 13, BOUGHS = 6, SPRAYS = 6;
int none() { return int(min(uTime, 0.0)); }  // Always 0: it keeps the compiler from unrolling the loops.
const vec3 FORK = vec3(0.04, 1.75, 0.0);
const vec4 TRUNK[6] = vec4[6](vec4(-0.16, -0.8, 0.0, 0.62), vec4(-0.06, 0.10, 0.0, 0.40), vec4(0.05, 0.75, 0.0, 0.30), vec4(-0.02, 1.35, 0.0, 0.29), vec4(0.02, 1.8, 0.0, 0.26), vec4(0.04, 2.25, 0.0, 0.20));
vec3 bez(vec3 a, vec3 b, vec3 c, float u) { return mix(mix(a, b, u), mix(b, c, u), u); }
void limb(float n, out vec3 a, out vec3 b, out vec3 c) {
  float v = n / float(LIMBS - 1), az = n * 2.39996 + 2.7, h = hash1(n * 3.7 + 1.0);
  float el = mix(0.22, 1.25, pow(v, 1.15)) + 0.16 * (h - 0.5), len = mix(4.6, 3.3, v) * (0.90 + 0.20 * hash1(n * 7.1 + 2.0));
  vec3 o = vec3(cos(az), 0.0, 0.85 * sin(az));
  a = FORK + vec3(0.0, 0.75 * v - 0.25, 0.0);
  b = a + 0.45 * len * (o * cos(el + 0.42) + vec3(0.0, sin(el + 0.42), 0.0));
  c = a + len * (o * cos(el) + vec3(0.0, sin(el), 0.0));
}
void bough(float n, float j, vec3 a, vec3 b, vec3 c, out vec3 s, out vec3 e) {
  float h = hash2(vec2(n, j) + 3.0), g = hash2(vec2(j, n) + 11.0), u = min(0.30 + 0.70 * (j + 0.4 * h) / float(BOUGHS - 1), 1.0);
  s = bez(a, b, c, u);
  vec3 t = normalize(mix(b - a, c - b, u)), side = normalize(cross(t, vec3(0.0, 1.0, 0.0))) * (mod(j, 2.0) < 0.5 ? 1.0 : -1.0);
  if (j > float(BOUGHS) - 1.5) side *= 0.2;
  e = s + normalize(t * 0.65 + side * 0.95 + vec3(0.0, 0.05 + 0.65 * g, 0.0)) * (1.95 - 0.85 * u) * (0.75 + 0.5 * h);
}
/** One spray: where, and how wide. */
vec4 spray(float n, float j, float k, vec3 s, vec3 e) {
  vec3 i = vec3(n, j, k);
  float w = 0.36 + 0.72 * (k + 0.5) / float(SPRAYS);
  vec3 o = vec3(hash3(i + 0.5), hash3(i + 5.5), hash3(i + 9.5)) - 0.5;
  return vec4(mix(s, e, w) + o * vec3(0.95, 0.60, 0.95), 0.34 + 0.26 * hash3(i + 14.5));
}

/** Where a ray passes nearest to a branch: how far along the ray, how far off its axis, how far up the branch. */
vec3 pass(vec3 ro, vec3 rd, vec3 a, vec3 b) {
  vec3 d = b - a, r = ro - a;
  float e = dot(d, d), f = dot(d, r), c = dot(rd, r), g = dot(rd, d);
  float u = clamp((g * (g * f - c * e) / max(e - g * g, 1e-4) + f) / e, 0.0, 1.0), s = g * u - c;
  return vec3(s, length(ro + rd * s - a - d * u), u);
}
struct Hit { float t; vec3 n; float leaf, tone; };
void wood(vec3 ro, vec3 rd, vec3 a, vec3 b, float r0, float r1, inout Hit h) {
  vec3 p = pass(ro, rd, a, b);
  float r = mix(r0, r1, p.z);
  if (p.y > r * 1.2 || p.x > h.t) return;
  vec3 at = mix(a, b, p.z), o = ro + rd * p.x - at;
  // Old wood is never straight: knots and hollows, each side its own.
  r *= 0.84 + 0.34 * noise(vec2((at.y + at.x) * 2.7, dot(o, vec3(b.y - a.y, a.x - b.x, 0.0)) > 0.0 ? 3.0 : 41.0));
  if (p.y > r) return;
  o /= r;
  float s = sqrt(max(1.0 - dot(o, o), 0.0));
  h = Hit(p.x - r * s, o - rd * s, 0.0, 0.7 + 0.6 * noise(vec2(atan(o.x, s) * 5.0, p.z * 9.0 * length(b - a))));
}
float off(vec3 ro, vec3 rd, vec3 c) { vec3 o = c - ro; return length(o - rd * dot(o, rd)); }

/** How much of the crown lies between q and the sun, and between q and the open sky. */
vec2 veil(vec3 q, vec3 l, vec3 up) {
  vec2 sum = vec2(0.0);
  for (int i = 0; i < LIMBS + none(); i++) {
    float n = float(i);
    vec3 a, b, c, s, e;
    limb(n, a, b, c);
    vec3 mid = mix(a, c, 0.7);
    if (min(off(q, l, mid), off(q, up, mid)) > 3.3) continue;
    for (int j = 0; j < BOUGHS + none(); j++) {
      bough(n, float(j), a, b, c, s, e);
      mid = mix(s, e, 0.6);
      if (min(off(q, l, mid), off(q, up, mid)) > 1.7) continue;
      for (int k = 0; k < SPRAYS + none(); k++) {
        vec4 w = spray(n, float(j), float(k), s, e);
        vec3 o = w.xyz - q;
        vec2 along = vec2(dot(o, l), dot(o, up)), d2 = dot(o, o) - along * along;
        sum += exp(-1.7 * d2 / (w.w * w.w)) * smoothstep(-w.w, w.w, along) * w.w;
      }
    }
  }
  return sum;
}

/** The oak: dark towards us, gold where the sun comes through its edges. */
vec4 oak(vec3 ro, vec3 rd, out float at) {
  at = 1e9;
  if (off(ro, rd, vec3(0.0, 4.2, 0.0)) > 6.4) return vec4(0.0);
  Hit h = Hit(1e9, vec3(0.0), 0.0, 1.0);
  // The trunk is a limb of its own, the first one; each limb is five lengths of wood.
  for (int i = -1; i < LIMBS + none(); i++) {
    float n = float(i);
    vec3 a = TRUNK[0].xyz, b, c, s, e;
    if (i >= 0) {
      limb(n, a, b, c);
      if (off(ro, rd, mix(a, c, 0.6)) > 4.1) continue;
    }
    vec3 last = a;
    for (int j = 1; j < 6 + none(); j++) {
      vec3 x = i < 0 ? TRUNK[j].xyz : bez(a, b, c, float(j) / 5.0) + 0.10 * (vec3(hash2(vec2(n, j)), hash2(vec2(j, n)), 0.5) - 0.5) * step(float(j), 4.5);
      wood(ro, rd, last, x, i < 0 ? TRUNK[j - 1].w : 0.215 - 0.037 * float(j - 1), i < 0 ? TRUNK[j].w : 0.215 - 0.037 * float(j), h);
      last = x;
    }
    if (i < 0) continue;
    for (int j = 0; j < BOUGHS + none(); j++) {
      bough(n, float(j), a, b, c, s, e);
      if (off(ro, rd, mix(s, e, 0.6)) > 1.9) continue;
      wood(ro, rd, s, e, 0.055, 0.012, h);
      float thick = 0.62 + 0.5 * hash2(vec2(n, j) + 23.0);
      for (int k = 0; k < SPRAYS + none(); k++) {
        vec4 w = spray(n, float(j), float(k), s, e);
        vec3 o = w.xyz - ro;
        float along = dot(o, rd);
        vec3 near = rd * along - o;
        if (length(near * vec3(1.0, 1.45, 1.0)) > w.w || along - w.w > h.t) continue;
        // Leaves, in a few layers through the spray.
        for (int m = 0; m < 4 + none(); m++) {
          float t = along + w.w * (float(m) - 1.5) * 0.42;
          if (t > h.t) break;
          vec3 q = (ro + rd * t - w.xyz) / w.w;
          float full = 1.0 - dot(q * vec3(1.0, 1.45, 1.0), q * vec3(1.0, 1.45, 1.0));
          if (full < 0.0) continue;
          float key = n * 61.0 + float(j) * 13.0 + float(k) * 3.7 + float(m) * 29.0, turn = key * 1.3;
          vec2 g = mat2(cos(turn), -sin(turn), sin(turn), cos(turn)) * q.xy * w.w / 0.076 + key, id = floor(g), f = fract(g) - 0.5;
          float r = hash2(id + key);
          if (r > (0.10 + 0.72 * full) * thick) continue;
          float r2 = hash2(id + key + 7.0), spin = r2 * 6.2831853;
          f -= (vec2(hash2(id + 5.0 + key), hash2(id + 8.0 + key)) - 0.5) * 0.5;
          f = mat2(cos(spin), -sin(spin), sin(spin), cos(spin)) * f;
          if (length(f * vec2(1.0, 1.5 + 1.6 * r)) > 0.50) continue;
          h = Hit(t, normalize(vec3(sin(spin), 0.9, cos(spin * 1.7) - 0.4)), 1.0, r2);
          break;
        }
      }
    }
  }
  if (h.t > 1e8) return vec4(0.0);
  at = h.t;
  vec3 q = ro + rd * h.t, l = sunDir();
  vec2 v = veil(q, l, normalize(vec3(-0.1, 1.0, -0.55)));
  float sun = exp(-2.6 * v.x), open = exp(-0.75 * v.y);
  vec3 dome = mix(srgb(0x8a6a58), srgb(0x8f86a8), 0.5 + 0.5 * h.n.y) * (0.10 + 0.55 * open);
  if (h.leaf < 0.5) return vec4(srgb(0x4a3424) * h.tone * dome * 0.55 + srgb(0xffb04c) * 2.2 * max(dot(h.n, l), 0.0) * sun, 1.0);
  vec3 leaf = mix(srgb(0x4c5220), srgb(0x7a6a28), h.tone);
  return vec4(leaf * dome * 1.15 + mix(srgb(0xffa01e), srgb(0xe8c23a), h.tone) * 1.7 * sun * (0.45 + 0.55 * h.tone), 1.0);
}

/** Two people in front of the sun, hand in hand: she has her camera on her hip, he hides flowers behind his back. */
float couple(vec2 p) {
  if (p.y > 2.2 || abs(p.x) > 2.0) return 1.0;
  // Her: hair up, a summer dress the wind has hold of.
  vec2 a = p - vec2(-0.50, 0.0);
  float d = seg(a, vec2(0.03, 0.80), vec2(0.05, 0.0), 0.070, 0.035);
  d = min(d, seg(a, vec2(-0.05, 0.80), vec2(-0.10, 0.0), 0.070, 0.035));
  float dress = seg(a, vec2(0.0, 1.29), vec2(0.0, 1.06), 0.112, 0.086);
  dress = smin(dress, seg(a, vec2(0.0, 1.02), vec2(-0.05, 0.62), 0.092, 0.225), 0.07);
  dress = smin(dress, seg(a, vec2(-0.10, 0.68), vec2(-0.34, 0.60 + 0.012 * sin(uTime * 1.4)), 0.13, 0.030), 0.08);
  d = min(d, dress);
  d = smin(d, seg(a, vec2(0.0, 1.36), vec2(0.018, 1.46), 0.050, 0.045), 0.05);
  d = min(d, length((a - vec2(0.035, 1.545)) * vec2(1.10, 0.90)) - 0.098);
  d = smin(d, seg(a, vec2(0.110, 1.535), vec2(0.136, 1.522), 0.016, 0.006), 0.02);
  d = smin(d, length(a - vec2(-0.030, 1.585)) - 0.088, 0.03);
  d = min(d, length(a - vec2(-0.112, 1.655)) - 0.056);
  d = min(d, seg(a, vec2(0.03, 1.32), vec2(0.18, 1.05), 0.046, 0.036));
  d = min(d, seg(a, vec2(0.18, 1.05), vec2(0.39, 1.00), 0.035, 0.026));
  vec2 b = abs(a - vec2(-0.20, 0.98)) - vec2(0.074, 0.050);
  d = min(d, max(b.x, b.y));
  d = min(d, seg(a, vec2(-0.19, 1.02), vec2(-0.02, 1.36), 0.009, 0.009));
  // Him: a jacket, and the other hand behind him.
  vec2 m = p - vec2(0.34, 0.0);
  d = min(d, seg(m, vec2(-0.03, 0.92), vec2(-0.06, 0.0), 0.092, 0.055));
  d = min(d, seg(m, vec2(0.05, 0.92), vec2(0.11, 0.0), 0.092, 0.055));
  float coat = seg(m, vec2(-0.03, 1.40), vec2(0.05, 1.40), 0.125, 0.125);
  coat = smin(coat, seg(m, vec2(0.01, 1.36), vec2(0.015, 1.10), 0.155, 0.128), 0.05);
  coat = smin(coat, seg(m, vec2(0.015, 1.10), vec2(0.035, 0.84), 0.128, 0.150), 0.05);
  d = min(d, coat);
  d = smin(d, seg(m, vec2(0.0, 1.50), vec2(-0.012, 1.58), 0.062, 0.058), 0.04);
  d = min(d, length((m - vec2(-0.026, 1.675)) * vec2(1.10, 0.88)) - 0.104);
  d = smin(d, seg(m, vec2(-0.112, 1.665), vec2(-0.142, 1.650), 0.018, 0.007), 0.02);
  d = smin(d, seg(m, vec2(-0.040, 1.745), vec2(0.040, 1.710), 0.064, 0.066), 0.02);
  d = min(d, seg(m, vec2(-0.05, 1.42), vec2(-0.20, 1.15), 0.064, 0.048));
  d = min(d, seg(m, vec2(-0.20, 1.15), vec2(-0.45, 1.00), 0.044, 0.028));
  d = min(d, seg(m, vec2(0.09, 1.42), vec2(0.250, 1.16), 0.062, 0.048));
  d = min(d, seg(m, vec2(0.250, 1.16), vec2(0.150, 1.00), 0.044, 0.032));
  // The flowers, heads up.
  d = min(d, seg(m, vec2(0.18, 0.92), vec2(0.30, 1.12), 0.016, 0.030));
  for (float i = 0.0; i < 9.0; i++) d = min(d, length(m - vec2(0.350, 1.215) - 0.100 * sqrt((i + 0.5) / 9.0) * vec2(cos(i * 2.4), sin(i * 2.4))) - 0.034);
  return d;
}

// What the light through the field does to a leaf of grass.
vec3 strawlight(float under, float mu, float h) {
  vec3 c = mix(srgb(0xffb23a), srgb(0xe87a20), h);
  float t = exp(-7.0 * under);
  return c * t * (0.06 + 1.05 * pow(mu, 14.0)) + mix(srgb(0x4a4a22), srgb(0x6a4a28), h) * 0.16 * (0.35 + 0.65 * exp(-4.0 * under));
}

/** The grass of one row, at q: across, and up from the ground. Alpha is whether the ray stops here. */
vec4 row(vec2 q, float z, float k, float mu) {
  // The trunk's long shadow, down the field towards us.
  if (z < TREE) { vec3 l = sunDir(); float x = q.x + (TREE - z) * l.x / l.z - treeX(); mu *= 1.0 - 0.14 * exp(-pow(abs(x) / 0.5, 4.0)); }
  float top = meadow(vec2(q.x, z));
  if (q.y > top * 2.6) return vec4(0.0);
  if (q.y < 0.0) return vec4(srgb(0x2a1a0c) * 0.05, 1.0);
  float big = max(1.0, z / 7.0);
  float lean = (hash1(k * 1.31) - 0.5) * 0.5 + wind(vec2(q.x, z)) * 2.0;
  // Blades.
  float w = 0.020 * big, u0 = q.y / top;
  if (u0 < 1.25) {
    float x = q.x - lean * 0.5 * u0 * u0 * top;
    float id = floor(x / w);
    for (float i = -1.0; i < 2.0; i++) {
      vec2 n = vec2(id + i, k);
      float h = hash2(n), g = hash2(n + 37.0), H = top * (0.55 + 0.7 * g), u = q.y / H;
      if (u > 1.0) continue;
      float at = (id + i + 0.2 + 0.6 * h) * w + (hash2(n + 71.0) - 0.5) * 2.0 * w * u * u;
      if (abs(x - at) < 0.0030 * big * (1.0 - u * u * u)) return vec4(strawlight(max(top * 1.08 - q.y, 0.0), mu, g) * (0.18 + 1.5 * h * h), 1.0);
    }
  }
  // Stalks and their seed heads, none of the tall ones in front of the tree.
  float ws = 0.085 * sqrt(big);
  float x = q.x - lean * 0.55 * pow(q.y, 2.0);
  float id = floor(x / ws);
  for (float i = -1.0; i < 2.0; i++) {
    vec2 n = vec2(id + i, k + 200.0);
    float h = hash2(n), g = hash2(n + 19.0);
    float clear = smoothstep(0.17, 0.21, abs((id + i) * ws / z - treeX() / TREE - 0.015));
    float H = top * (1.12 + 0.45 * g * g + 0.95 * pow(g, 14.0) * clear);
    float bend = (hash2(n + 53.0) - 0.5) * 0.6;
    float at = (id + i + 0.25 + 0.5 * h) * ws;
    float u = q.y / H;
    float c = at + bend * 0.10 * u * u * u;
    float L = 0.085 + 0.05 * h, a = (q.y - (H - L)) / L, b = x - c;
    if (a < 0.0) { if (abs(b) < 0.0017 * big) return vec4(strawlight(max(top - q.y, 0.0), mu, h) * 0.8, 1.0); continue; }
    if (a > 1.9) continue;
    // The ear: grains against the light, and awns that catch it.
    float r = 0.0074 * big * sqrt(max(4.0 * (a + 0.03) * (1.03 - a), 0.0)) * (0.82 + 0.25 * abs(sin(a * 34.0 + (b > 0.0 ? 1.57 : 0.0))));
    vec3 sun = mix(srgb(0xffc258), srgb(0xff9834), h) * (0.10 + 1.8 * pow(mu, 14.0)) * (0.35 + 1.35 * hash2(n + 83.0));
    if (a < 1.0 && abs(b) < r) { float th = sqrt(1.0 - b * b / (r * r)); return vec4(sun * (0.12 + 1.0 * exp(-1.9 * th)), 1.0); }
    float out1 = abs(b) - max(r, 0.0), s = a * L - abs(b) * 3.4;
    float hair = smoothstep(0.55, 0.95, abs(sin(s * 620.0 + h * 9.0)));
    if (s > -0.004 && s < L && out1 < 0.018 * big && rand() < 0.42 * hair * exp(-out1 * 130.0 / big) * smoothstep(L * 1.9, L * 0.7, a * L)) return vec4(sun * 1.3, 1.0);
  }
  return vec4(0.0);
}

// The strings of lights, from the tree to a pole on either side, and jars that hang from the boughs.
const vec3 POLES[2] = vec3[2](vec3(-8.9, 3.3, -1.4), vec3(8.7, 3.2, -1.4));
vec3 stringAt(int s, float u) {
  vec3 l = vec3(-3.6, 3.95, -1.6), r = vec3(2.9, 4.75, -1.6);
  vec3 p = s == 0 ? mix(l, POLES[0], u) : mix(r, POLES[1], u);
  p.y -= 3.8 * u * (1.0 - u);
  return p;
}
/** A jar: where it hangs, and how long its cord is. */
vec4 jar(float i) {
  float x = mix(-5.0, 3.3, (i + 0.25 + 0.5 * hash1(i * 5.3)) / 13.0);
  float cord = 0.45 + 1.0 * hash1(i * 2.7 + 1.0), top = 4.15 - 0.018 * x * x + 0.5 * exp(-x * x);
  return vec4(x + 0.03 * sin(uTime * 0.7 + i), top - cord, -2.6 + 3.0 * hash1(i * 8.1 + 3.0), cord);
}

vec3 shot(vec2 p, vec2 a) {
  vec3 L = sunDir();
  // A fast lens, focused halfway to the tree.
  const float FOCUS = 4.6, APERTURE = 0.0082;
  float ZOOM = mix(1.5, 1.23, uPoster);
  vec3 eye = vec3(0.0, 1.22, 0.0), ro = eye;
  vec3 to = mix(vec3(0.3, 3.5, 21.0), vec3(0.0, 6.35, 21.0), uPoster);
  vec3 dir = ray(vec2(-p.x, p.y), ro, to, ZOOM);
  vec3 at = ro + dir * FOCUS / dir.z;
  ro += APERTURE * sqrt(a.x) * vec3(cos(6.2831853 * a.y), sin(6.2831853 * a.y), 0.0);
  vec3 rd = normalize(at - ro);
  float mu = max(dot(rd, L), 0.0), stop = 1e4;
  vec4 c = vec4(0.0);
  vec3 root = vec3(treeX(), ground(vec2(treeX(), TREE)), TREE);
  for (int i = 0; i < ROWS; i++) {
    float z = 1.15 * pow(56.0, float(i) / float(ROWS));
    vec3 q = ro + rd * ((z - ro.z) / rd.z);
    if (q.y > 2.4 && z < TREE - 5.5) continue;
    // The tree stands between two rows, the two of them just in front of it.
    if (z > TREE && c.a == 0.0 && z < TREE * 1.08) {
      vec2 w = (ro + rd * ((TREE - 1.4 - ro.z) / rd.z)).xy - root.xy;
      float d = couple(w - vec2(-2.42, 0.0));
      if (d < 0.0) { c = vec4(srgb(0x1c120e) * 0.30 + srgb(0xffa040) * 0.5 * smoothstep(-0.022, 0.0, d) * pow(mu, 12.0), 1.0); stop = TREE - 1.4; break; }
      for (int j = 0; j < 2; j++) d = min(d, seg(w, vec2(POLES[j].x, -0.5), POLES[j].xy + vec2(0.0, 0.1), 0.06, 0.045));
      if (d < 0.0) { c = vec4(srgb(0x20140e) * 0.35, 1.0); stop = TREE; break; }
      float t;
      c = oak((ro - root) / BIG, rd, t);
      if (c.a > 0.0) { stop = ro.z + rd.z * t * BIG; break; }
    }
    if (c.a > 0.0) break;
    c = row(vec2(q.x, q.y - ground(vec2(q.x, z))), z, float(i), mu);
    if (c.a > 0.0) { c.rgb = mix(c.rgb * mix(0.5, 1.0, smoothstep(1.2, 4.5, z)), srgb(0xffc070) * 0.7, 1.0 - exp(-0.010 * z)); stop = z; break; }
  }
  vec3 o = c.a > 0.0 ? c.rgb : hills(rd);
  // The lights, each a soft disc as wide as the lens makes it, on their cords.
  float px = 1.6 * ZOOM;
  vec3 f = normalize(to - eye), r = normalize(cross(f, vec3(0, 1, 0))), up = cross(r, f);
  if (stop > TREE - 3.6) for (int s = 0; s < 35; s++) {
    bool swag = s < 22;
    float n = float(s), u = (mod(n, 11.0) + 0.5) / 11.0;
    vec4 j = swag ? vec4(stringAt(s / 11, u), 0.0) : jar(n - 22.0);
    vec3 b = j.xyz + root - eye;
    float far = dot(b, f), per = px / far;
    vec2 to2 = p - vec2(-dot(b, r), dot(b, up)) * per;
    float coc = APERTURE * abs(1.0 / FOCUS - 1.0 / far) * px, warm = 0.65 + 0.7 * hash1(n * 3.3);
    float cord;
    if (swag) {
      // The wire, straight from halfway to one neighbor to halfway to the other.
      vec3 e = 0.5 * (stringAt(s / 11, u + 0.045) - stringAt(s / 11, u - 0.045));
      vec2 t = vec2(-dot(e, r), dot(e, up));
      cord = seg(to2 / per - vec2(0.0, 0.08), -t, t, 0.0, 0.0);
    } else cord = seg(to2 / per, vec2(0.0, 0.10), vec2(0.0, j.w), 0.0, 0.0);
    o = mix(o, srgb(0x2a1c12) * 0.4, 0.75 * smoothstep(0.011 + coc / per * 0.5, 0.006, cord));
    float size = (swag ? 0.055 : 0.075) * per, d = length(to2 * (swag ? vec2(1.0) : vec2(1.0, 0.78)));
    o += srgb(0xffa040) * warm * (7.0 * smoothstep(size + coc, max(size - coc, 0.0), d) + 0.045 * smoothstep(12.0, 0.0, d / size) + 0.30 * size * size / (d * d + size * size));
  }
  // Pollen and gnats adrift in the light, close and out of focus.
  for (float i = 0.0; i < 80.0; i++) {
    vec3 m = vec3(hash1(i * 1.7), hash1(i * 2.9 + 4.0), hash1(i * 4.3 + 8.0));
    float far = mix(1.6, 16.0, m.z);
    vec3 b = vec3((m.x - 0.42) * 2.6 * far + 0.15 * sin(uTime * 0.3 + i), 0.95 + (m.y - 0.25) * 0.42 * far + 0.08 * sin(uTime * 0.41 + i * 2.0), far) - eye;
    float dz = dot(b, f);
    vec2 at2 = vec2(-dot(b, r), dot(b, up)) / dz * px;
    float size = 0.0022 / dz * px, coc = APERTURE * abs(1.0 / FOCUS - 1.0 / dz) * px + size;
    float d = length(p - at2);
    if (far < stop) o += srgb(0xffc060) * 14.0 * pow(mu, 16.0) * smoothstep(coc, coc * 0.8, d) * min(size * size / (coc * coc), 1.0) * (0.3 + 2.5 * m.x * m.x);
  }
  // Glare off the lens.
  return o + srgb(0xffa64a) * (0.07 * pow(mu, 14.0) + 0.10 * pow(mu, 120.0));
}

float weave(vec2 x) { return fract(52.9829189 * fract(dot(x, vec2(0.06711056, 0.00583715)))); }
vec3 scene(vec2 p, vec2 uv) {
  // Points on the lens spread evenly over the samples, several to each, so the soft edges come out clean.
  vec2 from = vec2(weave(gl_FragCoord.xy), weave(gl_FragCoord.yx + 31.7));
  vec3 c = vec3(0.0);
  int n = 6 + int(min(uTime, 0.0));
  for (int i = 0; i < n; i++) c += shot(p + (rand2() - 0.5) / uRes.y, fract(from + (uSample * 6.0 + float(i)) * vec2(0.7548777, 0.5698403)));
  return c / float(n);
}
