// Harbor Town: a fishing harbor at the end of the day, wooden houses on stilts with their lamps lit.
// One set for the key art and every episode; a shot picks the camera, the hour and the weather.
// Written for the Windows shader compiler, which unrolls loops and copies functions: loops start at ZERO,
// and what is big is called from one place only.
#define ZERO min(0, int(uSample))
const int LOOKS = 3; // rays for each of shade.mjs's samples: they are quick, and what they find is grainy

// ---- The shot -------------------------------------------------------------------------------------------
vec3 eye, look, sunDir, sunCol, skyTop, skyMid, skyLow, fogCol, forward, rightward;
vec3 person;   // where somebody stands
vec4 boat0;    // the near boat: x, z, heading, size (below zero: an open boat)
float haul, list;                    // how high it lies when it isn't afloat, how far it leans
float zoomed, focus, lens, exposure;
float level, chop, wet, rain, bank;        // the water's height and waves; how wet the ground is
float fogThick, mist, cloudy, sunLight, fill, dust, litShare, lampPower;
int V;

void shot() {
  V = int(uV + 0.5);
  // The key art: dusk, from a boat coming in.
  eye = mix(vec3(-7.0, 2.2, -45.0), vec3(3.0, 2.6, -52.0), uPoster);
  look = mix(vec3(2.0, 5.0, 0.0), vec3(8.5, 13.6, 0.0), uPoster);
  zoomed = mix(1.42, 1.5, uPoster);
  boat0 = vec4(mix(10.5, 8.2, uPoster), -19.5, 2.75, 1.0); haul = -9.0; list = 0.0; person = vec3(3.5, 1.9, -9.7);
  focus = 40.0; lens = 0.02;
  sunDir = vec3(0.32, 0.01, 1.0); sunCol = srgb(0xffa050) * 1.1; sunLight = 0.0;
  skyTop = srgb(0x08294c) * 0.7; skyMid = srgb(0x286a92) * 0.72; skyLow = srgb(0xff934c) * 0.95;
  fogCol = srgb(0x3a7294) * 0.42;
  level = 0.0; chop = 0.55; wet = 0.0; rain = 0.0;
  fogThick = 0.006; mist = 0.8; cloudy = 0.45; fill = 0.35; dust = 0.0;
  litShare = 0.66; lampPower = 0.75; exposure = 1.75; bank = 1.0;
  if (V == 1) {
    // Low tide: the boats aground on the wet sand, the sun just up behind the piles.
    eye = vec3(-17.5, -0.55, -15.5); look = mix(vec3(8.0, 1.7, -7.5), vec3(8.0, 9.8, -8.5), uPoster); zoomed = mix(1.1, 0.98, uPoster);
    boat0 = vec4(-6.0, -13.6, 0.55, 0.9); haul = -1.35; list = 0.2; focus = 14.0; lens = 0.03;
    level = -1.95; chop = 0.12; wet = 1.0;
    sunDir = vec3(0.96, 0.085, -0.27); sunCol = srgb(0xffb070) * 2.6; sunLight = 1.0;
    skyTop = srgb(0x5b8fb5) * 0.8; skyMid = srgb(0xa9c3cf) * 0.8; skyLow = srgb(0xffc9a0) * 1.0; fogCol = srgb(0xd9c6bd) * 0.7;
    fogThick = 0.009; mist = 0.6; cloudy = 0.35; litShare = 0.12; lampPower = 0.35; exposure = 0.9;
  }
  if (V == 2) {
    // Knots: the street behind the boathouses, in the rain.
    eye = vec3(-13.0, 3.1, 4.5); look = vec3(12.0, 3.7, 3.3); zoomed = 1.5; person = vec3(-1.2, 1.6, 4.0);
    focus = 15.0; lens = 0.03; wet = 1.0; rain = 1.0; mist = 0.0; fogThick = 0.02;
    skyTop = srgb(0x0f2438) * 0.6; skyMid = srgb(0x24506e) * 0.6; skyLow = skyMid; fogCol = srgb(0x24506e) * 0.6; sunCol = vec3(0.0);
    litShare = 0.7; lampPower = 0.8; exposure = 1.7; cloudy = 0.9;
  }
  if (V == 3) {
    // The pier that burned: black stumps walking into the sunset.
    eye = vec3(-49.0, 1.5, 3.0); look = vec3(-60.5, 1.75, -30.0); zoomed = 1.75; person = vec3(-59.8, 1.88, -15.4);
    boat0 = vec4(-49.5, -58.0, 0.5, -0.5); focus = 24.0; lens = 0.05;
    sunDir = vec3(-0.37, 0.045, -1.0); sunCol = srgb(0xff9a45) * 4.0; sunLight = 0.8;
    skyTop = srgb(0x1f4c86) * 0.7; skyMid = srgb(0x74809c) * 0.7; skyLow = srgb(0xff9a48) * 1.15; fogCol = srgb(0xc98d74) * 0.65;
    chop = 0.35; fogThick = 0.004; mist = 0.0; cloudy = 0.62; exposure = 0.9; lampPower = 0.0;
  }
  if (V == 4) {
    // A trawler comes out of the fog, past the lamp at the pier's end.
    eye = vec3(21.7, 3.4, -11.2); look = vec3(5.0, 4.6, -44.0); zoomed = 1.35; boat0 = vec4(4.0, -38.5, -0.9, 1.35); person = vec3(21.7, 1.9, -26.6);
    focus = 9.0; lens = 0.005; skyTop = srgb(0x8fabb2) * 0.7; skyMid = srgb(0x9cb5b8) * 0.7; skyLow = skyMid; fogCol = srgb(0x93afb5) * 0.7; sunCol = vec3(0.0);
    chop = 0.4; fogThick = 0.042; mist = 0.0; cloudy = 0.0; exposure = 0.8; lampPower = 1.1;
  }
  if (V == 5) {
    // The boathouse: early sun through its open door, over a boat nobody has seen for years.
    eye = vec3(-53.6, 1.75, -11.7); look = vec3(-42.0, 2.35, -9.7); zoomed = 1.0; boat0 = vec4(-47.2, -9.3, 2.75, -0.62); haul = 1.36; person = vec3(-41.6, 0.9, -11.75);
    focus = 6.0; lens = 0.015; sunDir = vec3(0.90, 0.33, -0.22); sunCol = srgb(0xffc27a) * 6.0; sunLight = 2.0; dust = 0.02; fill = 0.2; wet = 1.0;
    skyTop = srgb(0x7fb0d0) * 1.0; skyMid = srgb(0xc6d9de) * 1.0; skyLow = srgb(0xffdcb0) * 1.1; fogCol = srgb(0xc6d9de) * 0.8; chop = 0.4;
    fogThick = 0.012; mist = 0.0; cloudy = 0.4; litShare = 0.0; lampPower = 1.0; exposure = 1.1;
  }
  if (V == 6) {
    // High water: the town flooded to its windows, by moonlight.
    eye = vec3(-20.0, 23.0, -38.0); look = vec3(9.0, 3.5, 3.0); zoomed = 1.25; focus = 45.0; boat0 = vec4(-3.5, -14.0, 2.2, 0.9);
    level = 3.1; chop = 0.5; sunDir = vec3(-0.12, 0.36, 0.88); sunCol = srgb(0xbcd6ff) * 2.2; sunLight = 0.5;
    skyTop = srgb(0x12304f) * 1.0; skyMid = srgb(0x2b5f86) * 1.0; skyLow = skyMid; fogCol = srgb(0x2f6488) * 0.6;
    fogThick = 0.006; mist = 1.2; cloudy = 0.6; litShare = 0.4; lampPower = 0.9; exposure = 1.7;
  }
  sunDir = normalize(sunDir);
}

// ---- Sampling: each pixel's samples spread evenly instead of at random -----------------------------------
vec4 even(int k) { return fract(vec4(hash2(gl_FragCoord.xy), hash2(gl_FragCoord.xy + 37.7), hash2(gl_FragCoord.xy + 75.1), hash2(gl_FragCoord.xy + 113.3)) + (uSample * float(LOOKS) + float(k) + 1.0) * vec4(0.8566748838545, 0.7338918566271, 0.6287067210378, 0.5385972572236)); }
vec3 around(vec3 n, vec2 u) {
  float z = 1.0 - 2.0 * u.x, a = 6.2831853 * u.y;
  return normalize(n * 1.0001 + vec3(sqrt(max(0.0, 1.0 - z * z)) * vec2(cos(a), sin(a)), z));
}
vec2 spin(vec2 v, float a) { float c = cos(a), s = sin(a); return vec2(c * v.x + s * v.y, c * v.y - s * v.x); }
float is(bool b) { return b ? 1.0 : 0.0; }

// ---- What a ray meets -------------------------------------------------------------------------------------
const int NONE = 0, WALL = 1, ROOF = 2, LAND = 3, DECK = 4, PILE = 5, BOAT = 6, BRICK = 7, LAMP = 8, IRON = 9, WATER = 10;
// Kept small: what a surface is made of is worked out once, after.
struct Hit { float t; vec3 n; int what; int which; float dark; };
Hit H;

// Houses: x, z, base, ridge along the shore (1) or toward the sea (0) | half width, wall, half depth, rise.
const int HOUSES = 24;
const vec4 HA[24] = vec4[24](
  vec4(-9.5, -3.2, 1.9, 0.0), vec4(-2.6, -4.0, 1.9, 0.0), vec4(3.9, -3.0, 1.9, 0.0), vec4(10.8, -4.4, 1.9, 0.0),
  vec4(17.6, -3.4, 1.9, 0.0), vec4(27.4, -3.8, 1.9, 0.0), vec4(34.2, -3.0, 1.9, 0.0),
  vec4(-6.0, 9.5, 1.6, 1.0), vec4(3.5, 10.5, 1.6, 0.0), vec4(12.6, 9.6, 1.6, 1.0), vec4(22.4, 10.4, 1.6, 0.0), vec4(32.0, 9.8, 1.6, 1.0),
  vec4(-1.5, 26.5, 5.9, 0.0), vec4(8.2, 27.5, 5.9, 1.0), vec4(17.4, 26.4, 5.9, 0.0), vec4(27.4, 27.2, 5.9, 1.0), vec4(38.0, 26.4, 5.9, 0.0),
  vec4(5.0, 43.5, 11.8, 1.0), vec4(15.4, 42.6, 11.8, 0.0), vec4(34.0, 43.4, 11.8, 1.0),
  vec4(25.0, 58.0, 18.6, 0.0), vec4(25.0, 52.6, 18.6, 0.0), vec4(44.0, 9.8, 1.6, 0.0), vec4(-9.4, 24.6, 5.9, 0.0));
const vec4 HB[24] = vec4[24](
  vec4(2.5, 3.0, 4.0, 2.2), vec4(2.9, 5.0, 4.6, 2.5), vec4(2.4, 2.9, 4.0, 2.1), vec4(3.1, 5.3, 4.8, 2.7),
  vec4(2.6, 3.1, 4.2, 2.3), vec4(3.0, 5.1, 4.6, 2.6), vec4(2.6, 3.2, 4.0, 2.2),
  vec4(3.4, 5.4, 4.6, 2.7), vec4(3.2, 7.4, 4.4, 2.9), vec4(3.4, 5.4, 5.0, 2.6), vec4(3.4, 7.6, 4.6, 3.0), vec4(3.4, 5.6, 4.8, 2.7),
  vec4(3.0, 5.2, 4.0, 2.8), vec4(3.2, 5.4, 4.4, 2.6), vec4(3.0, 5.2, 4.2, 2.9), vec4(3.2, 5.3, 4.6, 2.6), vec4(3.0, 5.4, 4.0, 2.8),
  vec4(3.0, 3.2, 4.2, 2.5), vec4(3.0, 5.2, 4.0, 2.8), vec4(3.0, 5.2, 4.4, 2.6),
  vec4(4.0, 5.6, 7.0, 4.6), vec4(1.7, 10.5, 1.7, 7.5), vec4(3.3, 7.4, 4.6, 2.9), vec4(2.8, 3.2, 3.8, 2.5));

vec3 paint(int i) {
  int k = i == 0 ? 0 : i == 1 ? 1 : i == 2 ? 2 : i == 3 ? 0 : i == 4 ? 3 : i == 5 ? 4 : i == 6 ? 0 : (i * 5 + 2) % 7;
  if (i == 20 || i == 21) return srgb(0xc9cdca);
  return k == 0 ? srgb(0x7d2418) : k == 1 ? srgb(0xb7a98c) : k == 2 ? srgb(0x3d5a6b) : k == 3 ? srgb(0xa8752f) : k == 4 ? srgb(0x37544a) : k == 5 ? srgb(0xbfc2bb) : srgb(0x57514a);
}

// A ray through half-spaces: what is left of it is inside all of them.
float tn, tf; vec3 nn;
void cut(vec3 o, vec3 d, vec3 n, float w) {
  float k = dot(n, d), t = (w - dot(n, o)) / (abs(k) < 1e-6 ? 1e-6 : k);
  if (k < 0.0) { if (t > tn) { tn = t; nn = n; } } else tf = min(tf, t);
}
void slabs(vec3 o, vec3 d, vec3 lo, vec3 hi) {
  vec3 i = 1.0 / (d + step(abs(d), vec3(1e-6)) * 1e-6), a = (lo - o) * i, b = (hi - o) * i, m = min(a, b), M = max(a, b);
  tn = max(max(m.x, m.y), m.z); tf = min(min(M.x, M.y), M.z);
  nn = m.x == tn ? vec3(-sign(d.x), 0.0, 0.0) : m.y == tn ? vec3(0.0, -sign(d.y), 0.0) : vec3(0.0, 0.0, -sign(d.z));
}
bool nearer() { return tn < tf && tn > 0.002 && tn < H.t; }
void keep(int what, int which) { H.t = tn; H.n = nn; H.what = what; H.which = which; }

void box(vec3 ro, vec3 rd, vec3 c, vec3 s, int what, int which) {
  slabs(ro - c, rd, -s, s);
  if (nearer()) keep(what, which);
}
void houses(vec3 ro, vec3 rd) {
  for (int i = ZERO; i < HOUSES; i++) {
    vec4 a = HA[i], b = HB[i];
    vec3 c = vec3(a.x, a.z, a.y), oc = ro - c - vec3(0.0, 0.5 * (b.y + b.w), 0.0);
    float r = length(vec3(b.x, 0.5 * (b.y + b.w), b.z)) + 0.8, m = dot(oc, rd), q = dot(oc, oc) - r * r;
    if (m * m < q || (q > 0.0 && m > 0.0)) continue;
    vec3 o = ro - c, d = rd;
    if (a.w > 0.5) { o = vec3(o.z, o.y, -o.x); d = vec3(d.z, d.y, -d.x); }
    float slope = b.w / b.x, L = inversesqrt(1.0 + slope * slope);
    vec3 r1 = vec3(slope, 1.0, 0.0) * L, r2 = vec3(-slope, 1.0, 0.0) * L;
    bool spire = i == 21;
    // The roof, a slab a hand thick that hangs past the walls.
    float over = spire ? 0.25 : 0.42, top = b.y + b.w + 0.16;
    slabs(o, d, vec3(-b.x - over, b.y - slope * over - 0.05, -b.z - over), vec3(b.x + over, top + 0.1, b.z + over));
    cut(o, d, r1, top * L); cut(o, d, r2, top * L);
    if (spire) { cut(o, d, r1.zyx, top * L); cut(o, d, r2.zyx, top * L); }
    if (nearer()) {
      vec3 h = o + d * tn;
      float under = (top - slope * abs(h.x) - h.y) * L, out_ = tf;
      if (spire || under < 0.2) keep(ROOF, i);
      else {
        // From below: the roof's inner side.
        cut(o, d, r1, top * L - 0.2); cut(o, d, r2, top * L - 0.2);
        if (tf < out_ - 1e-4 && tf < H.t) { H.t = tf; H.n = vec3(-sign(o.x + d.x * tf) * slope, -1.0, 0.0) * L; H.what = ROOF; H.which = i; }
      }
    }
    // The walls, up to the gables.
    slabs(o, d, vec3(-b.x, -0.4, -b.z), vec3(b.x, b.y + b.w, b.z));
    cut(o, d, r1, (b.y + b.w) * L); cut(o, d, r2, (b.y + b.w) * L);
    if (nearer()) keep(WALL, i);
    if (i > 6 && !spire && i != 20) {
      vec3 e = vec3(b.x * 0.35, b.y + b.w * 0.75, b.z * (hash1(float(i)) - 0.5));
      slabs(o - e, d, vec3(-0.32, -1.0, -0.4), vec3(0.32, 1.5, 0.4));
      if (nearer()) keep(BRICK, i);
    }
  }
}
// Round piles on a grid under the decks, walked cell by cell.
void piles(vec3 ro, vec3 rd) {
  for (int j = ZERO; j < 3; j++) {
    // Under the front row, under the pier, and what is left of the pier that burned.
    vec3 lo = j == 0 ? vec3(-14.2, -3.0, -10.0) : j == 1 ? vec3(19.75, -3.0, -28.4) : vec3(-62.6, -3.0, -66.0), hi = j == 0 ? vec3(38.2, 1.7, 1.4) : j == 1 ? vec3(22.55, 2.5, -10.0) : vec3(-57.4, 3.6, -4.0);
    vec2 cell = j == 0 ? vec2(1.9, 2.3) : j == 1 ? vec2(2.8, 2.6) : vec2(2.6, 3.1);
    slabs(ro, rd, lo, hi);
    if (tn > tf || tf < 0.0 || tn > H.t) continue;
    float t = max(tn, 0.0) + 0.001, end = min(tf, H.t), h2 = dot(rd.xz, rd.xz);
    for (int i = ZERO; i < 40; i++) {
      if (t > end) break;
      vec2 q = ro.xz + rd.xz * t, id = floor((q - lo.xz) / cell);
      vec2 c = lo.xz + (id + 0.5) * cell + (vec2(hash2(id + 1.7), hash2(id + 5.1)) - 0.5) * 0.3, o = ro.xz - c;
      float b = dot(o, rd.xz), D = b * b - h2 * (dot(o, o) - 0.0196), s = (-b - sqrt(max(D, 0.0))) / h2, y = ro.y + rd.y * s;
      // The burned ones end anywhere, on a slant.
      float cap = hi.y - is(j == 2) * (3.2 * hash2(id + 9.4) + 1.6 * dot(o + rd.xz * s, vec2(hash2(id + 2.2), hash2(id + 8.8)) - 0.5));
      if (y > cap) { s += 2.0 * sqrt(max(D, 0.0)) / h2; y = ro.y + rd.y * s; }
      if (D > 0.0 && s > 0.002 && s < H.t && y > lo.y && y < cap) {
        H.t = s; H.n = vec3((o + rd.xz * s) / 0.14, 0.0).xzy; H.what = PILE; H.which = j == 2 ? 999 : int(id.x) * 7 + int(id.y);
        break;
      }
      vec2 e = (lo.xz + (id + step(0.0, rd.xz)) * cell - ro.xz) / (rd.xz + step(abs(rd.xz), vec2(1e-6)) * 1e-6);
      t = max(t, min(e.x, e.y)) + 0.002;
    }
  }
}

// ---- The land -----------------------------------------------------------------------------------------------
float ground(vec2 x) {
  float z = x.y;
  float g = 1.6 + 4.3 * smoothstep(14.0, 22.0, z) + 5.9 * smoothstep(31.0, 39.0, z) + (6.8 * smoothstep(47.0, 55.0, z) + 15.0 * smoothstep(64.0, 120.0, z)) * smoothstep(-22.0, 10.0, x.x - 0.22 * z);
  g += 9.0 * smoothstep(46.0, 80.0, x.x) * smoothstep(-6.0, 20.0, z) + 1.3 * (noise(x * 0.31) - 0.5) * smoothstep(-13.0, -17.0, x.x);
  return mix(-3.0, g, smoothstep(-31.0, -15.0, x.x - 0.22 * max(z, 0.0) + 3.0 * sin(z * 0.13)) * smoothstep(-1.0, 1.4, z));
}
// Spruces: cones, standing where the houses don't. Below 0 between them, by how far the next one is.
float spruces(vec2 x) {
  vec2 cell = floor(x / 3.4);
  float top = -7.0;
  for (int k = ZERO; k < 9; k++) {
    vec2 id = cell + vec2(float(k - (k / 3) * 3), float(k / 3)) - 1.0, r = vec2(hash2(id), hash2(id + 19.3)), c = (id + 0.15 + 0.7 * r) * 3.4;
    float woods = smoothstep(56.0, 68.0, c.y + 0.35 * abs(c.x - 25.0)) + smoothstep(47.0, 58.0, c.x);
    float gaps = 1.0 - smoothstep(2.0, 4.0, min(abs(c.y - 18.5), min(abs(c.y - 35.5), abs(c.y - 50.0))));
    float grows = step(hash2(id + 7.9), max(0.86 * woods, 0.3 * gaps)) * step(-8.0 + 0.22 * c.y, c.x);
    float tall = mix(4.0, 9.5, r.x * r.y + 0.3);
    vec2 e = x - c;
    float d = length(e);
    top = max(top, mix(-7.0, tall * (1.0 - d / (0.2 * tall) * (1.0 + 0.22 * sin(atan(e.y, e.x) * 7.0 + r.x * 40.0) * sin(d * 9.0))), grows));
  }
  return top;
}
void land(vec3 ro, vec3 rd, int steps) {
  slabs(ro, rd, vec3(-40.0, -3.0, -1.5), vec3(120.0, 62.0, 150.0));
  if (tn > tf || tf < 0.0 || tn > H.t) return;
  float t = max(tn, 0.02) + rand() * 0.1, end = min(tf, H.t), g0 = 0.0, gx = 0.0;
  int look2 = 0;
  vec3 q = ro;
  for (int i = ZERO; i < steps; i++) {
    // Once it is met, two more looks beside it give its slope.
    if (look2 == 0) q = ro + rd * t;
    float g = ground(q.xz + (look2 == 1 ? vec2(0.3, 0.0) : look2 == 2 ? vec2(0.0, 0.3) : vec2(0.0))), h = q.y - g;
    if (look2 == 2) {
      H.t = t; H.what = LAND; H.which = 0;
      H.dark = is(q.y - g0 > 0.25);
      H.n = normalize(vec3(g0 - gx, 0.3, g0 - g) + H.dark * vec3(hash2(floor(q.xz * 6.0)) - 0.5, 0.2, hash2(floor(q.xz * 6.0) + 9.0) - 0.7));
      return;
    }
    if (look2 == 1) { gx = g; look2 = 2; }
    else {
      h = h < 10.0 ? min(h, 0.2 * (h - spruces(q.xz))) : 0.5 * h - 4.5;
      if (h < 0.001 * t) { g0 = g; look2 = 1; } else t += max(0.8 * h, 0.04 + 0.0007 * t);
      if (t > end) return;
    }
  }
}

// ---- The boats ------------------------------------------------------------------------------------------------
float seg(vec3 p, vec3 a, vec3 b, float r) { vec3 q = p - a, e = b - a; return length(q - e * clamp(dot(q, e) / dot(e, e), 0.0, 1.0)) - r; }
float block(vec3 p, vec3 s) { vec3 q = abs(p) - s; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0); }
int part;
float hull(vec3 p) {
  // Bow at +x; the waterline at 0.
  float x = p.x - 0.32 * max(p.y, -0.3) * smoothstep(0.0, 5.0, p.x), s = x / 5.6, f = max(s, 0.0), a = max(-s, 0.0);
  float sheer = 0.95 + 1.05 * f * f + 0.28 * a * a, keel = -0.8 + 0.75 * f * f * f * f;
  float up = clamp((p.y - keel) / (sheer - keel), 0.0, 1.0);
  float beam = 1.85 * (1.0 - pow(f, 2.4)) * (1.0 - 0.22 * a * a) * mix(0.35, 1.0, sqrt(up));
  float side = (abs(p.z) - beam) * 0.75;
  float d = max(max(side, p.y - sheer), max(keel - p.y, abs(x) - 5.6));
  // The deck, behind a bulwark.
  float well = max(max(side + 0.09, 0.42 + 0.7 * f * f - p.y), abs(x + 0.05) - 5.35);
  return max(d, -well);
}
float boat(vec3 p, bool cabin) {
  float d = hull(p); part = 0;

  if (!cabin) { float seat = block(p - vec3(0.3, 0.62, 0.0), vec3(0.28, 0.05, 1.5)); if (seat < d) { d = seat; part = 5; } return d; }
  vec3 w = p - vec3(-1.5, 1.45, 0.0);
  float house = block(w, vec3(1.35, 1.05, 0.98)) - 0.03, roof = block(w - vec3(0.08, 1.13, 0.0), vec3(1.62, 0.06, 1.15)) - 0.02;
  if (house < d) { d = house; part = 1; }
  if (roof < d) { d = roof; part = 2; }
  // Mast, boom, stays and the gallows aft.
  float rig = seg(p, vec3(0.55, 0.4, 0.0), vec3(0.45, 6.4, 0.0), 0.075);
  rig = min(rig, seg(p, vec3(0.5, 2.1, 0.0), vec3(3.4, 4.2, 0.0), 0.05));
  rig = min(rig, seg(p, vec3(-4.3, 0.6, 0.9), vec3(-4.2, 3.2, 0.7), 0.06));
  rig = min(rig, seg(p, vec3(-4.3, 0.6, -0.9), vec3(-4.2, 3.2, -0.7), 0.06));
  rig = min(rig, seg(p, vec3(-4.2, 3.2, 0.7), vec3(-4.2, 3.2, -0.7), 0.06));
  if (rig < d) { d = rig; part = 3; }
  float wire = seg(p, vec3(0.45, 6.3, 0.0), vec3(6.2, 1.95, 0.0), 0.012);
  wire = min(wire, seg(p, vec3(0.45, 6.3, 0.0), vec3(-4.2, 3.2, 0.0), 0.012));
  wire = min(wire, seg(p, vec3(0.45, 6.0, 0.0), vec3(3.4, 4.2, 0.0), 0.012));
  wire = min(wire, seg(vec3(p.xy, abs(p.z)), vec3(0.45, 5.6, 0.0), vec3(0.2, 1.0, 1.7), 0.012));
  if (wire < d) { d = wire; part = 3; }
  float top = length(p - vec3(0.45, 6.5, 0.0)) - 0.07;
  if (top < d) { d = top; part = 6; }
  // Floats and boxes on the deck.
  float gear = min(length(p - vec3(2.6, 1.05, 0.55)) - 0.27, length(p - vec3(2.95, 1.1, 0.15)) - 0.25);
  gear = min(gear, length(vec3(p.x + 3.1, p.y - 0.75, abs(p.z) - 1.12)) - 0.24);
  if (gear < d) { d = gear; part = 4; }
  float crate = min(block(p - vec3(1.8, 0.75, -0.6), vec3(0.42, 0.25, 0.3)), block(p - vec3(-3.4, 0.7, 0.1), vec3(0.4, 0.28, 0.5)));
  if (crate < d) { d = crate; part = 5; }
  return d;
}
vec4 fleet(int i) {
  return i == 0 ? boat0 : i == 1 ? vec4(23.9, -14.8, -1.45, 0.86) : i == 2 ? vec4(-4.5, -13.0, 0.35, -0.42) : vec4(1.0, -10.5, 2.9, -0.4);
}
float bob(int i) { return i == 0 && haul > -5.0 ? haul : level < -1.0 ? level + 0.35 : level + 0.05 * sin(uTime * 0.9 + float(i) * 2.0); }
// From the world into a boat's own axes and size.
void aboard(int i, inout vec3 o, inout vec3 d) {
  vec4 b = fleet(i);
  float roll = 0.02 * sin(uTime * 0.8 + float(i)) + (i == 0 ? list : 0.0);
  o = (o - vec3(b.x, bob(i), b.y)) / abs(b.w);
  o.xz = spin(o.xz, b.z); d.xz = spin(d.xz, b.z);
  o.yz = spin(o.yz, roll); d.yz = spin(d.yz, roll);
}
void boats(vec3 ro, vec3 rd) {
  for (int i = ZERO; i < 4; i++) {
    float size = fleet(i).w, k = abs(size);
    bool cabin = size > 0.0;
    vec3 o = ro, d = rd;
    aboard(i, o, d);
    slabs(o, d, vec3(-5.9, -0.9, -1.95), vec3(6.6, cabin ? 6.7 : 2.2, 1.95));
    if (tn > tf || tf < 0.0 || tn * k > H.t) continue;
    float t = max(tn, 0.0), end = min(tf, H.t / k);
    int corner = -1, was = 0;
    vec3 n = vec3(0.0);
    for (int s = ZERO; s < 96; s++) {
      // Once it is met, four more looks around it give its normal.
      vec3 e = corner < 0 ? vec3(0.0) : 0.5773 * (2.0 * vec3(float(((corner + 3) >> 1) & 1), float((corner >> 1) & 1), float(corner & 1)) - 1.0);
      float h = boat(o + d * t + 0.004 * e, cabin);
      if (corner >= 0) {
        n += e * h; corner++;
        if (corner == 4) { H.t = t * k; H.n = normalize(n); H.what = BOAT; H.which = i * 10 + was; break; }
      } else {
        if (h < 0.0015 + 0.0002 * t) { corner = 0; was = part; } else t += h * 0.9;
        if (t > end) break;
      }
    }
  }
}

// ---- Lamps --------------------------------------------------------------------------------------------------------
const int LAMPS = 11;
const vec3 WARM = vec3(1.0, 0.52, 0.17);
// On the pier, along the quay, in the streets behind; the last is the near boat's, or the lantern in the boathouse.
const vec4 LIGHTS[10] = vec4[10](vec4(20.4, 4.9, -23.0, 1.0), vec4(20.4, 4.9, -11.0, 1.0), vec4(-6.4, 4.9, -9.0, 0.8), vec4(0.9, 4.9, -9.4, 1.0), vec4(7.2, 4.9, -9.2, 1.0),
  vec4(7.2, 5.0, 3.6, 1.0), vec4(-6.2, 5.0, 3.4, 1.0), vec4(30.8, 5.0, 3.6, 1.0), vec4(12.6, 9.6, 21.0, 0.8), vec4(22.0, 15.0, 38.5, 0.8));
vec4 lamp(int i) {
  return i < 10 ? LIGHTS[i] : dust > 0.0 ? vec4(-49.6, 3.35, -10.9, 0.35) : vec4(boat0.x, 3.5 * abs(boat0.w) + bob(0), boat0.y, 0.5 * is(boat0.w > 0.0));
}
void lamps(vec3 ro, vec3 rd) {
  for (int i = ZERO; i < (dust > 0.0 ? LAMPS : 10); i++) {
    vec3 l = lamp(i).xyz, o = ro - l;
    float b = dot(o, rd), off = dot(o, o) - b * b, D = 0.0225 - off;
    if (off > 9.0) continue;
    float t = -b - sqrt(max(D, 0.0));
    if (D > 0.0 && t > 0.01 && t < H.t) { H.t = t; H.n = normalize(o + rd * t); H.what = LAMP; H.which = i; }
    // The lantern hangs from a cord.
    if (i == 10) { box(ro, rd, l + vec3(0.0, 0.8, 0.0), vec3(0.01, 0.7, 0.01), IRON, i); box(ro, rd, l + vec3(0.0, 0.16, 0.0), vec3(0.13, 0.03, 0.13), IRON, i); continue; }
    // Its post, arm and hood.
    for (int j = ZERO; j < 3; j++) box(ro, rd, l + (j == 0 ? vec3(0.6, -1.5, 0.0) : j == 1 ? vec3(0.27, 0.22, 0.0) : vec3(0.0, 0.19, 0.0)), j == 0 ? vec3(0.06, 1.75, 0.06) : j == 1 ? vec3(0.33, 0.035, 0.035) : vec3(0.2, 0.05, 0.2), IRON, i);
  }
}

// The boathouse of the fifth episode: boards with gaps between them, a door open on the harbor.
void shed(vec3 ro, vec3 rd) {
  vec3 o = ro - vec3(-48.0, 0.9, -10.0);
  // Its frame: posts, and beams across.
  for (int j = ZERO; j < 9; j++) {
    float s = float(j / 3);
    box(ro, rd, vec3(-48.0 + 3.1 * (float(j - (j / 3) * 3) - 1.0), s > 1.5 ? 3.75 : 2.2, -10.0 + (s > 1.5 ? 0.0 : 6.96 * (s - 0.5))), s > 1.5 ? vec3(0.09, 0.1, 3.6) : vec3(0.09, 1.7, 0.09), DECK, 0);
  }
  for (int j = ZERO; j < 7; j++) {
    vec3 n = j < 2 ? vec3(0.0, 0.0, j == 0 ? 1.0 : -1.0) : j < 4 ? vec3(0.0, 0.876, j == 2 ? 0.482 : -0.482) : j == 4 ? vec3(0.0, -1.0, 0.0) : vec3(j == 5 ? 1.0 : -1.0, 0.0, 0.0);
    float w = j < 2 ? 3.6 : j < 4 ? 4.1 : j == 4 ? 0.0 : 6.6, t = (w - dot(n, o)) / dot(n, rd);
    vec3 h = o + rd * t;
    float u = j == 4 || j > 4 ? h.z : h.x, id = floor(u / 0.21 + 40.0), gap = 0.10 * smoothstep(0.80, 1.0, hash1(id + float(j) * 31.0)) - 0.001;
    bool there = abs(h.x) < 6.7 && abs(h.z) < 3.7 && h.y > -0.01 && h.y < 4.66 - 0.55 * abs(h.z) + 0.04;
    bool door = j == 5 && abs(h.z) < 2.5 && h.y < 3.1, crack = j != 4 && fract(u / 0.21 + 40.0) < gap * (j == 2 || j == 3 ? 0.6 : 1.0);
    // Two boards gone from the roof here and there, and a window toward the sun.
    crack = crack || (j == 3 && abs(h.x - 0.6) < 0.11 && abs(h.z + 1.7) < 0.9) || (j == 1 && abs(h.x - 2.2) < 0.45 && abs(h.y - 1.9) < 0.5 && min(abs(h.x - 2.2), abs(h.y - 1.9)) > 0.025);
    if (t > 0.01 && t < H.t && there && !door && !crack) { H.t = t; H.n = -n * sign(dot(n, rd)); H.what = DECK; H.which = 2; }
  }
}

// Somebody in a long coat with the hood up; in the rain, under an umbrella.
float figure(vec3 p) {
  float y = p.y, r = length(p.xz);
  vec3 q = vec3(abs(p.x), p.yz);
  float w = (y < 1.04 ? mix(0.235, 0.175, smoothstep(0.5, 1.04, y)) : mix(0.175, 0.215, smoothstep(1.04, 1.32, y))) * (1.0 - 0.72 * smoothstep(1.34, 1.52, y));
  float d = max((length(vec2(p.x, p.z * 1.5)) - w) * 0.6, max(0.52 - y, y - 1.52));
  d = min(d, min(seg(q, vec3(0.085, 0.1, 0.0), vec3(0.08, 0.7, 0.0), 0.06), seg(q, vec3(0.09, 0.05, 0.03), vec3(0.1, 0.045, -0.1), 0.05)));
  d = smin(d, seg(q, vec3(0.185, 1.36, 0.0), vec3(0.24, 1.1, 0.03), 0.055), 0.04);
  d = smin(d, seg(q, vec3(0.24, 1.1, 0.03), vec3(0.2, 0.9, -0.06), 0.045), 0.03);
  d = smin(d, (length((p - vec3(0.0, 1.62, 0.0)) * vec3(1.12, 0.86, 1.0)) - 0.115) * 0.85, 0.06);
  if (rain > 0.0) {
    d = min(d, seg(p, vec3(0.12, 1.1, -0.1), vec3(0.08, 2.12, -0.02), 0.012));
    vec3 u = p - vec3(0.08, 1.62, -0.02);
    float dome = length(u) - 0.56 - 0.018 * abs(sin(atan(u.z, u.x) * 4.0));
    d = min(d, max(abs(dome) - 0.008, 0.26 - u.y) * 0.7);
  }
  return d;
}
void somebody(vec3 ro, vec3 rd) {
  vec3 o = ro - person;
  slabs(o, rd, vec3(-0.62, 0.0, -0.62), vec3(0.72, 2.25, 0.62));
  float t = max(tn, 0.004), end = min(tf, H.t);
  for (int k = ZERO; k < 60; k++) {
    if (t > end) break;
    float d = figure(o + rd * t);
    if (d < 0.0015 + 0.0002 * t) { vec3 h = o + rd * t; H.t = t; H.n = normalize(vec3(h.x, 0.25, h.z)); H.what = IRON; H.which = 0; break; }
    t += d;
  }
}

// ---- Everything ------------------------------------------------------------------------------------------------------
void trace(vec3 ro, vec3 rd, float far, bool rough) {
  H.t = far; H.what = NONE; H.dark = 0.0;
  houses(ro, rd);
  // The deck the front row stands on, and the pier.
  for (int j = ZERO; j < 3; j++) box(ro, rd, j == 0 ? vec3(12.0, 1.78, -4.2) : j == 1 ? vec3(21.15, 1.78, -19.0) : vec3(-60.0, 1.76, -10.5), j == 0 ? vec3(26.4, 0.12, 5.9) : j == 1 ? vec3(1.5, 0.12, 9.5) : vec3(2.5, 0.12, 6.4), DECK, j == 2 ? 3 : j);
  piles(ro, rd);
  if (V == 5) shed(ro, rd);
  if (person.y > -9.0) somebody(ro, rd);
  if (!rough) lamps(ro, rd);
  boats(ro, rd);
  land(ro, rd, rough ? 60 : 230);
}

// ---- Light ---------------------------------------------------------------------------------------------------------------
vec3 sky(vec3 rd) {
  float y = max(rd.y, 0.0), up = dot(rd, sunDir);
  float toSun = max(dot(normalize(rd.xz), normalize(sunDir.xz)), 0.0);
  vec3 low = mix(skyMid * 0.8, skyLow, pow(toSun, 3.0));
  vec3 c = mix(mix(skyMid, skyTop, 1.0 - exp(-3.2 * y)), low, exp(-y * mix(9.0, 5.2, toSun)));
  c += sunCol * (0.5 * pow(max(up, 0.0), 60.0) + 0.16 * pow(max(up, 0.0), 9.0) + is(sunLight > 0.0) * 9.0 * smoothstep(0.99985, 0.99992, up));
  // Long clouds, lit from below.
  vec2 q = rd.xz / (y + 0.11) * vec2(0.55, 1.5) + vec2(uTime * 0.01, 0.0);
  q += 0.9 * noise(q * 0.9 + 4.0);
  float f = fbm(q * 1.1 + 2.0, 6), thick = smoothstep(0.52 - 0.32 * cloudy, 0.88 - 0.25 * cloudy, f);
  float edge = smoothstep(0.0, 0.35, thick) * (1.0 - smoothstep(0.3, 1.0, thick));
  vec3 under = mix(skyTop * 0.75, skyMid * 0.5, exp(-3.0 * y)) + sunCol * pow(toSun, 2.5) * (0.35 * edge + 0.09) * exp(-2.6 * y);
  c = mix(c, under, thick * 0.85 * smoothstep(0.01, 0.1, y));
  // Far shores across the water, one behind another.
  float az = atan(dot(rd, rightward), dot(rd, forward));
  for (int i = ZERO; i < 3; i++) {
    float k = float(i), ridge = (0.105 - 0.028 * k) * (0.2 + 1.2 * ridged(vec2(az * (1.7 + 1.3 * k) + 7.0 * k + 3.0 + uV, k), 6));
    vec3 tint = mix(low, skyMid * 0.42, 0.42 + 0.25 * k) * (0.8 - 0.12 * k);
    c = mix(c, mix(low * 0.8, tint, smoothstep(0.0, 0.03, y)), smoothstep(-0.0012, 0.0012, ridge - y));
  }
  return c;
}
// The glow of the lamps in the damp air along the ray.
vec3 halos(vec3 ro, vec3 rd, float t) {
  float c = 0.0;
  for (int i = ZERO; i < LAMPS; i++) {
    vec4 l = lamp(i);
    vec3 o = l.xyz - ro;
    float b = dot(o, rd), h = sqrt(max(dot(o, o) - b * b, 0.0025));
    c += l.w * (atan((t - b) / h) + atan(b / h)) / (h * (1.0 + 0.12 * h));
  }
  return WARM * c * lampPower * fogThick * 1.9;
}

vec3 glowing; // what a surface gives off by itself
// The ifs here are kept flat, one after another: the compiler takes minutes over nested ones.
vec3 surface(inout vec3 n, vec3 q, vec3 d) {
  glowing = vec3(0.0);
  vec3 c = srgb(0x1b1d1f);
  int what = H.what, i = H.which, who = i / 10, bit = i - who * 10;
  // Houses and boats have axes of their own.
  if (what == WALL || what == ROOF || what == BRICK) {
    vec4 a = HA[i];
    q -= a.xzy;
    if (a.w > 0.5) { q = vec3(q.z, q.y, -q.x); d = vec3(d.z, d.y, -d.x); }
  }
  if (what == BOAT) aboard(who, q, d);
  if (what == DECK && i == 2) { q -= vec3(-48.0, 0.9, -10.0); q = abs(n.x) > 0.5 ? vec3(q.z, 0.0, q.y) : n.y > 0.9 ? q.zyx : vec3(q.x, 0.0, q.z + q.y); }
  bool gable = abs(n.z) > 0.5;
  float u = gable ? q.x : q.z, seedy = float(i) * 13.7;
  // Weather, along the grain of each thing.
  vec3 w = vec3(q.x * 0.8, 0.0, q.z * 0.8);
  if (what == WALL) w = vec3(u * 5.0 + seedy, q.y * 0.7, 0.0);
  if (what == ROOF) w = vec3(q.x * 3.0, q.z * 1.1, seedy);
  if (what == DECK) w = i == 1 ? vec3(q.z * 6.0, q.x * 1.3, 0.0) : vec3(q.x * 6.0, q.z * 1.3, 0.0);
  if (what == PILE) w = vec3(n.x * 2.0 + seedy, q.y * 2.0, n.z * 2.0);
  if (what == BOAT) w = q * vec3(2.0, 3.0, 2.0);
  float wear = fbm(w, 4);

  if (what == WALL) {
    vec4 b = HB[i];
    float wide = gable ? b.x : b.z, side = gable ? sign(n.z) : 3.0 * sign(n.x);
    // Upright boards, weathered.
    float board = u / 0.19, id = floor(board), f = fract(board);
    c = paint(i) * (0.78 + 0.4 * hash1(id + seedy)) * (0.72 + 0.55 * wear) * (1.0 - smoothstep(1.6, 0.0, q.y) * 0.35);
    c = mix(c, srgb(0x6b665d) * (0.6 + 0.7 * wear), smoothstep(0.52, 0.75, wear) * 0.5);
    c *= smoothstep(0.0, 0.1, f) * smoothstep(1.0, 0.9, f) * 0.6 + 0.4;
    vec3 trim = srgb(0xc6c8c0) * (0.55 + 0.5 * wear), along = vec3(is(gable), 0.0, 1.0 - is(gable));
    c = mix(c, trim, is(wide - abs(u) < 0.13));
    // Windows, floor by floor, and one in the gable.
    float cols = max(1.0, floor(2.0 * wide / 1.75)), cw = 2.0 * wide / cols, col = floor((u + wide) / cw), cu = u + wide - (col + 0.5) * cw;
    float storey = floor(q.y / 2.55), cy = q.y - storey * 2.55 - 1.45, top = is(gable && q.y > b.y - 0.35);
    cu = mix(cu, u, top); col = mix(col, 7.0, top); storey = mix(storey, 5.0, top); cy = mix(cy, q.y - b.y - 0.42, top);
    float key = hash1(seedy + col * 3.1 + storey * 17.3 + side * 5.7), door = is(storey == 0.0 && key < 0.22);
    vec2 pane = mix(mix(vec2(0.42, 0.58), vec2(0.36, 0.42), top), vec2(0.48, 1.05), door);
    cy += 0.4 * door;
    vec2 e = abs(vec2(cu, cy)) - pane, bars = abs(vec2(cu, cy - 0.1));
    float edge = max(e.x, e.y), framed = is(i != 21 && (key > 0.1 || door > 0.5) && edge < 0.11), inside = framed * is(edge < 0.0);
    float glass = inside * (1.0 - door) * is(min(bars.x, bars.y) > 0.022);
    n = normalize(n + along * 0.25 * (1.0 - framed) * (smoothstep(0.12, 0.0, f) - smoothstep(0.88, 1.0, f)));
    c = mix(c, trim, framed);
    c = mix(c, srgb(0x2a2723) * (0.7 + 0.5 * wear), inside * door);
    c = mix(c, trim * 0.6, inside * (1.0 - door));
    c = mix(c, vec3(0.02), glass);
    // Behind the panes: a room with a lamp, curtains at its sides.
    vec2 slant = vec2(gable ? d.x : d.z, d.y) / max(abs(gable ? d.z : d.x), 0.15), back = vec2(cu, cy) + slant * 2.4;
    vec2 bulb = back - vec2(0.9 * (fract(key * 31.0) - 0.5), 0.35);
    float glow = 0.2 + 0.5 * noise(back * 1.4 + key * 90.0) + 1.3 * exp(-2.2 * dot(bulb, bulb));
    glow *= mix(0.45 + 0.1 * sin(cu * 70.0), 1.0, smoothstep(0.16, 0.24, pane.x - abs(cu) + 0.05 * sin(cy * 3.0 + key * 20.0)));
    glowing = glass * is(fract(key * 7.31) < litShare) * mix(vec3(1.0, 0.36, 0.09), vec3(1.0, 0.54, 0.2), fract(key * 17.0)) * glow * mix(0.35, 1.7, fract(key * 53.0) * fract(key * 53.0)) * lampPower;
    H.dark = -glass;
  }
  if (what == ROOF) {
    // Courses of slate, or ribs of iron.
    float iron = is(i - (i / 3) * 3 == 0), rib = mix(abs(fract(q.y / 0.19) - 0.5), abs(fract(q.z / 0.22) - 0.5), iron);
    c = mix(srgb(0x2b2f33), srgb(0x4a342b), iron) * (0.55 + 0.9 * wear) * (0.6 + 0.8 * rib) * (0.8 + 0.4 * hash2(floor(vec2(q.z / 0.3 + 0.5 * floor(q.y / 0.19), q.y / 0.19))));
    c = mix(c, srgb(0xa9aba3) * (0.4 + 0.5 * wear), is(gable));
  }
  if (what == DECK) {
    float board = (i == 1 ? q.z : q.x) / 0.2, f = fract(board);
    c = mix(srgb(0x4d463d), srgb(0x7b7468), wear) * (i == 3 ? 0.12 : 1.0) * (0.65 + 0.5 * hash1(floor(board))) * (0.35 + 0.65 * smoothstep(0.0, 0.09, f) * smoothstep(1.0, 0.91, f));
  }
  if (what == PILE) c = mix(srgb(0x5b5146), srgb(0x14160f), smoothstep(1.1, 0.2, q.y - max(level, 0.0) + 0.3 * wear)) * (0.6 + 0.6 * wear) * (i == 999 ? 0.12 : 1.0);
  if (what == BOAT) {
    // The hull: planks, a white strake, red below the water.
    float s = q.x / 5.6, sheer = 0.95 + 1.05 * max(s, 0.0) * max(s, 0.0) + 0.28 * min(s, 0.0) * min(s, 0.0);
    vec3 side = who == 0 ? srgb(0x7fb0b4) : who == 1 ? srgb(0x9a3324) : who == 2 ? srgb(0xb9b7a8) : srgb(0x356052);
    // Fresh paint on the one in the boathouse.
    if (who == 0 && dust > 0.0) side = srgb(0xf0e8d4) * 1.9;
    side = mix(side, dust > 0.0 ? srgb(0xd23a1e) * 1.7 : srgb(0x5a1d14), is(q.y < 0.12));
    side = mix(side, srgb(0xc9c9c0), is((q.y > 0.12 && q.y < 0.2) || q.y > sheer - 0.2));
    side = mix(side, srgb(0x7a6a52), is(n.y > 0.7));
    side *= 0.85 + 0.15 * smoothstep(0.0, 0.12, abs(fract((q.y - 0.35 * s * s) / 0.17) - 0.5));
    side = mix(side, srgb(0x5a3a22), smoothstep(0.5, 0.7, noise(vec2(q.x * 7.0, q.y * 1.1)) * wear * 2.0) * (dust > 0.0 ? 0.12 : 0.5)) * (0.7 + 0.5 * wear);
    // The wheelhouse and its windows.
    vec3 h = q - vec3(-1.5, 1.45, 0.0);
    float each = abs(n.x) > 0.5 ? 0.62 : 0.86, cu = mod((abs(n.x) > 0.5 ? h.z : h.x) + 10.0 * each, each) - 0.5 * each;
    vec2 e = abs(vec2(cu, h.y - 0.42)) - vec2(0.5 * each - 0.09, 0.3);
    float pane = is(bit == 1 && max(e.x, e.y) < 0.0 && abs(n.y) < 0.5);
    glowing = pane * is(who == 0) * vec3(1.0, 0.45, 0.14) * (0.25 + 1.3 * exp(-3.5 * dot(vec2(h.x + h.z - 0.2, h.y - 0.75), vec2(h.x + h.z - 0.2, h.y - 0.75)))) * lampPower;
    if (bit == 6) glowing = vec3(1.0, 0.86, 0.62) * 14.0 * lampPower;
    c = (bit == 1 ? srgb(0xc3c4bb) : bit == 2 ? srgb(0x8d3a22) : bit == 3 ? srgb(0x54493a) : bit == 4 ? srgb(0xd9541c) : srgb(0x7f745f)) * (0.6 + 0.6 * wear);
    c = mix(mix(c, vec3(0.015), pane), side, is(bit == 0));
  }
  if (what == LAND) {
    c = mix(mix(srgb(0x2c3522), srgb(0x5a5236), wear), srgb(0x4c4a47) * (0.5 + wear), smoothstep(0.86, 0.7, n.y + 0.2 * (wear - 0.5)));
    c = mix(c, srgb(0x1c2a1f) * (0.5 + 0.9 * hash2(floor(q.xz * 5.0))), is(H.dark > 0.5));
  }
  if (what == LAMP) glowing = WARM * 26.0 * lampPower;
  if (what == BRICK) c = srgb(0x5a3228) * (0.6 + 0.6 * hash2(floor(vec2(q.x + q.z, q.y) * vec2(5.0, 11.0))));
  return c;
}

// The slope of the water: ripples running across each other.
vec2 ripples(vec2 x) {
  vec2 s = vec2(0.0);
  float f = 0.6;
  mat2 m = mat2(1.0);
  x *= vec2(0.6, 1.15);
  for (int i = ZERO; i < 5; i++) {
    vec2 q = m * x * f + vec2(uTime * (0.25 + 0.1 * float(i)), float(i) * 17.0), c = floor(q), g = fract(q), u = g * g * (3.0 - 2.0 * g), du = 6.0 * g * (1.0 - g);
    float a = hash2(c), b = hash2(c + vec2(1.0, 0.0)), d = hash2(c + vec2(0.0, 1.0)), e = hash2(c + vec2(1.0, 1.0)), k = a - b - d + e;
    s += du * (vec2(b - a, d - a) + k * u.yx) * m * 0.042;
    f *= 2.1; m = TURN * m;
  }
  return s;
}

vec3 shoot(vec2 p, vec4 pick) {
  forward = normalize(look - eye); rightward = normalize(cross(vec3(0.0, 1.0, 0.0), forward));
  vec3 up = cross(forward, rightward), rd = normalize(p.x * rightward + p.y * up + 1.6 * zoomed * forward);
  // A lens with some width, focused on the subject.
  vec3 at = eye + rd * focus / dot(rd, forward), ro = eye;
  float a = 6.2831853 * pick.x;
  ro += lens * sqrt(rand()) * (cos(a) * rightward + sin(a) * up);
  rd = normalize(at - ro);

  vec3 sum = vec3(0.0), through = vec3(1.0), pending = vec3(0.0), nextO = ro, nextD = rd;
  bool diffuse = false, asking = dust > 0.0;
  float reach = 200.0;
  vec4 motes = vec4(0.0);
  if (asking) {
    // Dust in the light: four looks at the sun from along the ray.
    motes = 2.8 * (vec4(0.0, 1.0, 2.0, 3.0) + pick.y);
    ro = eye + rd * motes.x; rd = normalize(sunDir + 0.006 * randSphere());
  }
  for (int hop = ZERO; hop < (dust > 0.0 ? 10 : 6); hop++) {
    float sea = rd.y < -1e-4 && !asking ? (level - ro.y) / rd.y : 1e9;
    trace(ro, rd, asking ? reach : min(sea, 500.0), asking || diffuse);
    // A ray sent to a light: it brings its light if nothing stood in the way.
    if (asking) {
      bool seen = H.what == NONE, early = hop < 4 && dust > 0.0;
      if (seen && !early) sum += pending;
      vec4 one = vec4(is(hop == 0), is(hop == 1), is(hop == 2), is(hop == 3));
      if (!seen && early) motes += 1e4 * one;
      if (early && hop < 3) { ro = nextO + nextD * dot(motes, one.wxyz); continue; }
      asking = false; ro = nextO; rd = nextD;
      continue;
    }
    if (H.what == NONE && sea < 500.0) { H.what = WATER; H.t = sea; H.n = vec3(0.0, 1.0, 0.0); }
    float t = H.what == NONE ? 1e4 : H.t;

    // The air: thicker near the water, with banks that drift.
    float k = rd.y / 9.0, far = min(t, 900.0);
    float deep = fogThick * exp(-max(ro.y, 0.0) / 9.0) * (abs(k) < 1e-4 ? far : (1.0 - exp(-k * far)) / k);
    if (mist > 0.0 && hop == 0) {
      float s = min(t, 90.0), at2 = s * pick.y;
      vec3 m = ro + rd * at2;
      deep += mist * s * 0.03 * exp(-max(m.y - level, 0.0) * 0.9) * smoothstep(0.42, 0.75, noise(vec3(m.x * 0.12 - uTime * 0.05, m.y * 0.3, m.z * 0.15))) * smoothstep(8.0, 30.0, at2);
    }
    float clear = exp(-deep);
    vec3 air = mix(fogCol, skyLow * 0.8, 0.08 * pow(max(dot(normalize(rd.xz), normalize(sunDir.xz)), 0.0), 4.0));
    sum += through * air * (1.0 - clear);
    if (!diffuse) {
      // Rain shows where a lamp is behind it.
      float falls = 0.0;
      if (rain > 0.0 && hop == 0) for (int i = ZERO; i < 4; i++) {
        float z = 22.0 + 17.0 * float(i);
        vec2 x = vec2(p.x + 0.15 * p.y + float(i) * 3.3, p.y * 0.055 + uTime * 0.35) * z, id = floor(x);
        x = fract(x) - 0.5;
        falls += smoothstep(0.05, 0.0, abs(x.x + 0.7 * hash2(id) - 0.35)) * smoothstep(0.5, 0.1, abs(x.y)) * step(0.66, hash2(id + 5.0)) * (0.4 + hash2(id + 8.0));
      }
      sum += through * halos(ro, rd, min(t, 300.0)) * (1.0 + 5.0 * falls) + through * falls * fogCol * 0.5;
    }
    through *= clear;
    if (motes.w > 0.0) sum += sunCol * dust * 2.8 * dot(step(motes, vec4(t)), vec4(1.0));
    motes = vec4(0.0);
    if (H.what == LAND && hop < 2 && bank > 0.0) {
      vec3 m = ro + rd * t;
      float lies = bank * smoothstep(40.0, 90.0, m.z) * (0.22 + 0.7 * smoothstep(0.35, 0.75, noise(vec3(m.x * 0.045 + uTime * 0.01, m.y * 0.11, m.z * 0.03)))) * smoothstep(34.0, 14.0, m.y);
      sum += through * lies * (fogCol * 0.9 + skyLow * 0.10); through *= 1.0 - lies;
    }
    if (H.what == NONE) { sum += through * sky(rd) * (diffuse && dust > 0.0 ? 0.12 : 1.0); break; }

    // What it met: its color, its own light, how much it mirrors.
    vec3 n = H.n, q = ro + rd * t, c = vec3(0.0);
    float gloss = 0.0;
    if (H.what != WATER) c = surface(n, q, rd);
    else { gloss = 1.0; glowing = srgb(0x0a2a30) * 0.10 * min(skyMid.g * 8.0, 6.0); }
    // Water, sand the tide has left, and stones in the rain.
    bool puddled = wet > 0.0 && n.y > 0.8 && (H.what == LAND || H.what == DECK) && H.dark < 0.5;
    if (H.what == WATER || puddled) {
      float dry = wet * smoothstep(0.42, 0.56, noise(q.xz * vec2(0.16, 0.3) + 3.0) * 0.6 + 0.4 * noise(q.xz * 1.1)), rough = H.what == WATER ? 7.0 : 5.0;
      if (H.what == WATER) dry *= is(level < -1.0);
      // Where wet meets dry the two kinds of ripple are mixed, not stretched into each other.
      bool dried = rand() < dry;
      vec2 s = ripples(q.xz * (dried ? rough : 1.0)) * (dried ? 0.9 : chop);
      n = normalize(vec3(-s.x, 1.0, -s.y));
      if (H.what == WATER && dry > 0.0) { c = srgb(0x6e6253) * 0.7; glowing *= 1.0 - dry; }
      gloss = H.what == WATER ? 1.0 - 0.5 * dry : mix(1.0, 0.5, dry);
      if (puddled) c *= 0.45;
    }
    if (H.what == WALL || H.what == ROOF || H.what == BRICK) { if (HA[H.which].w > 0.5) n = vec3(-n.z, n.y, n.x); }
    if (H.what == BOAT) n.xz = spin(n.xz, -fleet(H.which / 10).z);
    sum += through * (diffuse ? min(glowing, vec3(1.6)) : glowing);
    if (H.what == LAMP) break;
    if (diffuse) { sum += through * c * skyMid * fill; break; }
    if (H.dark < -0.5) gloss = 1.0;
    q += n * 0.01;
    // Mirror or matter: one of them, by chance where it is both.
    float F = gloss * (0.02 + 0.98 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0)), odds = gloss == 1.0 ? 1.0 : gloss > 0.0 ? 0.5 : 0.0;
    bool mirror = rand() < odds;
    through *= mirror ? F / odds : (1.0 - F) / (1.0 - odds);
    if (mirror) {
      ro = q; rd = reflect(rd, n);
      if (n.y > 0.5) rd = normalize(vec3(rd.x, abs(rd.y) + 1e-3, rd.z));
      continue;
    }
    // One light of them all, picked by how much it gives here.
    float all = 0.0, dice = rand();
    vec3 to = vec3(0.0), tint = WARM;
    for (int i = ZERO; i <= LAMPS; i++) {
      vec4 l = lamp(i);
      vec3 o = l.xyz - q;
      float d2 = dot(o, o), g = 5.0 * lampPower * l.w * max(dot(n, o), 0.0) / sqrt(d2) / (d2 + 0.4);
      if (i == LAMPS) { o = sunDir * 200.0; g = sunLight * max(dot(n, sunDir), 0.0); }
      all += g;
      float share = g / max(all, 1e-9);
      bool take = dice < share;
      if (take) { to = o; tint = i == LAMPS ? sunCol : WARM; }
      dice = take ? dice / share : (dice - share) / max(1.0 - share, 1e-5);
    }
    through *= c;
    diffuse = true;
    nextO = q; nextD = around(n, pick.zw);
    ro = q; rd = nextD;
    if (all > 0.0005) {
      // Lights have a size, so shadows have soft edges.
      to += (tint == WARM ? 0.12 : 1.6) * randSphere();
      asking = true; pending = through * tint * all; reach = length(to); rd = to / reach; reach -= 0.5;
    }
  }
  return sum * exposure;
}

vec3 scene(vec2 p, vec2 uv) {
  shot();
  vec3 sum = vec3(0.0);
  for (int k = ZERO; k < LOOKS; k++) sum += min(shoot(p + (rand2() - 0.5) * 2.0 / uRes.y, even(k)), vec3(30.0));
  return sum / float(LOOKS);
}
