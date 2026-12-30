// Wild Coast: headland behind headland above the Atlantic, the sun low through the spray.
// The stills: 1 gray seals on a winter beach, 2 bird cliffs, 3 a kelp forest, 4 orcas.
// One loop walks every ray of a picture and asks map() once a turn, whatever the shot, or the shader compiles for minutes.

int O;                      // always 0, which the shader's compiler can't know, so it leaves loops as loops
int SHOT;
vec3 sunAt, beam;           // where the sun is seen, and where its light comes from
const int STONE = 0, WATER = 1, SAND = 2, BEAST = 3;
// What map() found nearest: its kind, how far the shore is, how high the cliff's top or a wave's crest, which animal, and where on it.
int kind; float shore, high; int which; vec3 local;

float noise1(float x) { float i = floor(x), f = fract(x); return mix(hash1(i), hash1(i + 1.0), f * f * (3.0 - 2.0 * f)); }
vec3 look(vec2 p, vec3 from, vec3 to, float zoom) { return ray(vec2(-p.x, p.y), from, to, zoom); } // x to the right
vec3 corner(int i) { return 0.5773 * (2.0 * vec3(float(((i + 3) >> 1) & 1), float((i >> 1) & 1), float(i & 1)) - 1.0); }

/** A wind-blown sea, 0 to 1: waves of many lengths that lean on one another. */
float sea(vec2 x, float wind, float spread, int count) {
  float a = 1.0, f = 1.0, s = 0.0, w = 0.0, speed = 1.0;
  for (int i = O; i < count; i++) {
    float turn = wind + spread * sin(float(i) * 12.9898);
    vec2 d = vec2(cos(turn), sin(turn));
    float at = dot(d, x) * f + uTime * speed + float(i) * 4.1, e = exp(sin(at) - 1.0);
    x -= d * e * cos(at) * a * 0.5 / f;
    s += e * a; w += a;
    a *= 0.80; f *= 1.21; speed *= 1.09;
  }
  return s / w;
}
/** Foam's lace: bright threads around dark cells. */
float lace(vec2 p) {
  float s = 0.0, a = 0.55;
  p += 0.3 * sin(p.yx * 1.9 + 1.0);
  for (int i = O; i < 4; i++) { s += a * (1.0 - abs(2.0 * noise(p) - 1.0)); p = TURN * p * 2.1 + 5.0; a *= 0.5; }
  return s;
}

// ---- The headlands: each one's tip on the map, its half width, and its height; the last is an arch in the sea ----
const vec4 HEAD[7] = vec4[](vec4(1.40, 3.6, 0.75, 2.80), vec4(1.15, 6.9, 0.9, 2.45), vec4(0.95, 11.5, 1.1, 3.1), vec4(0.45, 18.0, 1.5, 2.8), vec4(-0.9, 28.0, 2.0, 3.4), vec4(-3.4, 44.0, 3.0, 3.2), vec4(-0.98, 9.6, 0.34, 1.62));
float coast(vec2 x, out float top) {
  float d = 1e3; top = 2.0;
  for (int k = O; k < 7; k++) {
    vec4 h = HEAD[k];
    bool stack = k == 6;
    vec2 a = x - h.xy - vec2(stack ? 0.0 : h.z, 0.0), b = stack ? vec2(0.62, 0.30) : vec2(9.0, 2.2 + 0.1 * h.y);
    float along = clamp(dot(a, b) / dot(b, b), 0.0, 1.0), e = length(a - b * along) - h.z * (stack ? 1.0 : 1.0 + 1.6 * along);
    if (e < d) top = h.w + (stack ? -0.40 * along : 0.5 * along);
    d = stack ? min(d, e) : smin(d, e, 0.35);
  }
  return d;
}
// ---- The bird cliff: ledges cut into a wall, and who stands on them ----
const vec3 OUT = vec3(-0.90, 0.0, -0.436), ALONG = vec3(0.436, 0.0, -0.90);
const float STEP = 1.02;
float shelf(float u, float j) { return 0.10 + 0.78 * noise1(u * 0.42 + j * 17.3); }
float seg3(vec3 p, vec3 a, vec3 b, float ra, float rb) { vec3 pa = p - a, ba = b - a; float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0); return length(pa - ba * h) - mix(ra, rb, h); }
/** Guillemots shoulder to shoulder, some with their backs to the sea; and kittiwakes, white, on their nests. */
float perched(vec3 a, float j, out vec3 at, out int sort) {
  float cell = floor(a.x / 0.33), h = hash1(cell * 7.7 + j * 31.3), u = (cell + 0.5 + 0.28 * (hash1(cell * 3.1 + j) - 0.5)) * 0.33, room = shelf(u, j - 1.0);
  sort = h > 0.80 ? 1 : 0; at = vec3(0);
  if (room < 0.30 || h < 0.20 || u < -16.5 || noise1(u * 0.5 + j * 5.1) < 0.30) return 0.17;
  float turn = sort == 1 ? 1.57 + 0.9 * (hash1(cell * 9.1) - 0.5) : (hash1(cell * 5.3 + j) < 0.6 ? 1.2 : hash1(cell * 6.1 + j) < 0.5 ? -1.2 : 0.2) + 1.3 * (hash1(cell * 1.9 + j) - 0.5), c = cos(turn), n = sin(turn);
  vec3 q = vec3(a.x - u, a.y, a.z - room * 0.62);
  q = vec3(c * q.x + n * q.z, q.y, -n * q.x + c * q.z);
  if (sort == 1) q = (q - vec3(0.0, 0.03, 0.0)) * 1.05;
  at = q;
  if (sort == 1) {
    // A kittiwake on her nest: a white dove of a gull, gray wings folded to black tips past the tail.
    float d = (length((q - vec3(0.0, 0.105, -0.01)) / vec3(0.070, 0.074, 0.145)) - 1.0) * 0.07;
    d = smin(d, seg3(q, vec3(0.0, 0.13, 0.085), vec3(0.0, 0.215, 0.120), 0.048, 0.044), 0.05);
    d = min(d, (length((vec3(abs(q.x), q.yz) - vec3(0.050, 0.120, -0.075)) / vec3(0.026, 0.045, 0.160)) - 1.0) * 0.026);
    return smin(d, seg3(q, vec3(0.0, 0.208, 0.150), vec3(0.0, 0.196, 0.205), 0.016, 0.005), 0.012);
  }
  // A guillemot, bolt upright: a tapering body, a thin neck, and a bill like a dagger.
  float lean = 0.02 * sin(cell * 2.3), look_ = 0.5 * sin(cell * 5.1 + j);
  float d = (length((q - vec3(0.0, 0.165, 0.0)) / vec3(0.074, 0.165, 0.080)) - 1.0) * 0.07;
  d = smin(d, seg3(q, vec3(0.0, 0.25, 0.010), vec3(0.0, 0.375, 0.030), 0.050, 0.032), 0.045);
  d = smin(d, length((q - vec3(0.0, 0.392, 0.040)) / vec3(0.88, 0.88, 1.15)) - 0.039, 0.02);
  d = min(d, (length((vec3(abs(q.x), q.yz) - vec3(0.062, 0.165, -0.018)) / vec3(0.022, 0.115, 0.052)) - 1.0) * 0.022);
  return smin(d, seg3(q, vec3(0.0, 0.392, 0.070), vec3(0.0, 0.385 + lean, 0.165), 0.017, 0.004), 0.015);
}

const vec3 GRIT[5] = vec3[](vec3(1.5, 0.22, 1.5), vec3(3.7, 0.55, 3.7), vec3(9.0, 1.2, 9.0), vec3(11.5, 20.0, 11.5), vec3(31.0, 55.0, 31.0));
/** Beds of rock, each standing out by its own much, with a sharp edge. */
float beds(float y, float salt) { float i = floor(y); return mix(hash1(i + salt), hash1(i + 1.0 + salt), smoothstep(0.80, 1.0, y - i)); }
float rock(vec3 q, bool fine) {
  float d, floor_ = 1e3, top = 1e3, scale = 1.0, slope = 0.0, rough = 1.0;
  if (SHOT == 0) {
    d = coast(q.xz, top); shore = d + 0.10; high = top;
    if (d > 0.7 || q.y > top + 0.8) return max(d, q.y - top) - 0.35;
    if (top < 1.7) rough = 0.26;
    slope = mix(0.10, 0.17, rough) * (q.y - 0.5) + 0.12;
  } else {
    vec3 a = vec3(dot(q, ALONG), q.y, dot(q - vec3(2.0, 0.0, 9.0), OUT));
    if (a.z > 2.6) return a.z - 1.9;
    top = 1e3;
    float y = a.y / STEP + 0.22 * sin(a.x * 0.31) + 0.10 * sin(a.x * 0.9 + 2.0), j = floor(y), f = y - j;
    float lift = 0.7 * sin(a.x * 0.23 + 1.0) * smoothstep(-6.0, 3.0, a.y), under = shelf(a.x, j - 1.0);
    d = a.z - lift - shelf(a.x, j) * smoothstep(0.45, 0.93, f);
    floor_ = length(max(vec2(a.z - lift - under, f * STEP), 0.0)); // the ledge below
    high = f; which = -1;
    if (fine && f < 0.6) {
      int sort; vec3 at;
      float bird = perched(vec3(a.x, f * STEP, a.z - lift), j, at, sort);
      if (at != vec3(0) && bird < 0.05) { which = sort; local = at; if (bird < 0.0015) return bird; }
      d = min(d, bird + 0.02);
      if (bird < d) return bird;
    }
    scale = 0.42; rough = 0.45;
    float end = -a.x - 19.0 - 1.6 * sin(a.y * 0.4); // where the headland ends
    d = max(d, end); floor_ = max(floor_, end);
  }
  vec3 b = q * scale;
  b.xz += 0.12 * sin(b.zx * 2.3 + b.y * 1.1);
  float n[5];
  for (int k = O; k < (fine ? 5 : 2); k++) n[k] = noise(b * GRIT[k] * (k == 4 && SHOT == 0 ? 1.8 : 1.0) + float(k) * 3.0);
  // Buttresses and gullies, wider at the foot.
  float rib = 1.0 - abs(2.0 * n[1] - 1.0), e = rough * (0.75 * (n[0] - 0.45) - 0.20 * rib * rib);
  top += 0.16 * sin(q.x * 2.1 + sin(q.z * 1.7)) + 0.05 * sin(q.x * 6.3 + 2.0 * sin(q.z * 5.1)) - 0.22 * rough * smoothstep(0.55, 1.0, rib);
  if (SHOT == 0) {
    high = top;
    if (fine) {
      // Beds of rock, thick and thin, broken into blocks along their joints.
      float dip = b.y + 0.07 * b.x + 0.05 * sin(b.x * 1.9 + b.z * 1.3) + 0.03 * n[2], joint = 1.0 - abs(2.0 * n[2] - 1.0);
      e -= 0.085 * beds(dip * 5.0, 3.0) * (0.45 + 0.8 * n[2]) + 0.040 * beds(dip * 21.0, 9.0) * (0.3 + 1.0 * n[3])
        + 0.060 * (hash3(floor(vec3(b.x * 6.0 + 0.4 * n[3], dip * 5.0 + 0.2, b.z * 6.0))) - 0.5) + 0.030 * (hash3(floor(vec3(b.x * 17.0, dip * 21.0 + 0.2, b.z * 17.0))) - 0.5)
        + 0.022 * (n[3] - 0.5) + 0.016 * (n[4] - 0.5) - 0.05 * joint * joint * joint * joint * joint * joint;
      if (d < 0.6 && rough < 0.5) {
        // The sea has worn a way through.
        vec2 a = vec2(dot(q.xz - vec2(-0.60, 9.75), vec2(0.90, 0.436)), max(q.y - 0.42, 0.0));
        e = max(e, 0.25 - length(a * vec2(1.0, 0.85)) - (d + slope) + 0.6 * e);
      }
    }
  } else if (fine) {
    // Beds of rock, hard ones standing out over soft ones, and where blocks have broken off.
    float dip = b.y + 0.07 * b.x + 0.05 * sin(b.x * 1.9 + b.z * 1.3), crack = 1.0 - abs(2.0 * n[2] - 1.0);
    vec3 c = vec3(b.x * 5.0, dip * 9.0, b.z * 5.0) + 0.5 * sin(b.yzx * 5.0);
    e -= 0.06 * smoothstep(0.42, 0.58, noise1(dip * 9.0)) * (0.35 + 1.1 * n[3]) + 0.004 * noise1(dip * 47.0) + 0.055 * (hash3(floor(c)) - 0.5) + 0.026 * (hash3(floor(c * 2.7 + 3.3)) - 0.5) + 0.05 * (n[3] - 0.5) + 0.022 * (n[4] - 0.5) - 0.07 * crack * crack * crack * crack;
  }
  if (SHOT == 2) e *= smoothstep(48.0, 9.0, q.z) * 0.85 + 0.15;
  return min(max(d + slope + e / scale, (q.y - top) * 0.8), floor_ + 0.10 * e / scale);
}

// ---- Close by on the bird cliff: two puffins on a tussock, among the sea pinks. which: 2 and 3 the birds, 4 turf, 5 pinks, 6 fish ----
const vec4 PUFFIN[2] = vec4[](vec4(0.30, 1.30, -2.25, 0.300), vec4(0.64, 1.66, 2.35, 0.285)); // x, z, which way it looks, its height
float tussock(vec2 x) { return -0.285 + 0.035 * sin(x.x * 5.0 + 1.0) * sin(x.y * 4.0) + 0.06 * x.x - 1.3 * pow(max(0.02 - x.x, 0.0), 1.6) - 1.6 * pow(max(x.y - 1.70, 0.0), 1.7); }
float puffin(vec3 q, bool eels, out int part) {
  vec3 u = vec3(abs(q.x), q.yz);
  float t = clamp((q.y - 0.15) / 0.6, 0.0, 1.0);
  float d = (length((q - vec3(0.0, 0.43, -0.02 - 0.10 * (0.43 - q.y))) / vec3(0.232, 0.345, 0.255)) - 1.0) * 0.22;
  d = smin(d, seg3(q, vec3(0.0, 0.60, 0.015), vec3(0.0, 0.82, 0.075), 0.165, 0.142), 0.10);
  d = smin(d, length((q - vec3(0.0, 0.845, 0.085)) / vec3(0.92, 0.95, 1.05)) - 0.157, 0.05);
  d = smin(d, (length((q - vec3(0.0, 0.16, -0.235)) / vec3(0.085, 0.035, 0.12)) - 1.0) * 0.035, 0.06);
  float wing = (length((u - vec3(0.215, 0.43, -0.060)) / vec3(0.048, 0.265, 0.135)) - 1.0) * 0.045;
  part = 0; if (wing < d) part = 1;
  d = min(d, wing);
  // The bill: as tall as the face where it starts, thin as a coin.
  float b = clamp((q.z - 0.20) / 0.27, 0.0, 1.0), up = 0.905 - 0.155 * b * b - 0.02 * b, low = 0.735 + 0.000 * b;
  float bill = max(max(max(q.y - up, low - q.y) * 0.8, u.x - mix(0.050, 0.014, b)), max(0.17 - q.z, q.z - 0.47)) - 0.008;
  if (bill < d) part = 2;
  d = min(d, bill);
  float legs = min(seg3(u, vec3(0.085, 0.16, 0.0), vec3(0.085, 0.02, 0.03), 0.026, 0.022), (length((u - vec3(0.090, 0.012, 0.095)) / vec3(0.070, 0.016, 0.100)) - 1.0) * 0.016);
  if (legs < d) part = 3;
  d = min(d, legs);
  if (eels) for (int k = O; k < 4; k++) {
    // Sand eels, held crosswise.
    float f = float(k), z = 0.265 + 0.042 * f, e = seg3(vec3(u.x, q.y, q.z - 0.05 * u.x * sin(f * 9.0 + 1.0)), vec3(0.0, 0.748, z), vec3(0.17 + 0.03 * sin(f * 5.0 + sign(q.x)), 0.600 + 0.04 * sin(f * 7.0 + 2.0 * sign(q.x)), z), 0.016, 0.006);
    if (e < d) { d = e; part = 4; }
  }
  return d;
}
float tussocks(vec3 q, bool fine) {
  float top = tussock(q.xz), d = (q.y - top) * 0.55, grass = 0.0;
  which = 4; local = vec3(q.y - top, 0.0, 0.0);
  if (d > 0.35) return d - 0.05;
  if (fine) { vec2 g = q.xz + 0.10 * (q.y - top) * vec2(sin(q.x * 31.0), cos(q.z * 27.0)) + 0.012 * sin(q.zx * 60.0); float tuft = noise(q.xz * 13.0); grass = noise(g * vec2(150.0, 110.0)); grass = (0.018 + 0.040 * tuft) * grass * grass + 0.022 * tuft; local.y = grass; d -= grass * 0.55; }
  for (int k = O; k < 2; k++) {
    vec4 p = PUFFIN[k];
    vec3 a = (q - vec3(p.x, tussock(p.xy) + 0.018, p.y)) / p.w;
    float c = cos(p.z), n = sin(p.z); a = vec3(c * a.x - n * a.z, a.y, n * a.x + c * a.z);
    int part; float e = length(a - vec3(0.0, 0.5, 0.05)) - 0.75;
    if (e < 0.2) e = puffin(a, k == 0, part); else part = 0;
    e *= p.w;
    if (e < d) { d = e; which = part == 4 ? 6 : 2 + k; local = a; high = float(part); }
  }
  // Sea pinks on thin stems.
  vec2 cell = floor(q.xz / 0.115), at = (cell + 0.5 + 0.5 * (vec2(hash2(cell), hash2(cell + 7.0)) - 0.5)) * 0.115;
  float tall = 0.055 + 0.075 * hash2(cell + 3.0), y = tussock(at);
  if (hash2(cell + 11.0) < 0.75 * smoothstep(0.35, 0.65, noise(cell * 0.45)) + 0.10 && at.y > 0.92 && length(at - PUFFIN[0].xy) > 0.13 && length(at - PUFFIN[1].xy) > 0.13) {
    vec3 a = q - vec3(at.x + 0.10 * tall * sin(uTime + cell.x), y, at.y);
    float e = min(seg3(a, vec3(0), vec3(0, tall, 0), 0.0022, 0.0018), length((a - vec3(0, tall, 0)) * vec3(1.0, 1.35, 1.0)) - 0.0115 - (fine ? 0.0040 * noise(a * 420.0) : 0.0));
    if (e < d) { d = e; which = 5; local = a - vec3(0, tall, 0); }
  }
  return d;
}

// ---- The winter beach ----
float inland(vec2 x) { return x.x + 1.5 - 0.20 * x.y - 0.8 * sin(x.y * 0.13 + 0.6) - 0.25 * sin(x.y * 0.41); }
float beach(vec2 x, float s) {
  float drift = smoothstep(1.8, 5.0, s + 1.0 + sin(x.x * 0.9 + 2.0 * sin(x.y * 0.5)));
  return 0.045 * s - 0.01 + drift * 0.24 * fbm(x * vec2(0.55, 0.9) + 3.0, 4) + 5.2 * smoothstep(7.0, 30.0, s) * (0.75 + 0.22 * sin(x.y * 0.23 + 1.0) + 0.12 * sin(x.x * 0.37 + x.y * 0.31));
}
// Seals: x, z, which way each lies, size; mothers, and pups under 0.6.
const int SEALS = 9;
const vec4 SEAL[SEALS] = vec4[](vec4(1.62, 5.0, 2.80, 1.0), vec4(0.66, 3.0, -1.86, 0.50), vec4(4.4, 11.0, 0.5, 0.95), vec4(3.6, 8.2, 2.4, 0.48), vec4(3.4, 15.5, 2.9, 1.0), vec4(6.6, 17.0, 0.2, 1.05), vec4(5.6, 23.0, 2.5, 1.0), vec4(8.2, 26.0, 0.6, 1.0), vec4(7.4, 34.0, 2.2, 1.1));
vec3 sealHead(float pup) { return vec3(0.62, 0.30, 0.0) + mix(vec3(0.30, 0.26, 0.0), vec3(0.25, 0.21, 0.0), pup) * 1.12; }
float egg(vec3 p, vec3 r) { float a = length(p / r); return a * (a - 1.0) / length(p / (r * r)); }
float seal(vec3 q, float pup) {
  float side = q.z; q.z = abs(q.z);
  float d = egg(q - vec3(-0.05, 0.27, 0.0), vec3(0.98, 0.30, 0.36));
  d = smin(d, egg(q - vec3(0.42, 0.30, 0.0), vec3(0.42, 0.29, 0.31)), 0.18);
  vec3 head = sealHead(pup), a = q - vec3(0.62, 0.30, 0.0), b = (head - vec3(0.62, 0.30, 0.0)) / 1.12;
  float h = clamp(dot(a, b) / dot(b, b), 0.0, 1.0);
  d = smin(d, length(a - b * h) - mix(0.21, 0.135, h), 0.12);
  d = smin(d, length((q - head) / vec3(1.15, 1.0, 1.0)) - mix(0.135, 0.165, pup), 0.05);
  vec3 f = q - head;
  d = smin(d, length((f - vec3(0.125, -0.040, 0.0)) / vec3(1.2, 0.85, 1.0)) - 0.070, 0.07);
  d = smin(d, length(f - vec3(0.165, -0.055, 0.034)) - 0.050, 0.022); // the pads her whiskers grow from
  d = smin(d, length((f - vec3(0.210, -0.020, 0.0)) / vec3(0.8, 0.8, 1.15)) - 0.026, 0.012);
  d = min(d, length(f - mix(vec3(0.090, 0.045, 0.082), vec3(0.112, 0.034, 0.096), pup)) - mix(0.028, 0.043, pup));
  d = smin(d, egg(q - vec3(-1.04, 0.13, 0.09), vec3(0.26, 0.075, 0.10)), 0.10);
  vec3 g = q - vec3(0.32, 0.10, 0.34); g.xz = vec2(0.77 * g.x + 0.64 * g.z, -0.64 * g.x + 0.77 * g.z); g.y += 0.35 * g.x;
  d = smin(d, egg(g, vec3(0.20, 0.050, 0.095)), 0.07);
  if (pup > 0.5 && d < 0.2) {
    // Down, and whiskers.
    float down = noise(q * vec3(30.0, 110.0, 110.0)) + 0.6 * noise(q * vec3(60.0, 210.0, 210.0) + 3.0);
    d -= 0.0022 * down * smoothstep(0.0, 0.09, length(f - vec3(0.205, -0.02, 0.0)) - 0.03) * smoothstep(0.045, 0.075, length(f - vec3(0.112, 0.034, 0.096)));
    for (int k = O; k < 3; k++) { float w = float(k); d = min(d, seg3(f, vec3(0.180 - 0.012 * w, -0.050 - 0.012 * w, 0.070), vec3(0.150 - 0.045 * w, -0.085 - 0.030 * w + 0.01 * side, 0.215), 0.0030, 0.0012)); }
  }
  return d;
}
// ---- Orcas: x, z, heading, the fin's height; the first is an old male, the second leaps ----
const int PODS = 5;
const vec4 POD[PODS] = vec4[](vec4(1.75, 21.0, 2.95, 1.75), vec4(6.6, 25.0, 2.95, 0.90), vec4(-2.1, 28.0, 3.05, 0.85), vec4(-0.2, 36.0, 2.9, 0.80), vec4(12.4, 38.0, 3.0, 1.55));
const vec2 LEAP = vec2(0.602, 0.799); // which way the second points
float orca(vec3 q, float fin) {
  float big = 0.65 + 0.22 * fin;
  q.y += 0.05 * q.x * q.x / big;
  float d = (length((q - vec3(0.0, -0.42, 0.0)) / (vec3(2.9, 0.74, 0.72) * big)) - 1.0) * 0.6 * big;
  bool bull = fin > 1.2;
  float y = clamp((q.y - 0.10) / fin, 0.0, 1.0), back = 0.60 * big, tip = bull ? -0.24 * fin : -0.72 * fin, lead = mix(back, tip, bull ? 0.35 * y + 0.65 * y * y : 0.55 * y + 0.45 * y * y * y), trail = mix(-back * 0.70, tip, y) + (bull ? 0.07 : 0.22) * fin * sin(3.14 * y);
  float e = max(max(q.x - lead, trail - q.x) * 0.75, max(abs(q.z) - 0.10 * (1.03 - y), q.y - 0.08 - fin));
  d = smin(d, e, 0.12);
  // Broad paddles for front fins, and the lower jaw.
  vec3 g = vec3(q.x, q.y, abs(q.z)) - vec3(0.95, -0.98, 0.72) * big; g.xy = vec2(0.80 * g.x + 0.60 * g.y, -0.60 * g.x + 0.80 * g.y);
  d = smin(d, egg(g, vec3(0.24, 0.62, 0.08) * big), 0.10);
  return smin(d, egg(q - vec3(2.35, -0.44, 0.0) * big, vec3(0.60, 0.34, 0.36) * big), 0.25);
}

/** How far the nearest thing is. Shadows ask without the fine cut of the rock, and without the water. */
float map(vec3 q, bool fine) {
  float d = 1e3, w = 0.0;
  kind = STONE;
  if (SHOT == 0 || SHOT == 2) { d = rock(q, fine); if (SHOT == 2) {
    if (which >= 0) kind = BEAST;
    if (length(q - vec3(0.5, -0.5, 1.3)) < 1.7) { int was = which; vec3 at = local; float up = high, e = tussocks(q, fine); if (e < d) { d = e; kind = BEAST; } else { which = was; local = at; high = up; } }
  } }
  else {
    shore = SHOT == 1 ? inland(q.xz) : 1e3;
    float ground = SHOT == 1 ? beach(q.xz, shore) : -1e3;
    for (int k = O; k < (SHOT == 1 ? SEALS : PODS); k++) {
      vec4 e = SHOT == 1 ? SEAL[k] : POD[k];
      vec3 a = q - vec3(e.x, 0.0, e.y);
      float size = SHOT == 1 ? e.w : 1.0, far = length(a.xz) - (SHOT == 1 ? 1.5 * size : 3.4);
      if (far > 1.5) { d = min(d, far); continue; }
      if (SHOT == 1) a.y -= 0.045 * inland(e.xy) + (inland(e.xy) > 4.0 ? 0.10 : 0.0) - 0.04;
      else a.y -= 0.10 * sin(uTime * 0.5 + float(k) * 2.0) + 0.10;
      float c = cos(e.z), n = sin(e.z);
      a = vec3(c * a.x + n * a.z, a.y, -n * a.x + c * a.z) / size;
      if (SHOT == 4 && k == 1) { a.xy -= vec2(0.1, 0.75 + 0.10 * sin(uTime * 0.4)); a.xy = vec2(LEAP.x * a.x + LEAP.y * a.y, -LEAP.y * a.x + LEAP.x * a.y); }
      float f = (SHOT == 1 ? seal(a, size < 0.6 ? 1.0 : 0.0) : orca(a, e.w)) * size;
      if (f < d) { d = f; which = k; local = a; kind = BEAST; }
    }
    if (q.y - ground < d) { d = (q.y - ground) * 0.8; kind = SAND; }
  }
  if (!fine || SHOT == 2 || q.y > 2.0) return d;
  // The water: deep swell, or rows of breakers that stand up as the sand shelves.
  vec4 s = SHOT == 0 ? vec4(5.5, 1.75, 0.9, 0.075) : SHOT == 1 ? vec4(1.3, 0.25, 1.3, 0.20) : vec4(0.62, 1.9, 1.0, 0.95);
  float chop = sea(q.xz * s.x, s.y, s.z, SHOT == 4 ? 20 : 15);
  w = chop * s.w;
  if (SHOT == 1) {
    float k = shore * 0.56 + 1.8 * noise1(q.z * 0.07 + 2.0) + 0.3 * sin(q.z * 0.5) + uTime * 0.35, c = 0.5 + 0.5 * sin(k + 0.7 * cos(k));
    c *= c; c *= c;
    w = -0.05 + w * smoothstep(1.5, -5.0, shore) + smoothstep(-1.0, -9.0, shore) * 1.15 * c * (0.45 + 0.9 * noise1(q.z * 0.10 + 3.7 * floor(k / 6.2831853 + 0.25)));
    chop = c;
  } else if (SHOT == 4) w -= 0.30;
  if ((q.y - w) * 0.6 < d) { if (kind == SAND) high = q.y - w - d / 0.8; d = (q.y - w) * 0.6; kind = WATER; high = SHOT == 1 && shore > -1.5 ? high : chop; which = -1; }
  return d;
}

// ---- Skies ----
/** The light from a direction: haze, sun and two depths of cloud. */
vec3 sky(vec3 rd, bool seen) {
  float s = max(dot(rd, sunAt), 0.0), y = max(rd.y, 0.0);
  vec3 low, up, glow, dark, pale; vec4 k; // k: the glow's spread, its strength, clouds' cover, their weight
  if (SHOT == 0) { low = srgb(0x86c8e6) * 0.72; float warm = pow(s, 9.0) * exp(-2.6 * y); up = srgb(0x0a4fa4) * 0.52; glow = srgb(0xffb468) * 1.15; dark = mix(srgb(0x3f7cb4) * 0.55, srgb(0xc07a50) * 0.70, warm); pale = mix(srgb(0xe4edf6) * 0.90, srgb(0xffc880) * 2.2, warm); k = vec4(16.0, 0.80, 0.47, 0.88); }
  else if (SHOT == 1) { low = srgb(0xf6cdb4) * 0.92; up = srgb(0x6b93bd) * 0.72; glow = srgb(0xffb27c) * 1.3; dark = mix(srgb(0x5f7d9c) * 0.62, srgb(0xe0906c) * 0.8, pow(s, 14.0)); pale = mix(srgb(0xf0dedc) * 0.86, srgb(0xffd2a0) * 1.5, pow(s, 14.0)); k = vec4(14.0, 0.6, 0.45, 0.80); }
  else if (SHOT == 2) { low = srgb(0xa9d6ea) * 0.75; up = srgb(0x2f7fc4) * 0.60; glow = srgb(0xffffff) * 0.8; dark = srgb(0x8fb9d6) * 0.7; pale = vec3(0.95); k = vec4(30.0, 0.1, 0.55, 0.5); }
  else { low = srgb(0xe0787c) * 0.66; up = srgb(0x2f4c96) * 0.46; glow = srgb(0xffb868) * 1.5; dark = srgb(0x4a4480) * 0.42; pale = mix(srgb(0xe8808a) * 0.70, srgb(0xffd08a) * 2.0, pow(s, 24.0)); k = vec4(55.0, 0.85, 0.42, 0.9); }
  vec3 c = mix(low, up, min(pow(y, SHOT == 4 ? 0.62 : 0.45) * (SHOT == 4 ? 1.7 : 1.15), 1.0));
  c = mix(c, glow, k.y * pow(s, k.x) * exp(-3.0 * y));
  vec2 u = rd.xz / (y + 0.12) * vec2(0.5, 0.95) + vec2(11.0 + 5.0 * float(SHOT) + uTime * 0.004, 0.0);
  if (SHOT == 0) { u = vec2(u.x * 1.5, u.y * 1.15 + 3.0); u += 0.45 * vec2(noise(u * 1.3 + 4.0), noise(u * 1.1 + 9.0)); }
  vec2 n = vec2(0);
  for (int i = O; i < 2; i++) n[i] = fbm(u + float(i) * sunAt.xz * vec2(0.14, 0.20), 6);
  c = mix(c, mix(dark, pale, clamp(1.7 * (n.x - n.y) + 0.45, 0.0, 1.0)), k.w * smoothstep(k.z, k.z + 0.28, n.x) * smoothstep(0.01, 0.14, rd.y));
  vec3 disc = srgb(0xffb765) * (0.9 * pow(s, 260.0) + 0.35 * pow(s, 40.0));
  if (seen && SHOT == 0) disc += srgb(0xffdca0) * (34.0 * smoothstep(0.99987, 0.99993, s) + 5.0 * pow(s, 9000.0) + 0.9 * pow(s, 900.0));
  else if (seen && SHOT == 4) disc += mix(srgb(0xff9a50) * 5.0, srgb(0xffe6b8) * 16.0, smoothstep(-0.012, 0.016, rd.y - sunAt.y)) * smoothstep(0.99974, 0.99984, s) + srgb(0xffb060) * 0.8 * pow(s, 2500.0);
  c += SHOT == 2 ? vec3(0) : disc;
  if (seen && (SHOT == 1 || SHOT == 4)) {
    // Land far down the shore.
    float a = rd.x / rd.z + (SHOT == 4 ? 0.05 : 0.0), ridge = SHOT == 1 ? 0.05 + 0.11 * smoothstep(0.12, 0.42, a) - 0.09 * smoothstep(0.20, 0.06, a) : 0.012 + 0.075 * smoothstep(0.02, -0.38, a) + 0.03 * smoothstep(0.25, 0.60, a);
    ridge += 0.028 * fbm(vec2(a * 16.0, 2.0), 5) - 0.012;
    c = mix(c, SHOT == 1 ? mix(srgb(0xb4bccb) * 0.55, srgb(0xe6c6ba) * 0.62, 0.7 * smoothstep(0.10, 0.0, rd.y)) : mix(srgb(0x5c4470) * 0.42, srgb(0xffa066) * 0.8, 0.12 + 0.8 * pow(s, 50.0)), smoothstep(0.0015, -0.0015, rd.y - ridge));
    if (SHOT == 4) { // a nearer, darker shoulder of land, its foot in haze
      ridge = 0.004 + 0.040 * smoothstep(-0.10, -0.42, a) + 0.020 * smoothstep(0.38, 0.62, a) + 0.016 * fbm(vec2(a * 27.0, 7.0), 5) - 0.010;
      c = mix(c, mix(srgb(0x3a2c58) * 0.40, srgb(0xc87a68) * 0.55, exp(-60.0 * max(rd.y, 0.0))), smoothstep(0.001, -0.001, rd.y - ridge));
    }
  }
  return c;
}

// ---- A gull, seen from afar: size is half its span, lift bends its wings. Under 0 inside; y is along its back ----
float gull(vec2 q, float size, float lean, float lift, out vec2 at) {
  float c = cos(lean), n = sin(lean);
  q = vec2(c * q.x + n * q.y, -n * q.x + c * q.y) / size;
  float x = abs(q.x), arch = lift * (0.9 * x - 1.15 * x * x) - 0.10 * smoothstep(0.35, 1.0, x);
  float wing = max(abs(q.y - arch) - 0.055 * (1.0 - x) * (0.5 + 1.1 * smoothstep(0.0, 0.35, x)), x - 1.0);
  at = vec2(x, q.y - arch);
  return min(wing, length((q - vec2(0.02, -0.015)) * vec2(1.0, 2.0)) - 0.15) * size;
}

// ---- 3: under the kelp ----
float blade(vec2 q, float long_, float wide) {
  float x = clamp(q.x / long_, 0.0, 1.0);
  return max(abs(q.y - 0.05 * long_ * sin(x * 9.0)) - wide * pow(x, 0.45) * pow(1.0 - x, 0.6) * (1.0 + 0.12 * sin(q.x * 70.0)) * 1.7, max(-q.x, q.x - long_));
}
/** The sea otter, diving: y up, the nose to the left at -0.76, the tail to 1. part: 1 nose and eyes, 2 feet, 3 the urchin she has found. */
float otter(vec3 q, out int part) {
  vec3 u = vec3(q.xy, abs(q.z));
  part = 0;
  float d = egg(q - vec3(-0.590, 0.022, 0.0), vec3(0.118, 0.104, 0.112));
  d = smin(d, length(u - vec3(-0.690, -0.010, 0.026)) - 0.044, 0.035);
  d = smin(d, egg(u - vec3(-0.545, 0.072, 0.096), vec3(0.022, 0.026, 0.014)), 0.012);
  float t = clamp((q.x + 0.52) / 0.80, 0.0, 1.0);
  d = smin(d, (length(vec3(q.x + 0.52 - 0.80 * t, q.y + 0.02 * sin(t * 3.14), q.z * 0.92)) - 0.088 - 0.064 * sin(3.14 * pow(t, 0.8)) - 0.012 * t) * 0.9, 0.05);
  t = clamp((q.x - 0.22) / 0.78, 0.0, 1.0);
  d = smin(d, (length(vec3(q.x - 0.22 - 0.78 * t, (q.y - 0.05 * sin(t * 5.0 + 0.5 * uTime)) * 1.25, q.z * 0.8)) - mix(0.105, 0.030, t)) * 0.8, 0.07);
  // Arms folded under her chin.
  d = smin(d, seg3(u, vec3(-0.40, -0.070, 0.075), vec3(-0.565, -0.128, 0.035), 0.042, 0.030), 0.03);
  // Webbed hind feet, spread behind.
  vec3 g = u - vec3(0.34, -0.150, 0.095); g.xy = vec2(0.80 * g.x - 0.60 * g.y, 0.60 * g.x + 0.80 * g.y);
  float e = egg(g, vec3(0.120, 0.026, 0.052)) + 0.004 * sin(g.z * 190.0) * smoothstep(-0.05, 0.10, g.x);
  if (e < d) part = 2;
  d = smin(d, e, 0.04);
  e = min(length(q - vec3(-0.738, 0.006, 0.0)) - 0.024, length(u - vec3(-0.662, 0.048, 0.072)) - 0.0165);
  if (e < d) { d = e; part = 1; }
  g = q - vec3(-0.640, -0.150, -0.02); vec3 w = normalize(g + 1e-5);
  e = length(g) - 0.036 - 0.040 * pow(abs(sin(w.x * 9.0 + 1.0) * sin(w.y * 9.0) * sin(w.z * 9.0 + 2.0)), 0.6);
  if (e < d) { d = e * 0.5; part = 3; }
  return d;
}
vec3 kelp(vec2 p) {
  vec2 sun = mix(vec2(0.50, 1.50), vec2(0.15, 1.5), uPoster), o = p - sun;
  float ang = atan(o.x, -o.y), far = length(o);
  vec3 deep = srgb(0x022238) * 0.30, mid_ = srgb(0x07788e) * 0.46, bright = srgb(0xbdf5cc) * 1.25;
  vec3 water = mix(deep, mid_, smoothstep(-1.15, 0.9, p.y - 0.34 * abs(o.x))) + bright * (exp(-2.9 * far) * 4.6 + 0.11 * exp(-1.2 * far));
  // The surface from below, breaking up the sky.
  float roof = sea(vec2(p.x * 6.0, 4.0 / max(1.45 - p.y, 0.12)), 0.6, 2.0, 12);
  water += bright * smoothstep(0.55, 1.10, p.y) * pow(roof, 2.0) * 1.8 * exp(-0.5 * abs(o.x));
  // A sea otter, diving through the light with an urchin in her paws, the air she carries trailing behind.
  vec2 at_ = (p - mix(vec2(0.57, 0.07), vec2(0.06, 0.05), uPoster)) / 0.70;
  at_ = vec2(0.86 * at_.x + 0.51 * at_.y, -0.51 * at_.x + 0.86 * at_.y);
  at_.y += 0.30 * at_.x * at_.x - 0.04 + 0.03 * sin(uTime * 0.8 - at_.x * 3.0);
  bool swims = false; vec3 fur = vec3(0); float air = 1.0;
  if (abs(at_.x - 0.12) < 1.0 && abs(at_.y) < 0.32) {
    // She is solid: walk into her, a little from ahead, then look around for the way she faces.
    vec3 dir = normalize(vec3(0.30, 0.02, 1.0)), from = vec3(at_, 0.0) - dir * 0.36, q = from, n = vec3(0); int part = 0, was = 0, looks = 0; float t = 0.0;
    for (int j = O; j < 48; j++) {
      vec3 e = corner(looks) * 0.004; float g = otter(looks > 0 || swims ? q + e : from + dir * t, was);
      if (!swims) { if (g < 0.0015) { swims = true; q = from + dir * t; part = was; } else { t += g * 0.8; if (t > 0.8) break; } }
      else { n += e * g; if (++looks > 3) break; }
    }
    if (swims) {
      n = normalize(n);
      float hair = noise(q * vec3(30.0, 130.0, 130.0)) + 0.5 * noise(q * vec3(70.0, 260.0, 260.0));
      vec3 up = normalize(vec3(0.42, 0.80, -0.42));
      n = normalize(n + 0.45 * (hair - 0.75) * vec3(0.2, 1.0, 0.4));
      float lit = max(dot(n, up), 0.0), play = pow(1.0 - abs(2.0 * noise(vec2(q.x * 5.0, q.z * 5.0 + q.y * 3.0) + 0.2 * uTime) - 1.0), 2.5), edge = pow(1.0 - max(dot(-dir, n), 0.0), 3.0);
      vec3 coat = mix(srgb(0x4a2f1f), srgb(0x8a6040), 0.6 * hair);
      coat = mix(coat, srgb(0xe0cba8), 0.85 * smoothstep(-0.44, -0.62, q.x + 0.25 * q.y)); // the pale face
      if (part == 1) coat = vec3(0.004); if (part == 2) coat = srgb(0x35241c); if (part == 3) coat = srgb(0x8a3fae);
      fur = coat * (srgb(0xd8ffe0) * lit * (1.15 + 0.9 * play) + srgb(0x2a8a9a) * (0.34 + 0.22 * n.y)) + srgb(0xc8ffe8) * 0.55 * edge * smoothstep(-0.3, 0.6, n.y);
      if (part == 1) fur += 1.2 * pow(max(dot(reflect(dir, n), up), 0.0), 30.0);
    }
  }
  if (abs(at_.x) < 1.0 && at_.y > 0.1) for (int j = O; j < 14; j++) {
    float r = hash1(float(j) * 3.3), up = fract(r * 7.0 + uTime * 0.06);
    air = min(air, 0.6 * (length(at_ - vec2(-0.50 + 1.1 * r + 0.05 * sin(up * 20.0), 0.20 + 0.95 * up * (0.4 + r))) - 0.004 - 0.014 * hash1(float(j) * 7.1)));
  }
  vec3 c = vec3(0);
  float left = 1.0;
  const int LAYERS = 17;
  for (int k = O; k < LAYERS; k++) {
    float f = float(k), z = 1.15 + 0.32 * f + 0.010 * f * f, dim = exp(-0.52 * (z - 0.9)), blur = k < 2 ? 0.018 - 0.006 * f : 0.0015 + 0.0008 * f;
    // Shafts of sun between this layer and the next.
    float shaft = noise1(ang * 17.0 + f * 7.3 + uTime * 0.10) * noise1(ang * 41.0 - f * 3.1 - uTime * 0.13);
    c += left * srgb(0xb8ffd8) * 0.62 * shaft * shaft * exp(-0.95 * far) * smoothstep(0.0, 4.0, f);
    vec2 q = p * z / 1.7 + vec2(0.0, 0.10 * z);
    float every = 1.75, cell = floor(q.x / every + f * 0.37), h = hash1(cell * 5.3 + f * 13.7), x0 = (cell - f * 0.37 + 0.5 + 0.12 * (h - 0.5)) * every;
    // Leave the middle of the near water open, so there is somewhere to look.
    bool open = abs(x0 - q.x) < 9.0 && k < 9 && abs(x0 * 1.7 / z - 0.42) < 0.62 && uPoster < 0.5 || k < 7 && uPoster > 0.5 && abs(x0 * 1.7 / z) < 0.3;
    float d = 1.0, tone = 0.0, grain = 0.0;
    if (h > (k < 6 ? 0.18 : 0.42) && !open) {
      float bend = 0.11 * sin(q.y * 0.8 + h * 20.0 + uTime * 0.35) + 0.05 * sin(q.y * 2.3 + h * 9.0 + uTime * 0.5);
      float x = q.x - x0 - bend;
      d = abs(x) - 0.011; tone = 0.45;
      float gap = 0.15 + 0.09 * hash1(h * 31.0), at = q.y + h * 5.0;
      for (int j = O; j < 8; j++) {
        // Four leaves above and below the point, on both sides of the stem.
        float side = j % 2 == 0 ? 1.0 : -1.0, row = floor(at / gap) + float(j / 2) - 2.0, r = hash1(row * 3.7 + h * 50.0 + side);
        if (r < 0.14) continue;
        vec2 a = vec2(x * side, at - (row + 0.5 + 0.35 * r + 0.25 * side) * gap);
        float turn = 0.30 + 0.9 * fract(r * 5.3) + 0.16 * sin(uTime * 0.6 + row + h * 7.0) - 1.1 * a.x, cs = cos(turn), sn = sin(turn);
        a = vec2(cs * a.x + sn * a.y, -sn * a.x + cs * a.y);
        float bulb = length((a - vec2(0.035, 0.0)) * vec2(0.62, 1.0)) - 0.017, e = min(bulb, blade(a - vec2(0.05, 0.0), 0.26 + 0.34 * r, 0.030 + 0.014 * r));
        if (e < d) { d = e; tone = bulb < 0.0 ? 1.25 : 0.62 + 0.5 * r; grain = smoothstep(0.004, 0.0, abs(a.y)) * 0.5 - 0.15 * sin(a.x * 90.0 + 30.0 * a.y); }
      }
    }
    vec3 leafy = mix(srgb(0x5a4a10), srgb(0xeab02c), clamp(tone, 0.0, 1.0)) * (0.07 + 1.75 * exp(-1.10 * far)) * (1.0 + 0.35 * grain) * max(tone, 0.3);
    // The reef's shoulders, purple with urchins, the light playing over them.
    if (k == 3 || k == 7 || k == 11) {
      float rise = (k == 3 ? -1.02 : k == 7 ? -0.94 : -0.84) + 0.24 * abs(p.x - 0.45) * (k == 3 ? 1.2 : 0.8) + 0.16 * (fbm(vec2(p.x * 2.6 + f * 3.0, f), 5) - 0.5), e = (p.y - rise) * 0.8, ur = 0.0;
      if (k < 8 && e < 0.12) {
        float every2 = k == 3 ? 0.13 : 0.10, c2 = floor(p.x / every2), h2 = hash1(c2 * 3.1 + f), size = every2 * (0.20 + 0.18 * h2);
        vec2 a = p - vec2((c2 + 0.38 + 0.24 * h2) * every2, rise - every2 * 1.1 * fract(h2 * 7.0) + 0.012);
        float spikes = pow(abs(cos(atan(a.y, a.x) * 9.0 + h2 * 9.0)), 6.0), b = length(a) - size * (0.55 + 0.75 * spikes);
        if (h2 > 0.45 && b < 0.0) { e = min(e, b); ur = 0.4 + 0.6 * smoothstep(-size, size, a.y) + 0.4 * spikes; }
      }
      if (e < d) {
        d = e;
        float play = pow(1.0 - abs(2.0 * noise(vec2(p.x * 9.0 + uTime * 0.2, p.y * 16.0) + 0.8 * noise(p * 11.0)) - 1.0), 2.5), lit = exp(-9.0 * max(rise - p.y, 0.0));
        leafy = (mix(srgb(0x1c3a3e), srgb(0x6d5a58), noise(p * vec2(30.0, 44.0))) * (0.16 + 0.55 * lit) + srgb(0xb8f0d0) * 0.20 * play * lit) * (0.25 + 1.3 * exp(-0.8 * far) + 0.3);
        if (ur > 0.0) leafy = srgb(0x7a3a9a) * ur * (0.35 + 0.5 * exp(-0.5 * far));
      }
    }
    // A school of small fish, turning together.
    if (k == 10 || k == 11 || k == 13) {
      vec2 g = q * 5.2 + vec2(0.35 * sin(q.y * 1.7) + uTime * 0.25, 0.4 * sin(q.x * 0.9 + f)), i = floor(g), a = fract(g) - 0.5 - 0.42 * (vec2(hash2(i + f), hash2(i + f + 9.0)) - 0.5);
      float in_ = length((p - vec2(-0.30, 0.06)) * vec2(0.8, 1.9)) - 0.62 + 0.25 * sin(p.x * 5.0 + f);
      float fish = min(length(a * vec2(1.0, 3.6)) - 0.24, max(abs(a.y) + 0.55 * (a.x + 0.16) - 0.02, max(a.x + 0.20, -a.x - 0.36))) / 5.2;
      if (in_ < 0.0 && hash2(i + 3.0) > 0.25 && fish < d) { d = fish; leafy = mix(srgb(0x0e4a50), srgb(0xd8fff0), smoothstep(-0.02, 0.14, a.y)) * (0.20 + 1.1 * exp(-1.0 * far)); }
    }
    if (k == 5 && swims) { d = -1.0; dim = 0.90; leafy = fur; }
    if (k == 5 && air < d) { d = air; blur = 0.003; leafy = srgb(0xd8fff0) * (0.35 + 0.9 * smoothstep(-0.008, 0.0, air)); }
    float on = smoothstep(blur, -blur, d);
    c += left * on * mix(water * 0.62, leafy, dim);
    left *= 1.0 - on;
    if (left < 0.01) break;
  }
  c += left * water;
  // Specks drifting in the light.
  for (int k = O; k < 3; k++) {
    float f = float(k); vec2 u = p * (7.0 + 6.0 * f) + vec2(0.1 * uTime, 0.06 * uTime) + f * 9.7, i = floor(u);
    c += srgb(0xd8ffe8) * 0.30 * exp(-0.7 * far) * step(0.7, hash2(i)) * smoothstep(0.055, 0.0, length(fract(u) - 0.2 - 0.6 * vec2(hash2(i + 1.0), hash2(i + 2.0))));
  }
  return c * 1.15;
}

// ---- The other shots ----
vec3 shot(vec2 p) {
  // Each one's camera, lens and light.
  vec3 ro, to; float zoom, open = 0.0, focus = 8.0, t = 0.5, far = 70.0, sharp = 0.0007, stride = 0.55;
  if (SHOT == 0) { sunAt = vec3(-0.150, 0.125, 1.0); beam = vec3(-0.46, 0.24, 1.0); ro = vec3(0.0, 0.62, 0.0); to = ro + mix(vec3(-0.285, 0.165, 1.0), vec3(0.075, 0.015, 1.0), uPoster); zoom = mix(0.95, 1.0, uPoster); }
  else if (SHOT == 1) { sunAt = vec3(-0.17, 0.070, 1.0); beam = vec3(-0.80, 0.36, 0.42); ro = vec3(0.12, 0.58, 0.1); to = ro + mix(vec3(0.115, -0.060, 1.0), vec3(0.185, -0.17, 1.0), uPoster); zoom = mix(2.15, 1.75, uPoster); open = 0.009; focus = 2.75; t = 0.8; far = 160.0; sharp = 0.0008; }
  else if (SHOT == 2) { sunAt = vec3(-0.9, 0.9, -0.2); beam = vec3(-0.80, 0.85, -0.10); ro = vec3(0.0); to = vec3(0.0, -0.10, 1.0); zoom = mix(1.6, 1.3, uPoster); open = 0.0050; focus = 1.30; t = 0.35; far = 90.0; stride = 0.6; sharp = 0.0009; }
  else { sunAt = vec3(0.128, 0.052, 1.0); beam = vec3(0.13, 0.20, 1.0); ro = vec3(0.0, 1.25, 0.0); to = ro + mix(vec3(-0.055, -0.045, 1.0), vec3(0.085, -0.02, 1.0), uPoster); zoom = mix(2.5, 2.1, uPoster); open = 0.03; focus = 21.0; t = 1.6; far = 260.0; stride = 0.8; sharp = 0.0005; }
  sunAt = normalize(sunAt); beam = normalize(beam);
  vec3 rd = look(p, ro, to, zoom), eye = ro, straight = rd;
  float a0 = rand() * 6.2831853, r0 = sqrt(rand()) * open;
  ro += r0 * vec3(cos(a0), sin(a0), 0.0); rd = normalize(eye + rd * focus - ro);

  // The walk: 0 to what is seen, 1 four looks around it for the way it faces, 2 how open it lies,
  // 3 toward the sun, 4 along its reflection, 5 from points of the misty air toward the sun.
  int job = 0, step_ = 0, m = -1, w0 = -1, puffs = O;
  vec3 q = vec3(0), n = vec3(0), l0 = vec3(0), o = ro, d = rd, mist = vec3(0), e = vec3(0), r = rd;
  float s0 = 0.0, h0 = 0.0, seen = far, shade = 1.0, room = 1.0, walk = t, clear_ = 1.0, thick = 0.0, span = 0.0, jitter = rand(), wall = 0.0;
  const int PUFFS = 20;
  for (int i = O; i < 420; i++) {
    vec3 a = o + d * walk;
    float g = map(a, job < 2);
    if (job == 0) {
      if (g < sharp * walk) {
        q = a; seen = walk; m = kind; s0 = shore; h0 = high; w0 = which; l0 = local;
        span = m == WATER ? (SHOT == 0 ? 0.004 : 0.012) + 0.0016 * walk : max(0.0013 * walk, SHOT == 0 ? 0.002 : 0.004);
        job = 1; e = corner(0) * span; o = q + e; walk = 0.0;
      } else {
        walk += max(g * stride, sharp * walk);
        if (walk > far || i > 210) { if (SHOT != 0) break; job = 5; step_ = 0; walk = 1e9; shade = 1.0; }
      }
    } else if (job == 1) {
      n += e * g; step_++;
      if (step_ > 3) { n = normalize(n); if (m == WATER) n = normalize(n + vec3(0.0, SHOT == 4 ? 0.006 * seen : 0.02 * seen, 0.0)); job = 2; o = q + n * (SHOT == 0 ? 0.16 : 0.30); }
      else { e = corner(step_) * span; o = q + e; }
    } else if (job == 2) {
      room = clamp(g / (SHOT == 0 ? 0.16 : 0.24), 0.12, 1.0);
      job = 3; step_ = 0; o = q + n * 0.012; d = beam; walk = 0.04; shade = 1.0;
    } else if (job == 3) {
      shade = min(shade, 0.5 + 9.0 * g / walk); step_++;
      walk += clamp(g * 0.9, 0.03, 1.2);
      if (shade < 0.01 || step_ > 24 || walk > 9.0) {
        shade = smoothstep(0.0, 1.0, shade);
        r = reflect(rd, n); r.y = abs(r.y);
        job = m == WATER ? 4 : 5; step_ = 0; o = q; d = SHOT == 0 ? normalize(r + vec3(0.16, 0.05, 0.16) * randSphere()) : r; walk = job == 4 ? 0.05 : 1e9;
        if (job == 5 && SHOT != 0) break;
      }
    } else if (job == 4) {
      step_++;
      if (g < 0.02) wall = 1.0 - smoothstep(1.5, 7.0, walk);
      walk += max(g * 0.8, 0.04);
      if (g < 0.02 || step_ > 26 || walk > 14.0) { if (SHOT != 0) break; job = 5; walk = 1e9; step_ = 0; }
    } else {
      // Haze over the sea and spray at the cliffs' feet, with the sun coming through the gaps.
      if (walk < 1e8) { thick = min(thick, 0.5 + 9.0 * g / walk); walk += clamp(g * 0.9, 0.03, 1.2); step_++; }
      if (walk > 1e8 || thick < 0.01 || step_ > 9 || walk > 7.0) {
        float reach = min(seen, 60.0);
        if (walk < 1e8) {
          float near_, u = (float(puffs) + jitter) / float(PUFFS), dt = reach * 2.0 * u / float(PUFFS), s = max(dot(rd, sunAt), 0.0);
          near_ = e.x;
          float density = 0.007 * exp(-0.35 * o.y) + 0.020 * exp(-o.y * 2.0) + 2.2 * exp(-o.y * 2.4) * smoothstep(0.9, 0.0, near_) * smoothstep(0.42, 0.85, fbm(o * vec3(1.6, 2.8, 1.6) + vec3(uTime * 0.05, -uTime * 0.02, 0.0), 3) + 0.08);
          float gone = exp(-density * dt);
          mist += clear_ * (1.0 - gone) * (srgb(0xffbd74) * 2.6 * (0.035 + 0.95 * pow(s, 24.0) + 0.10 * pow(s, 4.0)) * smoothstep(0.0, 1.0, thick) + srgb(0x78b4dc) * 0.42);
          clear_ *= gone;
          puffs++;
        }
        if (puffs >= PUFFS) break;
        float u = (float(puffs) + jitter) / float(PUFFS);
        o = ro + rd * reach * u * u; d = beam; walk = 0.0; thick = 1.0; step_ = 0;
        if (o.y < 0.0) break;
      }
      if (step_ == 1) e.x = shore;
      if (walk == 0.0) walk = 0.04;
    }
  }

  // ---- What was seen, and what it's made of ----
  vec3 c = vec3(0), sunCol = SHOT == 0 ? srgb(0xffbe78) * 4.6 : SHOT == 1 ? srgb(0xffc3a0) * 1.9 : SHOT == 2 ? srgb(0xfff0d8) * 2.3 : srgb(0xffa050) * 3.2;
  vec3 dome = SHOT == 0 ? srgb(0x86bbdf) : SHOT == 1 ? srgb(0x9fb6cf) * 0.75 : SHOT == 2 ? srgb(0xa8cdea) * 0.62 : srgb(0x8a78a0) * 0.6;
  if (SHOT == 0 && m == WATER) {
    vec2 u = TURN * q.xz * vec2(24.0, 40.0) + 0.3 * uTime; float a = noise(u) + 0.5 * noise(u * 2.3 + 7.0);
    n = normalize(n + 0.11 * smoothstep(9.0, 1.0, seen) * vec3(noise(u + vec2(0.6, 0.0)) + 0.5 * noise(u * 2.3 + vec2(8.4, 7.0)) - a, 0.0, noise(u + vec2(0.0, 0.6)) + 0.5 * noise(u * 2.3 + vec2(7.0, 8.4)) - a));
    r = reflect(rd, n); r.y = abs(r.y);
  }
  float mirror = 1.0, sunny = max(dot(n, beam), 0.0) * shade;
  if (SHOT == 2 && m < 0 && rd.y < -0.002) { m = WATER; seen = min(42.0 / -rd.y, 4e3); q = ro + rd * seen; n = normalize(vec3(0.03 * (noise(q.xz * 0.3) - 0.5), 1.0, 0.0)); s0 = 6.0; h0 = 0.0; r = reflect(rd, n); }
  if (m == STONE) {
    mirror = 0.0;
    float k = SHOT == 0 ? 1.0 : 0.42;
    vec3 b = q * k;
    float bed = SHOT == 0 ? 0.0 : noise1((b.y + 0.07 * b.x) * 26.0), stain = fbm(b * vec3(3.0, 0.7, 3.0), 4), fuzz = noise(b * 9.0);
    c = mix(srgb(0x5b5148), srgb(0xa08e78), bed) * (0.55 + 0.9 * stain);
    float turf;
    if (SHOT == 0) {
      float dip = b.y + 0.07 * b.x + 0.05 * sin(b.x * 1.9 + b.z * 1.3), tone = 0.6 * beds(dip * 5.0, 3.0) + 0.4 * beds(dip * 21.0, 9.0);
      c = mix(srgb(0x453f3a), srgb(0xb09c7e), tone * 0.75 + 0.35 * (stain - 0.4)) * (0.55 + 0.8 * stain) * (0.75 + 0.5 * noise(b * vec3(60.0, 90.0, 60.0)));
      c = mix(c, srgb(0xd8d2c0), 0.45 * smoothstep(0.62, 0.85, noise(vec2((b.x + b.z) * 14.0, b.y * 1.6))) * smoothstep(0.35, 0.8, q.y / h0)); // whitewash under the ledges
      turf = max(smoothstep(0.55, 0.75, n.y + 0.35 * (fuzz - 0.5)) * smoothstep(-0.9, -0.3, q.y - h0 + 0.4 * stain), smoothstep(-0.10, -0.03, q.y - h0 + 0.10 * (noise(b * 22.0) - 0.5)));
      c = mix(c, mix(srgb(0x3c5426), srgb(0x8f8a48), fuzz) * (0.7 + 0.6 * noise(b * 45.0)), turf) * mix(0.30, 1.0, smoothstep(0.03, 0.26, q.y + 0.10 * stain)); // wet by the tide
    } else {
      // Lichen, thrift on the ledges, and generations of whitewash.
      turf = smoothstep(0.55, 0.8, stain + 0.25 * n.y);
      c = mix(c * 1.1, mix(srgb(0x6d8a3a), srgb(0xb9a53e), fuzz), 0.65 * turf);
      float drip = noise(vec2(dot(q, ALONG) * 7.0, q.y * 0.8)), white = smoothstep(0.60, 0.98, drip * 0.80 + 0.34 * smoothstep(0.70, 1.0, h0) + 0.12 * n.y);
      c = mix(c, srgb(0xe9e4d6), 0.72 * white);
    }
    vec3 fill = dome * (0.22 + 0.20 * n.y + 0.42 * max(dot(n, vec3(-0.75, 0.45, -0.35)), 0.0)) * (SHOT == 0 ? 1.0 : 2.1);
    c = c * (sunCol * sunny + (fill + srgb(0xffc890) * 0.14 * max(-n.x, 0.0)) * room * (SHOT == 0 ? room : 1.0));
    if (SHOT == 0) c += turf * srgb(0xc7d060) * 0.22 * pow(max(dot(rd, sunAt), 0.0), 4.0) * shade;
  } else if (m == BEAST) {
    vec3 fur, u = abs(l0);
    bool pup = SHOT == 1 && (w0 == 1 || w0 == 3);
    float gloss = 0.4, fuzz = noise(l0 * (SHOT == 1 ? pup ? vec3(44.0, 160.0, 160.0) : vec3(20.0, 60.0, 60.0) : w0 == 5 ? vec3(500.0) : vec3(46.0, 22.0, 46.0)));
    if (SHOT == 1) {
      fur = pup ? srgb(0xfaf1e2) * (0.84 + 0.22 * fuzz) : mix(mix(srgb(0x6b6d73), srgb(0xb3aca0), 0.8 * smoothstep(0.32, 0.05, l0.y)), srgb(0x25262b), 0.85 * smoothstep(0.52, 0.66, fbm(l0 * 7.0 + float(w0) * 5.0, 4))) * (0.8 + 0.3 * fuzz);
      vec3 a = vec3(l0.xy, u.z) - sealHead(pup ? 1.0 : 0.0), at = a - (pup ? vec3(0.112, 0.034, 0.096) : vec3(0.090, 0.045, 0.082));
      float eye = length(at) - (pup ? 0.047 : 0.032), nose = length((a - vec3(0.222, -0.014, 0.0)) * vec3(1.0, 1.0, 0.85)) - 0.030;
      fur *= mix(vec3(0.62, 0.55, 0.50), vec3(1), smoothstep(0.0, pup ? 0.030 : 0.05, eye)); // tear-dark round the eyes
      if (pup) fur = mix(fur, srgb(0x9a8f88), 0.55 * smoothstep(0.075, 0.02, length(a - vec3(0.195, -0.045, 0.0)) - 0.02));
      if (a.z < 0.003 && a.y < -0.03 && a.y > -0.082 && a.x > 0.16) fur *= 0.4;
      if (a.x > 0.12 && abs(a.y + 0.082 + 0.25 * a.z) < 0.005 && a.z < 0.07) fur *= 0.35; // her mouth
      n = normalize(n + (pup ? 0.16 : 0.12) * (fuzz - 0.5));
      gloss = pup ? 0.18 : 0.42;
      if (min(eye, nose) < 0.0) { fur = vec3(0.002); gloss = 0.45; if (eye < 0.0 && length(at - vec3(0.018, 0.026, l0.z < 0.0 ? 0.030 : 0.016)) < 0.0125) fur = vec3(1.3, 1.25, 1.2); }
      room = 0.30 + 0.70 * smoothstep(0.0, 0.35, l0.y);
    } else if (SHOT == 2) {
      if (w0 >= 2) {
        gloss = 0.0;
        if (w0 == 4) { fur = mix(srgb(0x22340f), mix(srgb(0x6f8a34), srgb(0xb5a75c), noise(q.xz * 5.0)), smoothstep(0.006, 0.050, l0.y)) * (0.55 + 0.7 * noise(q.xz * vec2(120.0, 90.0))); room *= 0.35 + 0.65 * smoothstep(0.004, 0.040, l0.y); }
        else if (w0 == 5) fur = u.y > 0.017 || u.x > 0.02 ? srgb(0x7d8a4a) : mix(srgb(0xc24f86), srgb(0xffb3d2), fuzz);
        else if (w0 == 6) { fur = mix(srgb(0x8fa3b0), srgb(0xf4fbff), smoothstep(0.0, 0.03, abs(fract(l0.y * 24.0) - 0.5) * 0.06)); gloss = 0.6; }
        else {
          // Black coat and collar, white shirt and face, orange feet, and the painted bill.
          int part = int(h0 + 0.5);
          float down = fuzz, face = length((l0.yz - vec2(0.842, 0.118)) * vec2(1.0, 0.88));
          vec3 coat = srgb(0x211e24) * (0.7 + 0.6 * down), shirt = srgb(0xf6f3ec) * (0.88 + 0.14 * down);
          fur = mix(shirt, coat, smoothstep(-0.02, 0.02, 0.055 - l0.z + 0.42 * max(u.x - 0.10, 0.0) + 0.02 * (down - 0.5)));
          fur = mix(fur, coat, smoothstep(0.605, 0.625, l0.y + 0.10 * u.x));
          fur = mix(mix(shirt, srgb(0xc3c6cc), 0.5 * smoothstep(0.0, 0.12, face)), fur, max(smoothstep(0.112, 0.122, face), smoothstep(0.060, 0.045, u.x)));
          vec2 e = l0.yz - vec2(0.875, 0.135);
          if (part == 0 && u.x > 0.05) { if (length(e * vec2(1.0, 0.9)) < 0.030) fur = srgb(0xd84a22); if (length(e) < 0.021) { fur = srgb(0x0a0809); gloss = 0.8; if (length(e - vec2(0.008, -0.004)) < 0.0055) fur = vec3(1.6); } if (abs(e.x + 0.35 * abs(e.y) - 0.034) < 0.007 && abs(e.y) < 0.03) fur = srgb(0x3a3c48); }
          if (part == 1) fur = coat * (0.8 + 0.5 * smoothstep(0.35, 0.5, fract(l0.y * 9.0 + 3.0 * l0.z)));
          if (part == 2) { float b = l0.z + 0.35 * abs(l0.y - 0.80); fur = b < 0.262 ? srgb(0x50617a) : b < 0.288 ? srgb(0xf7d070) : b < 0.375 && b > 0.360 || b < 0.415 && b > 0.402 ? srgb(0xf4b04a) : srgb(0xe8481c); if (abs(l0.y - 0.795 + 0.05 * (l0.z - 0.2)) < 0.004) fur *= 0.4; gloss = 0.35; if (length(l0.yz - vec2(0.775, 0.212)) < 0.026) fur = srgb(0xf59a1e); }
          if (part == 3) { fur = srgb(0xf0641c); gloss = 0.3; }
          n = normalize(n + 0.10 * (down - 0.5));
        }
      } else if (w0 == 1) {
        fur = l0.z < 0.05 && l0.y > 0.095 && u.x > 0.026 ? srgb(0x9aa7b6) : srgb(0xf1f2f2);
        if (l0.z < -0.155 && u.x > 0.02) fur = srgb(0x141417);
        if (l0.z > 0.162) fur = srgb(0xf0c030);
        if (length(vec3(u.x, l0.yz) - vec3(0.040, 0.225, 0.135)) < 0.012) fur = srgb(0x101012);
      } else {
        fur = l0.z > 0.010 + 0.10 * max(u.x - 0.045, 0.0) && l0.y < 0.272 + 0.35 * max(0.03 - u.x, 0.0) ? srgb(0xf0ece2) : srgb(0x33292a);
        if (abs(length(vec2(l0.y - 0.396, l0.z - 0.050)) - 0.013) < 0.0035 && u.x > 0.02) fur = srgb(0xe8e2d8);
        if (l0.z > 0.082 && l0.y > 0.33) fur = srgb(0x141214);
      }
      if (w0 < 2) { gloss = 0.12; sunny = max(dot(n, beam), 0.0) * 0.8 * shade + 0.10; }
    } else {
      // Black above, white below, a white patch behind the eye and a gray saddle behind the fin.
      float big = 0.65 + 0.22 * POD[w0].w; vec3 a = l0 / big;
      fur = mix(srgb(0x0b0c11), srgb(0x8d8f98), 0.7 * smoothstep(0.35, 0.05, length((a - vec3(-1.05, 0.12, 0.0)) * vec3(0.7, 1.4, 0.5)) - 0.18));
      float under = a.y + 0.62 - 0.16 * smoothstep(1.2, 2.2, a.x) + 0.30 * smoothstep(-0.2, -0.9, a.x) * smoothstep(-2.0, -1.2, a.x);
      vec2 e = a.xy - vec2(1.62, -0.10 - 0.05 * a.x); e.y -= 0.18 * e.x;
      float white = min(under, (length(e * vec2(0.42, 1.0)) - 0.135)); if (abs(a.z) > 0.70 && a.y < -0.85) white = 1.0;
      fur = mix(srgb(0xf4f2f4) * 0.95, fur, smoothstep(-0.02, 0.02, white));
      gloss = 0.60;
    }
    c = fur * (sunCol * sunny + dome * (0.55 + 0.45 * n.y) * room + vec3(0.12) * max(-n.y, 0.0));
    mirror = gloss * (0.06 + 0.94 * pow(1.0 - max(dot(-rd, n), 0.0), SHOT == 4 ? 4.0 : 3.0)) * room;
    r = normalize(reflect(rd, n) + vec3(0, 0.1, 0));
  } else if (m == SAND) {
    // Wet sand by the tide's edge, then stones, then snow lying in the drifts.
    float grit = noise(q.xz * 60.0), clod = noise(q.xz * vec2(16.0, 24.0)) + 0.6 * noise(q.xz * vec2(41.0, 60.0)), wet = smoothstep(0.95, 0.15, s0 + 0.5 * noise(q.xz * 1.8)), snow = smoothstep(0.30, 0.40, 0.62 * fbm(q.xz * vec2(1.3, 2.2), 6) + 0.30 * smoothstep(0.2, 1.6, s0) + 0.13 * (clod - 0.8) - 0.05) * (1.0 - wet);
    vec3 sand = mix(mix(srgb(0x6d6157), srgb(0x3a3533), wet) * (0.75 + 0.4 * grit), srgb(0x2c2b2e), 0.6 * smoothstep(0.70, 0.78, noise(q.xz * vec2(30.0, 38.0))) * (1.0 - 0.7 * wet));
    vec2 x = q.xz * vec2(7.0, 16.0); float ridge = noise(x) + 0.5 * noise(x * 2.7 + 3.0);
    n = normalize(n + 0.22 * snow * smoothstep(14.0, 2.0, seen) * vec3(ridge - noise(x + vec2(0.35, 0.0)) - 0.5 * noise(x * 2.7 + vec2(3.9, 3.0)), 0.0, 0.0));
    sunny = max(dot(n, beam), 0.0) * shade;
    c = mix(sand, srgb(0xf0f3f8) * (0.90 + 0.10 * grit + 1.6 * step(0.985, hash2(floor(q.xz * 260.0))) * shade), snow) * (sunCol * 0.8 * sunny + dome * (0.6 + 0.4 * n.y) * room);
    mirror = wet * (0.42 + 0.55 * pow(1.0 - max(-rd.y, 0.0), 6.0)) * room;
    r = reflect(rd, normalize(vec3(0, 1, 0) + 0.035 * randSphere()));
    c *= 1.0 - mirror;
  } else if (m == WATER) {
    float f = 0.02 + 0.98 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0), foam, web = lace(SHOT == 0 ? q.xz * vec2(5.0, 3.4) + vec2(uTime * 0.02, 0.0) : SHOT == 1 ? q.xz * vec2(1.1, 0.6) + vec2(uTime * 0.12, 0.0) : SHOT == 2 ? q.xz * vec2(0.10, 0.05) : q.xz * vec2(1.6, 0.9));
    vec3 deep, white = vec3(0.90, 0.95, 1.0) * (dome * 0.85 + sunCol * 0.42 * max(dot(n, beam), 0.0));
    if (SHOT == 0) {
      deep = mix(srgb(0x04304f) * 0.55, srgb(0x1b8a96) * 0.55, smoothstep(0.5, 0.0, s0) + 0.5 * smoothstep(0.40, 0.73, h0)) * (0.75 + 0.35 * shade);
      // Surf: broken water against the rock, lace drifting off it, and a few caps out at sea.
      float fine = 0.5 * lace(q.xz * vec2(17.0, 11.0) + 0.05 * uTime) + 0.5 * lace(q.xz * vec2(58.0, 40.0) + 0.08 * uTime), froth = 0.45 * web + 0.55 * fine;
      foam = smoothstep(0.0, 0.16, froth - 0.44 - 0.62 * smoothstep(-0.05, 0.50 + 1.0 * noise(q.xz * 1.3 + uTime * 0.03), s0));
      foam = max(foam, smoothstep(0.20, 0.0, s0 + 0.35 * (froth - 0.6)));
      foam = max(foam, 0.90 * smoothstep(0.61, 0.73, h0 + 0.30 * (froth - 0.6)) * smoothstep(0.54, 0.66, froth));
      white = vec3(0.90, 0.97, 1.0) * (0.24 + 0.80 * shade * srgb(0xffd9ae)) * (0.40 + 0.90 * fine);
    } else if (SHOT == 1) {
      deep = mix(srgb(0x1f5266) * 0.62, srgb(0x62b8b0) * 0.85, smoothstep(0.25, 0.95, h0) * smoothstep(-3.0, -9.0, s0));
      float shallow = smoothstep(-3.5, -0.1, s0);
      deep = mix(deep, srgb(0x9c8674) * 0.55, 0.85 * shallow);
      f *= 0.60; r.y += 0.22;
      float broken = smoothstep(0.30, 0.55, noise1(q.z * 0.13 + 5.0 + floor(s0 * 0.09) * 2.3));
      foam = max(smoothstep(0.0, 0.16, web - 0.86 + 0.20 * smoothstep(-16.0, -2.0, s0) + 0.12 * shallow), smoothstep(0.42, 0.66, h0 * (0.50 + 0.6 * broken) + 0.75 * (web - 0.6)) * smoothstep(-1.5, -5.0, s0));
      white *= 0.62 + 0.55 * noise(q.xz * vec2(9.0, 3.5) + vec2(uTime * 0.3, 0.0)) + 0.25 * (web - 0.5);
      foam = max(foam, smoothstep(0.09, 0.0, -h0 - 0.06 * (web - 0.5)) * step(-1.5, s0) * smoothstep(0.30, 0.52, web + 0.3 * noise(q.xz * 14.0)));
    } else if (SHOT == 2) {
      deep = mix(srgb(0x07406e), srgb(0x1c86a4), fbm(q.xz * 0.02, 3)) * 0.55; foam = 0.55 * smoothstep(0.80, 0.95, web); f *= 0.5; white *= 0.8;
    } else {
      deep = mix(srgb(0x0b2a48), srgb(0x2f7f90), smoothstep(0.35, 0.75, h0)) * 0.35;
      foam = 0.9 * smoothstep(0.66, 0.80, h0) * smoothstep(0.55, 0.8, web);
      // White water where a back breaks the surface.
      for (int k = O; k < PODS; k++) {
        vec4 o = POD[k]; vec2 a = q.xz - o.xy; float cs = cos(o.z), sn = sin(o.z);
        a = vec2(cs * a.x + sn * a.y, -sn * a.x + cs * a.y);
        float ring = length(max(abs(a + vec2(1.2, 0.0)) - vec2(1.9, 0.15), 0.0));
        if (k == 1) ring = max(length(a * vec2(0.8, 1.0)) - 1.5, 0.0) * 0.7;
        foam = max(foam, smoothstep(1.1, 0.0, ring + 1.5 * (0.75 - web)));
      }
    }
    mirror = f * (1.0 - foam); c = mix(deep * (1.0 - f), white, foam);
    c += srgb(0x3a4c56) * 0.45 * mirror * wall; mirror *= 1.0 - wall;
    c += mirror * sunCol * (SHOT == 0 ? 1.1 : SHOT == 4 ? 2.6 : 0.0) * (SHOT == 0 ? shade : 1.0) * pow(max(dot(r, sunAt), 0.0), SHOT == 4 ? 160.0 : 260.0);
  }
  if (mirror > 0.003) c += mirror * (SHOT == 1 && m == WATER ? vec3(1.0, 0.80, 0.74) : vec3(1)) * min(sky(m < 0 ? rd : r, m < 0), vec3(m < 0 ? 60.0 : 3.0));

  // ---- The air in between ----
  if (SHOT == 0) c = c * clear_ + mist;
  else if (m >= 0) {
    float s = max(dot(rd, sunAt), 0.0);
    vec3 haze = SHOT == 1 ? mix(srgb(0xd9c3bd) * 0.62, srgb(0xffc9a8) * 0.85, pow(s, 10.0)) : SHOT == 2 ? srgb(0xa9d6ea) * 0.62 : mix(srgb(0x7a6090) * 0.40, srgb(0xffb066) * 1.0, pow(s, 60.0));
    c = mix(haze, c, SHOT == 1 ? exp(-0.00055 * seen * seen - 0.006 * seen) : SHOT == 2 ? exp(-0.0016 * seen) : exp(-0.0042 * seen));
  }
  if (SHOT == 4) {
    // Breath hanging over the old male and another, and the water thrown up by the leap, all lit from behind.
    for (int k = O; k < 3; k++) {
      vec3 at = (k == 0 ? vec3(0.15, 0.28, 20.8) : k == 1 ? vec3(-1.05, 0.25, 36.0) : vec3(6.75, 0.0, 24.4)) - eye, f = normalize(to - eye), side = normalize(cross(vec3(0, 1, 0), f)), up = cross(f, side);
      vec2 s = vec2(dot(at, side), dot(at, up)) / dot(at, f) * 1.6 * zoom, a = (p - s) * (k == 1 ? 1.6 : 1.0);
      float body, wide = 0.018 + 0.34 * max(a.y, 0.0), way = 0.0; vec2 u = vec2(0);
      if (k < 2) a.x -= 0.22 * a.y;
      else { a -= vec2(-0.050, 0.055); way = sign(a.x); u.x = abs(a.x) - 0.050; u = vec2(u.x - 0.45 * a.y, a.y + 1.6 * u.x * u.x); }
      float puff = fbm(k < 2 ? vec3(a.x * 13.0, a.y * 8.0 - uTime * 0.5, 3.0 + uTime * 0.2 + float(k) * 9.0) : vec3(u.x * 24.0 + 7.0 * way, u.y * 15.0 - uTime * 0.4, 5.0 + way), 6);
      if (k < 2) body = exp(-pow(a.x / wide, 2.0)) * smoothstep(-0.01, 0.03, a.y) * smoothstep(0.52, 0.10, a.y + 0.5 * (puff - 0.5)) * (0.25 + 0.95 * smoothstep(0.30, 0.62, puff));
      else {
        // Two sheets of spray falling away from her, breaking up into drops at their tips, over a collar of foam.
        float tall = (way < 0.0 ? 0.10 : 0.13) * smoothstep(-0.07, 0.01, u.x) * smoothstep(0.15, 0.02, u.x);
        body = smoothstep(0.035, -0.05, u.y - tall * (0.2 + 1.7 * puff)) * smoothstep(0.30, 0.62, puff + 0.22 * smoothstep(0.09, 0.0, a.y)) * smoothstep(-0.035, 0.005, a.y + 0.03 * puff) * smoothstep(0.26, 0.14, abs(a.x));
        body = max(body, 0.9 * smoothstep(0.7, 1.3, puff + 1.15 * exp(-pow(a.x / 0.17, 2.0) - pow((a.y + 0.012) / 0.024, 2.0)) - 0.02) * smoothstep(0.32, 0.22, abs(a.x)) * smoothstep(0.12, 0.08, abs(a.y)));
        vec2 cell = floor(a * 62.0), drop = fract(a * 62.0) - 0.12 - 0.76 * vec2(hash2(cell), hash2(cell + 5.0));
        body = max(body, step(hash2(cell + 9.0), 0.24 * smoothstep(0.26, 0.10, abs(a.x)) * smoothstep(0.24, 0.08, a.y) * step(0.0, a.y)) * smoothstep(0.13, 0.04, length(drop)) * 0.8);
      }
      c = mix(c, mix(srgb(0xd9a0a8) * 0.8, srgb(0xffdcae) * 1.9, k == 2 ? smoothstep(0.35, 0.75, puff) : 0.75), 0.92 * body * (k == 2 || seen > length(at) - 1.0 ? 1.0 : 0.0));
    }
  } else if (SHOT == 1) {
    // Blowing snow, near and far.
    for (int k = O; k < 5; k++) {
      float f = float(k);
      vec2 u = p * (3.0 + 3.4 * f) + vec2(uTime * (0.72 - 0.08 * f), uTime * 0.64) + f * 13.7; u.x += 0.5 * u.y;
      vec2 i = floor(u), a = fract(u) - 0.25 - 0.5 * vec2(hash2(i + 1.0), hash2(i + 2.0));
      float s = (0.030 + 0.035 * hash2(i + 5.0)) * (1.6 - 0.22 * f);
      c += srgb(0xeaf0fa) * 0.42 * step(0.62, hash2(i)) * smoothstep(s, s * 0.35, length(a * vec2(1.0, 0.8))) * (0.35 + 0.13 * f);
    }
  }
  if (SHOT == 0 || SHOT == 2 && (m < 0 || m == WATER)) {
    // Gulls riding the wind along the cliffs; at the bird cliff, kittiwakes over the water, two of them close by.
    vec2 home = SHOT == 2 ? vec2(-0.75, 0.05) : mix(vec2(0.32, 0.34), vec2(-0.08, 0.36), uPoster);
    for (int k = O; k < 26; k++) {
      float f = float(k), size = k < 3 ? 0.095 - 0.022 * f : 0.010 + 0.020 * hash1(f * 3.3), soft = 0.0012;
      vec2 at = home + vec2(1.0, 0.75) * (vec2(hash1(f * 1.7), hash1(f * 2.9)) - vec2(0.45, 0.62)) * mix(1.0, 0.8, uPoster);
      if (k < 3 && SHOT == 0) at = home + mix(vec2(-0.42 + 0.52 * f, 0.34 - 0.19 * f), vec2(-0.24 + 0.27 * f, 0.30 - 0.10 * f), uPoster);
      if (SHOT == 2) { size *= k < 3 ? 1.0 : 2.0; at = vec2(-1.5, -0.9) + vec2(1.35, 1.7) * vec2(hash1(f * 1.7 + 3.0), hash1(f * 2.9 + 1.0)); if (k == 0) { size = 0.30; at = vec2(-1.02, 0.40); soft = 0.0035; } if (k == 1) { size = 0.17; at = vec2(-0.92, -0.38); soft = 0.002; } }
      at += size * vec2(sin(uTime * 0.23 + f), 0.6 * sin(uTime * 0.31 + f * 2.0));
      vec2 on;
      float g = gull(p - at, size, 0.7 * (hash1(f * 5.1) - 0.5), 0.55 + 0.45 * sin(uTime * (1.2 + hash1(f)) + f * 2.4), on);
      vec3 feather = SHOT == 0 ? mix(srgb(0x1d3b56) * 0.4, c, k < 3 ? 0.12 : 0.35 + 0.3 * hash1(f)) : mix(srgb(0x8ea2b8) * 0.62, vec3(1.0, 0.99, 0.95), smoothstep(-0.05, 0.035, on.y + 0.02 * sin(on.x * 46.0) * on.x)) * mix(1.0, 0.72, smoothstep(0.10, 0.34, on.x) * smoothstep(0.62, 0.36, on.x)) * mix(1.0, 0.06, smoothstep(0.80, 0.86, on.x + 0.8 * on.y));
      c = mix(c, feather, smoothstep(soft, -soft, g));
    }
  }
  return SHOT == 0 ? pow(c * 2.4, vec3(1.10)) * 0.48 : c;
}

vec3 scene(vec2 p, vec2 uv) {
  O = int(min(uSample, 0.0));
  SHOT = int(uV + 0.5) % 5;
  vec3 c;
  if (SHOT == 3) c = kelp(p); else c = shot(p);
  return c;
}
