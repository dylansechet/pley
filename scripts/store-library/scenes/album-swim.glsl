// Night Swim: a lit pool from straight above, one swimmer crossing it, pink light on the deck.
// Variant 1, Ada Vale's picture: the same pool from its edge, somebody with headphones on at the end of the
// diving board.

const float DEEP = 1.5;
const mat2 LEAN = mat2(0.970, -0.242, 0.242, 0.970);
const vec2 SWIMMER = vec2(2.35, -2.05);
// Loops that count to a uniform are kept as loops, which compiles far faster than one long shader.
#define KEPT int(min(uTime, 0.0))

// The pool's walls, in meters: negative inside.
float pool(vec2 x) {
  vec2 q = abs(x - vec2(-1.0, -2.3)) - vec2(5.35, 5.8) + 0.5;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.5;
}
// The water's surface: a dozen small waves crossing. Its slope, and how the slope changes (xx, yy, xy).
void swell(vec2 x, out vec2 g, out vec3 h) {
  g = vec2(0.0); h = vec3(0.0);
  x += 0.22 * vec2(sin(x.y * 0.9 + 0.3 * uTime), sin(x.x * 0.8 + 1.7 - 0.25 * uTime));
  for (int i = 0; i < 13 + KEPT; i++) {
    float f = float(i), a = f * 2.399 + 0.5 * hash1(f * 3.1), k = 4.2 * pow(1.135, f);
    vec2 d = vec2(cos(a), sin(a));
    float s = dot(d, x) * k + hash1(f * 7.7) * 6.28 + uTime * 0.55 * sqrt(k), much = 0.74 * pow(k, -1.10);
    g += d * cos(s) * much;
    h -= vec3(d.x * d.x, d.y * d.y, d.x * d.y) * sin(s) * much * k;
  }
}
vec2 slope(vec2 x) {
  vec2 g; vec3 h;
  swell(x, g, h);
  if (uV < 0.5) {
    // The swimmer's wake, spreading behind.
    vec2 s = x - SWIMMER;
    float behind = max(-s.x, 0.0), arm = abs(s.y) - 0.12 - 0.30 * behind;
    g += vec2(0.32, sign(s.y)) * 0.30 * cos(arm * 14.0) * exp(-arm * arm * 6.0) * smoothstep(0.0, 0.5, behind) * exp(-0.42 * behind);
  }
  return g;
}
// The light the waves gather on the floor. A ray that lands at [f] came through some point above; each sample
// looks for one from its own start, so folds of light lie over each other as they do in a real pool.
vec3 lace(vec2 f, float deep) {
  float k = 0.36 * deep;
  vec2 s = f + 0.42 * (rand2() - 0.5) * deep, g;
  vec3 h;
  for (int i = 0; i < 5 + KEPT; i++) {
    swell(s, g, h);
    vec2 e = s + k * g - f;
    mat2 j = mat2(1.0 + k * h.x, k * h.z, k * h.z, 1.0 + k * h.y);
    float d = determinant(j);
    d = abs(d) < 0.25 ? (d < 0.0 ? -0.25 : 0.25) : d;
    s -= clamp(vec2(j[1][1] * e.x - j[1][0] * e.y, j[0][0] * e.y - j[0][1] * e.x) / d, -0.12, 0.12);
  }
  swell(s, g, h);
  if (length(s + k * g - f) > 0.03) return vec3(0.35);
  // Each color bends a little differently.
  vec3 c = k * vec3(0.94, 1.0, 1.06);
  return min(0.55 / (abs((1.0 + c * h.x) * (1.0 + c * h.y) - c * c * h.z * h.z) + 0.045), vec3(5.0));
}
// Lamps set in the walls, under water.
float lamps(vec2 x) {
  float s = 0.0;
  for (int i = 0; i < 4; i++) {
    vec2 at = i < 2 ? vec2(4.30, i == 0 ? 1.2 : -2.9) : vec2(i == 2 ? -3.2 : 0.9, 3.45);
    vec2 d = x - at;
    s += 1.0 / (0.35 + dot(d, d));
  }
  return s;
}
float limb(vec2 p, vec2 a, vec2 b, float ra, float rb) { vec2 q = p - a, d = b - a; float h = clamp(dot(q, d) / dot(d, d), 0.0, 1.0); return length(q - d * h) - mix(ra, rb, h); }
float oval(vec2 p, vec2 at, vec2 r) { return (length((p - at) / r) - 1.0) * min(r.x, r.y); }
// The swimmer from above, in a front crawl, head to the right: how far from the body, and which part it is
// (0 skin, 1 the suit, 2 the cap).
vec2 body(vec2 s) {
  float kick = 0.05 * sin(uTime * 5.0);
  // Shoulders rolled to the reaching arm, a narrow waist, hips, then the legs' long taper.
  float d = limb(s, vec2(-0.05, 0.03), vec2(-0.22, 0.00), 0.150, 0.170);
  d = smin(d, limb(s, vec2(-0.02, 0.13), vec2(-0.08, -0.15), 0.080, 0.080), 0.08);
  d = smin(d, limb(s, vec2(-0.22, 0.0), vec2(-0.50, -0.005), 0.165, 0.118), 0.08);
  d = smin(d, limb(s, vec2(-0.52, 0.0), vec2(-0.72, 0.0), 0.122, 0.150), 0.08);
  float legs = smin(limb(s, vec2(-0.74, 0.070), vec2(-1.14, 0.085), 0.090, 0.060), limb(s, vec2(-1.14, 0.085), vec2(-1.50, 0.075 + kick), 0.060, 0.036), 0.05);
  legs = smin(legs, smin(limb(s, vec2(-0.74, -0.070), vec2(-1.14, -0.080), 0.090, 0.060), limb(s, vec2(-1.14, -0.080), vec2(-1.48, -0.110 - kick), 0.060, 0.036), 0.05), 0.02);
  legs = smin(legs, min(limb(s, vec2(-1.50, 0.075 + kick), vec2(-1.68, 0.095 + kick), 0.036, 0.022), limb(s, vec2(-1.48, -0.110 - kick), vec2(-1.66, -0.135 - kick), 0.036, 0.022)), 0.03);
  d = smin(d, legs, 0.05);
  // One arm long in front, the other bent and coming over.
  d = smin(d, limb(s, vec2(-0.02, 0.17), vec2(0.30, 0.205), 0.066, 0.048), 0.06);
  d = smin(d, limb(s, vec2(0.30, 0.205), vec2(0.60, 0.150), 0.047, 0.031), 0.03);
  d = smin(d, limb(s, vec2(0.60, 0.150), vec2(0.735, 0.120), 0.036, 0.018), 0.02);
  d = smin(d, limb(s, vec2(-0.10, -0.18), vec2(-0.20, -0.42), 0.062, 0.050), 0.05);
  d = smin(d, limb(s, vec2(-0.20, -0.42), vec2(0.05, -0.50), 0.047, 0.032), 0.03);
  d = smin(d, limb(s, vec2(0.05, -0.50), vec2(0.17, -0.505), 0.034, 0.018), 0.02);
  float neck = limb(s, vec2(0.0, 0.0), vec2(0.12, 0.0), 0.075, 0.065), cap = oval(s, vec2(0.215, -0.005), vec2(0.128, 0.098));
  d = smin(d, neck, 0.05);
  float suit = max(d, max(s.x + 0.12 + 0.10 * smoothstep(0.06, 0.14, abs(s.y)), -0.80 - s.x + 0.35 * abs(s.y)));
  return cap < d ? vec2(cap, 2.0) : vec2(d, suit < 0.0 ? 1.0 : 0.0);
}
vec3 water(vec2 x) {
  // The surface round this point, and the floor seen through it.
  vec2 g = slope(x), f = x - g * DEEP * 0.26;
  float wall = -pool(f), deep = DEEP * smoothstep(0.0, 0.05, wall), glow = lamps(f);
  vec3 light = lace(f, max(deep, 0.1));
  light = mix(vec3(0.62), light, 0.55 + 0.45 * smoothstep(0.20, 0.75, noise(x * 0.55 + 4.0)));
  // Small square tiles, with dark lines to swim along.
  vec2 cell = f / 0.17, id = floor(cell), q = abs(fract(cell) - 0.5);
  float grout = smoothstep(0.43, 0.48, max(q.x, q.y));
  vec3 tile = mix(srgb(0x79dfe4), srgb(0xb9fff2), hash2(id)) * mix(1.0, 0.66, grout);
  float lane = min(abs(f.y + 3.30), abs(f.y - 0.30));
  tile = mix(tile, srgb(0x0a3f7a), smoothstep(0.19, 0.17, lane) * smoothstep(0.75, 0.80, wall));
  vec3 c = tile * mix(srgb(0x1b52e8) * 0.8, srgb(0x35dfe6), smoothstep(0.15, 1.1, glow)) * (0.120 + 0.50 * glow) * (0.18 + 0.82 * light);
  // The water's own blue, violet where the lamps don't reach.
  c = mix(c, mix(srgb(0x2414a8) * 0.16, srgb(0x0b56e0) * 0.22, smoothstep(0.1, 0.8, glow)), 0.36);
  vec2 s = x - SWIMMER;
  c *= mix(0.22, 1.0, smoothstep(-0.05, 0.22, body(f + vec2(0.30, 0.46) - SWIMMER).x));
  // A tube of neon over the deck, bent into loops by the waves that lean its way.
  vec2 lean = g + 0.05 * (vec2(noise(x * 4.0 + uTime * 0.5), noise(x * 4.0 + 23.0 - uTime * 0.5)) - 0.5);
  float tube = abs(dot(lean, vec2(0.79, 0.61)) + 0.13), ends = abs(dot(lean, vec2(-0.61, 0.79)) + 0.02) - 0.13;
  float seen = smoothstep(3.6, 1.2, length((x - vec2(3.7, 0.2)) * vec2(1.25, 0.75)));
  c += seen * smoothstep(0.03, -0.03, ends) * (srgb(0xff6fb0) * 1.5 * smoothstep(0.022, 0.008, tube) + srgb(0xff2f8f) * 0.16 * exp(-26.0 * tube));
  // The moon on the dark end, broken by the ripples: whole at its middle, crumbs at its edge.
  vec2 m = x - vec2(-2.65, -2.75);
  vec2 crumbs = vec2(noise(x * vec2(6.0, 13.0) + uTime), noise(x * vec2(6.0, 13.0) + 31.0 - uTime)) - 0.5;
  float spot = length(m + g * vec2(0.7, 1.2) + crumbs * vec2(0.8, 1.5));
  c += srgb(0xffe9d2) * (0.95 * smoothstep(0.42, 0.30, spot) + 0.040 * exp(-1.1 * dot(m, m)));
  // The swimmer: wet skin in the lamps' light, a dark suit, a pale cap; the legs a little under water.
  float under = smoothstep(-0.55, -1.35, s.x);
  vec2 at = s + g * mix(0.015, 0.09, under), b = body(at);
  if (b.x < 0.02) {
    vec2 e = vec2(0.006, 0.0), up = vec2(body(at + e.xy).x - body(at - e.xy).x, body(at + e.yx).x - body(at - e.yx).x) / 0.012;
    vec3 n = normalize(vec3(up * smoothstep(-0.13, 0.0, b.x) * 1.5, 0.85));
    vec3 skin = b.y > 1.5 ? srgb(0xffe3d6) : b.y > 0.5 ? srgb(0x1a1238) : srgb(0xb98370);
    vec3 lit = srgb(0x7fe9ee) * (0.14 + 0.80 * max(dot(n, normalize(vec3(0.85, -0.25, 0.25))), 0.0)) + srgb(0xff7db4) * 1.25 * max(dot(n, normalize(vec3(0.30, 0.85, 0.42))), 0.0) + srgb(0x5a6cff) * 0.20 * n.z;
    lit += (b.y > 1.5 ? 0.35 : 0.0) * srgb(0xffd9e6);
    float shine = pow(max(dot(n, normalize(vec3(0.25, 0.62, 0.75))), 0.0), 26.0) * (0.4 + 0.9 * noise(at * vec2(16.0, 30.0)));
    vec3 who = skin * lit * 0.85 + srgb(0xffb0d6) * 0.55 * shine;
    who = mix(who, c * 0.8, 0.62 * under);
    c = mix(c, who, smoothstep(0.008, -0.008, b.x));
  }
  // White water: off the feet, round the hand going in, along the body, and the trail behind.
  vec2 u = s;
  float froth = fbm(u * vec2(7.0, 10.0) + 3.0 + vec2(uTime, 0.0), 6), beads = fbm(u * 34.0 + 9.0, 3);
  float feet = exp(-dot((u + vec2(1.78, 0.02)) * vec2(2.6, 4.2), (u + vec2(1.78, 0.02)) * vec2(2.6, 4.2)));
  float hand = exp(-dot((u - vec2(0.72, 0.12)) * vec2(5.0, 7.0), (u - vec2(0.72, 0.12)) * vec2(5.0, 7.0)));
  float trail = exp(-dot((u + vec2(2.75, 0.03)) * vec2(0.80, 3.4), (u + vec2(2.75, 0.03)) * vec2(0.80, 3.4)));
  float beside = exp(-max(b.x, 0.0) * 26.0) * smoothstep(-1.6, 0.2, u.x);
  float white = smoothstep(0.62, 1.02, froth * 0.75 + 0.30 * beads + 0.72 * max(max(feet, 0.60 * trail), max(0.80 * hand, 0.42 * beside)) - 0.17);
  return mix(c, mix(srgb(0xbdf3ff), srgb(0xffb9dc), smoothstep(0.0, 0.5, u.y)) * (0.42 + 0.45 * glow), white * smoothstep(-0.03, 0.02, b.x + 0.05 * under) * 0.92);
}
vec3 deck(vec2 x, float edge) {
  // Pale stone round the edge, then dark boards; neon from the right.
  float board = fract(x.y / 0.42), line = smoothstep(0.03, 0.05, board) * smoothstep(0.0, 0.02, 1.0 - board);
  vec3 stone = srgb(0x8f8aa8) * (0.7 + 0.5 * fbm(x * 6.0, 4)), wood = srgb(0x3a2f4d) * (0.55 + 0.7 * fbm(x * vec2(1.2, 14.0) + floor(x.y / 0.42) * 7.0, 4)) * line;
  float coping = smoothstep(0.56, 0.54, edge);
  vec3 c = mix(wood, stone * mix(0.45, 1.0, smoothstep(0.0, 0.012, abs(fract((x.x + x.y) / 1.1) - 0.5) - 0.003)), coping);
  vec2 n = x - vec2(5.9, 3.4);
  vec3 light = srgb(0xff2a86) * 1.5 / (1.0 + 0.16 * dot(n, n)) + srgb(0x3b2cff) * 0.16;
  light += srgb(0x37e6e0) * 0.85 * exp(-edge * 2.4) * (0.6 + 0.4 * lamps(x));
  c *= light;
  // Water splashed over the stones.
  float wet = smoothstep(0.46, 0.66, fbm(x * 1.4 + 5.0, 5) + 0.12 * (1.0 - edge));
  return mix(c, c * 0.40 + srgb(0xff4f9e) * 0.05 * noise(x * 3.0), wet);
}

// ---- Ada Vale's picture ----
const float BOARD = 7.4;       // how far off the diving board stands
const float RIM = 3.7;         // the pool's right side
const float BACK = 15.0;       // its far end
const vec3 TUBE = vec3(-0.9, 2.55, 18.6);
// The one on the board, sitting sideways to us and facing left, from the board's top at the hip: how far from
// them, and what it is (0 clothes, 1 skin, 2 hair, 3 the headphones).
vec2 sitting(vec2 m) {
  m.x = -m.x;
  float swing = 0.035 * sin(uTime * 1.1);
  // A loose jacket, leaning back on one hand.
  float d = limb(m, vec2(0.02, 0.13), vec2(-0.050, 0.34), 0.140, 0.128);
  d = smin(d, limb(m, vec2(-0.050, 0.34), vec2(-0.045, 0.53), 0.132, 0.112), 0.06);
  d = smin(d, limb(m, vec2(-0.045, 0.53), vec2(-0.010, 0.62), 0.092, 0.060), 0.05);
  d = smin(d, limb(m, vec2(-0.075, 0.555), vec2(-0.190, 0.315), 0.070, 0.056), 0.03);
  d = smin(d, limb(m, vec2(-0.190, 0.315), vec2(-0.235, 0.065), 0.054, 0.036), 0.02);
  // Bare legs, one swung out.
  float legs = smin(limb(m, vec2(0.04, 0.090), vec2(0.455, 0.105), 0.100, 0.068), limb(m, vec2(0.455, 0.095), vec2(0.500 + swing, -0.330), 0.066, 0.036), 0.03);
  legs = smin(legs, limb(m, vec2(0.462, -0.03), vec2(0.480 + 0.5 * swing, -0.13), 0.060, 0.056), 0.04);
  legs = smin(legs, limb(m, vec2(0.495 + swing, -0.350), vec2(0.625 + swing, -0.415), 0.036, 0.018), 0.03);
  legs = min(legs, smin(limb(m, vec2(0.440, 0.080), vec2(0.385 - swing, -0.345), 0.062, 0.035), limb(m, vec2(0.380 - swing, -0.365), vec2(0.500 - swing, -0.445), 0.035, 0.018), 0.03));
  // The head, tipped down to the water: brow, nose, lips and chin.
  vec2 h = m - vec2(0.045, 0.815);
  h = mat2(0.951, 0.309, -0.309, 0.951) * h;
  float head = oval(h, vec2(0.0, 0.010), vec2(0.092, 0.108));
  head = smin(head, limb(h, vec2(0.030, -0.060), vec2(0.068, -0.090), 0.040, 0.020), 0.030);
  head = smin(head, limb(h, vec2(0.086, 0.012), vec2(0.114, -0.018), 0.008, 0.011), 0.018);
  head = smin(head, length(h - vec2(0.088, -0.052)) - 0.012, 0.014);
  head = smin(head, limb(m, vec2(-0.010, 0.62), vec2(0.028, 0.745), 0.052, 0.046), 0.03);
  float hand = limb(m, vec2(-0.235, 0.045), vec2(-0.270, 0.022), 0.030, 0.020);
  // Hair cut at the jaw.
  float hair = max(oval(h, vec2(-0.022, 0.030), vec2(0.112, 0.112)), h.x - 0.062 - 0.25 * h.y);
  hair = smin(hair, limb(h, vec2(-0.066, 0.0), vec2(-0.062, -0.092), 0.066, 0.052), 0.04);
  float phones = min(length(h - vec2(-0.010, -0.012)) - 0.047, max(abs(length(h - vec2(-0.012, 0.028)) - 0.122) - 0.011, -h.y + 0.0));
  vec2 r = vec2(d, 0.0);
  float bare = min(min(legs, head), hand);
  // Shorts to the middle of the thigh.
  if (bare < r.x && !(m.x < 0.26 && m.y < 0.25)) r = vec2(bare, 1.0); else r.x = min(r.x, bare);
  if (hair < r.x) r = vec2(hair, 2.0);
  if (phones < r.x) r = vec2(phones, 3.0);
  return r;
}
// The board, its stand and its rail.
float board(vec2 m) {
  float d = max(abs(m.y - 0.020 * smoothstep(3.5, 0.0, m.x) + 0.035) - 0.030, max(-0.42 - m.x, m.x - 4.6));
  d = min(d, limb(m, vec2(2.62, -0.08), vec2(2.62, -0.95), 0.055, 0.075));
  d = min(d, limb(m, vec2(3.55, -0.08), vec2(3.55, -0.95), 0.055, 0.075));
  d = min(d, limb(m, vec2(2.62, 0.62), vec2(4.6, 0.62), 0.022, 0.022));
  return min(d, limb(m, vec2(2.62, 0.62), vec2(2.62, 0.0), 0.022, 0.022));
}
// Everything over the water: the pink wall and its tube of neon, dark trees, the sky.
vec3 beyond(vec3 ro, vec3 rd) {
  float y = max(rd.y, 0.0);
  vec3 c = mix(srgb(0x3a1f72) * 0.40, srgb(0x0a0a2a) * 0.40, smoothstep(0.0, 0.42, y));
  vec2 a = rd.xy / max(rd.z, 0.05);
  c += vec3(0.85, 0.9, 1.0) * 0.55 * stars(a * 1.7 + 3.0, 0.10) * smoothstep(0.12, 0.35, a.y);
  if (rd.z < 0.02) return c;
  // Palms behind the wall.
  vec2 t = (ro + rd * ((23.0 - ro.z) / rd.z)).xy;
  float tree = 9.0;
  for (int i = 0; i < 6 + KEPT; i++) {
    float f = float(i), tall = 6.3 + 3.4 * hash1(f * 3.7), x = -9.6 + 3.5 * f + 1.6 * hash1(f * 9.1);
    vec2 top = vec2(x + 1.1 * (hash1(f * 5.3) - 0.5), tall), o = t - top;
    float up = clamp(t.y / tall, 0.0, 1.0);
    tree = min(tree, max(abs(t.x - mix(x, top.x, up * up)) - 0.13 + 0.05 * up, t.y - tall));
    if (length(o) > 2.7) continue;
    for (int j = 0; j < 11 + KEPT; j++) {
      // A frond leaves the crown, hangs under its own weight, and is combed into leaves.
      float b = -0.55 + (float(j) + 0.5 * hash1(f * 3.0 + float(j))) * 0.37, len = 1.9 + 0.5 * hash1(f * 2.0 + float(j) * 1.3), k = length(o) / len;
      vec2 d = vec2(cos(b), sin(b)), q = o + vec2(0.0, 0.85 * k * k + 0.03 * sin(uTime * 0.7 + f + float(j)) * k);
      float u = dot(q, d) / len, v = dot(q, vec2(-d.y, d.x)) * (d.x < 0.0 ? -1.0 : 1.0);
      if (u < 0.0 || u > 1.0) continue;
      float leaf = 0.34 * pow(sin(3.1416 * pow(u, 0.6)), 0.7) * (0.45 + 0.55 * abs(sin(u * 42.0 + v * 5.0)));
      tree = min(tree, max(v - 0.12 * leaf, -v - leaf));
    }
  }
  c = mix(c, srgb(0x120a2e) * 0.30 + srgb(0xff2a86) * 0.035 * smoothstep(9.0, 3.0, t.y), smoothstep(0.03, -0.03, tree));
  // The wall of the changing rooms, lit by its neon; two doors.
  vec2 w = (ro + rd * ((TUBE.z + 0.3 - ro.z) / rd.z)).xy;
  float d = length(vec2(max(abs(w.x - TUBE.x) - 4.6, 0.0), w.y - TUBE.y));
  if (w.y < 3.4) {
    float plank = smoothstep(0.02, 0.05, abs(fract(w.x / 0.45) - 0.5));
    c = srgb(0x6a4a86) * (0.7 + 0.35 * noise(vec2(w.x * 3.0, w.y * 0.8))) * mix(0.55, 1.0, plank) * (srgb(0xff2f8c) * (1.15 / (0.35 + d * d)) + srgb(0x2ad0e0) * 0.16 * smoothstep(1.6, 0.0, w.y) + srgb(0x3b2cff) * 0.05);
    float door = min(abs(w.x + 4.9), abs(w.x + 3.4)) - 0.48;
    if (w.y < 2.1) c *= mix(0.25, 1.0, smoothstep(-0.02, 0.02, door));
    c *= 1.0 - 0.7 * smoothstep(0.10, 0.0, abs(w.y - 3.33));
  }
  c += srgb(0xff2f8c) * 0.020 / (d * d + 0.05);
  return c + srgb(0xffb4d6) * 7.0 * smoothstep(0.050, 0.030, d);
}
// Steam over the warm water: blue from under, pink from behind.
vec4 steam(vec3 ro, vec3 rd, float from, float to) {
  vec4 s = vec4(0.0, 0.0, 0.0, 1.0);
  for (int i = 0; i < 7; i++) {
    float t = mix(from, to, (float(i) + rand()) / 7.0);
    vec3 q = ro + rd * t;
    if (q.y < 0.0 || q.y > 4.0) continue;
    float over = smoothstep(RIM + 0.8, RIM - 1.0, abs(q.x + 1.9) - 1.9) * smoothstep(1.5, 4.0, q.z) * smoothstep(BACK + 2.0, BACK - 1.0, q.z);
    float d = 0.30 * exp(-1.05 * q.y) * over * smoothstep(0.36, 0.72, fbm(q * vec3(0.55, 0.62, 0.55) - vec3(0.05, 0.10, 0.0) * uTime, 5));
    float a = 1.0 - exp(-d * (to - from) / 7.0);
    s.rgb += s.a * a * (srgb(0x24c8de) * 0.62 * exp(-1.3 * q.y) + srgb(0xff3f96) * 0.40 * smoothstep(4.0, 16.0, q.z) + srgb(0x4a3cd0) * 0.10);
    s.a *= 1.0 - a;
  }
  return s;
}
// Whoever is on the board, and the board: a color, and how much it covers.
vec4 swimmer(vec2 m) {
  vec4 c = vec4(0.0);
  vec2 w = sitting(m);
  float b = board(m);
  if (b < 0.01) c = vec4(srgb(0x1a1838) * 0.16 + smoothstep(-0.030, 0.0, b) * (m.y > -0.035 ? srgb(0xff5aa6) * 0.45 : srgb(0x2ce0ea) * 0.30), smoothstep(0.004, -0.004, b));
  if (w.x > 0.02) return c;
  vec2 e = vec2(0.005, 0.0), up = vec2(sitting(m + e.xy).x - sitting(m - e.xy).x, sitting(m + e.yx).x - sitting(m - e.yx).x) / 0.01;
  vec3 n = normalize(vec3(up * smoothstep(-0.10, 0.0, w.x) * 1.6, 0.55));
  vec3 tint = w.y > 2.5 ? srgb(0xf2f0ff) : w.y > 1.5 ? srgb(0x1b1024) : w.y > 0.5 ? srgb(0xb08a86) : srgb(0x4a4c82);
  // Neon behind the shoulders, the pool's light from below.
  vec3 lit = srgb(0xff6fb0) * 1.25 * pow(max(dot(n, normalize(vec3(-0.45, 0.80, 0.05))), 0.0), 2.0) + srgb(0x62e4ec) * 0.62 * max(dot(n, normalize(vec3(-0.35, -0.85, 0.20))), 0.0) + srgb(0x8a6cd0) * (w.y > 0.5 && w.y < 1.5 ? 0.22 : 0.09);
  return mix(c, vec4(tint * lit, 1.0), smoothstep(0.004, -0.004, w.x));
}
// The pool under its surface, from a point on it: tiles, lines, the lamps in its walls and the net of light.
vec3 under(vec3 q, vec3 b) {
  float down = min(-DEEP / b.y, b.z > 0.0 ? (BACK - q.z) / b.z : 1e9);
  vec3 w = q + b * down;
  bool floor_ = w.y < -DEEP + 0.01;
  vec2 on = floor_ ? w.xz : w.xy, cell = on / 0.20, e = abs(fract(cell) - 0.5);
  vec3 tile = mix(srgb(0x79dfe4), srgb(0xb9fff2), hash2(floor(cell))) * mix(1.0, 0.70, smoothstep(0.43, 0.48, max(e.x, e.y)));
  if (floor_) tile = mix(tile, srgb(0x0a3f7a), smoothstep(0.20, 0.17, abs(abs(w.x + 1.6) - 1.9)));
  float glow = 0.0;
  for (int i = 0; i < 5 + KEPT; i++) { vec3 d = w - (i < 3 ? vec3(-5.6 + 3.7 * float(i), -0.75, BACK - 0.1) : vec3(RIM - 0.1, -0.75, i == 3 ? 5.2 : 10.6)); glow += 2.1 / (0.7 + dot(d, d)); }
  vec3 c = tile * mix(srgb(0x1b52e8), srgb(0x35dfe6), smoothstep(0.05, 0.7, glow)) * (0.13 + 0.95 * glow) * (0.25 + 0.75 * lace(on, DEEP));
  return mix(srgb(0x0a63d8) * 0.20 + srgb(0x1ad0e0) * 0.42 * glow, c, exp(-0.09 * down));
}
vec3 portrait(vec2 p) {
  vec3 ro = vec3(-0.55, 1.05, -0.6), rd = ray(p, ro, vec3(-0.42, 1.44, BOARD), 1.55), sum = vec3(0.0), left = vec3(1.0);
  // Out from the camera, then once more from the water or the wet stones.
  for (int pass = 0; pass < 2 + KEPT; pass++) {
    float far = rd.z > 0.0 ? (TUBE.z + 0.3 - ro.z) / rd.z : 1e9, on = rd.y < 0.0 ? (0.10 - ro.y) / rd.y : 1e9, t = min(far, 40.0);
    vec3 q = ro + rd * on;
    bool deck_ = pass == 0 && on < far && (q.z < 2.35 || q.x > RIM || q.x < -9.0 || q.z > BACK), wet_ = pass == 0 && on < far && !deck_;
    if (wet_) { on = -ro.y / rd.y; q = ro + rd * on; }
    if (deck_ || wet_) t = on;
    float to = (BOARD - ro.z) / rd.z;
    vec4 who = vec4(0.0);
    if (to > 0.0 && to < t) { who = swimmer((ro + rd * to).xy - vec2(0.62, 1.05)); if (rand() < who.a) t = to; else who.a = 0.0; }
    vec4 s = steam(ro, rd, 0.05, t);
    sum += left * s.rgb;
    left *= s.a;
    if (who.a > 0.0) { sum += left * who.rgb / who.a; break; }
    if (deck_) {
      vec2 x = q.xz;
      float edge = min(min(abs(x.y - 2.35), abs(x.x - RIM)), abs(x.y - BACK)), slab = smoothstep(0.490, 0.496, max(abs(fract(x.x / 1.2) - 0.5), abs(fract(x.y / 1.2 + 0.1) - 0.5)));
      vec3 n = normalize(vec3(0.05 * (noise(x * 9.0) - 0.5), 1.0, 0.05 * (noise(x * 9.0 + 7.0) - 0.5)) + 0.03 * randSphere());
      float wet = smoothstep(0.42, 0.60, fbm(x * vec2(0.9, 1.6) + 4.0, 4)), f = 0.04 + 0.96 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0);
      sum += left * srgb(0x6e6a88) * (0.45 + 0.7 * fbm(x * 5.0, 5)) * (1.0 - 0.6 * slab) * (srgb(0x2ad0e0) * 0.55 * exp(-1.7 * edge) + srgb(0xff2f8c) * 0.10 + srgb(0x3b2cff) * 0.05) * mix(1.0, 0.5, wet);
      left *= f * wet;
      ro = q; rd = reflect(rd, n);
    } else if (wet_) {
      vec2 g = slope(q.xz) * 0.17 * mix(1.0, 0.22, smoothstep(3.0, 13.0, q.z));
      vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
      float f = min((0.02 + 0.98 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0)) * 1.15, 1.0);
      sum += left * (1.0 - f) * under(q, refract(rd, n, 0.75));
      left *= f;
      ro = q; rd = reflect(rd, n);
    } else { sum += left * beyond(ro, rd); break; }
    rd.y = abs(rd.y) + 0.002;
  }
  return sum;
}
vec3 scene(vec2 p, vec2 uv) {
  if (uV > 0.5) return portrait(p) * 1.55;
  vec2 x = LEAN * p * 4.7;
  float edge = pool(x);
  vec3 c = edge < 0.0 ? water(x) : deck(x, edge);
  c *= mix(0.45, 1.0, smoothstep(0.0, 0.10, abs(edge)));
  // The ladder's two rails, bent over the edge, and their shadow.
  for (int i = 0; i < 2; i++) {
    vec2 r = x - vec2(-3.15 + 0.62 * float(i), 3.5);
    c *= mix(0.45, 1.0, smoothstep(0.0, 0.10, limb(r + vec2(0.13, 0.16), vec2(0.0, -0.34), vec2(0.0, 0.62), 0.03, 0.03)));
    float d = limb(r, vec2(0.0, -0.34), vec2(0.0, 0.62), 0.036, 0.036), across = r.x / 0.036;
    vec3 steel = mix(srgb(0x2a1840), srgb(0xffc6de), pow(max(1.0 - abs(across - 0.35), 0.0), 2.0)) * 0.9 + srgb(0x37e6e0) * 0.35 * smoothstep(-0.2, -0.9, across);
    c = mix(c, steel, smoothstep(0.008, -0.008, d));
  }
  return c * 1.7;
}
