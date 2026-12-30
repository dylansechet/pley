// The Last Lighthouse: a basalt stack at blue hour, its lamp turning through sea fog.
// Meters; the tower stands at the origin and the sea is at y = 0.

// Loops start here, not at a constant, so the shader compiler keeps them loops.
#define ZERO min(0, int(uSample))

const vec3 LAMP = vec3(0.0, 38.6, 0.0);

float cloudy(vec2 p, int n) { float a = 0.5, s = 0.0; for (int i = ZERO; i < n; i++) { s += a * noise(p); p = TURN * p * 2.03; a *= 0.5; } return s; }
float rough(vec3 p, int n) { float a = 0.5, s = 0.0; for (int i = ZERO; i < n; i++) { s += a * noise(p); p = p * 2.02 + vec3(13.1, 7.7, 5.3); p.xz = TURN * p.xz; a *= 0.5; } return s; }

vec3 beamWay() { float a = mix(3.98, 4.16, uPoster) + 0.03 * uTime; return normalize(vec3(cos(a), 0.01, sin(a))); }

// The sky: a last band of light behind the stack, storm cloud above.
vec3 sky(vec3 rd) {
  float y = max(rd.y, 0.0);
  float west = max(dot(normalize(rd.xz), normalize(vec2(0.10, 1.0))), 0.0);
  vec3 c = mix(srgb(0x37639a) * 0.52, srgb(0x081a3c) * 0.34, smoothstep(0.0, 0.50, y));
  c = mix(c, srgb(0xffa467) * 0.74, exp(-17.0 * y) * pow(west, 9.0) * 0.95);
  c += srgb(0xd98a80) * 0.045 * exp(-6.0 * y) * pow(west, 5.0);
  vec2 q = rd.xz / (y + 0.10) * 0.55 + vec2(3.0 + 0.004 * uTime, 1.0);
  q += 0.7 * vec2(cloudy(q * 0.8, 3), cloudy(q * 0.8 + 9.0, 3));
  float n = cloudy(q * vec2(0.8, 1.5), 6), m = cloudy(q * vec2(0.8, 1.5) + vec2(0.05, -0.16), 5);
  float comb = cloudy(q * vec2(2.4, 9.0) + 4.0, 5) - 0.47;
  n += 0.15 * comb;
  float cloud = smoothstep(0.42, 0.64, n) * smoothstep(0.0, 0.07, y);
  float lit = clamp((n - m) * 6.0 + 0.33 + 0.5 * comb, 0.0, 1.0);
  vec3 dark = mix(srgb(0x1c3354) * 0.36, srgb(0x071226) * 0.36, smoothstep(0.0, 0.5, y));
  vec3 edge = mix(mix(srgb(0x55749c) * 0.30, srgb(0xf5a078) * 0.42, smoothstep(0.1, 0.8, west)), srgb(0x3f74b0) * 0.36, smoothstep(0.03, 0.22, y));
  return mix(c, mix(dark, edge, lit * lit), cloud * 0.88);
}

// Wind waves: sharp crests from summed, dragged sines.
float sea(vec2 p, int n) {
  float f = 0.16, s = 0.0, w = 1.0, a = 0.6, sum = 0.0, v = 1.0;
  for (int i = ZERO; i < n; i++) {
    vec2 d = vec2(cos(a), sin(a));
    float x = dot(d, p) * f + uTime * v + float(i) * 1.7, k = exp(sin(x) - 1.0);
    p -= d * k * cos(x) * w * 0.38 / f * 0.32;
    s += k * w; sum += w;
    w *= 0.80; f *= 1.21; v *= 1.08; a += 2.399;
  }
  return s / sum * 3.4 - 1.35;
}

// Hexagonal columns: xy the place in the cell, zw the cell.
vec4 hex(vec2 p) {
  const vec2 s = vec2(1.0, 1.7320508);
  vec4 c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
  vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
  return dot(h.xy, h.xy) < dot(h.zw, h.zw) ? vec4(h.xy, c.xy) : vec4(h.zw, c.zw + 0.5);
}
// One stack: wide at the foot, its columns broken off in steps toward the edge.
float stack(vec3 q, vec2 at, vec2 size, float top, float loose, float drop) {
  float r = length((q.xz - at) / size);
  float side = (r - 1.0) * min(size.x, size.y) - loose - 0.10 * max(top - q.y, 0.0);
  float lid = q.y - top + drop * (0.35 + 3.4 * smoothstep(0.62, 1.05, r));
  return min(max(side, lid), 0.0) + length(max(vec2(side, lid), 0.0));
}
float rock(vec3 q) {
  float far = length(q * vec3(0.82, 1.0, 1.2) - vec3(1.0, 1.0, 0.0)) - 33.0;
  if (far > 3.0) return far;
  vec2 bend = vec2(noise(q * vec3(0.10, 0.05, 0.10)), noise(q * vec3(0.10, 0.05, 0.10) + 7.0)) * 2.6 + vec2(q.y * 0.05, 0.0);
  vec4 h = hex((q.xz + bend) / 1.55);
  vec2 a = abs(h.xy);
  float edge = 1.0 - 2.0 * max(dot(a, vec2(0.5, 0.8660254)), a.x);
  float r1 = hash2(h.zw), r2 = hash2(h.zw + 31.0);
  float loose = (r1 - 0.6) * 2.6, drop = r2 * r2 * 1.9;
  float d = stack(q, vec2(0.5, 1.0), vec2(11.5, 10.0), 11.2, loose, drop);
  d = min(d, stack(q, vec2(7.5, 6.0), vec2(5.0, 4.0), 14.5 - 0.3 * abs(q.x - 7.0), loose, drop));
  d = min(d, stack(q, vec2(-13.5, 1.0), vec2(10.0, 8.0), 6.8, loose, drop));
  d = min(d, stack(q, vec2(-25.0, -3.0), vec2(4.2, 3.8), 2.8, loose, drop));
  // The arch, open to the light behind it, and a stack left standing past it.
  float wing = stack(q, vec2(17.0, 1.0), vec2(10.0, 5.5), 11.6 - 0.18 * (q.x - 8.0), loose, drop);
  wing = max(wing, 4.0 - length((q.xy - vec2(18.4 + 0.12 * q.y, 1.0)) * vec2(1.0, 0.62)) + 0.4 * (r1 - 0.5));
  d = min(d, wing);
  d = min(d, stack(q, vec2(32.0, 0.0), vec2(2.4, 2.2), 7.6, loose * 0.6, drop));
  // Stubs worn down to steps, where the sea has the columns.
  float worn = noise(q.xz * 0.16 + 3.0);
  d = min(d, stack(q, vec2(-3.0, -2.0), vec2(25.0, 11.5), 0.4 + 3.0 * worn * worn + 1.7 * (r2 - 0.5), loose * 1.5, 0.0));
  d = min(d, stack(q, vec2(24.0, -1.0), vec2(9.0, 6.5), 0.2 + 2.6 * worn * worn + 1.7 * (r1 - 0.5), loose * 1.5, 0.0));
  // The cracks between columns, and the joints across them.
  d += 0.62 * smoothstep(0.20, 0.0, edge) + 0.10 * smoothstep(0.10, 0.0, abs(fract(q.y * 0.62 + 5.0 * r1) - 0.5)) * smoothstep(0.5, 0.2, edge);
  // The massive cap over the columns.
  float lump = 2.6 * (rough(q * vec3(0.28, 0.5, 0.28), 4) - 0.5);
  float cap = max(stack(q, vec2(0.3, 1.0), vec2(10.8, 9.5), 11.2, lump, 0.0), 8.0 - q.y + 2.2 * noise(q.xz * 0.45));
  cap = min(cap, max(stack(q, vec2(-13.5, 1.0), vec2(9.3, 7.6), 6.8, lump, 0.0), 4.7 - q.y + 1.6 * noise(q.xz * 0.45)));
  d = smin(d, cap, 0.5);
  return d + 0.22 * (rough(q * 1.4, 4) - 0.5);
}

float box(vec3 q, vec3 b) { vec3 d = abs(q) - b; return length(max(d, 0.0)) + min(max(d.x, max(d.y, d.z)), 0.0); }
float cyl(vec3 q, float r, float h) { vec2 d = vec2(length(q.xz) - r, abs(q.y) - h); return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0); }
/** Folds the plane into the nearest of n spokes. */
void around(inout vec2 p, float n) { float a = atan(p.y, p.x), s = 6.2831853 / n; a -= floor(a / s + 0.5) * s; p = length(p) * vec2(cos(a), sin(a)); }

// What a point belongs to: 1 rock, 2 painted stone, 3 dark iron, 4 glass, 5 roof, 6 the visitor.
vec2 near(vec2 a, float d, float id) { return d < a.x ? vec2(d, id) : a; }
vec2 tower(vec3 q) {
  float bound = cyl(q - vec3(0, 25.5, 0), 4.6, 18.5);
  if (bound > 2.0) return vec2(bound, 2.0);
  vec2 o = vec2(1e5, 0.0);
  float up = clamp((q.y - 10.0) / 25.0, 0.0, 1.0);
  float wide = 2.05 + 1.75 * pow(1.0 - up, 2.3);
  o = near(o, max(length(q.xz) - wide, abs(q.y - 22.5) - 12.6) * 0.9, 2.0);
  o = near(o, cyl(q - vec3(0, 34.6, 0), 2.35 + 0.35 * smoothstep(34.2, 35.0, q.y), 0.42) - 0.05, 2.0);
  o = near(o, cyl(q - vec3(0, 35.2, 0), 3.05, 0.10) - 0.04, 3.0);
  // The gallery's rail.
  vec3 g = q; around(g.xz, 20.0);
  o = near(o, cyl(g - vec3(2.95, 35.8, 0), 0.035, 0.62), 3.0);
  o = near(o, length(vec2(length(q.xz) - 2.95, q.y - 36.42)) - 0.055, 3.0);
  o = near(o, length(vec2(length(q.xz) - 2.95, q.y - 35.95)) - 0.03, 3.0);
  // The lantern room: a low wall, glass between iron bars, a dome.
  o = near(o, cyl(q - vec3(0, 36.1, 0), 1.75, 0.8), 3.0);
  o = near(o, cyl(q - vec3(0, 38.5, 0), 1.60, 1.65), 4.0);
  g = q; around(g.xz, 10.0);
  o = near(o, cyl(g - vec3(1.66, 38.5, 0), 0.07, 1.65), 3.0);
  o = near(o, length(vec2(length(q.xz) - 1.66, q.y - 38.5)) - 0.045, 3.0);
  o = near(o, cyl(q - vec3(0, 40.2, 0), 1.98, 0.12) - 0.04, 3.0);
  vec3 dome = q - vec3(0, 40.3, 0);
  o = near(o, max((length(dome / vec3(1.85, 1.55, 1.85)) - 1.0) * 1.5, -dome.y), 3.0);
  o = near(o, length(q - vec3(0, 42.0, 0)) - 0.32, 3.0);
  o = near(o, cyl(q - vec3(0, 43.0, 0), 0.04, 1.1), 3.0);
  return o;
}
vec2 house(vec3 q) {
  q -= vec3(-14.2, 6.5, 0.2);
  q.xz = mat2(0.955, -0.296, 0.296, 0.955) * q.xz;
  float bound = box(q - vec3(0, 2, 0), vec3(5.4, 3.2, 3.2));
  if (bound > 1.5) return vec2(bound, 2.0);
  vec2 o = vec2(1e5, 0.0);
  float gable = 2.7 + 2.0 * (1.0 - abs(q.z) / 2.3);
  o = near(o, max(box(q - vec3(0, 1.8, 0), vec3(4.2, 3.2, 2.2)), (q.y - gable) * 0.72), 2.0);
  vec2 s = vec2(abs(q.z), q.y) - vec2(0.0, 4.85);
  float slope = dot(s, normalize(vec2(2.0, 2.3)));
  o = near(o, max(abs(slope) - 0.10, max(abs(q.x) - 4.5, abs(q.z) - 2.65)), 5.0);
  o = near(o, box(q - vec3(3.3, 5.1, 0), vec3(0.45, 1.0, 0.5)), 2.0);
  o = near(o, box(q - vec3(-3.4, 5.1, 0), vec3(0.45, 0.9, 0.5)), 2.0);
  return o;
}
// Someone in a long coat at the edge, a case set down beside them.
vec2 visitor(vec3 q) {
  q = (q - vec3(-21.2, 6.35, -1.2)) / 1.25;
  float bound = length(q - vec3(0, 0.9, 0)) - 1.3;
  if (bound > 1.0) return vec2(bound * 1.25, 6.0);
  vec3 m = vec3(abs(q.x), q.yz);
  float coat = max(length(q.xz * vec2(1.0, 1.35)) - mix(0.235, 0.165, smoothstep(0.55, 1.05, q.y)) - 0.045 * smoothstep(1.05, 1.35, q.y), abs(q.y - 0.98) - 0.46) * 0.8;
  float d = min(coat, max(length(m.xz - vec2(0.095, 0.0)) - 0.07, abs(q.y - 0.3) - 0.32));
  d = min(d, max(length(m.xz - vec2(0.225 + 0.10 * (1.4 - q.y), 0.0)) - 0.055, abs(q.y - 1.08) - 0.33));
  d = min(d, min(length((q - vec3(0, 1.63, 0)) * vec3(1.15, 1.0, 1.0)) - 0.12, max(length(q.xz) - 0.06, abs(q.y - 1.5) - 0.1)));
  d = min(d, box(q - vec3(0.52, 0.24, 0), vec3(0.25, 0.22, 0.09)) - 0.02);
  return vec2(d * 1.25, 6.0);
}
vec2 map(vec3 q) {
  vec2 o = vec2(rock(q), 1.0);
  vec2 t = tower(q); if (t.x < o.x) o = t;
  t = house(q); if (t.x < o.x) o = t;
  t = visitor(q); if (t.x < o.x) o = t;
  return o;
}

// Sea fog: a thin haze, and banks lying on the water behind the stack.
vec2 mist(vec3 q) {
  vec3 w = q * vec3(0.026, 0.07, 0.020) + vec3(0.02 * uTime, 0.0, 0.004 * uTime);
  float n = rough(w + 0.9 * noise(w * 1.7), 5);
  float top = 2.0 + 15.0 * smoothstep(0.35, 0.8, noise(q.xz * 0.018 + vec2(0.01 * uTime, 2.0)));
  float bank = smoothstep(1.0, 0.1, q.y / top + 1.1 * (0.55 - n)) * smoothstep(-22.0, 14.0, q.z);
  // Spindrift along the waterline.
  float drift = 0.10 * exp(-max(q.y, 0.0) / 1.5) * smoothstep(0.35, 0.7, noise(q * vec3(0.35, 0.6, 0.35))) * exp(-pow((q.z + 12.0) / 4.0, 2.0)) * smoothstep(38.0, 28.0, abs(q.x - 3.0));
  return vec2(0.0005 + 0.0016 * smoothstep(0.35, 0.7, n), 0.040 * bank + drift);
}

// A swell bursting on the rock: flung up in a fan, its edge fraying into drops. Answers how much it hides, and how
// much light it holds.
vec2 burst(vec3 q, float k, float tall, float wide) {
  float h = q.y + 1.5;
  if (h < 0.0 || h > tall * 1.6 || abs(q.x) > wide * 3.6) return vec2(0.0);
  float up = h / tall, fan = (q.x - 0.16 * tall * up * up) / (wide * (0.70 + 0.95 * up)), rise = uTime * 0.25;
  float torn = 0.52 + 0.55 * noise(vec2(fan * 2.3 + k * 7.0, 0.25 * rise)) + 0.32 * noise(vec2(fan * 7.0 + k, 3.0)) + 0.18 * noise(vec2(fan * 19.0, k));
  float left = 1.0 - up / max(torn * exp(-0.75 * fan * fan), 0.02);
  float jets = cloudy(vec2(fan * 15.0, h * 0.55 - 2.0 * rise) + k * 3.0, 5), spatter = cloudy(vec2(q.x, h - 3.0 * rise) * 2.4 + k, 4);
  float thick = clamp(left * 1.15 + 1.5 * (jets - 0.50) + 1.1 * (spatter - 0.50), 0.0, 1.0);
  return vec2(smoothstep(0.02, 0.60, thick) * smoothstep(-0.9, 0.1, left) * smoothstep(-0.4, 1.6, q.y), 0.30 + 0.9 * jets * mix(0.55, 1.1, clamp(up, 0.0, 1.0)) + 0.25 * (spatter - 0.4));
}

// The two beams: samples gathered where the sight line crosses each.
vec3 beams(vec3 ro, vec3 rd, float end) {
  vec3 sum = vec3(0.0);
  vec3 way = beamWay();
  for (int k = ZERO; k < 2; k++) {
    vec3 d = k == 0 ? way : -way, w = ro - LAMP;
    float b = dot(rd, d), e = dot(d, w), f = dot(rd, w), g = max(1.0 - b * b, 1e-4);
    float s = clamp((e - b * f) / g, 0.0, 400.0);
    float mid = dot(LAMP + d * s - ro, rd);
    float breadth = 2.3 * (1.0 + 0.030 * s) / max(sqrt(g), 0.1);
    float c = dot(d, -rd), phase = 0.32 / pow(1.25 - c, 1.9);
    const int N = 9;
    for (int i = ZERO; i < N; i++) {
      float t = mid + breadth * (2.0 * (float(i) + rand()) / float(N) - 1.0);
      if (t < 0.0 || t > end) continue;
      vec3 q = ro + rd * t;
      float a = dot(q - LAMP, d);
      if (a < 0.0) continue;
      float r = 1.0 + 0.030 * a;
      vec3 off = q - LAMP - d * a;
      vec3 m = q * vec3(0.10, 0.16, 0.10) + vec3(0.05 * uTime, 0.0, 0.0);
      float x = dot(off, off) / (r * r), smoke = 0.42 + 1.05 * smoothstep(0.26, 0.76, rough(m * 1.2 + 1.2 * noise(m * 1.9), 6));
      sum += (0.75 * exp(-2.6 * x) + 0.30 * exp(-0.8 * x)) / pow(r, 1.5) * exp(-0.0050 * a) * smoke * phase * 2.0 * breadth / float(N);
    }
  }
  return sum * srgb(0xffc878) * 0.36;
}

// A surface's own light; its gloss, in [shine], is for the sky it mirrors.
vec3 stone(vec3 q, vec3 n, float id, vec3 rd, float occ, out float shine) {
  vec3 base = vec3(0.05);
  float gloss = 0.05;
  if (id < 1.5) {
    float grain = 0.55 * rough(q * vec3(2.5, 1.2, 2.5), 6) + 0.45 * rough(q * vec3(6.0, 2.0, 6.0) + 9.0, 4);
    base = mix(srgb(0x2a2d33), srgb(0x7a7a7a), grain * grain * 1.5);
    float wet = smoothstep(5.0, 1.0, q.y + 2.0 * noise(q.xz * 0.4));
    base *= mix(1.0, 0.45, wet);
    gloss = mix(0.06, 0.55, wet);
    float turf = smoothstep(0.55, 0.85, n.y + 0.3 * (grain - 0.5)) * smoothstep(4.0, 5.6, q.y);
    base = mix(base, srgb(0x4b5230), turf * 0.85);
    // Guano and lichen run down from the ledges.
    base = mix(base, srgb(0xa9a99c), 0.35 * smoothstep(0.62, 0.8, noise(q * vec3(1.6, 0.25, 1.6))) * smoothstep(3.0, 8.0, q.y));
  } else if (id < 2.5) {
    float streak = noise(vec3(q.x * 2.2, q.y * 0.18, q.z * 2.2)) * 0.6 + 0.4 * rough(q * 1.7, 3);
    base = mix(srgb(0xe9e4d8), srgb(0x8d8a80), smoothstep(0.35, 0.8, streak));
    if (length(q.xz) < 5.0 && q.y > 9.0) {
      // Faded red bands, rust under the gallery, a course line every meter.
      float band = step(0.5, fract((q.y - 11.0) / 9.2 + 0.006 * noise(q.xz * 3.0)));
      base = mix(base, srgb(0x93302a) * (0.65 + 0.6 * streak), band * 0.92);
      base = mix(base, srgb(0x4a2a1c), 0.65 * smoothstep(5.0, 0.0, 34.5 - q.y) * smoothstep(0.45, 0.75, noise(vec3(q.x * 4.0, q.y * 0.12, q.z * 4.0))));
      base *= 1.0 - 0.18 * smoothstep(0.08, 0.0, abs(fract(q.y) - 0.5));
    }
  } else if (id < 3.5) { base = srgb(0x1c2226); gloss = 0.3; }
  else if (id < 5.5 && id > 4.5) { base = srgb(0x2b3138) * (0.7 + 0.5 * step(0.5, fract(q.y * 3.0))); gloss = 0.25; }
  else if (id > 5.5) base = srgb(0x1a1c22);

  vec3 up = mix(srgb(0x223650), srgb(0x5f86b4), 0.5 + 0.5 * n.y) * 0.34;
  vec3 back = srgb(0xffb084) * 0.55 * pow(max(dot(n, normalize(vec3(0.25, 0.12, 1.0))), 0.0), 1.2);
  vec3 left = srgb(0x8fb4e0) * (id < 1.5 ? 1.05 : 0.46) * pow(max(dot(n, normalize(vec3(-0.80, 0.30, -0.52))), 0.0), id < 1.5 ? 1.6 : 1.0);
  vec3 toLamp = LAMP - q; float dl = length(toLamp);
  vec3 lamp = srgb(0xffc67a) * 26.0 / (dl * dl + 30.0) * max(dot(n, toLamp / dl) * 0.7 + 0.3, 0.0) * smoothstep(34.0, 20.0, q.y);
  // The house's lit window lights the turf before it.
  vec3 toRoom = vec3(-12.0, 8.0, -3.0) - q; float dr = length(toRoom);
  vec3 room = srgb(0xffb050) * 1.5 * max(dot(n, toRoom / dr), 0.0) / (1.0 + dr * dr);
  vec3 c = base * (up * occ + back * occ + left * occ + lamp * occ * 0.7 + (id < 1.5 ? room : vec3(0.0)));
  shine = gloss * (0.06 + 0.9 * pow(1.0 - max(dot(-rd, n), 0.0), 4.0)) * occ;
  return c;
}

vec3 scene(vec2 p, vec2 uv) {
  p.x = -p.x;
  vec3 ro = mix(vec3(-18.0, 3.4, -92.0), vec3(1.0, 3.6, -108.0), uPoster);
  vec3 to = ro + mix(vec3(0.0, 16.5, 96.0), vec3(0.0, 30.5, 108.0), uPoster);
  vec3 rd = ray(p, ro, to, mix(1.55, 1.30, uPoster));

  // The stack and what stands on it.
  float t = 62.0, id = 0.0;
  bool hit = false;
  for (int i = ZERO; i < 220; i++) {
    vec2 m = map(ro + rd * t);
    if (m.x < 0.0003 * t || (i > 210 && m.x < 0.3)) { hit = true; id = m.y; break; }
    t += min(m.x * (0.42 + 0.30 * rand()), 8.0); // uneven steps, so no contour lines
    if (t > 150.0) break;
  }
  if (!hit) t = 1e5;

  // The sea.
  float ts = 1e5;
  if (rd.y < 0.01) {
    float s = max((2.3 - ro.y) / min(rd.y, -1e-4), 0.0);
    for (int i = ZERO; i < 70; i++) {
      vec3 q = ro + rd * s;
      float d = q.y - sea(q.xz, 12);
      if (d < 0.002 * s) { ts = s; break; }
      s += max(d * 0.75, 0.004 * s);
      if (s > 900.0) break;
    }
    if (ts > 1e4 && rd.y < -0.0005) ts = -ro.y / rd.y;
  }

  float end = min(t, ts);
  vec3 c = vec3(0.0), n = vec3(0, 1, 0), look = rd, q = ro + rd * min(end, 2000.0);
  float share = 1.0, h = 0.0, occ = 1.0;
  bool water = ts < t;
  if (end < 1e4) {
    // One loop finds either surface's normal.
    float e = water ? 0.02 + 0.0012 * ts : 0.0006 * t;
    int fine = ts < 40.0 ? 26 : (ts < 120.0 ? 20 : 14);
    vec3 g = vec3(0.0);
    for (int i = ZERO; i < (water ? 4 : 8); i++) {
      if (i == 4) n = normalize(g);
      float far = 0.22 * float((i - 3) * (i - 3));
      vec3 k = 0.5773 * (2.0 * vec3((((i + 3) >> 1) & 1), ((i >> 1) & 1), (i & 1)) - 1.0);
      vec3 a = q + (i < 4 ? k * e : n * far);
      float d = water ? a.y - sea(a.xz, fine) : map(a).x;
      if (i < 4) g += k * d; else occ -= max(far - d, 0.0) * 0.55 / (1.0 + far * 1.6);
    }
    if (water) n = normalize(g);
    occ = clamp(occ, 0.08, 1.0);
  }
  if (water) {
    n = normalize(mix(n, vec3(0, 1, 0), 1.0 - exp(-ts * 0.0016)) + 0.03 * randSphere());
    h = q.y;
    look = reflect(rd, n); look.y = abs(look.y) + 0.01; look = normalize(look);
    float fr = 0.02 + 0.98 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0);
    c = (srgb(0x07304a) * 0.20 + srgb(0x1a6a78) * 0.16 * smoothstep(0.1, 1.9, h)) * (1.0 - fr);
    // White water: torn crests, streaks down the wind, and a wash around the stack.
    float shore = min((length((q.xz - vec2(-5.0, 1.0)) / vec2(20.0, 11.5)) - 1.0) * 11.5, min((length((q.xz - vec2(-25.0, -3.0)) / 5.6) - 1.0) * 5.6, min((length((q.xz - vec2(16.0, 1.0)) / vec2(12.5, 8.0)) - 1.0) * 8.0, length(q.xz - vec2(32.0, 0.0)) - 4.0)));
    vec2 w = q.xz + 0.8 * vec2(noise(q.xz * 0.7), noise(q.xz * 0.7 + 5.0));
    float lace = cloudy(w * 0.9, 5), web = 1.0 - abs(2.0 * cloudy(w * vec2(1.5, 0.9) + 11.0, 4) - 0.95);
    float foam = smoothstep(0.9, 2.0, h) * smoothstep(0.42, 0.66, lace);
    foam = max(foam, 0.38 * smoothstep(0.80, 1.0, web) * smoothstep(0.48, 0.70, noise(q.xz * 0.09)) * smoothstep(0.35, 0.6, lace));
    foam = max(foam, smoothstep(10.0, 0.0, shore + 9.0 * (lace - 0.35)) * smoothstep(0.30, 0.60, lace + 0.3 * smoothstep(3.0, 0.0, shore)));
    foam = clamp(foam, 0.0, 1.0) * 0.9;
    c = mix(c, srgb(0xa9c3e0) * mix(0.30, 0.13 + 0.12 * lace, smoothstep(60.0, 80.0, ts)), foam);
    share = fr * (1.0 - foam);
    // The stack and the tower stand in the water; the lamp breaks up along the waves.
    vec3 s = q + look * max((-2.0 - q.z) / max(look.z, 0.02), 0.0);
    float solid = max(smoothstep(28.0, 22.0, abs(s.x)) * smoothstep(12.0, 7.0, s.y), smoothstep(3.6, 2.4, abs(s.x)) * smoothstep(42.0, 34.0, s.y));
    if (q.z > -6.0) solid = 0.0;
    share *= 1.0 - 0.85 * solid;
    float gleam = max(dot(look, normalize(LAMP - q)), 0.0);
    c += fr * (srgb(0xffc56e) * 9.0 * pow(gleam, 700.0) + srgb(0xffb765) * 0.20 * pow(gleam, 80.0));
  } else if (hit) {
    if (id > 3.5 && id < 4.5) {
      // The lit lens behind the glass.
      c = srgb(0xffc36a) * (2.0 + 16.0 * exp(-pow((q.y - LAMP.y) / 0.9, 2.0)));
      share = 0.0;
    } else c = stone(q, n, id, rd, occ, share);
    look = normalize(reflect(rd, normalize(n + 0.25 * randSphere())));
    // Low on the rock, the sea and the next column stand before the afterglow.
    if (id < 1.5) share *= smoothstep(-0.05, 0.55, look.y) * 0.8;
    // The windows: one still lit in the tower, one in the house.
    if (id > 1.5 && id < 2.5) {
      float w = 0.0, o = 0.0;
      if (length(q.xz) < 5.0 && q.y > 9.0) {
        float a = (atan(q.z, q.x) + 1.75) * length(q.xz);
        w = step(abs(a), 0.36) * step(abs(q.y - 28.2), 0.66);
        o = step(abs(a), 0.36) * step(abs(q.y - 20.6), 0.66);
      } else {
        vec3 l = q - vec3(-14.2, 6.5, 0.2); l.xz = mat2(0.955, -0.296, 0.296, 0.955) * l.xz;
        if (l.z < -2.0) {
          w = step(abs(l.x - 1.9), 0.48) * step(abs(l.y - 1.75), 0.55) * step(0.045, abs(l.x - 1.9)) * step(0.04, abs(l.y - 1.85));
          o = max(step(abs(l.x + 2.3), 0.48) * step(abs(l.y - 1.75), 0.55), step(abs(l.x + 0.1), 0.52) * step(l.y, 2.15));
        }
      }
      c = mix(mix(c, srgb(0x0a1018) * 0.2, o), srgb(0xffb04e) * 2.6, w);
      share *= 1.0 - max(w, o);
    }
  }
  c += share * sky(look);

  // The air between: fog lit by the sky and by the lamp, spray at the rock's foot.
  float far = min(end, 420.0), through = 1.0;
  vec3 air = vec3(0.0);
  float glow = pow(max(dot(normalize(rd.xz), normalize(vec2(0.10, 1.0))), 0.0), 14.0) * exp(-9.0 * max(rd.y, 0.0));
  vec3 haze = mix(srgb(0x4a76b0) * 0.30, srgb(0xf09a74) * 0.40, 0.55 * glow);
  const int N = 22;
  for (int i = ZERO; i < N; i++) {
    float a = (float(i) + rand()) / float(N), s = far * a * a, ds = far * 2.0 * a / float(N);
    vec3 v = ro + rd * s;
    vec2 m = mist(v);
    float d = m.x + m.y, bank = m.y / d;
    // The banks take the sky's blue on top and the afterglow through their thin edges.
    vec3 light = mix(haze, mix(srgb(0x345a8c), srgb(0x7fa2cc), clamp(v.y / 12.0, 0.0, 1.0)) * 0.30, bank);
    v -= LAMP;
    light += srgb(0xffc67a) * 34.0 / (dot(v, v) + 60.0);
    float k = exp(-d * ds);
    air += through * (1.0 - k) * light;
    through *= k;
  }
  // The bursts stand before it, the farthest first.
  for (int i = ZERO; i < 5; i++) {
    vec4 b = i == 0 ? vec4(30.0, -5.0, 8.5, 3.4) : (i == 1 ? vec4(-28.0, -7.0, 13.5, 4.2) : (i == 2 ? vec4(10.0, -13.0, 5.0, 3.6) : (i == 3 ? vec4(-23.5, -11.0, 5.5, 4.6) : vec4(-7.0, -14.0, 2.8, 5.0))));
    float s = (b.y + 0.8 * (rand() - 0.5) - ro.z) / max(rd.z, 0.2);
    if (s > end + 1.5) continue;
    vec3 v = ro + rd * s;
    vec2 m = burst(v - vec3(b.x, 0.0, 0.0), float(i) + 1.3, b.z, b.w);
    vec3 white = mix(srgb(0x4a6890) * 0.30, mix(srgb(0xb8cce6), srgb(0xf0c4bc), 0.35 * smoothstep(0.6, 0.0, m.x)) * 0.52, clamp(m.y, 0.0, 1.0));
    air = mix(air, white, m.x * 0.92); through *= 1.0 - m.x * 0.92;
  }
  c = c * through + air;

  // The glow round the lamp, then its beams.
  vec3 v = LAMP - ro; float along = dot(v, rd), off = sqrt(max(dot(v, v) - along * along, 0.01));
  if (along < end + 3.0) c += srgb(0xffb761) * (0.42 / (off + 0.5) + 0.9 / (off * off + 0.9)) * 0.42;
  c += beams(ro, rd, end);
  return c * 1.5;
}
