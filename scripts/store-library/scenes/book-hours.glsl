// Small Hours: a house asleep in the moonlight, and on its ground floor the diner that never shuts. A nurse
// between shifts, two strangers back to back in the same coat, a man who missed his train, and the cook.

const float STEP = 1.78;       // from window to window, in meters
const float TOP = 0.0;         // the cornice
const float ROW = -1.62;       // the windows upstairs
const float STREET = -5.85;
const vec2 PANE = vec2(0.47, 0.80);
const vec3 MOON = vec3(-0.50, 0.66, -0.56);
// The diner's front: its glass from [x] to [y], then the door.
const vec2 GLASS = vec2(-4.15, 2.52);
const vec2 DOOR = vec2(2.70, 3.62);
const vec2 NEON = vec2(-4.38, 3.86);
const vec3 AMBER = vec3(1.0, 0.56, 0.20);

float column(float x) { return (clamp(floor(x / STEP + 3.0), 0.0, 5.0) - 2.5) * STEP; }
float box(vec3 q, vec3 b) { vec3 d = abs(q) - b; return length(max(d, 0.0)) + min(max(d.x, max(d.y, d.z)), 0.0); }
float box(vec2 q, vec2 b) { vec2 d = abs(q) - b; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0); }
float house(vec3 q) {
  vec3 w = vec3(q.x - column(q.x), q.y - ROW, q.z);
  // The wall, open at each window and along the diner.
  float d = max(-q.z, q.y - TOP);
  d = max(d, -box(w - vec3(0.0, 0.0, 0.1), vec3(PANE, 0.45)));
  d = max(d, -box(q - vec3(0.5 * (GLASS.x + DOOR.y), -4.70, 0.1), vec3(0.5 * (DOOR.y - GLASS.x), 1.20, 0.45)));
  // The molding round a window, its sill, and the ledge over it.
  d = min(d, max(box(w - vec3(0.0, 0.0, -0.02), vec3(PANE + 0.12, 0.055)), -box(w, vec3(PANE, 0.6))));
  d = min(d, box(w - vec3(0.0, -PANE.y - 0.09, -0.10), vec3(PANE.x + 0.19, 0.050, 0.15)) - 0.012);
  d = min(d, box(w - vec3(0.0, PANE.y + 0.25, -0.10), vec3(PANE.x + 0.21, 0.042, 0.16)) - 0.010);
  d = min(d, box(w - vec3(0.0, PANE.y + 0.16, -0.04), vec3(PANE.x + 0.12, 0.07, 0.07)));
  // The cornice in steps, on small blocks.
  d = min(d, box(q - vec3(0.0, TOP - 0.09, 0.0), vec3(9.0, 0.09, 0.44)) - 0.01);
  d = min(d, box(q - vec3(0.0, TOP - 0.24, 0.0), vec3(9.0, 0.07, 0.32)));
  vec3 k = q; k.x = mod(k.x, 0.356) - 0.178;
  d = min(d, box(k - vec3(0.0, TOP - 0.36, 0.0), vec3(0.055, 0.07, 0.25)));
  // The diner's steel fascia, rounded at its ends.
  float f = box(vec3(q.x - 0.5 * (NEON.x + NEON.y), q.y + 3.24, q.z), vec3(0.5 * (NEON.y - NEON.x) - 0.10, 0.20, 0.24)) - 0.06;
  return min(d, f);
}
float limb(vec2 p, vec2 a, vec2 b, float ra, float rb) { vec2 q = p - a, d = b - a; float h = clamp(dot(q, d) / dot(d, d), 0.0, 1.0); return length(q - d * h) - mix(ra, rb, h); }
float oval(vec2 p, vec2 at, vec2 r) { return (length((p - at) / r) - 1.0) * min(r.x, r.y); }
// A cat on the cornice, looking down at the light.
float cat(vec2 q) {
  float d = length((q - vec2(0.0, 0.13)) * vec2(1.0, 0.80)) - 0.105;
  d = smin(d, limb(q, vec2(0.03, 0.16), vec2(0.09, 0.30), 0.075, 0.058), 0.05);
  d = smin(d, length((q - vec2(0.115, 0.355)) * vec2(0.92, 1.0)) - 0.066, 0.02);
  d = min(d, limb(q, vec2(0.080, 0.40), vec2(0.066, 0.452), 0.022, 0.003));
  d = min(d, limb(q, vec2(0.145, 0.40), vec2(0.160, 0.452), 0.022, 0.003));
  d = min(d, limb(q, vec2(0.10, 0.02), vec2(0.10, 0.22), 0.026, 0.030));
  d = min(d, limb(q, vec2(-0.08, 0.035), vec2(-0.25, 0.03), 0.026, 0.020));
  return min(d, limb(q, vec2(-0.25, 0.03), vec2(-0.31, 0.10), 0.020, 0.012));
}
vec3 sky(vec3 rd) {
  vec2 a = rd.xy / max(rd.z, 0.1);
  vec3 c = mix(srgb(0x24506f), srgb(0x0a1a38), smoothstep(0.15, 0.62, a.y)) * 0.34;
  float cloud = fbm(vec2(a.x * 2.2 + uTime * 0.006, a.y * 6.0 - a.x) + 5.0, 6);
  c += srgb(0x7fa6c4) * 0.10 * smoothstep(0.44, 0.80, cloud);
  return c + vec3(0.85, 0.93, 1.0) * 0.55 * stars(a * 1.3 + 2.0, 0.10) * smoothstep(0.62, 0.42, cloud);
}

// Things in the diner are flat shapes, each a color and how far a point is outside it, rounded by the light.
vec4 over(vec4 a, vec4 b) { return b.w < a.w ? b : a; }
// Somebody at a table, facing right, in meters from the floor under them: 0 the nurse, 1 and 2 the strangers.
vec4 sitter(vec2 m, int id) {
  float bow = id == 0 ? 0.055 : id == 1 ? 0.015 : 0.035;
  vec3 coat = id == 0 ? srgb(0x4f9a94) : srgb(0xb87a34), skin = id == 0 ? srgb(0x7a4a2e) : id == 1 ? srgb(0xd39a74) : srgb(0x9a6242), hair = id == 1 ? srgb(0x4a2c1a) : srgb(0x120c0a);
  vec2 chest = vec2(0.03 + bow, 0.84), neck = vec2(0.05 + 2.0 * bow, 1.06), shoulder = vec2(0.03 + 1.5 * bow, 0.98);
  float d = limb(m, vec2(-0.02, 0.56), chest, 0.150, 0.158);
  d = smin(d, limb(m, chest, neck - vec2(0.02, 0.08), 0.150, 0.092), 0.07);
  d = smin(d, limb(m, vec2(-0.02, 0.53), vec2(0.42, 0.52), 0.120, 0.080), 0.05);
  // A coat's skirt hangs from the bench, its collar up.
  if (id > 0) { d = smin(d, limb(m, vec2(0.02, 0.50), vec2(0.10, 0.34), 0.11, 0.07), 0.05); d = smin(d, limb(m, neck + vec2(-0.062, -0.05), neck + vec2(-0.052, 0.030), 0.036, 0.024), 0.03); }
  vec4 r = vec4(coat, d);
  r = over(r, vec4(srgb(0x1c1a22), min(limb(m, vec2(0.42, 0.50), vec2(0.46, 0.10), 0.070, 0.048), limb(m, vec2(0.45, 0.06), vec2(0.60, 0.05), 0.045, 0.030))));
  // The head, and the hair on it: up in a knot, short, or curling to the collar.
  vec2 h = m - neck - vec2(0.045 + 0.5 * bow, 0.150);
  h = mat2(1.0, -2.2 * bow, 2.2 * bow, 1.0) * h;
  float face = smin(oval(h, vec2(0.0), vec2(0.086, 0.108)), limb(h, vec2(0.020, -0.055), vec2(0.050, -0.088), 0.045, 0.026), 0.03);
  face = smin(face, limb(h, vec2(0.080, 0.000), vec2(0.103, -0.026), 0.010, 0.013), 0.015);
  face = smin(face, limb(m, neck - vec2(0.01, 0.05), neck + vec2(0.012, 0.07), 0.050, 0.046), 0.03);
  r = over(r, vec4(skin, face));
  float locks = max(oval(h, vec2(-0.022, 0.026), vec2(0.100, 0.104)), h.x - 0.052 - 0.35 * h.y);
  if (id == 0) locks = smin(locks, length(h - vec2(-0.095, 0.085)) - 0.043, 0.02);
  if (id == 2) locks = smin(locks, limb(h, vec2(-0.070, 0.0), vec2(-0.070, -0.085), 0.052, 0.042), 0.03);
  r = over(r, vec4(hair, locks - 0.004));
  // The near arm, and a cup held in both hands.
  vec2 elbow = vec2(0.13 + bow, 0.76), hand = id == 0 ? vec2(0.40, 0.93) : vec2(0.43, 0.835);
  float arm = min(limb(m, shoulder, elbow, 0.076, 0.058), limb(m, elbow, hand, 0.056, 0.038));
  r.rgb *= 1.0 - 0.45 * smoothstep(0.035, 0.0, arm) * step(0.0, arm);
  if (arm < 0.0) r = vec4(coat * 1.15, arm); else r.w = min(r.w, arm);
  r = over(r, vec4(skin, length(m - hand - vec2(0.025, 0.006)) - 0.036));
  return over(r, vec4(srgb(0xf3ead6), box(m - hand - vec2(0.070, 0.0), vec2(0.030, 0.042)) - 0.006));
}
// The cook, from the counter up, a pot in one hand.
vec4 cook(vec2 m) {
  float d = limb(m, vec2(0.0, 0.90), vec2(0.0, 1.28), 0.19, 0.185);
  d = smin(d, limb(m, vec2(-0.14, 1.36), vec2(0.14, 1.36), 0.070, 0.070), 0.06);
  d = smin(d, limb(m, vec2(0.19, 1.34), vec2(0.30, 1.12), 0.060, 0.050), 0.03);
  d = smin(d, limb(m, vec2(-0.19, 1.34), vec2(-0.25, 1.08), 0.060, 0.050), 0.03);
  vec4 r = vec4(srgb(0xe9e4d6), d);
  r = over(r, vec4(srgb(0x8d5a3c), min(limb(m, vec2(0.30, 1.12), vec2(0.40, 1.26), 0.042, 0.036), limb(m, vec2(-0.25, 1.08), vec2(-0.12, 1.02), 0.042, 0.036))));
  r = over(r, vec4(srgb(0x8d5a3c), smin(oval(m, vec2(0.0, 1.58), vec2(0.086, 0.115)), limb(m, vec2(0.0, 1.38), vec2(0.0, 1.50), 0.055, 0.052), 0.03)));
  r = over(r, vec4(srgb(0x2a1a14), max(oval(m, vec2(0.0, 1.61), vec2(0.096, 0.095)), 1.61 - m.y)));
  r = over(r, vec4(srgb(0xf7f2e6), max(oval(m, vec2(0.0, 1.70), vec2(0.115, 0.085)), 1.655 - m.y)));
  return over(r, vec4(srgb(0x2b1208), min(oval(m, vec2(0.50, 1.24), vec2(0.075, 0.085)), limb(m, vec2(0.50, 1.32), vec2(0.50, 1.35), 0.045, 0.050))));
}
// The man who missed his train, from behind on a stool at the counter, his hat on and his case beside him.
vec4 late(vec2 m) {
  float d = limb(m, vec2(0.0, 0.84), vec2(0.0, 1.16), 0.175, 0.165);
  d = smin(d, limb(m, vec2(-0.13, 1.25), vec2(0.13, 1.25), 0.072, 0.072), 0.06);
  d = smin(d, limb(m, vec2(-0.20, 1.22), vec2(-0.25, 0.98), 0.060, 0.050), 0.03);
  d = smin(d, limb(m, vec2(0.20, 1.22), vec2(0.27, 1.00), 0.060, 0.050), 0.03);
  d = smin(d, limb(m, vec2(-0.09, 0.78), vec2(-0.12, 0.42), 0.090, 0.060), 0.03);
  d = smin(d, limb(m, vec2(0.09, 0.78), vec2(0.12, 0.42), 0.090, 0.060), 0.03);
  vec4 r = vec4(srgb(0x2e3a4a), d);
  r = over(r, vec4(srgb(0xa87452), smin(oval(m, vec2(0.0, 1.47), vec2(0.080, 0.105)), limb(m, vec2(0.0, 1.28), vec2(0.0, 1.40), 0.055, 0.050), 0.03)));
  r = over(r, vec4(srgb(0x4a3526), min(max(oval(m, vec2(0.0, 1.545), vec2(0.105, 0.120)), 1.53 - m.y), oval(m, vec2(0.0, 1.535), vec2(0.165, 0.024)))));
  float suitcase = box(m - vec2(-0.34, 0.27), vec2(0.15, 0.20)) - 0.02;
  return over(r, vec4(srgb(0x8a4a22), min(suitcase, abs(length(m - vec2(-0.34, 0.50)) - 0.055) - 0.012)));
}
// The light at a point in the diner: a lamp over each table, and the row over the counter.
vec3 lamps(vec3 x) {
  float s = 0.06;
  for (int i = 0; i < 3; i++) { vec3 d = x - vec3(-3.04 + 2.225 * float(i), 1.86, 0.9); s += 0.40 / (0.20 + dot(d, d)); }
  vec2 k = x.yz - vec2(2.6, 3.4);
  return srgb(0xffbe6e) * s + srgb(0xffd9a0) * 0.85 / (1.0 + 0.9 * dot(k, k));
}
// Lays one flat shape over what is behind it. [far] is its distance into the room.
vec3 lay(vec3 c, vec4 r, vec4 rx, vec4 ry, vec2 m, float far) {
  float a = smoothstep(0.008, -0.008, r.w);
  if (a <= 0.0) return c;
  // Its edge falls away from us, as on something round.
  vec2 g = vec2(rx.w - r.w, ry.w - r.w) / 0.006;
  float edge = smoothstep(-0.085, 0.0, r.w);
  vec3 n = normalize(vec3(g * edge * 1.3, 0.55));
  vec3 lit = lamps(vec3(m, far)) * (0.16 + 0.95 * max(dot(n, normalize(vec3(0.0, 1.0, 0.25))), 0.0));
  return mix(c, r.rgb * lit, a);
}
#define LAY(shape, at, far) { vec2 m = at; vec4 r = shape; m.x += 0.006; vec4 rx = shape; m = at + vec2(0.0, 0.006); vec4 ry = shape; c = lay(c, r, rx, ry, at + vec2(0.0), far); }
vec3 diner(vec3 q, vec3 rd) {
  // Points on upright planes farther and farther in; heights are from the floor.
  q.y -= STREET + 0.05;
  #define AT(z_) (q + rd * ((z_ - q.z) / rd.z)).xy
  vec2 w = AT(4.6);
  // The back wall: cream tile over a green one, shelves of cups, the hatch to the kitchen.
  vec2 t = w / vec2(0.30, 0.15);
  t.x += 0.5 * mod(floor(t.y), 2.0);
  float line = smoothstep(0.0, 0.07, min(min(fract(t.x), 1.0 - fract(t.x)) * 2.0, min(fract(t.y), 1.0 - fract(t.y))));
  vec3 c = mix(srgb(0x2f7468), srgb(0xefd9ae), smoothstep(1.17, 1.19, w.y)) * (0.86 + 0.16 * hash2(floor(t))) * mix(0.70, 1.0, line);
  // Lit in pools from above, dim between them.
  float pools = 0.0;
  for (int i = 0; i < 4; i++) { vec2 d = w - vec2(-3.75 + 2.35 * float(i), 1.95); pools += exp(-1.5 * d.x * d.x - 1.3 * d.y * d.y); }
  c *= srgb(0xffc27a) * (0.22 + 0.95 * pools);
  float hatch = box(w - vec2(-1.55, 1.55), vec2(0.62, 0.30));
  c = mix(c, srgb(0xc9ccd0) * 0.75, smoothstep(0.07, 0.06, hatch));
  if (hatch < 0.0) { 
    // A bright kitchen beyond: pans on hooks, plates waiting on the sill.
    c = srgb(0xffdfa8) * (0.50 + 0.22 * w.y);
    float pan = floor(w.x * 5.0), hang = 1.74 - 0.05 * hash1(pan);
    c = mix(c, srgb(0x4a2c1a) * 0.7, smoothstep(0.004, -0.004, min(length(vec2((fract(w.x * 5.0) - 0.5) / 5.0, w.y - hang)) - 0.050 - 0.020 * hash1(pan + 3.0), max(abs(fract(w.x * 5.0) - 0.5) / 5.0 - 0.006, hang - w.y))));
    float dish = floor(w.x * 3.2);
    c = mix(c, srgb(0xfff3dc) * 1.05, step(hash1(dish * 1.3), 0.6) * smoothstep(0.004, -0.004, max(abs(fract(w.x * 3.2) - 0.5) / 3.2 - 0.10 * smoothstep(1.24, 1.33, w.y), w.y - 1.32)));
   }
  for (int i = 0; i < 2; i++) {
    vec2 s = w - vec2(2.05, 1.42 + 0.38 * float(i));
    if (abs(s.x) < 1.15) {
      c = mix(c, srgb(0x6a4326) * lamps(vec3(w, 4.2)), smoothstep(0.028, 0.020, abs(s.y)));
      vec2 k = vec2((fract(s.x * 6.2) - 0.5) / 6.2, s.y - 0.085);
      float one = hash2(vec2(floor(s.x * 6.2), i)), cup = one > 0.86 ? 1.0 : box(k, vec2(0.040, 0.050 * (0.7 + 0.8 * one)));
      c = mix(c, mix(srgb(0xfff4dc), srgb(0xb5442c), step(0.70, one)) * lamps(vec3(w, 4.0)) * (1.0 - 5.0 * abs(k.x)), smoothstep(0.004, -0.004, cup));
    }
  }
  // The clock, at three.
  vec2 k = w - vec2(-0.02, 1.96);
  c = mix(c, srgb(0x1c1c20), smoothstep(0.215, 0.205, length(k)));
  c = mix(c, srgb(0xfff3da) * 1.05, smoothstep(0.180, 0.172, length(k)));
  float tick = abs(fract(atan(k.y, k.x) / 6.2831853 * 12.0 + 0.5) - 0.5);
  c = mix(c, srgb(0x2a2622), smoothstep(0.012, 0.004, min(limb(k, vec2(0.0), vec2(0.100, 0.0), 0.009, 0.007), limb(k, vec2(0.0), vec2(0.0, 0.145), 0.006, 0.005))));
  c = mix(c, srgb(0x2a2622), step(tick, 0.09) * smoothstep(0.140, 0.146, length(k)) * smoothstep(0.168, 0.162, length(k)));
  // The urn, the cook, the long counter and its stools.
  vec2 u = AT(3.9) - vec2(1.02, 1.30);
  float urn = min(box(u, vec2(0.17, 0.32)) - 0.03, oval(u, vec2(0.0, 0.36), vec2(0.17, 0.09)));
  c = mix(c, mix(srgb(0x5a5148), srgb(0xfff0d0), pow(abs(sin(u.x * 11.0 + 0.9)), 3.0)) * lamps(vec3(u.x + 1.02, 1.5, 3.9)) * 0.9, smoothstep(0.008, -0.008, urn));
  LAY(cook(m), AT(3.3) - vec2(-0.32, 0.0), 3.3)
  w = AT(2.7);
  if (w.y < 1.06) {
    float rib = 0.5 + 0.5 * sin(w.x * 60.0);
    vec3 front = w.y > 1.0 ? srgb(0xd8d2c4) * 1.1 : w.y > 0.93 ? srgb(0x8a3a24) : srgb(0xa8322a) * (0.35 + 0.4 * rib);
    c = front * lamps(vec3(w, 2.7));
  }
  w = AT(2.2);
  float seat = (fract(w.x / 0.74) - 0.5) * 0.74;
  if (w.x > -4.1 && w.x < 2.7) {
    c = mix(c, srgb(0xc9c4b8) * lamps(vec3(w, 2.2)) * 0.6, smoothstep(0.024, 0.018, abs(seat)) * step(w.y, 0.72));
    c = mix(c, srgb(0xb52a22) * lamps(vec3(w, 2.2)) * smoothstep(0.62, 0.82, w.y), smoothstep(0.004, -0.004, box(vec2(seat, w.y - 0.75), vec2(0.15, 0.028)) - 0.02));
  }
  LAY(late(m), AT(2.1) - vec2(3.36, 0.0), 2.1)
  // Three booths by the glass, a lamp over each table.
  w = AT(0.9);
  for (int i = 0; i < 3; i++) {
    float at = -3.04 + 2.225 * float(i);
    vec2 b = vec2(w.x - at, w.y);
    vec3 here = lamps(vec3(w, 0.9));
    float bench = min(box(vec2(abs(b.x) - 1.00, b.y - 0.68), vec2(0.035, 0.52)) - 0.045, box(vec2(abs(b.x) - 0.80, b.y - 0.40), vec2(0.20, 0.050)) - 0.03);
    float tuft = 0.75 + 0.25 * cos(b.y * 34.0);
    c = mix(c, srgb(0xc22d22) * here * tuft * (0.35 + 0.65 * smoothstep(0.3, 1.2, b.y)), smoothstep(0.006, -0.006, bench));
    if (i == 0) LAY(sitter(m, 0), vec2(b.x + 0.68, b.y), 0.9)
    if (i == 1) LAY(sitter(m, 1), vec2(0.70 - b.x, b.y), 0.9)
    if (i == 2) LAY(sitter(m, 2), vec2(b.x + 0.70, b.y), 0.9)
    float top = box(b - vec2(0.0, 0.755), vec2(0.42, 0.012)) - 0.008;
    c = mix(c, srgb(0x9a9488) * here * 0.35, smoothstep(0.006, -0.006, box(b - vec2(0.0, 0.40), vec2(0.028, 0.35))));
    c = mix(c, mix(srgb(0xf0e6d0), srgb(0xb8b2a6), smoothstep(0.765, 0.750, b.y)) * here * 0.8, smoothstep(0.004, -0.004, top));
    // Sugar and a red bottle on every table.
    c = mix(c, srgb(0xfff6e6) * here * 0.6, smoothstep(0.004, -0.004, box(b - vec2(-0.02, 0.815), vec2(0.022, 0.040))));
    c = mix(c, srgb(0xc9281c) * here * 0.6, smoothstep(0.004, -0.004, min(box(b - vec2(0.06, 0.815), vec2(0.020, 0.040)), box(b - vec2(0.06, 0.875), vec2(0.008, 0.022)))));
    // The lamp: its cord, its shade, the bulb under it.
    vec2 l = b - vec2(0.0, 1.98);
    float shade = max(abs(l.x) - 0.23 + 1.55 * max(l.y, 0.0), abs(l.y - 0.055) - 0.075);
    c = mix(c, srgb(0x1a1410), smoothstep(0.008, 0.002, abs(l.x)) * step(0.1, l.y));
    c = mix(c, mix(srgb(0xffb050) * 1.1, srgb(0xa82a1c) * 0.55, smoothstep(-0.02, 0.03, l.y)), smoothstep(0.006, -0.006, shade));
    c += srgb(0xffd08a) * (0.018 / (dot(l + vec2(0.0, 0.05), l + vec2(0.0, 0.05)) * vec3(1.0, 1.3, 1.9) + 0.010)) * smoothstep(0.06, -0.02, l.y);
    // A cone of lit air down to the table.
    c += srgb(0xffc070) * 0.13 * smoothstep(0.02, -0.05, l.y) * smoothstep(0.0, 0.16, 0.22 - 0.30 * l.y - abs(l.x)) * exp(0.8 * l.y);
  }
  return c * 0.98;
}
// The diner's front: steel frames, ribbed steel under the glass, and the breath of the room on the panes.
vec3 shopfront(vec3 q, vec3 rd) {
  float y = q.y - STREET, x = q.x;
  bool door = x > DOOR.x - 0.09;
  float from = door ? 0.30 : 0.47;
  float bars = min(abs(x - DOOR.x + 0.09) - 0.07, min(x - GLASS.x, DOOR.y - x) - 0.05);
  if (door) bars = min(bars, min(min(x - DOOR.x, DOOR.y - x) - 0.075, 2.25 - y));
  else bars = min(bars, abs(x - GLASS.x - 2.225 * floor((x - GLASS.x) / 2.225 + 0.5)) - 0.032);
  vec3 steel = mix(srgb(0x24384c) * 0.22, srgb(0x9fc3dc) * 0.20, smoothstep(0.2, 0.9, noise(vec2(x * 3.0, y * 9.0))));
  if (y < from) {
    float rib = fract(y / 0.082);
    steel = mix(srgb(0x15222f) * 0.3, srgb(0x8fb4cc) * 0.30, smoothstep(0.25, 0.7, rib) * smoothstep(1.0, 0.8, rib));
    return steel + AMBER * 0.07 * smoothstep(from - 0.10, from, y) + srgb(0xff3a2e) * 0.012;
  }
  if (bars < 0.0) return steel * 0.8 + AMBER * 0.06;
  vec3 c = diner(q, rd);
  // A door handle; breath on the glass, thickest low in the corners; the street's faint reflection.
  if (door) c = mix(c, srgb(0xffe0b0) * 0.6, smoothstep(0.022, 0.016, abs(x - DOOR.x - 0.16)) * step(abs(y - 1.05), 0.16));
  float pane = door ? 1.0 : abs(fract((x - GLASS.x) / 2.225) - 0.5) * 2.0;
  float fog = smoothstep(0.95, 0.0, y - from + 0.55 * (1.0 - pane * pane) + 0.25 * noise(vec2(x * 3.0, y * 3.0)));
  c = mix(c, srgb(0xffc987) * 0.55, fog * 0.26);
  return c + srgb(0x3d6f96) * 0.030 * smoothstep(0.35, 0.75, fbm(vec2(x * 0.6 + 0.5 * y, y * 0.5) + 4.0, 4));
}
vec3 window(vec3 q, vec3 rd, vec2 at) {
  vec2 w = q.xy - at;
  float id = hash2(at * 3.7 + 2.0);
  // The frame: two sashes, two panes each.
  vec2 e = PANE - abs(w);
  float bars = min(min(e.x, e.y) - 0.050, min(abs(w.x) - 0.018, abs(w.y - 0.08) - 0.028));
  if (bars < 0.0) return srgb(0x9fb6c4) * 0.060;
  // Dark glass: curtains or a blind half seen behind the night's reflection.
  float fold = 0.5 + 0.5 * sin(w.x * 70.0 + 3.0 * id + 1.5 * sin(w.y * 1.5 + id * 6.0));
  vec3 in_ = srgb(0x0a1a28) * 0.35;
  if (id < 0.45) in_ = mix(in_, srgb(0x5f8296) * (0.05 + 0.07 * fold), smoothstep(0.10 + 0.3 * id, 0.16 + 0.3 * id, abs(w.x)));
  else if (id < 0.75) in_ = mix(in_, srgb(0x6d8f9f) * 0.10, step(0.30 - 1.0 * (id - 0.45) * 3.0, w.y) * (0.8 + 0.2 * step(0.2, fract(w.y * 16.0))));
  vec3 r = reflect(rd, normalize(vec3(0.012 * sin(id * 40.0) + 0.02 * (noise(w * 3.0 + id * 9.0) - 0.5), 0.02 * (noise(w * 3.0 + 9.0 * id + 5.0) - 0.5) + 0.03, -1.0)));
  float cloud = fbm(vec2(r.x * 5.0, r.y * 9.0) + 11.0 + id, 4);
  return in_ + mix(srgb(0x16405c), srgb(0x7fb0cc), smoothstep(0.35, 0.75, cloud + 0.25 * w.y)) * 0.13;
}
// The neon: a red tube along the fascia's top and bottom, and a cup of coffee on a dark disc over the door.
const vec2 SIGN = vec2(3.52, -2.86);
float tubes(vec2 p) { return min(abs(p.y + 3.02), abs(p.y + 3.46)); }
vec2 cup(vec2 p) {
  p = (p - SIGN) / 0.40;
  float d = abs(max(max(abs(p.x + 0.08) - 0.46 - 0.22 * (p.y + 0.2), abs(p.y + 0.20) - 0.34), -9.0));
  d = min(d, max(abs(length(p - vec2(0.48, -0.14)) - 0.19), 0.38 - p.x));
  d = min(d, limb(p, vec2(-0.62, -0.72), vec2(0.50, -0.72), 0.0, 0.0));
  float steam = 9.0;
  for (int i = 0; i < 3; i++) steam = min(steam, length(vec2(p.x + 0.36 - 0.28 * float(i) - 0.07 * sin(p.y * 9.0 + uTime + float(i)), max(abs(p.y - 0.52) - 0.21, 0.0))));
  return vec2(d, steam) * 0.40;
}
vec3 scene(vec2 p, vec2 uv) {
  vec3 ro = vec3(0.4, -4.05, -15.0), rd = normalize(vec3(p.x * 5.10 - 0.65, p.y * 5.10 - 1.70 - ro.y, 15.0));
  vec3 through = vec3(1.0), sum = vec3(0.0);
  float tg = (STREET - ro.y) / rd.y;
  if (rd.y < 0.0 && ro.z + rd.z * tg < 0.0) {
    // The wet street: rough stone, and puddles that hold the whole front upside down.
    vec3 g = ro + rd * tg;
    float curb = smoothstep(-2.30, -2.34, g.z), pool = smoothstep(0.40, 0.62, fbm(g.xz * vec2(0.55, 0.9) + vec2(3.0, 8.0), 5));
    vec2 slab = abs(fract(g.xz / vec2(1.5, 1.15)) - 0.5);
    float joint = (1.0 - curb) * smoothstep(0.488, 0.494, max(slab.x, slab.y));
    float rough = mix(0.060, 0.008, pool);
    vec3 n = normalize(vec3(rough * (rand() + rand() - 1.0) + 0.05 * (1.0 - pool) * (noise(g.xz * 34.0) - 0.5), 1.0, 1.4 * rough * (rand() + rand() - 1.0) + 0.08 * (1.0 - pool) * (noise(g.xz * 34.0 + 50.0) - 0.5) + 0.012 * (noise(g.xz * vec2(2.0, 7.0) + uTime * 0.2) - 0.5)));
    float f = 0.05 + 0.95 * pow(1.0 - max(dot(-rd, n), 0.0), 4.0);
    float spill = smoothstep(5.4, 2.6, abs(g.x + 0.3)) / (1.0 + 0.30 * g.z * g.z);
    sum = mix(srgb(0x31404e), srgb(0x1b2734), curb) * (0.5 + 0.7 * fbm(g.xz * 9.0, 4)) * (AMBER * 0.50 * spill + srgb(0x3a6a8c) * 0.12) * (1.0 - 0.6 * joint);
    sum *= 1.0 - 0.55 * exp(-pow((g.z + 2.32) * 16.0, 2.0));
    through = vec3(min(f * 1.25, 1.0) * mix(0.55, 1.0, pool)) * (1.0 - 0.5 * joint);
    ro = g + vec3(0.0, 0.002, 0.0);
    rd = reflect(rd, n);
    rd.y = abs(rd.y);
  }
  float t = max((-0.75 - ro.z) / rd.z, 0.01);
  bool hit = false;
  for (int i = 0; i < 90; i++) { vec3 q = ro + rd * t; float d = house(q); if (d < 0.0012) { hit = true; break; } t += d * 0.9; if (q.z > 0.33) break; }
  vec3 q = ro + rd * t, c;
  if (!hit && q.y > TOP) c = sky(rd);
  else if (q.z > 0.30 || !hit) {
    vec3 x = ro + rd * ((0.30 - ro.z) / rd.z);
    if (x.y < -3.0) { x = ro + rd * ((0.12 - ro.z) / rd.z); c = shopfront(x, rd); }
    else c = window(x, rd, vec2(column(q.x), ROW));
  } else {
    vec2 e = vec2(0.002, 0.0);
    vec3 n = normalize(vec3(house(q + e.xyy) - house(q - e.xyy), house(q + e.yxy) - house(q - e.yxy), house(q + e.yyx) - house(q - e.yyx)));
    // Old plaster over brick: stains under the sills, patches gone.
    float age = fbm(q.xy * vec2(1.6, 0.9) + 3.0, 6), run = fbm(vec2(q.x * 7.0, q.y * 0.8) + 9.0, 5);
    vec3 stone = mix(srgb(0x5d8396), srgb(0x86a9b4), age) * (0.72 + 0.45 * run) * (0.90 + 0.2 * noise(q.xy * 70.0));
    float bare = smoothstep(0.60, 0.63, fbm(q.xy * 0.9 + 21.0, 6)) * step(-0.01, q.z);
    vec2 b = q.xy / vec2(0.25, 0.082); b.x += 0.5 * mod(floor(b.y), 2.0);
    float mortar = smoothstep(0.0, 0.12, min(min(fract(b.x), 1.0 - fract(b.x)) * 2.4, min(fract(b.y), 1.0 - fract(b.y))));
    stone = mix(stone, srgb(0x7a5a58) * (0.45 + 0.5 * hash2(floor(b))) * mix(1.25, 0.9, mortar), bare);
    bool steel = abs(q.y + 3.24) < 0.27 && q.z < -0.02 && q.x > NEON.x - 0.05 && q.x < NEON.y + 0.05;
    if (steel) stone = srgb(0x2c3d4a) * (0.7 + 0.5 * smoothstep(0.2, 0.8, abs(fract((q.y + 3.24) / 0.115) - 0.5) * 2.0)) * (0.85 + 0.3 * noise(vec2(q.x * 2.0, q.y * 160.0)));
    vec3 l = normalize(MOON + 0.045 * randSphere());
    float lit = 1.0, s = 0.01;
    for (int i = 0; i < 44; i++) { vec3 x = q + n * 0.004 + l * s; float d = house(x); if (d < 0.001) { lit = 0.0; break; } s += max(d, 0.008); if (x.z < -0.6) break; }
    float nook = clamp(house(q + n * 0.16) / 0.16, 0.0, 1.0);
    c = stone * (srgb(0xa9d2ea) * 0.40 * lit * max(dot(n, l), 0.0) + srgb(0x2c5a7c) * 0.17 * mix(0.35, 1.0, nook));
    // The diner on the stone round it: the neon from the fascia up, the room's light at its sides.
    float along = max(max(NEON.x - q.x, q.x - NEON.y), 0.0), up = length(vec2(along, q.y + 3.02));
    vec3 to = normalize(vec3(clamp(q.x, NEON.x, NEON.y), -3.02, -0.42) - q);
    c += stone * srgb(0xff3524) * (0.20 / (0.16 + up)) * max(dot(n, to) * 0.8 + 0.2, 0.0) * exp(-0.55 * up);
    if (steel) c += srgb(0xff5238) * 0.10 * exp(-12.0 * tubes(q.xy));
    else c += stone * AMBER * 0.35 * smoothstep(-3.4, -4.4, q.y) * exp(-2.2 * along);
  }
  vec2 a = (ro + rd * ((-0.30 - ro.z) / rd.z)).xy;
  if (!hit || q.y > TOP - 0.05) c = mix(c, srgb(0x02060d), smoothstep(0.006, -0.006, cat((a - vec2(-3.35, TOP + 0.01)) / 1.25)));
  // The tubes, and the sign's cup.
  float tube = length(vec2(max(max(NEON.x + 0.12 - a.x, a.x - NEON.y + 0.12), 0.0), tubes(a)));
  c = mix(c, srgb(0x0a0f18) * 0.5, smoothstep(0.56, 0.55, length(a - SIGN)));
  float rim = abs(length(a - SIGN) - 0.52);
  vec2 s = cup(a);
  c += srgb(0xff3a26) * (2.4 * smoothstep(0.022, 0.012, tube) + 0.0036 / (tube * tube + 0.012));
  c += srgb(0xff3a26) * (1.8 * smoothstep(0.018, 0.010, rim) + 0.0030 / (rim * rim + 0.010));
  c += srgb(0xffb45a) * (2.6 * smoothstep(0.020, 0.010, s.x) + 0.0022 / (s.x * s.x + 0.006));
  c += srgb(0x8fe0ff) * (1.8 * smoothstep(0.018, 0.008, s.y) + 0.0014 / (s.y * s.y + 0.006));
  // Light hanging in the damp air before the glass.
  vec2 g = max(abs(a - vec2(-0.3, -4.6)) - vec2(3.6, 0.7), 0.0);
  c += AMBER * 0.045 * exp(-1.1 * length(g));
  return (sum + through * c) * 1.6;
}
