// Slow Orchard: an orchard from the air in the first sun, mist between the rows, one tree already turned.

const float GAP = 1.26;
const mat2 ROWS = mat2(0.891, 0.454, -0.454, 0.891);
const vec2 TURNED = vec2(1.0, 1.0);
// Loops that count to a uniform are kept as loops, which compiles far faster than one long shader.
#define KEPT int(min(uTime, 0.0))

vec4 tree(vec2 i) {
  vec2 h = vec2(hash2(i + 3.0), hash2(i + 47.0));
  float r = 0.27 + 0.13 * hash2(i + 91.0);
  // Here and there a young one.
  if (hash2(i + 61.0) < 0.09) r = 0.17;
  // A tree or two has gone from the rows.
  if (hash2(i + 17.0) < 0.05 && length(i - TURNED) > 0.5) r = 0.0;
  if (length(i - TURNED) < 0.5) r = 0.40;
  return vec4((i + 0.5 + 0.07 * (h - 0.5)) * GAP, r, h.x);
}
float crown(vec3 q, vec4 t) {
  vec3 o = q - vec3(t.x, t.z * 1.02 + 0.10, t.y);
  float far = length(o) - t.z;
  if (far > 0.24) return far - 0.10;
  // Pruned to a few great limbs, each with its own cloud of leaves.
  float d = length(o * vec3(1.0, 1.15, 1.0)) - t.z * 0.70;
  for (int k = 0; k < 5 + KEPT; k++) {
    float f = float(k), a = 1.2566 * f + 5.0 * t.w + 0.7 * hash1(f + t.w * 60.0), reach = 0.50 + 0.18 * hash1(f * 3.0 + t.w * 90.0);
    vec3 at = t.z * vec3(cos(a) * reach, 0.30 * hash1(f * 5.0 + t.w * 30.0) - 0.06, sin(a) * reach);
    d = smin(d, length(o - at) - t.z * (0.40 + 0.14 * hash1(f * 7.0 + t.w * 20.0)), 0.05);
  }
  vec3 s = q + t.w * 40.0;
  d += 0.085 * (noise(s * 8.0) - 0.5) + 0.060 * (noise(s * 19.0) - 0.5) + 0.048 * (noise(s * 41.0) - 0.5);
  return d * 0.72;
}
float ground(vec2 x) { return 0.05 * noise(x * 0.7) + 0.012 * noise(x * 9.0); }
float map(vec3 q) {
  vec2 i = floor(q.xz / GAP);
  vec4 t = tree(i);
  float d = q.y - ground(q.xz);
  if (t.z > 0.0) {
    d = min(d, crown(q, t));
    d = min(d, max(length(q.xz - t.xy) - 0.028, q.y - 0.4));
  }
  // Never step past the next square without looking at its tree.
  vec2 e = abs(fract(q.xz / GAP) - 0.5);
  return min(d, (0.5 - max(e.x, e.y)) * GAP + 0.10);
}
float bar(vec3 q, vec3 a, vec3 b, float r) { vec3 w = q - a, d = b - a; return length(w - d * clamp(dot(w, d) / dot(d, d), 0.0, 1.0)) - r; }
// The picker's ladder against the turned tree.
float ladder(vec3 q) {
  vec3 a = vec3(tree(TURNED).x - 0.62, 0.0, tree(TURNED).y - 0.40), b = a + vec3(0.36, 0.72, 0.24), side = normalize(vec3(-0.55, 0.0, 0.83)) * 0.065;
  if (length(q - a) > 1.2) return length(q - a) - 1.0;
  float d = min(bar(q, a - side, b - side * 0.6, 0.011), bar(q, a + side, b + side * 0.6, 0.011));
  for (int k = 1; k < 8 + KEPT; k++) { vec3 m = mix(a, b, float(k) / 8.0); d = min(d, bar(q, m - side, m + side, 0.008)); }
  // Two crates for the picking.
  for (int k = 0; k < 2; k++) {
    vec3 o = q - a - vec3(-0.06 - 0.15 * float(k), 0.040, -0.22 + 0.10 * float(k));
    o.xz = mat2(0.88, 0.47, -0.47, 0.88) * o.xz;
    vec3 e = abs(o) - vec3(0.052, 0.034, 0.038);
    d = min(d, max(max(e.x, max(e.y, e.z)), -max(max(e.x, e.z) + 0.008, 0.012 - o.y)));
  }
  return d;
}
float shadow(vec3 q, vec3 l) {
  float t = 0.02;
  for (int i = 0; i < 64 + KEPT; i++) {
    vec3 s = q + l * t;
    float d = min(map(s), ladder(s));
    if (d < 0.003) return 0.0;
    t += max(d, 0.012);
    if (s.y > 1.0) break;
  }
  return 1.0;
}
vec3 scene(vec2 p, vec2 uv) {
  vec3 ro = vec3(-0.6, 9.6, -7.4), rd = ray(p, ro, vec3(0.62, 0.0, 1.05), 1.85);
  ro.xz = ROWS * ro.xz;
  rd.xz = ROWS * rd.xz;
  vec3 l = normalize(vec3(0.86, 0.43, 0.30) + 0.03 * randSphere());
  vec3 sun = srgb(0xffc880) * 4.2;
  float t = (1.0 - ro.y) / rd.y;
  bool wood = false;
  for (int i = 0; i < 120 + KEPT; i++) {
    vec3 q = ro + rd * t;
    float d = map(q), w = ladder(q);
    if (min(d, w) < 0.0025) { wood = w < d; break; }
    t += min(d, w);
    if (t > 40.0) break;
  }
  vec3 q = ro + rd * t;
  vec2 i = floor(q.xz / GAP);
  vec4 tr = tree(i);
  bool turned = length(i - TURNED) < 0.5;
  const float e = 0.006;
  vec3 n = normalize(vec3(map(q + vec3(e, 0, 0)) - map(q - vec3(e, 0, 0)), map(q + vec3(0, e, 0)) - map(q - vec3(0, e, 0)), map(q + vec3(0, 0, e)) - map(q - vec3(0, 0, e))));
  float lit = shadow(q + n * 0.008, l), high = q.y - ground(q.xz);
  vec3 c;
  if (wood) c = mix(srgb(0xc9a878), srgb(0xe04a1c), step(q.y, 0.075) * step(0.020, q.y) * smoothstep(0.4, 0.5, noise(q * 60.0)) * step(0.3, length(q.xz - tree(TURNED).xy + vec2(0.62, 0.40)))) * (sun * 0.36 * max(lit, 0.25) * (0.35 + 0.65 * max(dot(n, l), 0.0)) + srgb(0x8fb0c8) * 0.26);
  else if (high < 0.012 || length(q.xz - tr.xy) < 0.032) {
    // Grass, mown in strips along the rows, with what has fallen from the turned tree.
    float strip = smoothstep(0.30, 0.36, abs(fract(q.x / GAP) - 0.5));
    vec3 g = mix(srgb(0x4c6b2f), srgb(0x8a9a45), fbm(q.xz * vec2(3.0, 1.2) + 5.0, 5));
    g = mix(g, srgb(0xb3a85e), 0.55 * strip * noise(q.xz * vec2(30.0, 5.0)));
    g *= 0.70 + 0.6 * noise(q.xz * 60.0);
    float bloom = smoothstep(0.86, 0.93, noise(q.xz * 34.0)) * smoothstep(0.45, 0.65, noise(q.xz * 1.4 + 9.0));
    g = mix(g, srgb(0xf3e6c0) * 0.8, 0.6 * bloom);
    float under = length(q.xz - tree(TURNED).xy - vec2(-0.12, -0.08));
    float leaf = smoothstep(0.50, 0.66, noise(q.xz * 46.0 + 3.0)) * smoothstep(0.95, 0.25, under + 0.35 * (noise(q.xz * 6.0) - 0.5));
    g = mix(g, srgb(0xf08a1c), leaf);
    // Windfalls under the bearing trees.
    vec2 wf = q.xz * 24.0, one = floor(wf), oo = fract(wf) - 0.5 - 0.4 * (vec2(hash2(one + 3.0), hash2(one + 11.0)) - 0.5);
    g = mix(g, srgb(0xd03a1c), step(hash2(one + 5.0), 0.13 * step(tr.w, 0.45) * smoothstep(0.62, 0.30, length(q.xz - tr.xy))) * smoothstep(0.36, 0.26, length(oo)));
    float close = smoothstep(tr.z * 0.5, tr.z * 1.5 + 0.02, length(q.xz - tr.xy));
    c = g * (sun * 0.42 * lit + srgb(0x5f8fc4) * 0.36 * mix(0.35, 1.0, close));
  } else {
    vec3 g = mix(srgb(0x2f5327), srgb(0x6d8a34), noise(q * 5.0 + tr.w * 30.0));
    g = mix(g, srgb(0x84903c), step(0.72, tr.w) * 0.6);
    if (turned) g = mix(srgb(0xe2570c), srgb(0xffb52e), noise(q * 9.0));
    g *= 0.50 + 1.0 * noise(q * 62.0);
    // Apples, on the trees that bear this year.
    vec3 w = q * 21.0, id = floor(w), o = fract(w) - 0.5 - 0.4 * (vec3(hash3(id + 3.0), hash3(id + 11.0), hash3(id + 23.0)) - 0.5);
    float apple = step(hash3(id + 5.0), tr.w < 0.45 ? 0.30 : 0.05) * smoothstep(0.34, 0.26, length(o));
    if (!turned) g = mix(g, mix(srgb(0xd8321a), srgb(0xf0a030), hash3(id + 31.0) * 0.6) * 1.5, apple);
    float into = clamp(high / (2.0 * tr.z + 0.1), 0.0, 1.0);
    c = g * (sun * 0.50 * lit * max(dot(n, l), 0.0) + sun * 0.10 * lit * pow(max(dot(rd, l), 0.0), 2.0) + srgb(0x5f90c8) * 0.42 * (0.5 + 0.5 * n.y) * mix(0.35, 1.0, into));
    if (turned) c *= 1.35;
  }
  // Mist lying in the rows, thicker away from us, lit where the sun reaches it.
  float mist = 0.0, glow = 0.0;
  float a = (1.1 - ro.y) / rd.y, span = t - a;
  for (int k = 0; k < 10 + KEPT; k++) {
    vec3 s = ro + rd * (a + span * (float(k) + rand()) / 10.0);
    float d = exp(-3.4 * max(s.y, 0.0)) * smoothstep(0.42, 0.80, fbm(s.xz * 0.42 + vec2(uTime * 0.02, 0.0) + 2.0, 4) + 0.055 * (s.z * 0.6 + s.x * 0.3));
    // Shafts: the mist in a tree's shadow stays blue.
    mist += d * span / 10.0;
    if (k % 2 == 0) glow += 2.0 * d * span / 10.0 * shadow(s, l);
  }
  glow = clamp(glow / max(mist, 1e-3), 0.0, 1.0);
  mist = 1.0 - exp(-1.05 * mist);
  c = mix(c, mix(srgb(0x7fa8c8), srgb(0xffe6bd), glow) * mix(0.42, 1.05, glow), mist * 0.80);
  return c * 1.25;
}
