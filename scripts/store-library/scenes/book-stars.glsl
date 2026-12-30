// A Field Guide to Falling Stars: five meteors over a summer meadow, each burning its own metal's color, and an
// astronomer by a telescope and a lit tent, looking up.

// Loops that count to a uniform are kept as loops, which compiles far faster than one long shader.
#define KEPT int(min(uTime, 0.0))

// A meteor from [a] to its head [b]: a thin green start, the metal's color, a white-hot head.
vec3 meteor(vec2 p, vec2 a, vec2 b, vec3 metal, float size, float salt) {
  vec2 d = b - a;
  float len = length(d);
  d /= len;
  vec2 o = p - a;
  float h = dot(o, d) / len, s = dot(o, vec2(-d.y, d.x));
  // The train drifts a little where the high wind takes it.
  s += 0.006 * size * (noise(vec2(h * 7.0, salt)) - 0.5) * (1.0 - h);
  float body = smoothstep(0.0, 0.75, h) * smoothstep(1.012, 0.985, h);
  float flare = 1.0 + 0.9 * exp(-pow((h - 0.72) * 26.0, 2.0)) + 0.6 * exp(-pow((h - 0.88) * 40.0, 2.0)) + 0.35 * noise(vec2(h * 60.0, salt + 4.0));
  float w = size * mix(0.0011, 0.0060, pow(clamp(h, 0.0, 1.0), 1.6)) * flare;
  float core = exp(-s * s / (w * w));
  vec3 tint = mix(srgb(0x39ffb0), metal, smoothstep(0.10, 0.55, h));
  vec3 c = body * flare * core * mix(tint, vec3(1.0, 0.97, 0.92), smoothstep(0.55, 1.0, h) * 0.9) * mix(0.8, 6.0, h * h);
  // Lit air round it: from the nearest point of the trail, so the glow has no edge.
  float k = clamp(h, 0.0, 0.985), near = length(o - d * len * k);
  c += mix(srgb(0x39ffb0), metal, smoothstep(0.10, 0.55, k)) * size * (0.00034 * k * k / (near * near + 0.0010) + 0.020 * k * k * exp(-near * 9.0));
  float r = length((p - b) * mat2(d.x, -d.y, d.y, d.x) * vec2(0.55, 1.0));
  c += (metal * 0.0011 / (r * r + 0.0006) + vec3(1.0) * 0.00012 / (r * r + 0.00002)) * size * size * 0.55;
  // Sparks thrown off the head.
  for (int i = 0; i < 7; i++) {
    float f = float(i), k = 0.70 + 0.045 * f;
    vec2 at = a + d * len * k + vec2(-d.y, d.x) * (hash1(f + salt) - 0.5) * 0.030 * size * (1.2 - k);
    float q = length(p - at);
    c += metal * 0.0000022 * size / (q * q + 0.000004);
  }
  return c;
}
vec3 heaven(vec2 p) {
  float y = clamp((p.y + 0.75) / 1.75, 0.0, 1.0);
  vec3 c = mix(srgb(0xe8a06a) * 0.52, srgb(0x4f7f95) * 0.42, smoothstep(0.0, 0.16, y));
  c = mix(c, srgb(0x1f3f74) * 0.40, smoothstep(0.10, 0.42, y));
  c = mix(c, srgb(0x0b1335) * 0.42, smoothstep(0.34, 0.95, y));
  // The Milky Way, rising from the horizon, split by dust.
  vec2 q = mat2(0.80, 0.60, -0.60, 0.80) * (p - vec2(0.10, 0.0));
  float band = exp(-pow((q.x + 0.12 * (noise(q * 1.6) - 0.5)) * 2.7, 2.0));
  float dust = smoothstep(0.42, 0.66, fbm(q * vec2(4.6, 1.7) + 6.0, 6)) * exp(-pow(q.x * 5.0, 2.0));
  float gas = fbm(q * 3.0 + 20.0, 6);
  float high = smoothstep(0.08, 0.42, y);
  c += high * band * (srgb(0x9fb2e8) * 0.17 * gas + srgb(0xffc7a8) * 0.10 * gas * gas) * (1.0 - 0.85 * dust);
  float s = stars(p * 1.25 + 3.0, 0.12) + 0.42 * stars(p * 2.5 + 9.0, 0.08 + 0.20 * band) * (1.0 - 0.7 * dust);
  float tint = noise(p * 40.0);
  return c + s * high * mix(srgb(0xffd2a6), srgb(0xa9c8ff), tint) * 0.85;
}
float limb(vec2 p, vec2 a, vec2 b, float ra, float rb) { vec2 q = p - a, d = b - a; float h = clamp(dot(q, d) / dot(d, d), 0.0, 1.0); return length(q - d * h) - mix(ra, rb, h); }
float oval(vec2 p, vec2 at, vec2 r) { return (length((p - at) / r) - 1.0) * min(r.x, r.y); }
const vec2 TENT = vec2(0.60, -0.585);
const vec2 ASTRONOMER = vec2(0.335, -0.605);
// The astronomer, one unit tall, facing left with her head back: wool hat, long coat, one hand on the telescope,
// the other holding her notes.
float astronomer(vec2 m) {
  float d = limb(m, vec2(0.012, 0.50), vec2(0.004, 0.70), 0.086, 0.080);
  d = smin(d, limb(m, vec2(0.004, 0.70), vec2(0.016, 0.79), 0.078, 0.052), 0.05);
  // The coat's skirt, open behind, over legs a stride apart.
  d = smin(d, max(abs(m.x - 0.016 - 0.05 * (0.5 - m.y)) - mix(0.118, 0.082, smoothstep(0.27, 0.52, m.y)), abs(m.y - 0.40) - 0.13), 0.02);
  d = min(d, min(limb(m, vec2(-0.020, 0.32), vec2(-0.046, 0.05), 0.046, 0.034), limb(m, vec2(0.052, 0.32), vec2(0.086, 0.05), 0.046, 0.034)));
  d = min(d, min(limb(m, vec2(-0.048, 0.030), vec2(-0.105, 0.020), 0.030, 0.020), limb(m, vec2(0.084, 0.030), vec2(0.030, 0.020), 0.030, 0.020)));
  // The arms.
  d = smin(d, smin(limb(m, vec2(-0.010, 0.755), vec2(-0.120, 0.640), 0.044, 0.036), limb(m, vec2(-0.120, 0.640), vec2(-0.262, 0.700), 0.034, 0.024), 0.02), 0.02);
  d = smin(d, smin(limb(m, vec2(0.050, 0.750), vec2(0.108, 0.600), 0.044, 0.036), limb(m, vec2(0.108, 0.600), vec2(0.012, 0.535), 0.034, 0.024), 0.02), 0.02);
  // The head, tipped back; a scarf; the hat and its bobble.
  vec2 h = m - vec2(0.018, 0.905);
  h = mat2(0.906, -0.423, 0.423, 0.906) * h;
  d = smin(d, limb(m, vec2(0.018, 0.80), vec2(0.022, 0.845), 0.046, 0.042), 0.03);
  float face = smin(oval(h, vec2(0.0), vec2(0.052, 0.063)), limb(h, vec2(-0.018, -0.034), vec2(-0.040, -0.050), 0.024, 0.013), 0.018);
  face = smin(face, limb(h, vec2(-0.050, 0.004), vec2(-0.065, -0.012), 0.006, 0.007), 0.010);
  d = min(d, face);
  d = min(d, max(oval(h, vec2(0.006, 0.022), vec2(0.064, 0.064)), 0.012 - h.y + 0.25 * h.x));
  return min(d, length(h - vec2(0.012, 0.096)) - 0.021);
}
// The telescope, on three legs, aimed at the falling stars.
float telescope(vec2 z) {
  vec2 a = vec2(0.155, 0.590), b = vec2(-0.290, 0.985), u = normalize(b - a);
  float d = limb(z, a, b, 0.030, 0.036);
  d = min(d, limb(z, b - u * 0.10, b, 0.046, 0.046));
  d = min(d, limb(z, a, a - u * 0.055, 0.018, 0.018));
  d = min(d, limb(z, a - u * 0.05, a - u * 0.05 + vec2(0.035, 0.045), 0.015, 0.015));
  vec2 hub = vec2(-0.045, 0.725);
  d = min(d, length(z - hub) - 0.040);
  d = min(d, min(limb(z, hub, vec2(-0.215, 0.0), 0.015, 0.012), min(limb(z, hub, vec2(0.115, 0.0), 0.015, 0.012), limb(z, hub, vec2(-0.050, 0.0), 0.015, 0.012))));
  return min(d, limb(z, vec2(-0.125, 0.36), vec2(0.035, 0.36), 0.008, 0.008));
}
// Cow parsley, near and dark: a stem that bends, a wheel of rays, a ruff of tiny flowers on each.
float parsley(vec2 p, vec2 root, float tall, float lean, float size) {
  vec2 top = root + vec2(lean * tall, tall), o = p - top;
  float t = clamp((p.y - root.y) / tall, 0.0, 1.0);
  float d = max(abs(p.x - root.x - lean * tall * t * t) - 0.0040 * size, max(root.y - p.y, p.y - top.y));
  if (dot(o, o) > 0.05 * size * size) return d;
  for (int i = 0; i < 9 + KEPT; i++) {
    float f = float(i), a = (f - 4.0) * 0.30, len = size * (0.115 - 0.004 * abs(f - 4.0) + 0.012 * hash1(f + root.x * 9.0));
    vec2 end = vec2(sin(a), cos(a) * 0.62) * len;
    d = min(d, limb(o, vec2(0.0), end, 0.0022 * size, 0.0015 * size));
    for (int j = 0; j < 11 + KEPT; j++) {
      float g = float(j), b = (g - 5.0) * 0.27 + 0.4 * a;
      vec2 e = end + vec2(sin(b), cos(b) * 0.7) * size * (0.018 + 0.013 * hash1(g + f * 7.0));
      d = min(d, min(length(o - e) - size * (0.0030 + 0.0022 * hash1(g * 3.0 + f)), limb(o, end, e, 0.0011 * size, 0.0008 * size)));
    }
  }
  return d;
}
vec3 scene(vec2 p, vec2 uv) {
  vec3 c = heaven(p);
  c += meteor(p, vec2(-0.70, 0.36), vec2(0.36, -0.22), srgb(0xffa52e), 1.45, 1.0);
  c += meteor(p, vec2(-0.16, 0.34), vec2(0.70, 0.02), srgb(0x3fe6c0), 0.85, 5.0);
  c += meteor(p, vec2(-0.86, 0.14), vec2(-0.52, -0.16), srgb(0xb18cff), 0.80, 9.0);
  c += meteor(p, vec2(-0.42, -0.14), vec2(-0.10, -0.40), srgb(0xff5a4a), 0.65, 13.0);
  c += meteor(p, vec2(0.52, 0.36), vec2(0.86, 0.24), srgb(0xffe27a), 0.55, 17.0);

  // Two lines of far hills, a wood, and mist lying before it.
  vec3 mist = mix(srgb(0x4f86a0), srgb(0xc88a6e), smoothstep(0.9, -0.2, abs(p.x + 0.1)) * 0.35) * 0.26;
  float far = -0.575 + 0.075 * fbm(vec2(p.x * 2.2 + 4.0, 1.0), 5), mid = -0.625 + 0.085 * fbm(vec2(p.x * 3.1 + 11.0, 4.0), 5);
  c = mix(c, srgb(0x35607e) * 0.30, smoothstep(0.002, -0.002, p.y - far));
  c = mix(c, srgb(0x1f4460) * 0.27, smoothstep(0.002, -0.002, p.y - mid));
  for (int i = 0; i < 2; i++) {
    float f = float(i), s = 62.0 - 16.0 * f, x = p.x * s + 7.0 * f, k = floor(x), up = 0.022 + 0.014 * f + 0.040 * hash1(k * 1.7 + f) * smoothstep(0.25, 0.70, noise(vec2(p.x * 4.0 + 5.0 * f, 8.0)));
    float t = abs(fract(x) - 0.5) * 2.0, y = (p.y + 0.655 + 0.014 * f - 0.02 * sin(p.x * 2.0)) / up;
    float fir = 1.0 - 1.25 * t + 0.10 * sin(y * 24.0) * (1.0 - y);
    c = mix(c, mix(srgb(0x12304a) * 0.30, srgb(0x0c2436) * 0.30, f), smoothstep(0.06, -0.06, y - max(fir, 0.18 + 0.2 * noise(vec2(p.x * 60.0, f)))));
  }
  c = mix(c, mist, 0.75 * exp(-pow((p.y + 0.655) * 26.0, 2.0)) * (0.55 + 0.6 * fbm(vec2(p.x * 2.4 + uTime * 0.02, p.y * 11.0), 4)));

  // The tent, the telescope and whoever is by it, standing in the first grass.
  vec2 t = (p - TENT) / 0.128;
  float side = abs(t.x) + 0.60 * t.y, tent = max(side - 0.72, -t.y);
  c += srgb(0xff9a3c) * 0.040 / (dot(t, t) + 0.8);
  c = mix(c, vec3(0.02, 0.015, 0.01), smoothstep(0.012, 0.0, min(limb(t, vec2(0.0, 1.17), vec2(-1.15, 0.0), 0.004, 0.004), limb(t, vec2(0.0, 1.17), vec2(1.15, 0.0), 0.004, 0.004))) * step(0.0, t.y));
  if (tent < 0.02) {
    // Canvas lit from inside: a lantern on the floor, seams, folds, and the door tied back.
    float fold = 0.85 + 0.15 * sin(t.x * 13.0 / (1.35 - t.y) + 1.0), seam = smoothstep(0.022, 0.0, abs(abs(t.x) - 0.40 + 0.34 * t.y));
    vec3 canvas = mix(srgb(0xff7a1c), srgb(0xffb84a), exp(-1.6 * length(t - vec2(-0.10, 0.22)))) * (0.28 + 1.5 * exp(-2.6 * length(t - vec2(-0.10, 0.22)))) * fold * (1.0 - 0.40 * seam);
    float door = max(abs(t.x + 0.02) - 0.20 * (1.0 - 1.15 * t.y), t.y - 0.80);
    canvas = mix(canvas, srgb(0xffd488) * (0.9 + 1.4 * exp(-4.0 * length(t - vec2(-0.06, 0.16)))), smoothstep(0.02, -0.02, door));
    canvas *= mix(1.0, 0.55, smoothstep(0.035, 0.0, abs(door)));
    c = mix(c, canvas, smoothstep(0.012, -0.012, tent));
  }
  vec2 m = (p - ASTRONOMER) / 0.132;
  float who = astronomer(m), glass = telescope(m - vec2(-0.40, 0.0)), both = min(who, glass);
  // The tent's light along her back, the meteors' on her face.
  float back = smoothstep(-0.034, 0.0, who) * smoothstep(-0.06, 0.08, m.x - 0.02) + 0.5 * smoothstep(-0.02, 0.0, glass) * step(who, 1.0) * step(glass, who);
  float front = smoothstep(-0.020, 0.0, both) * smoothstep(0.0, -0.10, m.x) * smoothstep(0.35, 0.9, m.y);
  c = mix(c, srgb(0x0a1622) * 0.16 + srgb(0xff9a3c) * 0.34 * back + srgb(0xffd9a8) * 0.10 * front, smoothstep(0.012, -0.012, both));
  c += srgb(0xff3a22) * 0.00042 / (dot(m - vec2(0.0, 0.545), m - vec2(0.0, 0.545)) + 0.0011);

  // The meadow, row before row, every blade its own; the far rows stand in mist, the near ones in the dark.
  for (int i = 0; i < 11 + KEPT; i++) {
    float f = float(i), high = 0.016 * pow(1.215, f), gap = high * 0.150;
    float base = -0.622 + 0.034 * p.x - 0.0135 * f - 0.00205 * f * f + 0.016 * sin(p.x * (3.1 - 0.12 * f) + 2.3 * f) + 0.012 * (noise(vec2(p.x * 5.0 + 9.0 * f, f)) - 0.5);
    vec2 w = (p - TENT - vec2(-0.02, 0.02)) * vec2(1.0, 1.7);
    float warm = exp(-4.6 * length(w)), away = exp(-0.34 * f), clump = 0.45 + 1.1 * noise(vec2(p.x * 7.0 + 3.0 * f, f * 2.0));
    vec3 dark = mix(srgb(0x0c2130) * 0.16, srgb(0x1b4458) * 0.24, away) + srgb(0xff8a30) * 0.07 * warm;
    vec3 tip = mix(srgb(0x3a7382) * 0.15, srgb(0x5d9aa2) * 0.27, away) * (0.55 + 0.75 * noise(vec2(p.x * 3.0 + 6.0 * f, f))) + srgb(0xffa64a) * 0.62 * warm;
    c = mix(c, dark, smoothstep(0.0015, -0.0015, p.y - base));
    float k = floor(p.x / gap);
    for (int j = -3; j < 4 + KEPT; j++) {
      float id = k + float(j), one = hash1(id * 1.37 + f * 13.0), up = high * clump * (0.45 + 0.95 * one), v = (p.y - base + 0.004) / up;
      if (v < 0.0 || v > 1.0) continue;
      float lean = 1.15 * (hash1(id * 2.7 + f) - 0.5) + 0.16 + 0.07 * sin(uTime * 1.1 + 4.0 * p.x + f);
      float mid = (id + 0.2 + 0.6 * hash1(id * 5.1 + f)) * gap + lean * up * v * v * 0.75, wide = gap * 0.40 * pow(1.0 - v, 0.65);
      // Some carry seed.
      if (one > 0.80) wide = max(wide * 0.5, gap * 0.42 * smoothstep(0.62, 0.80, v) * smoothstep(1.0, 0.92, v));
      c = mix(c, mix(dark, tip, v * v * (0.35 + 0.65 * one)), smoothstep(wide, wide * 0.35, abs(p.x - mid)));
    }
    if (i < 6) c = mix(c, mist * 0.8, 0.20 * away * exp(-pow((p.y - base) * 30.0, 2.0)));
  }
  // Cow parsley at the corners, closest of all, dark against the mist.
  float near = 9.0;
  for (int i = 0; i < 7 + KEPT; i++) {
    float f = float(i), x = i < 4 ? -1.01 + 0.105 * f : 0.80 + 0.11 * (f - 4.0), tall = i < 4 ? 0.60 - 0.105 * f + 0.05 * hash1(f) : 0.30 + 0.11 * (f - 4.0);
    near = min(near, parsley(p, vec2(x, -1.10), tall, (i < 4 ? 0.10 : -0.12) + 0.10 * (hash1(f * 3.1) - 0.5) + 0.012 * sin(uTime * 0.8 + f), 0.92 + 0.35 * hash1(f * 5.3)));
  }
  c = mix(c, srgb(0x0a1a26) * 0.09, 0.96 * smoothstep(0.0012, -0.0012, near));
  return c * 1.35;
}
