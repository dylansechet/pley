// The Night Train: a sleeper crosses a curved stone viaduct high over a misty valley, under a winter moon.
// In meters. The rails lie at height 0; the viaduct is an arc, so its parts are placed along it (arc()).

const vec2 HUB = vec2(-100.0, 20.0);
const float BEND = 140.0, FRONT = 55.0, SPAN = 16.0;
const int COACHES = 5;
const float COACH = 23.0, TENDER = 19.6;
const vec3 WARM = vec3(1.0, 0.47, 0.13), MOON = vec3(0.55, 0.74, 1.0);

/** Two numbers from 0 to 1 that fill the square evenly over a pixel's samples, for its place, the mist and the steam. */
vec2 even(int n) {
  vec2 turn = vec2(hash2(gl_FragCoord.xy + float(n) * 37.0), hash2(gl_FragCoord.yx + float(n) * 91.0 + 13.0));
  return fract(turn + (uSample + 1.0) * (n == 0 ? vec2(0.898654, 0.807578) : n == 1 ? vec2(0.725733, 0.652184) : vec2(0.586088, 0.526690)));
}

int what;    // what map() found nearest: 1 ground, 2 tree, 3 stone, 4 iron, 5 coach, 6 engine, 7 lamp
vec3 moon;   // the way to the moon

float box(vec3 p, vec3 b) { vec3 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0); }
float box(vec2 p, vec2 b) { vec2 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0); }
void join(inout float d, float e, int id) { if (e < d) { d = e; what = id; } }

/** A place as (way along the viaduct, height, way out from its middle). */
vec3 arc(vec3 p) { vec2 v = p.xz - HUB; return vec3(BEND * atan(v.y, v.x), p.y, length(v) - BEND); }
float headway() { return FRONT + 25.0 * uPoster - 1.6 * uTime; }

/** The valley: steep sides either way of a low floor. */
float valley(vec2 x) {
  float w = abs(x.x + 6.0 - 0.10 * x.y);
  return -56.0 + 66.0 * smoothstep(22.0, 165.0, w) + 0.42 * max(w - 130.0, 0.0) + 16.0 * (noise(x * 0.011 + 3.0) - 0.5);
}
float viaduct(vec3 a) {
  float u = mod(a.x, SPAN) - SPAN * 0.5, n = round(a.x / SPAN), lean = 0.04 * max(-9.0 - a.y, 0.0), z = abs(a.z);
  float gap = a.y > -9.0 ? length(vec2(u, a.y + 9.0)) - 6.2 : abs(u) - 6.2 + lean * 0.7;
  float d = max(max(z - 2.3 - lean, a.y), -gap);
  // The deck's cornice on its corbels, and a band where the arches spring.
  d = min(d, box(vec2(z - 2.5, a.y + 0.42), vec2(0.42, 0.24)));
  d = min(d, box(vec3(mod(a.x, 1.0) - 0.5, a.y + 0.95, z - 2.4), vec3(0.24, 0.3, 0.34)));
  d = min(d, max(max(abs(a.y + 9.0) - 0.24, z - 2.6), 5.9 - abs(u)));
  // The ring of stones around each arch stands a little proud.
  d = min(d, max(max(abs(gap - 0.45) - 0.45, z - 2.42), -9.0 - a.y));
  // Every fourth pier runs up as a buttress to a bay at the rails.
  if (mod(n, 4.0) < 0.5) d = min(d, max(box(vec2(a.x - n * SPAN, z), vec2(1.7 + lean * 0.7, 2.85 + lean)), a.y - 0.9));
  return d;
}
float engine(vec3 q) {
  // q.x runs back from the buffers.
  float z = abs(q.z), d = 1e9;
  float boiler = max(length(vec2(q.y - 2.45, q.z)) - (q.x < 3.4 ? 1.02 : 0.95), max(1.1 - q.x, q.x - 11.6));
  d = min(d, boiler);
  d = min(d, max(length(vec2(q.y - 2.45, q.z)) - 0.7, max(0.95 - q.x, q.x - 2.0)));
  d = min(d, max(length(vec2(q.x - 2.3, q.z)) - mix(0.27, 0.40, smoothstep(3.8, 4.35, q.y)), max(3.0 - q.y, q.y - 4.4)));
  d = min(d, length((q - vec3(5.6, 3.35, 0.0)) * vec3(0.8, 1.0, 1.0)) - 0.42);
  d = min(d, length((q - vec3(8.3, 3.32, 0.0)) * vec3(0.7, 1.0, 1.0)) - 0.38);
  // The cab, with its roof, and the tender with the coal in it.
  d = min(d, box(q - vec3(12.6, 2.45, 0.0), vec3(1.25, 1.35, 1.35)) - 0.05);
  d = min(d, box(q - vec3(12.75, 3.98, 0.0), vec3(1.7, 0.05, 1.5)) - 0.05);
  d = min(d, box(q - vec3(16.6, 2.0, 0.0), vec3(2.3, 1.0, 1.3)) - 0.05);
  d = min(d, max(length((q - vec3(16.8, 2.2, 0.0)) * vec3(0.5, 1.0, 0.9)) - 1.25 - 0.1 * noise(q * 4.0), abs(q.x - 16.8) - 2.0));
  // The running plate, cylinders, buffer beam and plough.
  d = min(d, box(q - vec3(6.4, 1.52, 0.0), vec3(5.6, 0.05, 1.4)));
  d = min(d, max(length(vec2(q.y - 1.0, z - 1.2)) - 0.42, abs(q.x - 2.5) - 0.75));
  d = min(d, box(q - vec3(0.75, 1.15, 0.0), vec3(0.12, 0.28, 1.35)));
  d = min(d, max(length(vec2(q.y - 1.15, z - 0.85)) - 0.2, abs(q.x - 0.35) - 0.35));
  d = min(d, max(max(0.3 - q.x + 0.75 * z, q.x - 1.4), abs(q.y - 0.55) - 0.4) * 0.8);
  // Driving wheels, and their rods.
  float wx = clamp(round((q.x - 4.6) / 1.85), 0.0, 3.0) * 1.85 + 4.6;
  float wheel = length(vec2(q.x - wx, q.y - 0.95));
  d = min(d, max(min(abs(wheel - 0.74) - 0.09, max(wheel - 0.7, abs(sin(atan(q.y - 0.95, q.x - wx) * 5.0)) * wheel - 0.07)), abs(z - 1.12) - 0.08));
  d = min(d, box(vec3(q.x - 7.3, q.y - 0.75, z - 1.27), vec3(3.0, 0.07, 0.04)));
  float tw = clamp(round((q.x - 14.9) / 1.15), 0.0, 3.0) * 1.15 + 14.9;
  d = min(d, max(length(vec2(q.x - tw, q.y - 0.55)) - 0.5, abs(z - 1.05) - 0.1));
  return d;
}
float train(vec3 a) {
  float x = a.x - headway(), total = TENDER + COACH * float(COACHES), d = 1e9;
  float near = box(vec3(x - total * 0.5, a.y - 2.2, a.z), vec3(total * 0.5 + 0.5, 2.4, 1.7));
  if (near > 1.0) return near;
  if (x < TENDER) {
    join(d, engine(vec3(x, a.y, a.z)), 6);
    join(d, length(vec3(x - 0.95, a.y - 3.62, a.z)) - 0.21, 7);
    join(d, length(vec3(x - 0.55, a.y - 1.62, abs(a.z) - 0.95)) - 0.10, 7);
  }
  float k = clamp(floor((x - TENDER) / COACH), 0.0, float(COACHES) - 1.0), c = x - TENDER - (k + 0.5) * COACH, z = abs(a.z);
  // A coach: a rounded shell with a clerestory, its frame, bogies and the bellows to the next.
  float shell = max(box(vec2(z, a.y - 2.42), vec2(0.86, 0.95)) - 0.55, abs(c) - 11.05);
  shell = min(shell, max(box(vec2(z, a.y - 3.95), vec2(0.45, 0.2)) - 0.1, abs(c) - 10.4));
  join(d, shell, 5);
  float under = min(box(vec3(c, a.y - 0.95, z), vec3(10.6, 0.14, 1.15)), box(vec3(c, a.y - 0.7, z - 0.7), vec3(3.4, 0.28, 0.45)));
  float b = abs(c) - 8.0, w = abs(b) - 1.2;
  under = min(under, max(length(vec2(w, a.y - 0.5)) - 0.46, abs(z - 0.8) - 0.1));
  under = min(under, box(vec3(b, a.y - 0.62, z - 1.0), vec3(1.7, 0.13, 0.08)));
  under = min(under, box(vec3(abs(c) - 11.5, a.y - 2.2, z), vec3(0.6, 1.2, 0.7)));
  join(d, under, 6);
  return d;
}
/** A fir of [tall] meters, standing at the origin: drooping boughs set around a trunk each at its own height, snow in lumps on them. */
float fir(vec3 q, float tall, float h) {
  q.xz += (h - 0.5) * 0.022 * q.y * vec2(1.0, 0.6);
  float r = length(q.xz), y = q.y / tall, n = 6.0 + floor(h * 3.0), turn = (atan(q.z, q.x) / 6.2831853 + 0.5) * n + 0.9 * noise(vec2(q.y * 0.5, h * 70.0)) + h * 9.0;
  float side = floor(turn), across = abs(fract(turn) - 0.5) * 2.0;
  float level = (q.y + (0.55 + 0.25 * h) * r) * 0.92 + hash1(mod(side, n) + h * 40.0), whorl = floor(level), f = fract(level);
  float cone = tall * mix(0.15, 0.215, fract(h * 17.0)) * pow(max(1.0 - y, 0.0), 0.85), one = hash2(vec2(side + h * 90.0, whorl));
  // Each bough is a tongue: full at its middle, thin at its sides, longer or shorter than the next.
  float bough = smoothstep(1.0, 0.25, across) * smoothstep(0.0, 0.30, f) * smoothstep(1.0, 0.45, f);
  float reach = cone * mix(0.40, mix(0.72, 1.18, one), bough);
  float rough = 0.42 * (noise(q * 2.3 + h * 50.0) - 0.5) + 0.26 * (noise(q * 6.3) - 0.5);
  float d = max(r - reach - rough * min(1.0, 4.0 * (1.0 - y) + 0.12), max(q.y - tall, 0.04 * tall - q.y)) * 0.5;
  return min(d, max(r - 0.013 * tall * (1.05 - y), max(q.y - tall * 1.03, -q.y)));
}
float map(vec3 p) {
  what = 0;
  float d = 60.0, floor_ = valley(p.xz);
  if (p.y - floor_ < 33.0) {
    float rough = 1.6 * noise(p.xz * 0.09) + 0.5 * noise(p.xz * 0.43);
    join(d, (p.y - floor_ - rough) * 0.7, 1);
    // The forest: one fir to a square of a grid, and clearings in it.
    vec2 i = floor(p.xz / 7.0 - 0.5);
    float firs = 5.0, tallest = 1.0, one = 0.0;
    vec3 stands = vec3(0.0);
    for (int n = 0; n < 4; n++) {
      vec2 c = i + vec2(n & 1, n >> 1);
      float h = hash2(c + 17.0), tall = 6.5 + 17.0 * h * h + 5.0 * noise(c * 0.13);
      vec2 at = (c + 0.5 + 0.55 * (vec2(hash2(c + 5.0), hash2(c + 11.0)) - 0.5)) * 7.0;
      if (noise(at * 0.021 + 7.0) + 0.35 * h < 0.36 || length(at - HUB) > BEND - 9.0 && length(at - HUB) < BEND + 9.0 || length(at) < 26.0) continue;
      // Of the four about, the nearest by its plain cone is the one drawn.
      vec3 q = p - vec3(at.x, valley(at) + 0.6, at.y);
      float near = max((length(q.xz) - tall * 0.28 * max(1.0 - q.y / tall, 0.0)) * 0.95, q.y - tall * 1.02);
      if (near < firs) { firs = near; tallest = tall; one = h; stands = q; }
    }
    if (firs < 0.5) firs = fir(stands, tallest, one);
    join(d, firs, 2);
  } else d = min(d, (p.y - floor_ - 30.0) * 0.8);
  vec3 a = arc(p);
  if (abs(a.z) < 14.0) {
    join(d, viaduct(a), 3);
    // Rails, sleepers under snow, and the railing.
    float post = mod(a.x, 2.0) - 1.0, z = abs(a.z);
    join(d, box(vec2(z - 0.72, a.y - 0.24), vec2(0.04, 0.07)), 4);
    join(d, min(box(vec2(z - 2.7, a.y - 1.05), vec2(0.03)), min(box(vec2(z - 2.7, a.y - 0.55), vec2(0.022)), box(vec3(post, a.y - 0.5, z - 2.7), vec3(0.035, 0.6, 0.035)))), 4);
    join(d, max(max(a.y - 0.14 - 0.10 * noise(vec2(a.x, a.z) * 1.7), -a.y - 0.2), z - 2.55), 1);
    int before = what;
    float t = train(a);
    if (t < d) d = t; else what = before;
  } else d = min(d, abs(a.z) - 9.0);
  return d;
}

/** Noise with its slope, for mountains that look worn by water. */
vec3 sloped(vec2 x) {
  vec2 i = floor(x), f = fract(x), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0), du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
  float a = hash2(i), b = hash2(i + vec2(1, 0)), c = hash2(i + vec2(0, 1)), d = hash2(i + vec2(1, 1));
  return vec3(a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y, du * (vec2(b - a, c - a) + (a - b - c + d) * u.yx));
}
float peaks(vec2 x, int octaves) {
  float open = smoothstep(500.0, 2300.0, x.y), side = smoothstep(100.0, 1500.0, abs(x.x - 0.12 * x.y));
  vec2 p = x / 1150.0 + vec2(3.3, 8.1), slope = vec2(0.0);
  float a = 0.0, b = 1.0;
  for (int i = 0; i < octaves; i++) {
    vec3 n = sloped(p);
    slope += n.yz * b * 1.35;
    a += b * n.x / (1.0 + dot(slope, slope));
    b *= 0.49;
    p = TURN * p * 2.0;
  }
  return -70.0 + 1150.0 * a * open * mix(0.55, 1.0, side) + 120.0 * side;
}

/** The night behind it all: stars, thin cloud and the moon. */
vec3 sky(vec3 rd) {
  float up = max(rd.y, 0.0), near = max(dot(rd, moon), 0.0), off = acos(min(near, 1.0));
  vec3 c = mix(vec3(0.030, 0.062, 0.125), vec3(0.004, 0.010, 0.030), pow(up, 0.5));
  c += MOON * (0.16 * exp(-off * 9.0) + 0.05 * exp(-off * 2.6));
  vec2 x = rd.xz / (rd.y + 0.22) * vec2(1.0, 1.4) + uTime * 0.004;
  float cloud = smoothstep(0.42, 0.85, fbm(x * 1.5 + 0.5 * fbm(x * 2.2, 3) + 4.0, 6));
  c += vec3(0.8, 0.9, 1.0) * stars(rd.xz / (rd.y + 0.5) * 1.7, 0.13) * 0.55 * (1.0 - cloud) * smoothstep(0.05, 0.3, up) * smoothstep(0.05, 0.3, off);
  // The moon's face, with its seas.
  const float SIZE = 0.050;
  float disc = smoothstep(SIZE, SIZE * 0.975, off);
  vec3 r = normalize(cross(moon, vec3(0, 1, 0))), u = cross(r, moon);
  vec2 m = vec2(dot(rd, r), dot(rd, u)) / SIZE;
  float seas = smoothstep(0.38, 0.66, fbm(m * 1.5 + 7.3, 5)), rays = noise(m * 9.0);
  c = mix(c, vec3(1.0, 0.95, 0.86) * (2.1 - 1.15 * seas + 0.3 * rays) * sqrt(max(1.0 - 0.45 * dot(m, m), 0.0)), disc * (1.0 - 0.45 * cloud));
  c += MOON * cloud * (0.012 + 0.22 * exp(-off * 6.0) + 0.05 * exp(-off * 1.8)) * (1.0 - disc);
  return c;
}
vec3 mountains(vec3 ro, vec3 rd) {
  float t = 480.0 * (1.0 + 0.04 * rand()), far = 9000.0;
  bool hit = false;
  for (int i = 0; i < 130 && rd.y < 0.45; i++) {
    vec3 q = ro + rd * t;
    float h = q.y - peaks(q.xz, 8);
    if (h < 0.0007 * t) { hit = true; break; }
    t += max(0.42 * h, 0.0012 * t);
    if (t > far) break;
  }
  if (!hit) return sky(rd);
  vec3 q = ro + rd * t;
  vec2 e = vec2(0.0011 * t, 0.0);
  vec3 at;
  for (int i = 0; i < 3; i++) at[i] = peaks(q.xz + (i == 1 ? e.xy : i == 2 ? e.yx : e.yy), 12);
  vec3 n = normalize(vec3(at.x - at.y, e.x, at.x - at.z));
  // The light on them comes a little from the side, so their faces are not all in shadow.
  vec3 key = normalize(vec3(moon.x + 0.55, moon.y + 0.12, moon.z * 0.25));
  float shade = 1.0, s = 25.0;
  for (int i = 0; i < 22; i++) {
    vec3 x = q + key * s;
    float h = x.y - peaks(x.xz, 6);
    shade = min(shade, 0.5 + 6.0 * h / s);
    s += clamp(h, 22.0, 160.0);
    if (shade < 0.0) break;
  }
  shade = clamp(shade, 0.0, 1.0) * smoothstep(600.0, 2200.0, t);
  float snow = smoothstep(0.50, 0.72, n.y + 0.13 * (noise(q.xz * 0.02) - 0.5)) , forest = smoothstep(120.0, 20.0, q.y + 60.0 * noise(q.xz * 0.012));
  vec3 paint = mix(vec3(0.05, 0.055, 0.065), vec3(0.72, 0.76, 0.82), snow);
  paint = mix(paint, vec3(0.03, 0.04, 0.045) + 0.12 * step(0.62, noise(q.xz * 0.12)), forest * 0.85);
  vec3 c = paint * (MOON * 0.50 * max(dot(n, key), 0.0) * shade + vec3(0.018, 0.034, 0.068) * (0.65 + 0.35 * n.y));
  // Cold air between, brighter toward the moon.
  float haze = 1.0 - exp(-t / 7000.0 - 0.0009 * t * exp(-max(q.y + 40.0, 0.0) / 130.0));
  vec3 flat_ = normalize(vec3(rd.x, max(rd.y, 0.03), rd.z));
  float off = acos(clamp(dot(flat_, moon), 0.0, 1.0));
  return mix(c, vec3(0.018, 0.040, 0.082) + MOON * 0.14 * exp(-off * 3.0), haze);
}

/** The engine's steam at a place along the viaduct: how thick it is. It swells as it trails, and its billows with it. */
float steam(vec3 a, int octaves) {
  float x = a.x - headway() - 2.3;
  if (x < -1.0) return 0.0;
  float back = max(x, 0.0), rise = 4.7 + 9.0 * (1.0 - exp(-back / 17.0)) + 0.07 * back + 1.6 * (noise(vec2(back * 0.085 - uTime * 0.08, 9.0)) - 0.5) * smoothstep(3.0, 20.0, back), drift = 0.05 * back + 0.0006 * back * back;
  float wide = 0.40 + 0.50 * pow(back, 0.64), grow = 1.0 + 0.045 * back;
  vec2 off = vec2(a.y - rise, (a.z - drift) * 0.85);
  vec3 q = vec3(log(grow) / 0.045 - uTime * 0.9, off / grow) * 0.62;
  q += 0.9 * vec3(noise(q * 0.7), noise(q * 0.7 + 17.0), noise(q * 0.7 + 41.0));
  float fold = 2.0 * noise(q * 0.95 + 5.0) - 1.0, billow = 1.1 - sqrt(fold * fold + 0.05) + 1.15 * (fbm(q * 1.9, octaves) - 0.5);
  float d = length(off) / wide - billow * 0.95 + 0.62 * noise(vec2(back * 0.09, 3.0)) + 0.10 + 0.0040 * back;
  return smoothstep(0.92, 0.30, d) * exp(-back / 62.0) * smoothstep(-1.0, 0.6, x) * 1.5;
}
/** The light the train's windows throw on what stands beside it. */
vec3 beside(vec3 a, vec3 n) {
  float x = a.x - headway(), along = smoothstep(TENDER - 1.0, TENDER + 2.0, x) * smoothstep(TENDER + COACH * float(COACHES) + 2.0, TENDER + COACH * float(COACHES) - 2.0, x);
  vec2 to = vec2(sign(a.z) * 1.4 - a.z, 2.5 - a.y);
  float l = length(to) + 0.2;
  return WARM * along * step(-0.6, a.y) * (0.35 + 0.65 * abs(n.y)) * 0.5 / l * exp(-l * 0.12);
}
/** A coach's side: its windows, some with the blind down, some dark, someone awake in one or two. */
vec3 coach(vec3 a, vec3 n, out vec3 paint) {
  float x = a.x - headway() - TENDER, k = floor(x / COACH), c = x - (k + 0.5) * COACH;
  paint = vec3(0.012, 0.02, 0.045);
  // A cream line over the windows and one below them, and snow on the roof.
  float line = smoothstep(0.03, 0.015, abs(a.y - 1.95)) + smoothstep(0.03, 0.015, abs(a.y - 3.2));
  paint = mix(paint, vec3(0.5, 0.36, 0.16), line);
  paint = mix(paint, vec3(0.62, 0.68, 0.76), smoothstep(0.55, 0.8, n.y + 0.2 * (noise(a.xz * 2.0) - 0.5)));
  if (abs(a.z) < 1.2 || abs(c) > 10.7) return vec3(0.0);
  float bay = 1.94, i = floor(c / bay), w = c - (i + 0.5) * bay, h = hash2(vec2(i + 11.0 * k, a.z > 0.0 ? 5.0 : 2.0));
  float pane = smoothstep(0.02, -0.02, box(vec2(w, a.y - 2.6), vec2(0.62, 0.40)) - 0.04);
  float lit = h < 0.20 ? 0.05 : mix(0.35, 1.5, fract(h * 7.0) * fract(h * 7.0));
  float blind = fract(h * 23.0) < 0.35 ? smoothstep(0.02, -0.02, 2.55 - 0.3 * fract(h * 5.0) - a.y) : 0.0;
  float curtain = smoothstep(0.42, 0.50, abs(w));
  float glow = mix(0.55 + 0.55 * smoothstep(2.1, 3.0, a.y), 0.55, blind) * mix(1.0, 0.45, curtain);
  // Someone at the glass.
  if (fract(h * 41.0) < 0.2) glow *= 1.0 - 0.9 * smoothstep(0.02, -0.02, min(length(vec2(w - 0.15, a.y - 2.68)) - 0.12, length(vec2(w - 0.15, (a.y - 2.2) * 0.7)) - 0.2));
  return mix(WARM, vec3(1.0, 0.70, 0.36), 0.35 * fract(h * 13.0)) * glow * lit * pane * 2.7;
}

/** Snowflakes near the lens and far, out of focus the nearer they are. */
float flakes(vec3 rd, float far) {
  float sum = 0.0, depth = 3.0;
  for (int i = 0; i < 9; i++) {
    if (depth > far) break;
    vec2 x = rd.xy / rd.z * depth + vec2(uTime * 0.5 + float(i) * 13.0, uTime * 0.9) + 0.12 * depth * vec2(noise(vec2(uTime * 0.2, float(i))), 0.0);
    float cell = 0.55 + 0.05 * depth;
    vec2 c = floor(x / cell), o = (c + 0.2 + 0.6 * vec2(hash2(c + float(i) * 7.0), hash2(c + float(i) * 7.0 + 50.0))) * cell;
    float h = hash2(c + float(i) * 3.0 + 90.0), size = 0.010 + 0.010 * h + 0.0009 * depth + 0.010 * max(1.0 - depth / 9.0, 0.0);
    float r = length((x - o) * vec2(1.0, 0.85));
    sum += step(0.45, h) * smoothstep(size, size * 0.35, r) * (0.35 + h) * min(1.0, 0.0002 / (size * size));
    depth *= 1.55;
  }
  return sum;
}

vec3 scene(vec2 p, vec2 uv) {
  vec2 o = 2.0 * even(0) - 1.0;
  p = (2.0 * (gl_FragCoord.xy + 0.8 * sign(o) * (1.0 - sqrt(1.0 - abs(o)))) - uRes) / uRes.y;
  float zoom = mix(1.42, 1.36, uPoster) * 1.6;
  vec2 shift = mix(vec2(-0.20, 0.05), vec2(0.02, -0.14), uPoster), at = mix(vec2(0.62, 0.66), vec2(0.20, 0.66), uPoster);
  vec3 ro = mix(vec3(0.0, -7.0, 0.0), vec3(-6.0, -13.0, -20.0), uPoster), rd = normalize(vec3(p + shift, zoom));
  moon = normalize(vec3(at + shift, zoom));

  // One walk: along the ray until it meets something, four looks around for the way that faces, then toward the moon.
  vec3 q, n = vec3(0.0), from;
  float t = 2.0, s = 0.0, e = 0.0;
  int id = 0, looks = 0;
  bool moonlit = false;
  for (int i = 0; i < 330; i++) {
    vec3 k = vec3(((looks + 3) >> 1) & 1, (looks >> 1) & 1, looks & 1) * 2.0 - 1.0;
    float d = map(id == 0 ? ro + rd * t : looks < 4 ? q + k * e : from + moon * s);
    if (id == 0) {
      if (d < 0.00035 * t + 0.001) { id = what; q = ro + rd * t; e = 0.0005 * t + 0.003; }
      else t += d * 0.9;
      if (t > 520.0) break;
    } else if (looks < 4) {
      n += k * d;
      if (++looks == 4) {
        n = normalize(n);
        from = q + n * (0.03 + 0.0006 * t);
        if (dot(n, moon) <= 0.0) break;
      }
    } else {
      if (d < 0.001) break;
      s += d * 0.9;
      if (s > 140.0) { moonlit = true; break; }
    }
  }
  vec3 c = vec3(0.0);
  float reach = 6000.0;
  if (id > 0) {
    reach = t;
    vec3 a = arc(q), paint = vec3(0.62, 0.68, 0.76), glows = vec3(0.0);
    float rough = 0.0, sees = 0.55 + 0.45 * n.y;
    if (id == 1) paint *= 0.85 + 0.15 * noise(q.xz * 3.0);
    if (id == 2) { paint = mix(vec3(0.010, 0.018, 0.020), vec3(0.60, 0.67, 0.75), 0.9 * smoothstep(0.28, 0.75, n.y + 0.5 * (noise(q * 2.1) - 0.5))); sees *= 0.62; }
    if (id == 3) {
      // Courses of stone, each block its own gray, with snow on whatever faces up.
      float along = abs(n.z * cos(a.x / BEND) - n.x * sin(a.x / BEND)) > 0.7 ? a.z : a.x, row = floor(a.y / 0.62);
      vec2 b = vec2(along / 1.3 + 0.5 * mod(row, 2.0), a.y / 0.62), f = abs(fract(b) - 0.5);
      paint = vec3(0.145, 0.16, 0.19) * (0.65 + 0.6 * hash2(floor(b) + 3.0)) * (0.7 + 0.5 * noise(q * 0.7)) * mix(0.45, 1.0, smoothstep(0.5, 0.44, max(f.x, f.y)));
      paint = mix(paint, vec3(0.62, 0.68, 0.76), smoothstep(0.45, 0.75, n.y));
      paint = mix(paint, vec3(0.45, 0.5, 0.58), 0.35 * smoothstep(0.62, 0.8, noise(q * vec3(1.6, 1.1, 1.6))));
    }
    if (id == 4) { paint = vec3(0.03, 0.035, 0.045); rough = 30.0; }
    if (id == 5) { glows = coach(a, n, paint); rough = 60.0; }
    if (id == 6) { paint = mix(vec3(0.012, 0.013, 0.017), vec3(0.6, 0.66, 0.74), 0.8 * smoothstep(0.80, 0.95, n.y) * smoothstep(3.3, 4.0, a.y)); rough = 30.0; }
    if (id == 7) glows = vec3(1.0, 0.80, 0.50) * 30.0;
    c = glows + paint * (vec3(0.020, 0.037, 0.074) * sees + beside(a, n));
    if (id > 3 && id < 7) c += vec3(0.10, 0.17, 0.30) * pow(1.0 - max(dot(n, -rd), 0.0), 3.0) * (0.5 + 0.5 * n.y);
    if (moonlit) c += MOON * 0.90 * (paint * max(dot(n, moon), 0.0) + (rough > 0.0 ? pow(max(dot(n, normalize(moon - rd)), 0.0), rough) * rough * 0.05 : 0.0));
  } else c = mountains(ro, rd);

  // Mist lies in the valley, uneven at the top, and the moon lights it.
  float off = acos(clamp(dot(rd, moon), 0.0, 1.0));
  for (int i = 0; i < 2; i++) {
    float deep = min(reach, 1500.0), s = deep * (float(i) + even(1)[i]) * 0.5;
    vec3 q = ro + rd * s;
    float top = -40.0 + 16.0 * (fbm(vec3(q.x, q.y * 2.0, q.z) * 0.016 + vec3(uTime * 0.012, 0.0, 0.0), 5) - 0.4);
    float thick = 0.030 * exp(-max(q.y - top, 0.0) / 6.0) * exp(-s / 900.0) * smoothstep(20.0, 130.0, s) + 0.00035;
    float hides = 1.0 - exp(-thick * deep * 0.5);
    vec3 a = arc(q);
    vec3 light = vec3(0.030, 0.058, 0.108) + MOON * (0.17 * exp(-off * 2.2)) * smoothstep(-70.0, -20.0, q.y);
    c = mix(c, light, hides);
  }

  // The steam, between the inside and the outside of the bend.
  vec2 v = ro.xz - HUB;
  float A = dot(rd.xz, rd.xz), B = dot(v, rd.xz), C0 = dot(v, v), inner = BEND - 9.0, outer = BEND + 22.0;
  float t0 = (-B + sqrt(max(B * B - A * (C0 - inner * inner), 0.0))) / A, t1 = min((-B + sqrt(B * B - A * (C0 - outer * outer))) / A, reach);
  float clear = 1.0;
  vec3 sum = vec3(0.0);
  if (ro.y + rd.y * t1 > 2.0 && t1 > t0) {
    const int N = 24;
    vec2 at = even(2);
    float dt = (t1 - t0) / float(N);
    for (int i = 0; i < N; i++) {
      float s = t0 + (float(i) + fract(at.x + float(i) * 0.618034)) * dt;
      vec3 q = ro + rd * s, a = arc(q);
      float thick = steam(a, 5);
      if (thick < 0.003) continue;
      float above = 0.0;
      for (int j = 0; j < 2; j++) { vec3 x = q + moon * (j == 0 ? 1.6 : 4.2); above += steam(arc(x), 3) * (j == 0 ? 1.0 : 1.7); }
      vec3 light = MOON * (0.16 + 0.75 * exp(-off * 3.5)) * exp(-above * 1.1) + vec3(0.03, 0.05, 0.09);
      float x = a.x - headway();
      light += WARM * (0.75 * exp(-max(a.y - 4.0, 0.0) * 0.42) * smoothstep(0.0, 26.0, x) * smoothstep(TENDER + COACH * float(COACHES) + 6.0, TENDER + COACH * float(COACHES) - 8.0, x) + 1.6 * exp(-length(vec2(x - 12.0, a.y - 4.0)) * 0.42));
      float hides = 1.0 - exp(-thick * dt * 0.42);
      sum += clear * hides * light;
      clear *= 1.0 - hides;
    }
  }
  c = c * clear + sum;

  // The headlamp's beam in the falling snow.
  float place = headway() / BEND;
  vec3 lamp = vec3(HUB.x + BEND * cos(place), 3.62, HUB.y + BEND * sin(place)), ahead = normalize(vec3(sin(place), -0.035, -cos(place)));
  float middle = dot(lamp + ahead * 9.0 - ro, rd);
  for (int i = 0; i < 6; i++) {
    float s = middle + (float(i) + fract(even(1).x + float(i) * 0.618034) - 3.0) * 7.0;
    if (s > reach || s < 1.0) continue;
    vec3 to = ro + rd * s - lamp;
    float l = length(to), cone = dot(to / l, ahead);
    c += vec3(1.0, 0.78, 0.48) * 7.0 * smoothstep(0.955, 0.995, cone) / (l * l * 0.05 + l * 0.35 + 1.5) * 0.17 * exp(-l / 60.0);
  }
  vec3 to = lamp - ro;
  float b = dot(to, rd), h = length(to - rd * b);
  // Its glare: the lamp itself where it is in sight, and a wide bloom in the lens over all.
  c += vec3(1.0, 0.72, 0.40) * ((b < reach + 2.0 ? 0.14 / (h * h + 0.10) : 0.0) * smoothstep(9.0, 0.0, h) + 0.026 / (h + 0.25));

  c += flakes(rd, reach) * (vec3(0.10, 0.14, 0.20) + MOON * 0.35 * exp(-off * 2.5));
  return c * 1.75;
}
