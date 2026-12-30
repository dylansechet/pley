// The Glasshouse: a Victorian palm house lit from within at night, its plants grown up against the panes.
// One building for the key art and every episode; a shot picks the camera, the hour and the light.
// Written for the Windows shader compiler, which unrolls loops and copies functions: loops start at ZERO,
// and what is big is called from one place only.
#define ZERO min(0, int(uSample))
const int LOOKS = 3; // rays for each of shade.mjs's samples: they are quick, and what they find is grainy

// ---- The shot -------------------------------------------------------------------------------------------
vec3 eye, look, sunDir, sunCol, skyTop, skyLow, moss, person;
vec4 bloom;                             // the flower: x, y, z, size
float zoomed, focus, lens, exposure;
float lampPower, glow, damp, haze, sunLight, ambient, dust, steam, bench, starry, frost, beams, trees;
int V;

void shot() {
  V = int(uV + 0.5);
  // The key art: night, from across the lily pond.
  eye = mix(vec3(-13.0, 1.15, -30.0), vec3(0.0, 1.3, -36.0), uPoster);
  look = mix(vec3(-3.4, 5.9, 0.0), vec3(0.0, 7.6, 0.0), uPoster);
  zoomed = mix(1.62, 1.2, uPoster);
  focus = 27.0; lens = 0.02; exposure = 1.4;
  sunDir = vec3(-0.75, 0.55, 0.3); sunCol = srgb(0x9cc4ff) * 0.5; sunLight = 0.07;
  skyTop = srgb(0x06182e) * 0.4; skyLow = srgb(0x1b5068) * 0.42; moss = srgb(0x8cffa0);
  person = vec3(0.35, 0.3, -7.3); bloom = vec4(0.0, -9.0, 0.0, 1.0);
  lampPower = 2.8; glow = 0.27; damp = 0.026; haze = 0.004; ambient = 0.35; dust = 0.0; steam = 1.1; bench = 0.0; starry = 0.6; frost = 0.005; beams = 1.0; trees = 0.0;
  if (V == 1) {
    // Seedling: a pale morning, somebody comes up the path.
    eye = mix(vec3(10.5, 1.5, -17.5), vec3(5.0, 1.4, -21.0), uPoster); look = mix(vec3(2.6, 4.2, 0.0), vec3(0.4, 8.0, 0.0), uPoster); zoomed = mix(1.05, 1.1, uPoster); focus = 14.0; lens = 0.03;
    sunDir = vec3(-0.66, 0.17, 0.72); sunCol = srgb(0xffc588) * 2.8; sunLight = 0.4;
    skyTop = srgb(0x6fa0c0) * 0.75; skyLow = srgb(0xe2d6c8) * 0.8; moss = srgb(0xc4e2c4);
    person = vec3(0.55, 0.0, -9.3); lampPower = 0.3; glow = 0.26; damp = 0.028; haze = 0.009; ambient = 0.22; steam = 1.6; starry = 0.0; frost = 0.006; beams = 0.0; trees = 1.0; exposure = 0.95;
  }
  if (V == 2) {
    // Root and Branch: down the east wing in the sun, and what flowered there overnight.
    eye = vec3(20.1, 1.5, 0.75); look = vec3(9.0, 1.75, -1.0); zoomed = 1.15; focus = 2.3; lens = 0.035; bloom = vec4(17.95, 1.32, -0.1, 0.36); person.y = -9.0;
    sunDir = vec3(-0.35, 0.62, -0.72); sunCol = srgb(0xffdf9c) * 2.6; sunLight = 0.48; dust = 0.014;
    skyTop = srgb(0x6ea3d0) * 0.8; skyLow = srgb(0xbfd8e2) * 0.8; moss = srgb(0x9fd89a);
    lampPower = 0.0; glow = 0.16; damp = 0.02; haze = 0.004; ambient = 0.3; steam = 0.0; starry = 0.0; frost = 0.02; beams = 0.0; trees = 1.0; exposure = 0.95;
  }
  if (V == 3) {
    // Cuttings: the aunt's notebook on the bench, by one lamp.
    eye = vec3(2.02, 1.38, -1.80); look = vec3(1.46, 1.03, -2.66); zoomed = 1.2; focus = 0.78; lens = 0.010; bench = 1.0; person.y = -9.0;
    sunLight = 0.0; skyTop = srgb(0x1b3a5c) * 0.6; skyLow = srgb(0x4f7f9f) * 0.55; moss = srgb(0x8fc8b0);
    lampPower = 0.9; glow = 0.13; damp = 0.03; ambient = 0.3; steam = 0.0; starry = 0.0; frost = 0.02; beams = 0.0; exposure = 1.7;
  }
  if (V == 4) {
    // Graft: somebody behind the wet panes, seen from the garden.
    eye = vec3(5.9, 1.62, -9.5); look = vec3(3.05, 1.72, -5.5); zoomed = 1.7; focus = 4.1; lens = 0.03; person = vec3(3.25, 0.12, -5.0);
    sunLight = 0.0; skyTop = srgb(0x1a3558) * 0.7; skyLow = srgb(0x4a7898) * 0.6; moss = srgb(0xa6f0a8);
    lampPower = 1.7; glow = 0.42; damp = 0.05; haze = 0.01; ambient = 0.35; steam = 0.4; starry = 0.0; frost = 0.11; beams = 0.0; exposure = 1.05;
  }
  if (V == 5) {
    // Night Bloom: under the dome in the dark, the flower open.
    eye = vec3(2.1, 1.3, -2.7); look = vec3(0.75, 1.75, 0.2); zoomed = 0.9; focus = 1.2; lens = 0.012; bloom = vec4(1.17, 1.10, -1.92, 0.4); person.y = -9.0;
    sunDir = vec3(-0.35, 0.8, 0.5); sunCol = srgb(0xa9c8ff) * 1.6; sunLight = 0.25; dust = 0.028;
    skyTop = srgb(0x0b2348) * 0.6; skyLow = srgb(0x1f4c74) * 0.6; moss = srgb(0x4f9fae);
    lampPower = 0.6; glow = 0.07; damp = 0.026; ambient = 0.4; steam = 0.0; starry = 1.5; frost = 0.004; beams = 0.0; exposure = 1.6;
  }
  sunDir = normalize(sunDir);
}

// ---- Sampling: each pixel's samples spread evenly instead of at random -----------------------------------
vec4 even(int k) { return fract(vec4(hash2(gl_FragCoord.xy), hash2(gl_FragCoord.xy + 37.7), hash2(gl_FragCoord.xy + 75.1), hash2(gl_FragCoord.xy + 113.3)) + (uSample * float(LOOKS) + float(k) + 1.0) * vec4(0.8566748838545, 0.7338918566271, 0.6287067210378, 0.5385972572236)); }
float is(bool b) { return b ? 1.0 : 0.0; }

// ---- What a ray meets -------------------------------------------------------------------------------------
const int NONE = 0, GLASS = 1, IRON = 2, LEAF = 3, TRUNK = 4, GROUND = 5, YEW = 6, GLOBE = 7, SOMEBODY = 8, BRICK = 9, WOOD = 10;
struct Hit { float t; vec3 n; int what; int which; vec2 at; };
Hit H;
float own; // which feather of a leaf was met, as a number of its own
void meet(float t, vec3 n, int what, int which, vec2 at) { H.t = t; H.n = n; H.what = what; H.which = which; H.at = at; }

// The building: a round hall under a dome, a vaulted wing to each side, a lantern on top.
const float R = 6.6, HALL = 5.2, DOME = 6.4, WING = 3.7, EAVES = 3.0, LONG = 21.0;
bool indoors(vec3 p) {
  float up = max(p.y - HALL, 0.0) / DOME, over = max(p.y - EAVES, 0.0);
  return dot(p.xz, p.xz) / (R * R) + up * up < 1.0 || (abs(p.x) < LONG && p.z * p.z + over * over < WING * WING);
}
// Every wall and roof is a quadric, |(p - c) * m| = 1: a cylinder, a dome, or a pair of planes.
void shell(vec3 ro, vec3 rd, bool light) {
  for (int j = ZERO; j < 7; j++) {
    vec3 c = vec3(0.0, j == 1 ? HALL : j == 3 ? EAVES : j == 6 ? HALL + DOME + 1.25 : 0.0, 0.0);
    vec3 m = j == 0 ? vec3(1.0 / R, 0.0, 1.0 / R) : j == 1 ? vec3(1.0 / R, 1.0 / DOME, 1.0 / R) : j == 2 ? vec3(0.0, 0.0, 1.0 / WING) : j == 3 ? vec3(0.0, 1.0 / WING, 1.0 / WING)
      : j == 4 ? vec3(1.0 / LONG, 0.0, 0.0) : j == 5 ? vec3(1.0, 0.0, 1.0) : vec3(0.86, 0.72, 0.86);
    vec3 o = (ro - c) * m, d = rd * m;
    float a = dot(d, d), b = dot(o, d), D = b * b - a * (dot(o, o) - 1.0);
    if (D < 0.0 || a < 1e-9) continue;
    for (int k = ZERO; k < 2; k++) {
      float t = (-b + (k == 0 ? -1.0 : 1.0) * sqrt(D)) / a;
      if (t < 0.003 || t > H.t) continue;
      vec3 h = ro + rd * t, n = normalize((o + d * t) * m);
      float az = atan(h.x, -h.z), arc = length(h.xz);
      float over = max(h.y - HALL, 0.0) / DOME;
      bool wing = dot(h.xz, h.xz) / (R * R) + over * over > 0.985 && abs(h.x) < LONG + 0.01;
      bool there = j == 0 ? h.y > 0.0 && h.y < HALL && !(abs(h.z) < 1.2 && h.y < 2.9) || (h.z < 0.0 && abs(h.x) < 1.5 && h.y > 0.0 && h.y < HALL) : j == 1 ? h.y > HALL : j == 2 ? h.y > 0.0 && h.y < EAVES && wing
        : j == 3 ? h.y > EAVES && wing : j == 4 ? abs(h.z) < WING && h.y > 0.0 && h.y < EAVES + sqrt(max(WING * WING - h.z * h.z, 0.0)) : j == 5 ? h.y > HALL + DOME - 0.2 && h.y < HALL + DOME + 1.3 : h.y > HALL + DOME + 1.25;
      if (!there) continue;
      // Where on the wall, in panes: across and up.
      float up = j == 1 ? atan((h.y - HALL) / DOME, arc / R) : 0.0;
      vec2 u = j == 0 ? vec2(az * 60.0 / 6.2831853, h.y / 1.04) : j == 1 ? vec2(az * (up > 1.02 ? 30.0 : 60.0) / 6.2831853, up * 6.6) : j == 2 ? vec2(h.x / 0.69, h.y / 1.0)
        : j == 3 ? vec2(h.x / 0.69, atan(h.y - EAVES, abs(h.z)) * 3.8) : j == 4 ? vec2(h.z / 0.69, h.y / 1.0) : vec2(az * 12.0 / 6.2831853, h.y / 0.8);
      float wide = j == 1 ? max(arc * 6.2831853 / (up > 1.02 ? 30.0 : 60.0), 0.02) : 0.69;
      vec2 f = abs(fract(u) - 0.5), bar = (0.5 - f) * vec2(wide, 1.0), big = (0.5 - abs(fract(u / vec2(5.0, 3.0)) - 0.5)) * vec2(5.0 * wide, 3.0);
      bool iron = min(bar.x, bar.y) < 0.017 || big.x < 0.055 || (big.y < 0.04 && j != 3);
      // Gutters, the ring under the dome, the crown.
      iron = iron || (j == 0 && h.y > HALL - 0.2) || (j == 1 && (up < 0.05 || up > 1.46)) || (j == 2 && h.y > EAVES - 0.1) || (j == 3 && (h.y < EAVES + 0.07 || h.y > EAVES + WING - 0.003)) || j == 6;
      // The doors.
      vec2 door = vec2(abs(h.x), h.y);
      if (j == 0 && h.z < 0.0 && door.x < 1.5 && door.y < 3.3) iron = door.x > 1.36 || door.y > 3.14 || abs(door.y - 2.4) < 0.05 || door.x < 0.05 || abs(door.x - 1.2) < 0.03 || door.y < 0.35;
      else if (h.y < 0.62) { if (j == 0 || j == 2 || j == 4) { meet(t, n, BRICK, j, vec2(j == 0 ? az * R : j == 2 ? h.x : h.z, h.y)); continue; } }
      if (iron) meet(t, n, IRON, j, u);
      else if (!light) meet(t, n, GLASS, j, u);
    }
  }
}

// ---- The plants: every leaf lies on an arc, drooping from its stem --------------------------------------------
const int PLANTS = 45;
vec4 stand(int i, out int kind) {
  float a = hash1(float(i) * 3.7 + 1.3), b = hash1(float(i) * 7.1 + 4.7), k = float(i);
  kind = i - (i / 3) * 3;
  // Cuttings, in the pots on the bench.
  if (bench > 0.0 && i > 0 && i < 4) { kind = i == 2 ? 1 : 2; return vec4(1.72 - 0.24 * k, -2.98 + 0.05 * k, 1.05, 0.23 + 0.07 * a); }
  // The great palm under the dome, a ring of plants around it, rows along the wings; last, the flower.
  if (i == 0) { kind = 0; return vec4(-0.6, 0.6, 6.6, 5.0); }
  if (i >= PLANTS) { kind = 3; return i == PLANTS ? vec4(bloom.x, bloom.z, bloom.y, bloom.w) : vec4(bloom.x - bloom.w * (V == 5 ? (i == PLANTS + 1 ? -1.6 : 1.5) : i == PLANTS + 1 ? 2.6 : 1.1), bloom.z + bloom.w * (V == 5 ? (i == PLANTS + 1 ? 2.5 : 1.7) : i == PLANTS + 1 ? -1.3 : 2.3), bloom.y - bloom.w * (i == PLANTS + 1 ? 0.35 : 0.9), bloom.w * (i == PLANTS + 1 ? 0.8 : 0.62)); }
  if (i < 19) { float t = (k - 0.5) * 0.34907 + 0.2; return vec4((4.6 + 0.8 * a) * sin(t), -(4.6 + 0.8 * a) * cos(t), 0.3 + (kind == 0 ? 1.4 + 3.2 * b : 1.3 * b), 2.3 + 1.4 * a); }
  float j = float(i - 19 - (i > 31 ? 13 : 0));
  return vec4((i > 31 ? 1.0 : -1.0) * (7.4 + 1.05 * j + 0.4 * a), (int(j) - (int(j) / 2) * 2 == 0 ? -1.0 : 1.0) * (2.2 + 0.7 * b), 0.2 + (kind == 0 ? 1.0 + 1.9 * a : 1.1 * a), 2.2 + 0.9 * b);
}
void plants(vec3 ro, vec3 rd) {
  for (int i = ZERO; i < PLANTS + 3; i++) {
    int kind;
    vec4 p = stand(i, kind);
    vec3 crown = vec3(p.x, p.z, p.y), o = ro - crown;
    float reach = p.w, r = reach * 1.12, b = dot(o, rd), q = dot(o, o) - r * r;
    // Its trunk.
    if ((kind == 0 || kind == 3) && p.z > 0.5) {
      float a2 = dot(rd.xz, rd.xz), b2 = dot(o.xz, rd.xz), w = kind == 3 ? 0.012 : 0.035 * reach + 0.02, D = b2 * b2 - a2 * (dot(o.xz, o.xz) - w * w), t = (-b2 - sqrt(max(D, 0.0))) / a2, y = ro.y + rd.y * t;
      if (D > 0.0 && t > 0.003 && t < H.t && y > 0.0 && y < p.z) meet(t, normalize(vec3(o.xz + rd.xz * t, 0.0)).xzy, TRUNK, i, vec2(0.0, y));
    }
    if (b * b < q || (q > 0.0 && b > 0.0) || -b - r > H.t) continue;
    // None stands quite straight, and a flower turns its face to us.
    vec3 lean = kind == 3 ? 0.62 * normalize(eye - crown) : 0.22 * vec3(hash1(float(i) * 2.3) - 0.5, 0.0, hash1(float(i) * 4.1) - 0.5) * is(bench < 0.5), U = normalize(vec3(lean.x, 1.0 + max(lean.y, 0.0), lean.z)), S = normalize(vec3(U.y, -U.x, 0.0)), T = cross(S, U), d = vec3(dot(rd, S), dot(rd, U), dot(rd, T));
    o = vec3(dot(o, S), dot(o, U), dot(o, T));
    int leaves = kind == 0 ? 17 : kind == 1 ? 10 : kind == 2 ? 16 : 38;
    for (int k = ZERO; k < leaves; k++) {
      float n = float(k) / float(leaves), h = hash1(float(i) * 5.3 + float(k) * 1.9), az = float(k) * 2.39996 + float(i) * 1.7;
      // How steeply it rises, how far it bends, how long it is.
      float rise = mix(0.25, 1.4, n) + 0.2 * h, bend = kind == 1 ? 1.1 + 0.6 * h : 1.5 + 0.7 * h;
      float size = reach * (0.75 + 0.35 * h);
      if (kind == 3) {
        // Three rings of petals, wide open to nearly shut, and the threads in the middle.
        int ring = k < 8 ? 0 : k < 16 ? 1 : k < 22 ? 2 : 3;
        az = float(k) * (ring < 2 ? 0.7853982 : ring == 2 ? 1.0471976 : 2.39996) + 0.4 * float(ring) + 0.16 * h;
        rise = (ring == 0 ? 0.62 : ring == 1 ? 0.98 : ring == 2 ? 1.08 : 1.0 + 0.55 * h) + 0.14 * (h - 0.5); bend = (ring == 0 ? 0.5 : ring == 1 ? 0.42 : ring == 2 ? 0.3 : 0.7) + 0.2 * h;
        size = reach * (ring == 0 ? 1.0 : ring == 1 ? 0.95 : ring == 2 ? 0.62 : 0.42 + 0.14 * h) * (0.94 + 0.12 * h);
      }
      float arc = size / bend;
      rise += 0.025 * sin(uTime * 0.7 + h * 40.0);
      vec2 e = vec2(cos(az), sin(az)), o2 = vec2(dot(o.xz, e), o.y), d2 = vec2(dot(d.xz, e), d.y);
      float w0 = dot(o.xz, vec2(-e.y, e.x)), dw = dot(d.xz, vec2(-e.y, e.x));
      o2 -= arc * vec2(sin(rise), -cos(rise));
      float A = dot(d2, d2), B = dot(o2, d2), C = dot(o2, o2);
      if (B * B - A * (C - arc * arc * 1.1) < 0.0) continue;
      // Across, a blade folds up from its rib and falls at its edges; a petal is a cup.
      vec2 fold = kind == 3 ? vec2(0.0, 1.25 / reach) : kind == 1 ? vec2(0.34, -1.5 / reach) : vec2(0.3, -1.6 / reach);
      float most = 0.32 * reach;
      for (int side = ZERO; side < 2; side++) {
        float t = 0.0, v = 0.0, av = 0.0, rr = arc, D = 0.0;
        for (int again = ZERO; again < 3; again++) {
          D = B * B - A * (C - rr * rr);
          t = (-B + (side == 0 ? -1.0 : 1.0) * sqrt(max(D, 0.0))) / A;
          v = w0 + dw * t; av = min(abs(v), most);
          rr = arc + fold.x * av + fold.y * av * av;
        }
        if (D < 0.0 || t < 0.003 || t > H.t) continue;
        vec2 c = normalize(o2 + d2 * t);
        float turn = atan(c.x, c.y) + rise;
        turn += turn < 0.0 ? 6.2831853 : 0.0;
        float x = turn / bend, s = x * size;
        av = abs(v);
        vec3 h3 = ro + rd * t;
        if (x > 1.0 || !indoors(h3) || (kind != 3 && bench < 0.5 && distance(h3, eye) < (V == 5 ? 2.5 : V == 2 ? 1.9 : 0.6))) continue;
        // The outline: feathers of a palm, a fern's, a torn banana leaf, a petal, a thread at the flower's heart.
        float full = kind == 0 ? 0.24 * pow(sin(3.1416 * min(0.08 + 0.9 * x, 1.0)), 0.55) : kind == 1 ? 0.17 * pow(sin(3.1416 * pow(clamp(x * 1.2 - 0.2, 0.0, 1.0), 0.75)), 0.7) : kind == 2 ? 0.17 * (1.0 - x) * smoothstep(0.0, 0.15, x)
          : k > 21 ? 0.007 + 0.016 * smoothstep(0.8, 0.86, x) : 0.29 * pow(sin(3.1416 * pow(x, 1.3)), 0.62) * (1.0 - 0.3 * x * x * x);
        full *= reach;
        float cell = kind == 0 ? 0.026 * reach : kind == 2 ? 0.032 * reach : 0.16 * reach, along = (s - av * (kind == 1 ? 0.35 : 0.6)) / cell, id = floor(along), g = fract(along) - 0.5, f = abs(g), edge = av / max(full, 1e-4), one = hash1(id + h * 90.0 + step(0.0, v) * 7.0);
        bool on = kind == 1 ? edge < 1.0 && !(edge > 0.35 + 0.6 * one && f > 0.44) : kind == 3 ? edge < 1.0 : edge < 0.82 + 0.26 * one && f < 0.44 * sqrt(max(1.06 - edge, 0.0)) * (0.35 + 0.65 * smoothstep(0.0, 0.25, edge));
        if (on || av < 0.006 * reach * (1.2 - x)) {
          // It faces away from the arc's middle, tilted by the fold; each feather has a fold of its own.
          float tilt = -sign(v) * (fold.x + 2.0 * fold.y * min(av, most)), roll = kind == 3 ? 0.0 : kind == 1 ? 0.10 * sin(along * 44.0) : 1.1 * g + 0.5 * (one - 0.5);
          vec2 lie = c + roll * vec2(c.y, -c.x);
          vec3 nn = vec3(e * lie.x + vec2(-e.y, e.x) * tilt, lie.y);
          meet(t, normalize(S * nn.x + U * nn.z + T * nn.y), LEAF, i * 4 + kind, vec2(x, edge * sign(v)));
          own = kind == 3 ? float(k) : one;
        }
      }
    }
  }
}

// ---- Lamps -----------------------------------------------------------------------------------------------------------
const int LAMPS = 7;
const vec3 SHADE = vec3(1.12, 1.235, -2.72);
vec4 lamp(int i) {
  // By day they are out; the bench has one of its own, and the flower gives its own light.
  return i == 0 ? (V == 5 ? vec4(bloom.x, bloom.y + 0.55, bloom.z, 0.35) : vec4(1.5, 7.7, -1.0, 2.2)) : i == 1 && bench > 0.0 ? vec4(SHADE - vec3(0.0, 0.012, 0.0), 0.06) : V == 5 ? vec4(0.0, -5.0, 0.0, 0.0) : i == 1 ? vec4(-2.6, 3.4, -1.6, 1.2) : i == 2 ? vec4(2.9, 3.1, 1.0, 1.2) : i == 3 ? vec4(-10.2, 3.9, 0.0, 0.55) : i == 4 ? vec4(-16.4, 3.9, 0.0, 0.4)
    : i == 5 ? vec4(10.2, 3.9, 0.0, 0.8) : vec4(16.4, 3.9, 0.0, 0.8);
}
const vec3 WARM = vec3(1.0, 0.8, 0.4);

// ---- The bench of the third episode ------------------------------------------------------------------------------------
// How high the open notebook's paper lies, from its spine out.
float paper(float u) { float a = abs(u); return 0.003 + 0.019 * smoothstep(0.0, 0.03, a) * (1.0 - 0.5 * a * a / 0.0225); }
const vec3 BOOK = vec3(1.70, 0.958, -2.40);
void things(vec3 ro, vec3 rd, bool light) {
  // The bench top, the notebook's cover, cards under it, a pencil, the handle of the lens, the lamp's foot and stem.
  for (int j = ZERO; j < 8; j++) {
    vec3 c = j == 0 ? vec3(1.4, 0.93, -2.75) : j == 1 ? BOOK : j == 2 ? BOOK + vec3(-0.23, -0.0016, 0.08) : j == 3 ? BOOK + vec3(0.16, -0.0012, -0.24) : j == 4 ? BOOK + vec3(-0.20, 0.0035, 0.10) : j == 5 ? BOOK + vec3(-0.30, 0.004, -0.045) : j == 6 ? vec3(SHADE.x, 0.965, SHADE.z) : vec3(SHADE.x, 1.12, SHADE.z);
    vec3 s = j == 0 ? vec3(1.1, 0.025, 0.55) : j == 1 ? vec3(0.156, 0.002, 0.206) : j == 2 ? vec3(0.075, 0.0006, 0.105) : j == 3 ? vec3(0.10, 0.0006, 0.07) : j == 4 ? vec3(0.004, 0.004, 0.085) : j == 5 ? vec3(0.007, 0.005, 0.05) : j == 6 ? vec3(0.055, 0.009, 0.055) : vec3(0.006, 0.15, 0.006);
    float a = j == 0 || j > 5 ? 0.0 : j == 1 ? 0.3 : j == 2 ? -0.35 : j == 3 ? 0.75 : j == 4 ? -0.6 : 0.9, C = cos(a), S = sin(a);
    vec3 o = ro - c, d = rd;
    o.xz = vec2(C * o.x + S * o.z, C * o.z - S * o.x); d.xz = vec2(C * d.x + S * d.z, C * d.z - S * d.x);
    if (j == 1) {
      // Its pages: walked over, since they curve.
      vec3 i = 1.0 / (d + step(abs(d), vec3(1e-6)) * 1e-6), b0 = (vec3(-0.15, 0.0, -0.2) - o) * i, b1 = (vec3(0.15, 0.0225, 0.2) - o) * i, lo = min(b0, b1), hi = max(b0, b1);
      float t = max(lo.x, max(lo.y, max(lo.z, 0.002))), far = min(hi.x, min(hi.y, min(hi.z, H.t))), dt = (far - t) / 40.0, t0 = t;
      if (far > t) for (int k = ZERO; k < 41; k++) {
        vec3 h = o + d * t;
        if (h.y < paper(h.x)) {
          float slope = (paper(h.x + 0.001) - paper(h.x - 0.001)) / 0.002;
          vec3 n = k > 0 || t0 == lo.y ? normalize(vec3(-slope, 1.0, 0.0)) : lo.x > lo.z ? vec3(-sign(d.x), 0.0, 0.0) : vec3(0.0, 0.0, -sign(d.z));
          int side = n.y > 0.01 ? 20 : 21;
          n.xz = vec2(C * n.x - S * n.z, C * n.z + S * n.x);
          meet(t, n, WOOD, side, side == 20 ? h.xz : vec2(h.x + h.z, h.y));
          break;
        }
        t += dt;
      }
    }
    vec3 i = 1.0 / (d + step(abs(d), vec3(1e-6)) * 1e-6), lo = min((-s - o) * i, (s - o) * i), hi = max((-s - o) * i, (s - o) * i);
    float t = max(lo.x, max(lo.y, lo.z)), far = min(hi.x, min(hi.y, hi.z));
    if (t > far || t < 0.002 || t > H.t) continue;
    vec3 n = lo.x == t ? vec3(-sign(d.x), 0.0, 0.0) : lo.y == t ? vec3(0.0, -sign(d.y), 0.0) : vec3(0.0, 0.0, -sign(d.z));
    n.xz = vec2(C * n.x - S * n.z, C * n.z + S * n.x);
    meet(t, n, WOOD, j, (o + d * t).xz);
  }
  // The brass ring of a lens, lying by it.
  float down = (0.9645 - ro.y) / rd.y, ring = distance(ro.xz + rd.xz * down, BOOK.xz + vec2(-0.345, -0.105));
  if (down > 0.002 && down < H.t && abs(ring - 0.042) < 0.0045) meet(down, normalize(vec3(ro.x + rd.x * down - BOOK.x + 0.345, 0.03, ro.z + rd.z * down - BOOK.z + 0.105)), WOOD, 5, vec2(0.0));
  // The lamp's shade: half a shell of green glass.
  vec3 o1 = (ro - SHADE) / vec3(0.115, 0.075, 0.115), d1 = rd / vec3(0.115, 0.075, 0.115);
  float a1 = dot(d1, d1), b1 = dot(o1, d1), D1 = b1 * b1 - a1 * (dot(o1, o1) - 1.0);
  if (D1 > 0.0) for (int k = ZERO; k < 2; k++) {
    float t = (-b1 + (k == 0 ? -1.0 : 1.0) * sqrt(D1)) / a1;
    vec3 h = o1 + d1 * t;
    if (t > 0.002 && t < H.t && h.y > 0.0) meet(t, normalize(h / vec3(0.115, 0.075, 0.115)), WOOD, 30, vec2(h.y, 0.0));
  }
  // Three pots.
  for (int j = ZERO; j < 3; j++) {
    vec2 c = vec2(1.48 - 0.24 * float(j), -2.93 + 0.05 * float(j)), o = ro.xz - c;
    float a = dot(rd.xz, rd.xz), b = dot(o, rd.xz), D = b * b - a * (dot(o, o) - 0.0042);
    if (D < 0.0) continue;
    for (int k = ZERO; k < 2; k++) {
      float t = (-b + (k == 0 ? -1.0 : 1.0) * sqrt(D)) / a, y = ro.y + rd.y * t;
      if (t > 0.002 && t < H.t && y > 0.955 && y < 1.07) meet(t, normalize(vec3(o + rd.xz * t, 0.0)).xzy, WOOD, y > 1.045 ? 9 : 8, vec2(0.0, y));
    }
  }
}
// What the aunt drew: a stem, its leaves in pairs, the white flower at its top. Color, and how much there is of it.
vec4 drawing(vec2 q) {
  float x = q.x - 0.14 * sin(q.y * 2.4), wash = 0.65 + 0.5 * noise(q * 5.0) + 0.25 * noise(q * 19.0);
  vec4 c = vec4(srgb(0x33502a), 0.85 * smoothstep(0.022, 0.008, abs(x)) * step(-0.88, q.y) * step(q.y, 0.42));
  for (int k = ZERO; k < 7; k++) {
    float s = (k - (k / 2) * 2 == 0) ? 1.0 : -1.0, y = -0.74 + 0.155 * float(k), size = 0.5 - 0.045 * float(k);
    vec2 l = vec2(x * s, q.y - y);
    l = vec2(0.83 * l.x + 0.55 * l.y, 0.83 * l.y - 0.55 * l.x) / size;
    float wide = 0.2 * pow(sin(3.1416 * clamp(l.x, 0.0, 1.0)), 0.8), in_ = wide - abs(l.y);
    float on = smoothstep(0.0, 0.02, in_) * step(0.0, l.x) * step(l.x, 1.0);
    vec3 green = mix(srgb(0x4d7a3a), srgb(0x9bb35a), noise(l * 3.0 + float(k)));
    c = mix(c, vec4(green * wash, 0.8), on);
    c = mix(c, vec4(srgb(0x2c3a22), 0.9), on * max(smoothstep(0.022, 0.0, in_), smoothstep(0.016, 0.004, abs(l.y))));
  }
  vec2 f = vec2(q.x - 0.14 * sin(1.2) - 0.02, q.y - 0.56);
  float a = atan(f.y, f.x), r = length(f), edge = 0.36 * (0.52 + 0.48 * pow(abs(cos(a * 4.0)), 0.6)), inside = edge - r;
  c = mix(c, vec4(mix(srgb(0xd9517c), srgb(0xffe6e4), smoothstep(0.02, 0.26, r)) * (0.75 + 0.3 * wash), 0.85), smoothstep(0.0, 0.02, inside));
  c = mix(c, vec4(srgb(0x4a2a30), 0.9), smoothstep(0.018, 0.0, abs(inside)));
  return mix(c, vec4(srgb(0xd99a2a), 0.95), smoothstep(0.06, 0.045, r));
}

// ---- Everything -------------------------------------------------------------------------------------------------------
float limb(vec3 p, vec3 a, vec3 b, float r) { vec3 q = p - a, e = b - a; return length(q - e * clamp(dot(q, e) / dot(e, e), 0.0, 1.0)) - r; }
// Somebody in a long coat and a hat, with a suitcase.
float figure(vec3 p) {
  float y = p.y, r = length(p.xz);
  vec3 q = vec3(abs(p.x), p.yz);
  float w = (y < 1.04 ? mix(0.25, 0.165, smoothstep(0.42, 1.04, y)) : mix(0.165, 0.21, smoothstep(1.04, 1.32, y))) * (1.0 - 0.72 * smoothstep(1.34, 1.52, y));
  float d = max((length(vec2(p.x, p.z * 1.55)) - w) * 0.6, max(0.44 - y, y - 1.52));
  d = min(d, min(limb(q, vec3(0.085, 0.1, 0.0), vec3(0.08, 0.6, 0.0), 0.055), limb(q, vec3(0.09, 0.05, 0.02), vec3(0.1, 0.045, -0.1), 0.045)));
  d = smin(d, limb(q, vec3(0.185, 1.36, 0.0), vec3(0.235, 1.1, 0.02), 0.052), 0.04);
  d = smin(d, limb(q, vec3(0.235, 1.1, 0.02), vec3(0.245, 0.84, -0.03), 0.042), 0.03);
  d = smin(d, limb(p, vec3(0.0, 1.42, 0.0), vec3(0.0, 1.58, 0.0), 0.05), 0.05);
  d = min(d, (length((p - vec3(0.0, 1.635, -0.01)) * vec3(1.2, 0.85, 1.0)) - 0.1) * 0.85);
  d = min(d, max(r - 0.17 - 0.03 * smoothstep(0.0, 0.1, abs(p.z)), abs(y - 1.7 - 0.6 * p.x * p.x) - 0.008));
  d = min(d, max(r - 0.105 + 0.12 * (y - 1.7), abs(y - 1.755) - 0.06));
  vec3 c = abs(p - vec3(-0.29, 0.62, -0.03)) - vec3(0.06, 0.16, 0.22);
  return min(d, min(length(max(c, 0.0)) - 0.015, limb(p, vec3(-0.29, 0.8, -0.1), vec3(-0.29, 0.8, 0.04), 0.012)));
}
void somebody(vec3 ro, vec3 rd) {
  vec3 o = ro - person, i = 1.0 / (rd + step(abs(rd), vec3(1e-6)) * 1e-6), a = (vec3(-0.4, 0.0, -0.3) - o) * i, b = (vec3(0.4, 1.85, 0.3) - o) * i, lo = min(a, b), hi = max(a, b);
  float t = max(max(lo.x, lo.y), max(lo.z, 0.004)), end = min(min(hi.x, hi.y), min(hi.z, H.t));
  for (int k = ZERO; k < 50; k++) {
    if (t > end) break;
    float d = figure(o + rd * t);
    if (d < 0.0015) { vec3 h = o + rd * t; meet(t, normalize(vec3(h.x, 0.15, h.z)), SOMEBODY, 0, vec2(h.y)); break; }
    t += d;
  }
}
// Ellipsoids: the lamps' globes, clipped yews by the pond, the spike on the lantern, somebody at the door.
void rounds(vec3 ro, vec3 rd) {
  for (int j = ZERO; j < LAMPS + 11; j++) {
    int y = j - LAMPS, w = j - LAMPS - 8;
    vec3 c, s;
    if (j < LAMPS) { c = lamp(j).xyz; s = vec3(V == 5 || V == 2 || (bench > 0.0 && j == 1) ? 0.0001 : V == 4 ? 0.34 : 0.14); }
    else if (y < 8) { float k = float(y / 2); c = vec3((y - (y / 2) * 2 == 0 ? -1.0 : 1.0) * (y < 2 ? 2.9 : 2.3 + 5.3 * k), 0.5, -8.8 + 0.2 * k * k); s = y > 1 && y < 4 ? vec3(0.8) : vec3(0.62, 1.7 + 0.25 * k, 0.62); }
    else { float up = HALL + DOME + 2.62; c = vec3(0.0, w == 0 ? up + 0.75 : w == 1 ? up + 0.2 : up - 0.35, 0.0); s = w == 0 ? vec3(0.04, 1.0, 0.04) : w == 1 ? vec3(0.15) : vec3(0.3, 0.42, 0.3); }
    vec3 o = (ro - c) / s, d = rd / s;
    float a = dot(d, d), b = dot(o, d), r = 1.0;
    // Clipped leaves aren't smooth.
    if (y >= 0 && y < 8) { vec3 g = normalize(o + d * (-b / a)) * 11.0 + float(j); r = 0.86 + 0.1 * noise(g) + 0.06 * noise(g * 3.1); }
    float D = b * b - a * (dot(o, o) - r * r), t = (-b - sqrt(max(D, 0.0))) / a;
    if (D > 0.0 && t > 0.003 && t < H.t && c.y + (o.y + d.y * t) * s.y > 0.0) meet(t, normalize((o + d * t) / s), j < LAMPS ? GLOBE : y < 8 ? YEW : IRON, j, vec2(0.0));
  }
}
void trace(vec3 ro, vec3 rd, float far, bool light) {
  meet(far, vec3(0.0, 1.0, 0.0), NONE, 0, vec2(0.0));
  if (rd.y < 0.0) { float t = -ro.y / rd.y; if (t > 0.003 && t < H.t) meet(t, vec3(0.0, 1.0, 0.0), GROUND, 0, vec2(0.0)); }
  shell(ro, rd, light);
  plants(ro, rd);
  if (bench > 0.0) things(ro, rd, light);
  if (!light) { rounds(ro, rd); if (person.y > -5.0) somebody(ro, rd); }
}

// ---- Light ----------------------------------------------------------------------------------------------------------------
vec3 sky(vec3 rd) {
  float y = max(rd.y, 0.0);
  vec3 c = mix(skyTop, skyLow, exp(-4.5 * y)) + sunCol * (0.25 * pow(max(dot(rd, sunDir), 0.0), 24.0) + 0.6 * pow(max(dot(rd, sunDir), 0.0), 400.0));
  vec2 q = rd.xz / (y + 0.2);
  float cloud = smoothstep(0.4, 0.8, fbm(q * vec2(1.1, 1.9) + 3.0 + uTime * 0.01, 5));
  c = mix(c, skyLow * 0.55, 0.6 * cloud * smoothstep(0.02, 0.3, y));
  c += starry * vec3(0.7, 0.85, 1.0) * stars(rd.xz / (y + 0.4) * 1.5, 0.12) * (1.0 - cloud) * smoothstep(0.15, 0.45, y) * 0.35;
  // Old trees around the garden: round crowns, one stand behind another, the nearest catching the house's light.
  float az = atan(rd.x, rd.z);
  for (int i = ZERO; i < 3; i++) {
    float k = float(2 - i), x = az * (3.4 + 2.2 * k) + 5.3 * k + 1.9, crown = 0.0;
    for (int j = ZERO; j < 3; j++) {
      float id = floor(x) + float(j) - 1.0, a = hash1(id * 1.7 + k * 9.1), b = hash1(id * 3.3 + k * 5.7), u = (x - id - 0.25 - 0.5 * a) / (0.62 + 0.3 * b);
      crown = max(crown, (0.34 - 0.085 * k) * (0.6 + 0.65 * a) * sqrt(max(1.0 - u * u, 0.0)));
    }
    vec2 q2 = vec2(x * 4.4, y * (15.0 + 9.7 * k));
    float leafy = 0.075 * (noise(q2) - 0.5) + 0.05 * (noise(q2 * 2.7 + 4.0) - 0.5) + 0.03 * (noise(q2 * 7.1) - 0.5) + 0.018 * (noise(q2 * 17.0) - 0.5);
    float in_ = max(crown, 0.15 - 0.03 * k) - y + leafy;
    vec3 tree = skyLow * (0.07 + 0.09 * k + trees * (0.23 + 0.18 * k)) * mix(0.75 + 0.9 * smoothstep(-0.06, 0.09, leafy) * smoothstep(0.16, 0.0, in_), 0.95 + 1.2 * leafy, trees);
    tree += moss * lampPower * 0.03 * exp(-7.0 * y) * (0.35 + 0.65 * smoothstep(-0.02, 0.06, leafy)) / (1.0 + k);
    c = mix(c, tree, smoothstep(-0.004, 0.006, in_));
  }
  return c;
}
vec3 halos(vec3 ro, vec3 rd, float t) {
  float c = 0.0;
  for (int i = ZERO; i < LAMPS; i++) {
    vec4 l = lamp(i);
    vec3 o = l.xyz - ro;
    float b = dot(o, rd), h = sqrt(max(dot(o, o) - b * b, 0.02));
    c += l.w * (atan((t - b) / h) + atan(b / h)) / h;
  }
  return vec3(c * lampPower);
}
vec2 ripples(vec2 x) {
  vec2 s = vec2(0.0);
  float f = 0.7;
  mat2 m = mat2(1.0);
  for (int i = ZERO; i < 4; i++) {
    vec2 q = m * x * f + vec2(uTime * (0.2 + 0.1 * float(i)), float(i) * 17.0), c = floor(q), g = fract(q), u = g * g * (3.0 - 2.0 * g), du = 6.0 * g * (1.0 - g);
    float a = hash2(c), b = hash2(c + vec2(1.0, 0.0)), d = hash2(c + vec2(0.0, 1.0)), e = hash2(c + vec2(1.0, 1.0));
    s += du * (vec2(b - a, d - a) + (a - b - d + e) * u.yx) * m * 0.014;
    f *= 2.2; m = TURN * m;
  }
  return s;
}

vec3 shoot(vec2 p, vec4 pick) {
  vec3 forward = normalize(look - eye), right = normalize(cross(vec3(0.0, 1.0, 0.0), forward)), up = cross(forward, right);
  vec3 rd = normalize(p.x * right + p.y * up + 1.6 * zoomed * forward), at = eye + rd * focus / dot(rd, forward), ro = eye;
  float turn = 6.2831853 * pick.x;
  ro += lens * sqrt(rand()) * (cos(turn) * right + sin(turn) * up);
  rd = normalize(at - ro);

  vec3 sum = vec3(0.0), through = vec3(1.0), pending = vec3(0.0);
  bool asking = false;
  float reach = 60.0;
  vec3 first = ro, ahead = rd;
  // Sun in the damp air: four looks at it from along the ray, before the ray itself.
  vec4 motes = dust > 0.0 ? 2.6 * (vec4(0.0, 1.0, 2.0, 3.0) + pick.y) : vec4(0.0);
  int looks = dust > 0.0 || beams > 0.0 ? 4 : 0;
  // Or at the great lamp, for what the palms and the ironwork let out into the mist: more looks where it is near.
  vec3 great = lamp(0).xyz, toGreat = great - ro;
  float mid = dot(toGreat, rd), off = sqrt(max(dot(toGreat, toGreat) - mid * mid, 0.01)), low1 = atan(-mid / off), low2 = atan((70.0 - mid) / off);
  if (beams > 0.0) motes = mid + off * tan(mix(vec4(low1), vec4(low2), 0.25 * (vec4(0.0, 1.0, 2.0, 3.0) + pick.y)));
  vec4 shed = vec4(0.42 * beams * (low2 - low1) / off * 0.25) * (0.12 + 0.88 * smoothstep(vec4(5.0), vec4(15.0), ro.y + rd.y * motes));
  for (int hop = ZERO; hop < 9 + looks; hop++) {
    vec4 turnOf = vec4(is(hop == 0), is(hop == 1), is(hop == 2), is(hop == 3));
    if (hop < looks) {
      ro = first + ahead * dot(motes, turnOf); rd = normalize(sunDir + 0.008 * randSphere());
      if (beams > 0.0) {
        // Some panes are whitewashed or grown over, so the light leaves in shafts.
        vec3 w = normalize(ro - great);
        shed *= 1.0 - turnOf * (1.0 - 0.12 - 1.5 * smoothstep(0.36, 0.7, noise(vec3(atan(w.x, w.z) * 7.0 + 0.12 * sin(uTime * 0.2), w.y * 4.0, uTime * 0.04))));
        rd = great + 0.05 * randSphere() - ro; reach = length(rd) - 0.3; rd = normalize(rd); }
    }
    if (looks > 0 && hop == looks) { ro = first; rd = ahead; }
    trace(ro, rd, asking || hop < looks ? reach : 300.0, asking || hop < looks);
    if (hop < looks) { motes += turnOf * (H.what == NONE && !(beams > 0.0 && indoors(ro)) ? 0.0 : 1e4); continue; }
    // A ray sent to a light: it brings its light if nothing stood in the way.
    if (asking) { if (H.what == NONE) sum += pending; break; }
    if (looks > 0 && hop == looks) sum += (beams > 0.0 ? mix(moss, WARM, 0.25) * dot(step(motes, vec4(H.t)), shed) : sunCol * dust * 2.6 * dot(step(motes, vec4(H.t)), vec4(1.0)));
    float t = H.t;
    if (V == 5 && hop == looks) {
      // What the flower lets go into the air.
      for (int i = ZERO; i < 3; i++) {
        float z = 5.0 + 4.0 * float(i);
        vec2 x = (p + float(i) * 3.7) * z + 0.25 * vec2(sin(uTime * 0.3 + float(i)), -uTime * 0.35), id = floor(x);
        x = fract(x) - 0.5 - 0.6 * (vec2(hash2(id), hash2(id + 4.0)) - 0.5);
        float big = 0.012 + 0.05 * pow(hash2(id + 8.0), 4.0);
        sum += srgb(0xfff0d0) * smoothstep(big, big * 0.5, length(x)) * step(0.72, hash2(id + 11.0)) * 0.02 / (big + 0.01);
      }
    }
    bool inside = indoors(ro + rd * 0.02);

    // The air: a warm green damp indoors, thin mist on the lawn.
    bool opening = hop == looks;
    float m = pick.y * min(t, 60.0);
    vec3 q = ro + rd * m;
    if (inside) {
      float thick = damp * (0.55 + 0.9 * noise(q * 0.9 + vec3(0.0, -uTime * 0.05, 0.0))), clear = exp(-thick * t);
      sum += through * (moss * glow * (1.0 - clear) + mix(moss, WARM, 0.55) * halos(ro, rd, t) * thick * 0.5);
      through *= clear;
    } else {
      float thick = haze + (opening ? steam * 0.07 * exp(-1.1 * q.y) * smoothstep(0.35, 0.8, noise(vec3(q.x * 0.22 + uTime * 0.03, q.y * 0.5, q.z * 0.22))) * smoothstep(3.0, 14.0, m) : 0.0);
      float clear = exp(-thick * min(t, 60.0));
      sum += through * (1.0 - clear) * (skyLow * 0.8 + sunCol * trees * (0.10 * pow(max(dot(rd, sunDir), 0.0), 6.0) + 0.3 * pow(max(dot(rd, sunDir), 0.0), 40.0)));
      if (opening) sum += through * moss * halos(ro, rd, min(t, 60.0)) * thick * 0.2;
      through *= clear;
    }
    if (H.what == NONE) { sum += through * sky(rd); break; }

    vec3 n = H.n;
    q = ro + rd * t;
    float face = dot(rd, n);
    if (H.what == GLASS) {
      // A pane: a little of the sky, or through it, softened where it is wet.

      vec2 id = floor(H.at);
      vec3 tilt = 0.012 * (vec3(hash2(id), hash2(id + 7.0), hash2(id + 13.0)) - 0.5);
      if (rand() < 0.03 + 0.97 * pow(1.0 - abs(face), 5.0)) { rd = reflect(rd, normalize(n + tilt)); ro = q + n * 0.004 * -sign(face); }
      else {
        float wet = smoothstep(0.35, 0.7, noise(H.at * vec2(9.0, 1.3) + 3.0) * 0.5 + 0.5 * noise(H.at * 0.7 + 20.0));
        rd = normalize(rd + frost * (0.1 + wet) * randSphere());
        through *= vec3(0.84, 0.94, 0.88) * (0.75 + 0.3 * hash2(id + 3.0));
        ro = q + rd * 0.004;
      }
      continue;
    }
    vec3 c = vec3(0.5), back = vec3(0.0);
    float shine = 0.0, low = 1.0;
    if (H.what == GLOBE) { sum += through * (WARM * (bench > 0.0 ? 0.8 + 2.4 * pow(abs(face), 4.0) : V == 4 ? 1.8 * pow(abs(face), 2.0) : 9.0) * lampPower + skyLow * 0.35); break; }
    if (H.what == GROUND) {
      // The pond, its stone edge, gravel, lawn; indoors, tiles and soil.
      vec2 e = (q.xz - vec2(0.0, -28.0)) / vec2(26.0, 18.0);
      float pond = length(e), grain = fbm(q.xz * 3.0, 4);
      if (!inside && pond < 1.0) {
        // Lily pads.
        vec2 cell = floor(q.xz / 0.9), o = fract(q.xz / 0.9) - 0.5 - 0.3 * (vec2(hash2(cell), hash2(cell + 5.0)) - 0.5);
        bool pad = length(o) < 0.16 + 0.2 * hash2(cell + 9.0) && noise(q.xz * 0.35 + 7.0) > 0.58 && abs(atan(o.y, o.x) - 5.0 * hash2(cell + 2.0) + 2.5) > 0.25;
        vec2 s = ripples(q.xz);
        n = normalize(vec3(-s.x, 1.0, -s.y));
        if (!pad) {
          through *= 0.02 + 0.98 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0);
          rd = reflect(rd, n); rd.y = abs(rd.y) + 1e-3; rd = normalize(rd); ro = q + vec3(0.0, 0.004, 0.0);
          continue;
        }
        c = srgb(0x2f5a34) * (0.6 + 0.6 * grain);
      } else {
        bool gravel = abs(q.x) < 1.6 || abs(q.z + 7.9) < 0.6;
        c = inside ? mix(srgb(0x2a2018), srgb(0x77756a) * (0.6 + 0.5 * hash2(floor(q.xz / 0.4))), is(bench > 0.0 || abs(q.z) < 0.9 || abs(length(q.xz) - 3.1) < 0.6)) : gravel ? srgb(0x8a8474) : srgb(0x2c4a22);
        if (pond < 1.02 && !inside) c = srgb(0x8f8c80);
        c *= 0.45 + 1.0 * grain;
        n = normalize(n + 0.35 * (vec3(hash2(floor(q.xz * 60.0)), 1.0, hash2(floor(q.xz * 60.0) + 7.0)) - 0.5));
      }
    }
    if (H.what == LEAF) {
      int id = H.which / 4, kind = H.which - id * 4;
      bool inner = face < 0.0;
      float x = H.at.x, e = abs(H.at.y), r = hash1(float(id) * 1.7 + 0.3), blotch = noise(vec2(x * 7.0 + r * 40.0, H.at.y * 2.0 + own * 9.0));
      if (face > 0.0) n = -n;
      // No two plants are the same green, nor two feathers of one; tips and edges go dry.
      c = mix(mix(srgb(0x1b4a28), srgb(0x5f8436), r * r), srgb(0x2c5f4c), 0.6 * step(0.62, hash1(float(id) * 2.9)));
      c *= (0.65 + 0.6 * own) * (0.7 + 0.6 * blotch);
      if (kind == 1) c *= 0.86 + 0.2 * smoothstep(0.0, 0.5, abs(fract((x * 1.0 - e * 0.09) * 26.0) - 0.5)) + 0.5 * smoothstep(0.09, 0.03, e);
      c = mix(c, srgb(0x8a6c3a) * 0.7, 0.45 * smoothstep(0.68, 1.0, blotch * 0.5 + 0.55 * max(x, 0.9 * e)));
      back = c * vec3(1.15, 1.4, 0.55);
      low = 0.25 + 0.75 * smoothstep(0.0, 0.45, x);
      shine = 0.3;
      if (V == 5) { c *= vec3(0.75, 0.8, 1.15); back = c * vec3(1.2, 1.3, 0.9); }
      if (kind == 3) {
        // Petals: fine veins along them, deeper in color toward the heart, thin enough to glow.
        bool thread = own > 21.5;
        float vein = 0.9 + 0.1 * smoothstep(0.1, 0.4, abs(fract(e * 6.0 + 0.1 * sin(x * 9.0)) - 0.5)) - 0.1 * smoothstep(0.1, 0.0, e);
        c = (V == 2 ? mix(srgb(0xc81e36), srgb(0x4a0418), smoothstep(0.55, 0.0, x)) : mix(srgb(0xfff3ea), srgb(0xf27ba6), smoothstep(0.62, 0.05, x))) * vein;
        if (thread) c = mix(V == 2 ? srgb(0x8a1020) : srgb(0xffd9b0), srgb(0xe8a848), smoothstep(0.7, 0.85, x));
        back = c * c * 0.9; shine = 0.08; low = 0.45 + 0.55 * smoothstep(0.0, 0.6, x);
        sum += through * c * (V == 5 ? vec3(1.0, 0.92, 0.84) * ((inner ? 1.7 : 1.0) * exp(-2.4 * x) + 0.10 + 0.8 * is(thread)) : vec3(0.06));
      }
      // Waxy: at a slant it takes the color of the air around.
      sum += through * (0.03 + 0.4 * pow(1.0 - abs(face), 4.0)) * low * (inside ? moss * glow * 1.3 : skyLow) * (kind == 3 ? 0.3 : 1.0);
    }
    if (H.what == WOOD) {
      vec2 g = H.at;
      c = srgb(0x6a4a30) * (0.45 + 0.9 * fbm(vec2(g.x * 4.0, g.y * 60.0), 4)) * (0.5 + 0.5 * smoothstep(0.0, 0.03, abs(fract(g.y / 0.18) - 0.5) * 0.36));
      shine = 0.12;
      if (H.which == 20) {
        // Lines of a small, quick hand on one page; on the other a plant in watercolor, with notes beside it.
        float side = abs(g.x), line = g.y / 0.0135, row = floor(line), curl = 0.5 + 0.34 * (noise(vec2(g.x * 420.0, row * 9.0)) - 0.5) + 0.22 * sin(g.x * 1500.0 + 9.0 * noise(vec2(g.x * 90.0, row)));
        bool drawn = g.x < 0.0;
        float ink = smoothstep(0.17, 0.05, abs(fract(line) - curl)) * step(0.3, noise(vec2(g.x * 110.0 + 40.0, row * 5.0)));
        ink *= drawn ? step(0.012, side) * step(side, 0.036) * step(abs(row + 6.5), 2.0) + step(0.10, side) * step(side, 0.138) * step(abs(row - 5.0), 1.5) : step(0.022, side) * step(side, 0.138 - 0.03 * hash1(row)) * step(abs(g.y), 0.17);
        c = srgb(0xeadcbc) * (0.86 + 0.18 * fbm(g * 30.0, 3)) * (1.0 - 0.2 * smoothstep(0.11, 0.15, side)) * (0.55 + 0.45 * smoothstep(0.0, 0.03, side));
        if (drawn) { vec4 d = drawing(vec2((side - 0.08) / 0.115, -g.y / 0.17)); c = mix(c, d.rgb, d.a); }
        c = mix(c, srgb(0x2a2320), ink * 0.85);
        shine = 0.0;
      }
      if (H.which == 21) { c = srgb(0xd8c8a4) * (0.55 + 0.4 * step(0.5, fract(g.y / 0.0011))); shine = 0.0; }
      if (H.which == 1) c = srgb(0x4a1a18);
      if (H.which == 2 || H.which == 3) { c = srgb(0xdccaa2) * (0.8 + 0.2 * fbm(g * 40.0, 3)); shine = 0.0; float l = g.y / 0.015; c = mix(c, srgb(0x3a3430), 0.6 * step(abs(g.x), 0.055) * smoothstep(0.14, 0.06, abs(fract(l) - 0.5 - 0.3 * (noise(vec2(g.x * 300.0, floor(l))) - 0.5))) * step(0.35, noise(vec2(g.x * 90.0, floor(l) * 3.0)))); }
      if (H.which == 4) c = srgb(0xb8862a);
      if (H.which > 4 && H.which < 10) { c = H.which > 7 ? srgb(0xa85a38) * (0.6 + 0.1 * float(H.which - 8) + 0.5 * noise(q * 40.0)) : srgb(0xb58a3c); shine = H.which > 7 ? 0.05 : 1.6; if (face > 0.0) n = -n; }
      if (H.which == 30) {
        // Green glass with the bulb behind it.
        if (face > 0.0) { n = -n; c = srgb(0xe8efe0); sum += through * WARM * 1.6; }
        else { c = srgb(0x0c5a34) * 0.5; shine = 1.5; sum += through * (srgb(0x1fa862) * (0.16 + 1.5 * exp(-4.5 * g.x)) + vec3(0.8, 1.0, 0.6) * 0.5 * pow(abs(face), 6.0) * exp(-3.0 * g.x)); }
      }
    }
    if (H.what == TRUNK) c = H.which >= PLANTS ? srgb(0x5f9a4a) : srgb(0x4a3a28) * (0.5 + 0.5 * abs(sin(H.at.y * 22.0)));
    if (H.what == TRUNK && H.which >= PLANTS) sum += through * c * 0.12;
    if (H.what == IRON) { if (face > 0.0) n = -n; c = srgb(0xc9d3cc) * (inside && V < 2 ? 0.2 : 0.6); if (H.which == 6) c *= 0.35 + 0.65 * smoothstep(0.03, 0.2, abs(fract(H.at.x) - 0.5)); }
    if (H.what == BRICK) { if (face > 0.0) n = -n; vec2 b = H.at / vec2(0.24, 0.085); b.x += 0.5 * floor(b.y); vec2 f = abs(fract(b) - 0.5); c = max(f.x - 0.03, f.y) > 0.43 ? srgb(0x8d877b) : srgb(0x6b3a2a) * (0.6 + 0.6 * hash2(floor(b))); }
    if (H.what == YEW) { c = srgb(0x10261a) * (0.5 + rand()); n = normalize(n + 0.8 * randSphere()); }
    if (H.what == SOMEBODY) c = srgb(0x14161a);

    // What comes from all around, then one light of them all, picked by how much it gives here.
    vec3 around = inside ? moss * glow * 0.55 : mix(skyLow, skyTop, 0.5 + 0.5 * n.y) * ambient * 3.0;
    // Outdoors, what the panes throw on the lawn.
    if (!inside) { float far = max(length(vec2(max(abs(q.x) - 14.0, 0.0), max(abs(q.z) - 5.0, 0.0))), 0.4); around += mix(moss, WARM, 0.4) * lampPower * 0.5 / (1.0 + 0.35 * far * far) * is(H.what != IRON); }
    sum += through * mix(c, back, 0.3 * is(H.what == LEAF)) * around * low * (0.6 + 0.4 * n.y);
    float all = 0.0, dice = rand();
    vec3 to = vec3(0.0, 1.0, 0.0), tint = WARM;
    q += n * 0.004;
    for (int i = ZERO; i <= LAMPS; i++) {
      vec4 l = lamp(i);
      vec3 o = i == LAMPS ? sunDir * 100.0 : l.xyz - q;
      float d2 = dot(o, o), g = i == LAMPS ? sunLight * 6.0 : lampPower * l.w * 7.0 / (d2 + 0.3), k = dot(n, o) / sqrt(d2);
      g *= H.what == LEAF ? abs(k) : max(k, 0.0);
      if (V == 5 && i == 0 && H.what == LEAF && H.which >= PLANTS * 4) g = 0.0;
      all += g;
      float share = g / max(all, 1e-9);
      bool take = dice < share;
      if (take) { to = o; tint = i == LAMPS ? sunCol : WARM; }
      dice = take ? dice / share : (dice - share) / max(1.0 - share, 1e-5);
    }
    if (all < 0.0005) break;
    // Lights have a size, so shadows have soft edges.
    to += (tint == WARM ? bench > 0.0 ? 0.025 : 0.12 : 0.9) * randSphere();
    reach = length(to);
    to /= reach;
    bool behind = dot(n, to) < 0.0;
    vec3 half_ = normalize(to - rd);
    pending = through * tint * all * ((behind ? back : c) + shine * is(!behind) * pow(max(dot(n, half_), 0.0), 50.0));
    ro = q + (behind ? -n * 0.008 : vec3(0.0));
    rd = to; reach -= 0.2;
    asking = true;
  }
  return sum * exposure;
}

vec3 scene(vec2 p, vec2 uv) {
  shot();
  vec3 sum = vec3(0.0);
  for (int k = ZERO; k < LOOKS; k++) sum += min(shoot(p + (rand2() - 0.5) * 2.0 / uRes.y, even(k)), vec3(30.0));
  return sum / float(LOOKS);
}
