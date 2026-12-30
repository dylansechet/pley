// Wildflower: a cosmos in a spring meadow and the goat that has its eye on it, a bumblebee, a glasshouse far behind.
// x runs to the right of the picture, z away from it, in meters.

const int ROWS = 78;
const float ZOOM = 1.2;
int none() { return int(min(uTime, 0.0)); }  // Always 0: it keeps the compiler from unrolling the loops.
const vec3 SUN = vec3(0.46, 0.50, 0.73);
vec3 EYE = vec3(0.0, 0.34, 0.0);
vec3 hero() { return mix(vec3(0.112, 0.432, 0.45), vec3(-0.022, 0.462, 0.47), uPoster); }

float ground(vec2 x) { return 0.75 * smoothstep(1.2, 15.0, x.y) + 0.10 * (noise(x * 0.35 + 5.0) - 0.5) * smoothstep(0.8, 3.0, x.y); }
float wind(vec2 x) { return 0.030 * sin(uTime * 1.1 + x.x * 3.0 + x.y * 1.5) + 0.014 * sin(uTime * 2.3 + x.x * 7.0); }

vec3 sky(vec3 rd) {
  vec3 l = normalize(SUN);
  float y = max(rd.y, 0.0), mu = max(dot(rd, l), 0.0);
  vec3 c = mix(srgb(0xd4ecec), srgb(0x74b8e2), smoothstep(0.02, 0.30, y));
  c = mix(c, srgb(0x2f7cc4), smoothstep(0.20, 0.75, y)) * 0.74;
  // Fair-weather cloud: heaped up, bright towards the sun, blue underneath.
  vec2 q = vec2(rd.x / rd.z * 1.9, y * 4.4 - 0.5 * y * y) + vec2(uTime * 0.004 + 60.4, 14.2);
  vec2 tow = vec2(0.10, 0.16);
  float a = 0.0, b = 0.0, amp = 0.5;
  vec2 u = q, v = q + tow;
  for (int i = 0; i < 6 + none(); i++) {
    a += amp * (i < 2 ? noise(u) : 1.0 - abs(2.0 * noise(u) - 1.0));
    b += amp * (i < 2 ? noise(v) : 1.0 - abs(2.0 * noise(v) - 1.0));
    u = TURN * u * 2.03; v = TURN * v * 2.03; amp *= 0.5;
  }
  float thin = 0.10 * smoothstep(0.0, 0.6, y) + 0.17 * smoothstep(0.30, 1.05, rd.x / rd.z);
  vec3 cloud = mix(srgb(0x8fa9c8), vec3(1.0, 0.95, 0.86) * 1.6, clamp(0.40 + 3.6 * (a - b), 0.0, 1.0));
  c = mix(c, cloud, smoothstep(0.50, 0.63, a - thin) * 0.95);
  return mix(c, vec3(1.0, 0.93, 0.78) * 2.6, 0.07 * pow(mu, 12.0) + 0.75 * pow(mu, 70.0));
}

float seg(vec2 p, vec2 a, vec2 b, float r0, float r1) { vec2 ab = b - a; float h = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0); return length(p - a - ab * h) - mix(r0, r1, h); }

float limb(vec3 p, vec3 a, vec3 b, float r0, float r1) { vec3 ab = b - a; float h = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0); return length(p - a - ab * h) - mix(r0, r1, h); }
/** The goat, its head at the left; what is 0 for the coat, 1 for horn, 2 for an eye or the nose, 3 for an ear. */
float goat(vec3 p, out float what) {
  what = 0.0;
  float d = smin(limb(p, vec3(-0.17, 0.60, 0.0), vec3(0.36, 0.58, 0.0), 0.175, 0.195), length((p - vec3(0.10, 0.50, 0.0)) * vec3(0.6, 1.0, 1.0)) - 0.185, 0.08);
  d = smin(d, limb(p, vec3(-0.24, 0.68, 0.0), vec3(-0.42, 0.93, 0.0), 0.150, 0.088), 0.10);
  // The head, turned to us a little: a long face, a blunt muzzle, a beard.
  vec3 h = p - vec3(-0.45, 1.00, 0.0);
  h.xz = mat2(0.90, -0.43, 0.43, 0.90) * h.xz;
  vec3 m = vec3(h.xy, abs(h.z));
  float head = smin(length(h * vec3(0.88, 1.0, 1.05)) - 0.088, limb(h, vec3(-0.06, -0.025, 0.0), vec3(-0.215, -0.110, 0.0), 0.068, 0.046), 0.05);
  head = smin(head, limb(h, vec3(-0.04, -0.07, 0.0), vec3(-0.20, -0.145, 0.0), 0.045, 0.030), 0.03);
  d = smin(d, head, 0.05);
  float beard = limb(h, vec3(-0.165, -0.165, 0.0), vec3(-0.135, -0.29, 0.0), 0.034, 0.008);
  d = smin(d, beard, 0.02);
  for (float x = -0.18; x < 0.5; x += 0.52) d = smin(d, min(limb(p, vec3(x, 0.45, 0.09), vec3(x, 0.0, 0.09), 0.060, 0.030), limb(p, vec3(x + 0.03, 0.45, -0.09), vec3(x + 0.05, 0.0, -0.09), 0.060, 0.030)), 0.05);
  d = smin(d, limb(p, vec3(0.50, 0.70, 0.0), vec3(0.60, 0.86, 0.0), 0.045, 0.020), 0.04);
  // Ears held out to the sides, and ringed horns that sweep back.
  vec3 e = m - vec3(0.045, 0.012 - 0.35 * (m.z - 0.07), 0.155);
  float ear = (length(e / vec3(0.018, 0.040, 0.092)) - 1.0) * 0.018;
  if (ear < d) { d = ear; what = 3.0; }
  float horn = min(min(limb(m, vec3(0.005, 0.065, 0.034), vec3(0.028, 0.150, 0.044), 0.025, 0.021), limb(m, vec3(0.028, 0.150, 0.044), vec3(0.075, 0.220, 0.058), 0.021, 0.016)),
    min(limb(m, vec3(0.075, 0.220, 0.058), vec3(0.140, 0.262, 0.076), 0.016, 0.011), limb(m, vec3(0.140, 0.262, 0.076), vec3(0.205, 0.268, 0.092), 0.011, 0.004)));
  if (horn < d) { d = horn; what = 1.0; }
  float eye = min(length(m - vec3(-0.064, 0.016, 0.068)) - 0.026, length((m - vec3(-0.262, -0.105, 0.014)) * vec3(1.0, 1.3, 0.8)) - 0.012);
  if (eye < d) { d = eye; what = 2.0; }
  return d;
}
vec4 goatAt(vec3 ro, vec3 rd, vec3 at) {
  float turn = mix(0.42, 0.62, uPoster);
  mat2 m = mat2(cos(turn), -sin(turn), sin(turn), cos(turn));
  vec3 o = ro - at, l = normalize(SUN), d = rd;
  o.xz = m * o.xz; d.xz = m * d.xz; l.xz = m * l.xz;
  vec3 c = vec3(-0.08, 0.65, 0.0) - o;
  float t = dot(c, d) - 0.85, what, e;
  if (length(c - d * dot(c, d)) > 0.85) return vec4(0.0);
  float h = 1.0;
  for (int i = 0; i < 56 + none() && h > 0.002; i++) { h = goat(o + d * t, what); t += h * 0.95; if (t > dot(c, d) + 0.85) return vec4(0.0); }
  if (h > 0.008) return vec4(0.0);
  vec3 p = o + d * t, n = vec3(0.0);
  float kind = what;
  for (int i = 0; i < 4 + none(); i++) { vec3 k = 0.5773 * (2.0 * vec3(((i + 3) >> 1) & 1, (i >> 1) & 1, i & 1) - 1.0); n += k * goat(p + 0.004 * k, e); }
  n = normalize(normalize(n) + 0.35 * randSphere());
  // Russet, a white blaze down its face, white flanks and beard, a dark muzzle.
  vec3 k = p - vec3(-0.45, 1.00, 0.0);
  k.xz = mat2(0.90, -0.43, 0.43, 0.90) * k.xz;
  bool face = k.x < 0.06 && k.y > -0.17;
  float white = face ? smoothstep(0.040, 0.026, abs(k.z)) * smoothstep(0.02, 0.05, k.y - 0.42 * k.x + 0.02)
    : max(smoothstep(0.50, 0.56, noise(p.xy * vec2(3.0, 3.4) + vec2(3.3, 2.0)) - 0.35 * smoothstep(0.0, -0.2, p.x)), smoothstep(-0.17, -0.20, k.y) * step(k.x, -0.08));
  vec3 coat = mix(srgb(0x94501f), srgb(0xfaf2e2), white);
  if (face) coat = mix(coat, srgb(0x5c3a28), smoothstep(-0.175, -0.225, k.x));
  if (face) coat = mix(coat, srgb(0xf0d8b0), smoothstep(0.046, 0.034, length((vec3(k.xy, abs(k.z)) - vec3(-0.062, 0.016, 0.070)) * vec3(1.0, 1.0, 0.7))));
  coat *= 0.80 + 0.34 * noise(p * vec3(50.0, 16.0, 50.0));
  if (kind > 2.5) coat = mix(srgb(0x8a4c28), srgb(0xe6a88c), smoothstep(0.1, -0.3, n.z) * 0.7);
  else if (kind > 1.5) return vec4(vec3(0.016, 0.012, 0.012) + 0.8 * pow(max(dot(reflect(d, n), normalize(vec3(-0.2, 0.8, -0.6))), 0.0), 20.0), 1.0);
  else if (kind > 0.5) coat = srgb(0x6a5642) * (0.8 + 0.4 * sin(length(k.xy) * 260.0));
  float rim = pow(1.0 - max(dot(n, -d), 0.0), 2.6);
  vec3 light = vec3(1.0, 0.93, 0.78) * (1.7 * max(dot(n, l), 0.0) + 1.5 * rim * smoothstep(-0.35, 0.6, dot(n, l)));
  light += srgb(0xbcd6ea) * (0.40 + 0.30 * n.y) + srgb(0x9fc060) * 0.16 * max(-n.y, 0.0);
  return vec4(coat * light, 1.0);
}

/** A bumblebee on its way to the flower, at c. */
float fuzz(vec3 p) {
  vec3 a = p - vec3(-0.27, -0.07, 0.0);
  a.xy = mat2(0.94, 0.34, -0.34, 0.94) * a.xy;
  float d = length(a * vec3(0.70, 1.0, 1.0)) - 0.245;
  d = smin(d, length(p - vec3(0.13, 0.05, 0.0)) - 0.235, 0.05);
  d = smin(d, length(p - vec3(0.40, -0.03, 0.0)) - 0.135, 0.03);
  return d - 0.022 * hash3(floor(p * 90.0));
}
vec4 bee(vec3 ro, vec3 rd, vec3 c, float size) {
  vec3 o = (ro - c) / size;
  float along = -dot(o, rd);
  if (length(o + rd * along) > 1.25) return vec4(0.0);
  vec2 w = (o + rd * along).xy;
  float t = along - 0.7;
  for (int i = 0; i < 26 + none(); i++) {
    vec3 p = o + rd * t;
    float d = fuzz(p);
    if (d < 0.006) {
      vec3 n = 0.012 * randSphere();
      for (int j = 0; j < 4 + none(); j++) { vec3 k = 0.5773 * (2.0 * vec3(((j + 3) >> 1) & 1, (j >> 1) & 1, j & 1) - 1.0); n += k * fuzz(p + 0.03 * k); }
      n = normalize(n);
      float x = p.x + 0.35 * p.y;
      vec3 coat = srgb(0x15100c);
      coat = mix(coat, srgb(0xf2a80c), smoothstep(0.19, 0.22, x) * smoothstep(0.37, 0.34, x));
      coat = mix(coat, srgb(0xf2a80c), smoothstep(-0.27, -0.24, x) * smoothstep(-0.09, -0.12, x));
      coat = mix(coat, srgb(0xf6efe0), smoothstep(-0.44, -0.47, x));
      float r = 1.0 - max(dot(n, -rd), 0.0);
      return vec4(coat * (vec3(1.0, 0.94, 0.82) * 1.7 * max(dot(n, normalize(SUN)), 0.0) + srgb(0xb8d4ea) * (0.55 + 0.35 * n.y)) + srgb(0xffe0a0) * 0.35 * r * r * r * smoothstep(-0.2, 0.7, dot(n, normalize(SUN))), 1.0);
    }
    t += d * 0.9;
    if (t > along + 0.7) break;
  }
  // Legs, feelers, and wings too quick to see.
  float d = min(seg(w, vec2(0.48, 0.05), vec2(0.60, 0.17), 0.016, 0.012), seg(w, vec2(0.60, 0.17), vec2(0.74, 0.13), 0.012, 0.012));
  for (float i = 0.0; i < 3.0; i++) d = min(d, min(seg(w, vec2(0.22 - 0.16 * i, -0.12), vec2(0.20 - 0.24 * i, -0.36), 0.026, 0.020), seg(w, vec2(0.20 - 0.24 * i, -0.36), vec2(0.10 - 0.27 * i, -0.52), 0.020, 0.010)));
  if (d < 0.0) return vec4(srgb(0x1a120c), 1.0);
  for (float i = 0.0; i < 2.0; i++) {
    float beat = mix(-0.28, 0.42, rand()) - 0.35 * i;
    vec2 v = w - vec2(0.06, 0.22);
    v = mat2(cos(beat), -sin(beat), sin(beat), cos(beat)) * v;
    v.y -= 0.40;
    float in1 = length(v / vec2(0.17, 0.42));
    if (in1 < 1.0 && rand() < 0.26 + 0.35 * smoothstep(0.86, 1.0, in1)) return vec4(vec3(0.95, 0.93, 0.85) * 0.85, 1.0);
  }
  return vec4(0.0);
}

bool glazed = false;
/** The glasshouse: white iron, panes with the sky in them. */
vec4 glasshouse(vec3 ro, vec3 rd) {
  const float turn = 0.5;
  mat2 m = mat2(cos(turn), -sin(turn), sin(turn), cos(turn));
  vec3 o = ro - vec3(mix(-0.5, -2.0, uPoster), 0.62, 14.5), d = rd;
  o.xz = m * o.xz; d.xz = m * d.xz;
  const vec3 size = vec3(3.6, 1.9, 1.9);
  float best = 1e9;
  vec2 at = vec2(0.0);
  float shade = 0.0;
  // The front and end walls, then the two slopes of the roof.
  float t = (-size.z - o.z) / d.z; vec3 q = o + d * t;
  if (t > 0.0 && abs(q.x) < size.x && q.y > 0.0 && q.y < size.y) { best = t; at = vec2(q.x / 0.6, q.y / 0.95); shade = 0.55; }
  t = (sign(-d.x) * size.x - o.x) / d.x; q = o + d * t;
  float gable = size.y + 1.25 * (1.0 - abs(q.z) / size.z);
  if (t > 0.0 && t < best && abs(q.z) < size.z && q.y > 0.0 && q.y < gable) { best = t; at = vec2(q.z / 0.63 + 0.5, q.y / 0.95); shade = 0.85; }
  vec3 n = normalize(vec3(0.0, size.z, -1.25));
  t = dot(vec3(0.0, size.y, -size.z) - o, n) / dot(d, n); q = o + d * t;
  if (t > 0.0 && t < best && abs(q.x) < size.x + 0.1 && q.y >= size.y - 0.05 && q.y < size.y + 1.25) { best = t; at = vec2(q.x / 0.6, (q.y - size.y) / 0.63); shade = 1.25; }
  if (best > 1e8) return vec4(0.0);
  vec2 f = abs(fract(at) - 0.5);
  float bar = smoothstep(0.445, 0.46, max(f.x, f.y));
  vec2 id = floor(at);
  vec3 glass = mix(srgb(0x2f5a44), srgb(0xd8ecec), 0.20 + 0.6 * hash2(id) * shade) * shade * 0.8;
  if (shade > 1.0) glass = mix(srgb(0x86b8d0), srgb(0xc8e0e4), hash2(id)) * 0.52;
  // Green things growing inside.
  glass = mix(glass, srgb(0x3f7a34) * 0.6, 0.6 * smoothstep(0.45, 0.7, fbm(at * 1.3 + 4.0, 3)) * step(shade, 1.0));
  return vec4(mix(glass, vec3(1.0, 0.98, 0.92) * (0.66 + 0.50 * shade), bar), 1.0);
}

/** Trees along the far side of the meadow, and what is behind them. */
vec3 beyond(vec3 ro, vec3 rd) {
  vec3 c = sky(rd);
  float a = rd.x / rd.z, e = rd.y / rd.z, mu = max(dot(rd, normalize(SUN)), 0.0);
  for (int i = 2; i >= 0; i--) {
    float n = float(i);
    float h = 0.055 + 0.035 * n + (0.10 + 0.02 * n) * fbm(vec2(a * (3.2 + 1.5 * n) + n * 17.0, n), 3) + 0.035 * fbm(vec2(a * 26.0, e * 26.0) + n, 3);
    h *= mix(1.0, 0.75, smoothstep(0.1, -0.3, a));
    if (e < h) {
      float leaf = fbm(vec2(a, e * 1.2) * (34.0 - 8.0 * n) + n * 7.0, 4);
      vec3 green = mix(srgb(0x0f3020), srgb(0x86b040), smoothstep(0.35, 0.75, leaf) * (0.45 + 0.55 * smoothstep(-0.05, h, e)));
      c = mix(green * 0.55, srgb(0xb4dcd8) * 0.6, 0.04 + 0.17 * n) + srgb(0xffe08a) * 0.16 * pow(mu, 8.0);
    }
  }
  vec4 g = glasshouse(ro, rd);
  glazed = g.a > 0.0;
  return g.a > 0.0 ? g.rgb : c;
}

struct Kind { float petals, size, wide, bowl, heart; vec3 inner, outer, center; };
Kind kind(float k, float s) {
  if (k < 0.5) return Kind(8.0, 0.037, 0.60, 0.22, 0.19, mix(srgb(0xc01a78), srgb(0xe04a98), s), mix(srgb(0xf24ea4), srgb(0xff9ccb), s), srgb(0xf2b01c));
  if (k < 1.5) return Kind(17.0, 0.021, 0.43, -0.10, 0.30, srgb(0xe8e6d8), srgb(0xfbfaf4), srgb(0xf5b400));
  if (k < 2.5) return Kind(5.0, 0.034, 0.66, 0.70, 0.17, srgb(0x8a1408), mix(srgb(0xf03a1c), srgb(0xff7a30), s), srgb(0x2a1c18));
  if (k < 3.5) return Kind(11.0, 0.018, 0.42, 0.30, 0.26, srgb(0x3a2ab0), srgb(0x6a80f8), srgb(0x382080));
  return Kind(5.0, 0.0135, 0.58, 0.45, 0.28, srgb(0xf0b000), srgb(0xffe038), srgb(0xd89a10));
}

/** A flower head at c, facing n: petals the light comes through, and a heart of stamens. */
vec4 bloom(vec3 ro, vec3 rd, vec3 c, vec3 n, float R, Kind k, float s) {
  vec3 o = c - ro;
  float along = dot(o, rd);
  if (dot(o, o) - along * along > R * R * 1.5) return vec4(0.0);
  float dn = dot(rd, n);
  if (abs(dn) < 0.05) return vec4(0.0);
  float base = dot(o, n), h = 0.0, r = 0.0;
  vec3 p, l = normalize(SUN);
  for (int i = 0; i < 4 + none(); i++) {
    p = rd * ((base + h) / dn) - o;
    r = length(p - n * dot(p, n)) / R;
    h = R * k.bowl * min(r * r, 1.3);
  }
  vec3 u = normalize(cross(n, vec3(0.31, 0.12, 0.94))), v = cross(n, u);
  vec2 q = vec2(dot(p, u), dot(p, v));
  float round = atan(q.y, q.x) / 6.2831853 * k.petals + s * 7.0;
  if (r < k.heart) {
    // The heart: a dome of florets set in a spiral, each with a dark tip.
    float dome = sqrt(max(1.0 - r * r / (k.heart * k.heart), 0.0)), near = 9.0, which = 0.0;
    vec2 at = q / (R * k.heart);
    for (float i = 0.0; i < 72.0 + float(none()); i++) {
      float a = i * 2.39996;
      float d = length(at - sqrt((i + 0.5) / 72.0) * vec2(cos(a), sin(a)));
      if (d < near) { near = d; which = i; }
    }
    vec3 m = normalize(n * (0.30 + dome) + (u * q.x + v * q.y) / R / k.heart);
    float floret = smoothstep(0.125, 0.03, near), dark = smoothstep(0.055, 0.03, near) * step(0.45, hash1(which + s));
    vec3 c = mix(k.center * vec3(0.42, 0.28, 0.2), k.center * 1.25, floret);
    c = mix(c, vec3(0.10, 0.03, 0.02), dark * 0.75 * smoothstep(0.35, 0.75, r / k.heart));
    return vec4(c * (0.20 + 1.15 * max(dot(m, l), 0.0) + 0.55 * max(m.y, 0.0)), 1.0);
  }
  // The petal here, and the one it overlaps: every other petal lies on top.
  float id = floor(round), x = fract(round) - 0.5;
  bool top = mod(id, 2.0) < 0.5;
  float len, w, hh;
  bool on = false, laid = false;
  for (int i = 0; i < 2 + none(); i++) {
    float j = (i == 0) == top ? 0.0 : (x > 0.0 ? 1.0 : -1.0);
    float xx = x - j;
    hh = hash2(vec2(mod(id + j, k.petals), s * 91.0));
    len = (0.90 + 0.13 * hh) * (1.0 - 0.16 * pow(abs(1.7 * xx), 2.4)) - 0.040 * exp(-pow((abs(xx + 0.03 * (hh - 0.5)) - 0.17) / 0.055, 2.0)) - 0.010 * noise(vec2(xx * 14.0, hh * 40.0));
    w = k.wide * (0.93 + 0.14 * hh) * smoothstep(-0.25, 0.60, r) * sqrt(max(1.0 - pow(r / len, 6.0), 0.0));
    if (r < len && abs(xx) < w) { x = xx; on = true; laid = i == 1; break; }
  }
  if (!on) {
    // The green sepals show between the petals' narrow feet.
    float sepal = 0.50 * (1.0 - r / 0.52);
    return abs(x) > 0.5 - sepal && k.petals < 9.0 ? vec4(srgb(0x4f8a2c) * (0.35 + 0.8 * abs(dot(n, l))), 1.0) : vec4(0.0);
  }
  float grain = noise(vec2(x * 46.0 + hh * 30.0, r * 2.2)) - 0.5;
  float vein = 1.0 + (0.34 * grain + 0.07 * sin(x * 40.0 + 5.0 * hh)) * smoothstep(0.1, 0.5, r);
  vec3 tint = mix(k.inner, k.outer, smoothstep(0.10, 0.80, r + 0.16 * (hh - 0.5) + 0.10 * grain)) * vein * (0.84 + 0.32 * hh);
  vec3 radial = (u * q.x + v * q.y) / max(length(q), 1e-5), side = cross(n, radial);
  vec3 m = normalize(n - radial * 2.0 * k.bowl * r + side * (x * 1.5 + 0.16 * sin(x * 17.0)) + radial * (0.45 * sin(r * 4.4 + hh * 6.0) - 0.25 * smoothstep(0.7, 1.0, r / len)) + side * 0.7 * (hh - 0.5));
  if (dot(m, rd) > 0.0) m = -m;
  float d = dot(m, l);
  // Where two petals lie over each other less light comes through, and the upper one shades the lower.
  float over = 1.0 - 0.50 * smoothstep(0.36, 0.42, abs(x)) * step(0.5, k.wide);
  if (laid) over *= 0.45 + 0.55 * smoothstep(0.50, 0.30, abs(x));
  vec3 light = d > 0.0 ? vec3(1.0, 0.95, 0.82) * 1.5 * d * over : pow(tint, vec3(0.35)) * vec3(1.0, 0.95, 0.80) * 1.75 * -d * over;
  light += srgb(0xa8cce0) * (0.26 + 0.26 * m.y) * mix(over, 1.0, 0.5);
  vec3 o1 = tint * light * (0.50 + 0.50 * smoothstep(k.heart, k.heart + 0.34, r));
  if (R > 0.05) for (float i = 0.0; i < 13.0 + float(none()); i++) {
    float a = 6.2831853 * (floor(hash1(i * 3.3) * 8.0) + 0.5 + 0.55 * (hash1(i * 5.9 + 1.0) - 0.5)) / 8.0, big = 0.016 + 0.036 * pow(hash1(i * 9.7), 2.5);
    vec2 g = (q / R - mix(0.36, 0.90, sqrt(hash1(i * 7.1 + 2.0))) * vec2(cos(a), sin(a))) / big;
    float in1 = dot(g, g);
    // Each drop is a small lens: the sun on one side of it, its light gathered on the other.
    if (in1 < 1.0) {
      vec2 sun = normalize(vec2(dot(l, u), dot(l, v)));
      float glint = dot(vec3(g, sqrt(1.0 - in1)), normalize(vec3(sun * 0.62, 0.78)));
      return vec4(o1 * (0.62 + 0.85 * smoothstep(-0.2, 1.0, dot(g, -sun)) - 0.25 * smoothstep(0.7, 1.0, in1)) + vec3(1.0, 0.97, 0.9) * 4.0 * smoothstep(0.965, 0.990, glint), 1.0);
    }
  }
  return vec4(o1, 1.0);
}

vec3 green(float under, float h, float mu) {
  vec3 lit = mix(srgb(0xc4cc3c), srgb(0x6ca834), h);
  return lit * exp(-9.0 * under) * (0.18 + 1.35 * pow(mu, 4.0)) + mix(srgb(0x164a34), srgb(0x2c5a2a), h) * 0.26 * (0.25 + 0.75 * exp(-5.0 * under));
}

vec4 stalk(vec2 q, float H, float sway);
/** One row of the meadow; lead is the one the flower in focus stands in. Alpha is whether the ray stops here, 2 for that flower. */
vec4 row(vec3 ro, vec3 rd, vec2 q, float z, float k, float mu, bool lead) {
  float g0 = ground(vec2(q.x, z)), y = q.y - g0;
  if (y > 0.62) return vec4(0.0);
  if (y < 0.0) return vec4(srgb(0x16301a) * 0.12, 1.0);
  float big = max(1.0, z / 2.2);
  vec3 h0 = hero();
  // Flowers, in drifts of a kind.
  float w = 0.105 * pow(big, 0.55), id = floor(q.x / w);
  for (float i = lead ? -2.0 : -1.0; i < 2.0 + float(none()); i++) {
    bool star = i < -1.5;
    vec2 n = vec2(id + i, k);
    float a = hash2(n), b = hash2(n + 31.0), c = hash2(n + 67.0), e = hash2(n + 93.0);
    float x = (id + i + 0.15 + 0.7 * a) * w;
    float drift = noise(vec2(x * 1.1, z * 0.9) + 3.0);
    if (b > mix(0.30, 0.85, smoothstep(0.7, 3.0, z)) * (0.55 + 0.9 * drift) && !star) continue;
    float s = star ? 0.45 : fract(b * 17.3);
    float pick = fract(drift * 2.2 + 0.42 * c);
    float kd = star || pick < 0.36 ? 0.0 : pick < 0.62 ? 1.0 : pick < 0.74 ? 2.0 : pick < 0.87 ? 3.0 : 4.0;
    Kind f = kind(kd, s);
    float H = mix(0.20, 0.40, e) + (kd < 0.5 ? 0.06 : 0.0) - 0.06 * smoothstep(1.0, 4.0, z);
    float sway = wind(vec2(x, z));
    vec3 p = vec3(x + sway * H * 1.5, H + ground(vec2(x, z)), z);
    // Nothing in front of the one in focus, or too near it.
    vec2 seen = (p.xy - vec2(sway * H * 1.5, 0.0) - EYE.xy) / z, off = seen - (h0.xy - EYE.xy) / h0.z;
    if (z < 0.85 && !star && (length(off * vec2(1.0, 0.8)) < mix(0.32, 0.24, uPoster) || (abs(off.x) < 0.15 && off.y < 0.0))) continue;
    // The sky, and the left for what is written there, stay open.
    if (z < 0.95 && seen.y < -0.02 && uPoster > 0.5 && !star) continue;
    if (z < 2.2 && !star && seen.y > mix(-0.10, 0.03, smoothstep(-0.30, 0.05, seen.x)) - 0.09 * smoothstep(0.14, 0.26, seen.x)) continue;
    vec3 face = normalize(vec3(1.1 * (c - 0.5), 0.25 + 0.6 * a, -0.95 + 0.7 * e));
    float lean0 = 0.35 * wind(h0.xz), R = f.size * (0.85 + 0.35 * s);
    if (star) { p = h0 + vec3(lean0, 0.0, 0.0); face = normalize(vec3(-0.30, 0.34, -0.88)); R = 0.056; }
    vec4 o = bloom(ro, rd, p, face, R, f, star ? 0.37 : s);
    if (o.a > 0.0) return vec4(o.rgb, star ? 2.0 : 1.0);
    if (star) {
      // Its own stem, with a bud beside it.
      float turned = 1.0 - 2.0 * uPoster;
      o = stalk(((ro + rd * ((h0.z + 0.012 - ro.z) / rd.z)).xy - vec2(h0.x, 0.0)) * vec2(turned, 1.0), h0.y, lean0 * turned);
      if (o.a > 0.0) return vec4(o.rgb, 2.0);
      continue;
    }
    // Its stem.
    float u = clamp(y / H, 0.0, 1.0), line = q.x - mix(x + 0.05 * (c - 0.5), p.x, u * u);
    if (y < H && abs(line) < 0.0011 * big) return vec4(green(max(0.24 - y, 0.0), c, mu) * (line > 0.0 ? 1.2 : 0.6), 1.0);
  }
  // Grass.
  float top = (0.17 + 0.13 * noise(vec2(q.x * 1.3, z) + 11.0));
  float wb = 0.0125 * big, lean = (hash1(k * 1.31) - 0.5) * 0.9 + 3.0 * wind(vec2(q.x, z));
  float u0 = y / top;
  if (u0 < 1.5) {
    float x = q.x - lean * 0.6 * u0 * u0 * top;
    float idb = floor(x / wb);
    for (float i = -1.0; i < 2.0 + float(none()); i++) {
      vec2 n = vec2(idb + i, k + 300.0);
      float a = hash2(n), b = hash2(n + 37.0), H = top * (0.5 + b), u = y / H;
      if (u > 1.0) continue;
      float at = (idb + i + 0.2 + 0.6 * a) * wb + (hash2(n + 71.0) - 0.5) * 2.0 * wb * u * u, d = x - at, r = 0.0021 * big * (1.0 - u * u * u);
      if (abs(d) < r) return vec4(green(max(top - y, 0.0), b, mu) * (0.45 + 0.9 * a) * (d > 0.0 ? 1.15 : 0.8), 1.0);
    }
  }
  return vec4(0.0);
}

/** The stem of the one in focus, and a bud to come. */
vec4 stalk(vec2 q, float H, float sway) {
  if (q.y > H) return vec4(0.0);
  float u = clamp(q.y / H, 0.0, 1.0);
  vec2 s = vec2(q.x - sway * u * u - 0.016 * (sin(u * 3.6 + 0.4) - sin(4.0)), q.y);
  float d = abs(s.x) - mix(0.0021, 0.0013, u);
  // The side branch and its bud.
  vec2 b0 = vec2(0.0, 0.66 * H), b1 = vec2(0.030, 0.79 * H), b2 = vec2(0.040, 0.885 * H);
  d = min(d, min(seg(s, b0, b1, 0.0010, 0.0009), seg(s, b1, b2, 0.0009, 0.0010)));
  // Sepals still wrapped round it, the petals' tips just out.
  vec2 k = s - b2;
  float up1 = k.y / 0.0195, wide = 0.0074 * sqrt(max(up1 * (1.0 - up1) * 4.0, 0.0)) * (1.18 - 0.42 * up1);
  if (up1 > 0.0 && up1 < 1.0 && abs(k.x) < wide) {
    float x = k.x / wide, th = sqrt(1.0 - x * x), turn = asin(x) * 1.6;
    float edge = 0.66 - 0.34 * pow(abs(sin(turn * 1.5 + 0.5)), 1.6);
    vec3 petal = mix(srgb(0xb0186c), srgb(0xff86c0), smoothstep(0.45, 1.0, up1)) * (0.75 + 0.35 * sin(turn * 9.0));
    vec3 leaf = mix(srgb(0x3f7424), srgb(0x9cc24a), up1) * (0.8 + 0.25 * sin(turn * 12.0));
    float lit = 0.32 + 0.85 * smoothstep(-0.5, 0.9, 0.75 * x + 0.6 * (up1 - 0.4)) + 0.35 * pow(1.0 - th, 2.0);
    return vec4(mix(leaf, petal, smoothstep(-0.02, 0.02, up1 - edge)) * lit, 1.0);
  }
  if (d > 0.0) return vec4(0.0);
  return vec4(mix(srgb(0x2c5a26), srgb(0x9cc048), smoothstep(-0.0018, 0.0016, s.x)) * (0.10 + 0.55 * smoothstep(0.12, 0.40, q.y)), 1.0);
}

vec3 shot(vec2 p, vec2 a) {
  const float A = 0.0044;
  vec3 h0 = hero(), to = vec3(0.0, mix(0.375, 0.385, uPoster), 0.6);
  vec3 dir = ray(vec2(-p.x, p.y), EYE, to, ZOOM);
  vec3 at = EYE + dir * h0.z / dir.z;
  vec3 ro = EYE + A * sqrt(a.x) * vec3(cos(6.2831853 * a.y), sin(6.2831853 * a.y), 0.0);
  vec3 rd = normalize(at - ro);
  float mu = max(dot(rd, normalize(SUN)), 0.0);
  float goatZ = mix(2.9, 3.0, uPoster);
  bool grazed = false;
  vec4 c = vec4(0.0);
  bool done = false;
  for (int i = 0; i < ROWS; i++) {
    float z = 0.20 * pow(75.0, float(i) / float(ROWS));
    bool lead = !done && z > h0.z;
    if (lead) {
      done = true;
      c = bee(ro, rd, h0 + vec3(-0.088, 0.066 + 0.004 * sin(uTime * 1.7), -0.01), 0.0135);
      if (c.a > 0.0) break;
    }
    vec3 q = ro + rd * ((z - ro.z) / rd.z);
    if (!grazed && z > goatZ) {
      grazed = true;
      c = goatAt(ro, rd, vec3(mix(2.02, 1.04, uPoster), mix(0.0, 0.05, uPoster), goatZ + 0.1));
      if (c.a > 0.0) break;
    }
    if (q.y - ground(q.xz) > 0.62) continue;
    c = row(ro, rd, q.xy, z, float(i), mu, lead);
    if (c.a > 1.5) break;
    if (c.a > 0.0) { c.rgb = mix(c.rgb * mix(0.55, 1.0, smoothstep(0.25, 1.1, z)), srgb(0xcfe4c4) * 0.6, 1.0 - exp(-0.016 * z)); break; }
  }
  vec3 o = c.a > 0.0 ? c.rgb : beyond(ro, rd);
  // Sun through the far leaves, as soft discs.
  if (c.a == 0.0 && !glazed) for (float i = 0.0; i < 44.0 + float(none()); i++) {
    vec2 m = vec2(hash1(i * 1.7 + 2.0), hash1(i * 2.9 + 4.0));
    vec2 at2 = vec2(mix(-0.42, 1.0, m.x), 0.03 + 0.17 * m.y);
    float s = hash1(i * 4.3 + 8.0), R = A / h0.z * (0.9 + 0.7 * s), d = length(dir.xy / dir.z - at2);
    vec3 e = normalize(vec3(at2, 1.0));
    o += mix(srgb(0xfff0a0), srgb(0xc8f080), s) * (0.08 + 0.75 * s * s) * (0.15 + 1.6 * pow(max(dot(e, normalize(SUN)), 0.0), 6.0)) * smoothstep(R, R * 0.70, d);
  }
  // Warm glare from the sun, just out of the picture.
  return o + vec3(1.0, 0.92, 0.76) * (0.03 * pow(mu, 6.0) + 0.34 * pow(mu, 30.0));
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
