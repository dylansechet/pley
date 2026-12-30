// Tidal Memory: a round pool the tide left in rippled sand at dusk, still holding the morning's sky.
// Variant 1, Low Harbor's picture: the same pool from the beach, the four of them standing beyond it.

const float POOL = 0.62;
const float LEVEL = -0.036;
// Loops that count to a uniform are kept as loops, which compiles far faster than one long shader.
#define KEPT int(min(uTime, 0.0))

// A few stones and shells, each on its own square of sand: how high one stands, and which.
vec2 stone(vec2 x) {
  vec2 i = floor(x * 7.0);
  float id = hash2(i + 5.0);
  if (id > 0.13 || length(x) < POOL + 0.10 || abs(abs(x.y) - 1.01) < 0.14) return vec2(0.0, id);
  vec2 o = fract(x * 7.0) - 0.5 - 0.5 * (vec2(hash2(i + 21.0), hash2(i + 33.0)) - 0.5);
  float a = id * 90.0, r = 0.05 + 0.10 * hash2(i + 77.0);
  o = mat2(cos(a), sin(a), -sin(a), cos(a)) * o;
  return vec2(0.55 * sqrt(max(r * r - dot(o * vec2(1.0, 1.5), o * vec2(1.0, 1.5)), 0.0)) / 7.0, id);
}
// Where a ripple forks in two, as wind and water make them.
float fork(vec2 x, vec2 at, float way) { x -= at; return way * atan(x.y, x.x); }
// The sand: ripples the current drew round the pool, on a slow swell, dipping into the bowl.
float sand(vec2 x) {
  float r = length(x);
  float away = smoothstep(POOL, POOL + 0.7, r);
  vec2 w = x + 0.26 * away * (vec2(noise(x * 1.25 + 3.0), noise(x * 1.25 + 17.0)) - 0.5) + 0.050 * (vec2(noise(x * 4.3 + 8.0), noise(x * 4.3 + 27.0)) - 0.5);
  float flow = w.y * (1.0 - 0.93 * POOL * POOL / max(dot(w, w), 0.12)) + 0.05 * w.x;
  float s = flow * 74.0 + 3.0 * noise(x * 3.1 + 5.0);
  s += fork(w, vec2(-0.86, 0.50), 1.0) + fork(w, vec2(0.72, 0.66), -1.0) + fork(w, vec2(-0.40, -0.86), -1.0) + fork(w, vec2(-0.55, 0.80), -1.0);
  s += fork(w, vec2(0.90, -0.44), 1.0) + fork(w, vec2(0.12, 0.92), 1.0) + fork(w, vec2(-0.98, -0.30), -1.0) + fork(w, vec2(0.48, -0.90), 1.0) + fork(w, vec2(-0.76, -0.60), 1.0);
  // Long backs and short faces, their crests worn uneven.
  float ripple = 0.5 + 0.5 * sin(s + 0.55 * sin(s + 0.6));
  ripple = mix(ripple, pow(ripple, 1.6), 0.6) * (0.72 + 0.56 * noise(vec2(flow * 12.0, w.x * 5.0))) + 0.10 * noise(vec2(s * 0.9, flow * 9.0 + w.x * 22.0));
  float amp = 0.0098 * (0.35 + 0.95 * smoothstep(0.22, 0.72, noise(x * 1.7 + 40.0))) * mix(0.25, 1.0, smoothstep(POOL - 0.1, POOL + 0.16, r));
  float bowl = -0.17 * smoothstep(POOL + 0.10, POOL - 0.26, r);
  float grain = 0.0006 * noise(x * 60.0) + 0.0003 * noise(x * 140.0);
  return ripple * amp + grain + stone(x).x + 0.05 * (fbm(x * 0.9 + 9.0, 3) - 0.45) * away + bowl + 0.004 * noise(x * 9.0) * smoothstep(0.35, 0.0, abs(r - POOL));
}

// The sky in the pool: an early sun behind thin cloud, not the dusk above.
vec3 morning(vec2 x) {
  float g = clamp(0.5 + 0.62 * dot(x, normalize(vec2(-0.35, 1.0))) / POOL * 0.8, 0.0, 1.0);
  vec3 c = mix(srgb(0xffb27a), srgb(0xff7e6b), smoothstep(0.0, 0.45, g));
  c = mix(c, srgb(0xc95a86), smoothstep(0.4, 0.8, g));
  c = mix(c, srgb(0x5b4a93), smoothstep(0.72, 1.05, g));
  float cloud = fbm(vec2(x.x * 1.6 + x.y * 0.5, x.y * 5.2 - x.x * 0.8) + vec2(uTime * 0.02, 4.0), 5);
  c = mix(c, srgb(0xffcfa6), smoothstep(0.47, 0.82, cloud) * 0.62);
  float d = length(x - vec2(0.13, -0.16));
  c += srgb(0xffd9a0) * (1.9 * smoothstep(0.083, 0.078, d) + 0.35 * exp(-d * 7.0));
  return c;
}

float limb(vec2 p, vec2 a, vec2 b, float ra, float rb) { vec2 q = p - a, d = b - a; float h = clamp(dot(q, d) / dot(d, d), 0.0, 1.0); return length(q - d * h) - mix(ra, rb, h); }
float oval(vec2 p, vec2 at, vec2 r) { return (length((p - at) / r) - 1.0) * min(r.x, r.y); }
// A leg down to its shoe: hip, knee, ankle, and where the toe points.
float leg(vec2 p, vec2 hip, vec2 knee, vec2 heel, float toe, float wide) {
  float d = smin(limb(p, hip, knee, 0.056 * wide, 0.038 * wide), limb(p, knee, heel, 0.038 * wide, 0.027 * wide), 0.02);
  return min(d, limb(p, heel - vec2(0.0, 0.022), heel + vec2(toe, -0.030), 0.019, 0.013));
}
float arm(vec2 p, vec2 shoulder, vec2 elbow, vec2 hand, float wide) {
  return smin(limb(p, shoulder, elbow, 0.034 * wide, 0.028 * wide), limb(p, elbow, hand, 0.028 * wide, 0.021 * wide), 0.012);
}
// The four of them, each about one unit tall.
float tall(vec2 p) {
  // In a long coat left open, a wool hat, hands in the pockets.
  float d = limb(p, vec2(0.004, 0.60), vec2(0.0, 0.765), 0.076, 0.086);
  d = smin(d, limb(p, vec2(-0.082, 0.806), vec2(0.080, 0.800), 0.030, 0.030), 0.05);
  d = smin(d, limb(p, vec2(0.0, 0.81), vec2(0.004, 0.872), 0.034, 0.028), 0.03);
  float skirt = max(abs(p.x - 0.004 - 0.02 * (0.6 - p.y)) - mix(0.112, 0.072, smoothstep(0.29, 0.62, p.y)), abs(p.y - 0.455) - 0.17);
  d = min(d, max(skirt, -max(abs(p.x - 0.012) - 0.030 * smoothstep(0.46, 0.27, p.y), p.y - 0.50)));
  d = min(d, min(leg(p, vec2(-0.040, 0.42), vec2(-0.050, 0.24), vec2(-0.058, 0.040), -0.030, 0.92), leg(p, vec2(0.044, 0.42), vec2(0.062, 0.24), vec2(0.058, 0.040), 0.036, 0.92)));
  d = smin(d, arm(p, vec2(-0.094, 0.792), vec2(-0.146, 0.630), vec2(-0.092, 0.520), 1.10), 0.014);
  d = smin(d, arm(p, vec2(0.092, 0.788), vec2(0.142, 0.626), vec2(0.094, 0.516), 1.10), 0.014);
  d = min(d, smin(oval(p, vec2(0.006, 0.920), vec2(0.043, 0.058)), limb(p, vec2(0.006, 0.90), vec2(0.007, 0.875), 0.034, 0.026), 0.02));
  return smin(d, max(oval(p, vec2(0.006, 0.950), vec2(0.052, 0.056)), 0.932 - p.y), 0.006);
}
float folded(vec2 p) {
  // Arms folded, long loose hair, wide trousers, the weight on one hip.
  float d = limb(p, vec2(0.016, 0.545), vec2(0.004, 0.640), 0.086, 0.066);
  d = smin(d, limb(p, vec2(0.004, 0.640), vec2(0.0, 0.750), 0.066, 0.078), 0.04);
  d = smin(d, limb(p, vec2(-0.066, 0.802), vec2(0.070, 0.792), 0.027, 0.027), 0.04);
  d = smin(d, smin(limb(p, vec2(-0.090, 0.788), vec2(-0.124, 0.672), 0.031, 0.030), limb(p, vec2(-0.124, 0.672), vec2(0.060, 0.690), 0.030, 0.030), 0.02), 0.02);
  d = smin(d, smin(limb(p, vec2(0.092, 0.780), vec2(0.122, 0.660), 0.031, 0.030), limb(p, vec2(0.122, 0.660), vec2(-0.060, 0.690), 0.030, 0.030), 0.02), 0.02);
  // Trousers falling straight from the hip.
  float l = limb(p, vec2(-0.022, 0.50), vec2(-0.052, 0.055), 0.062, 0.050), r = limb(p, vec2(0.058, 0.50), vec2(0.086, 0.055), 0.060, 0.050);
  d = smin(d, min(max(l, 0.030 - p.y), max(r, 0.030 - p.y)), 0.02);
  d = min(d, min(limb(p, vec2(-0.055, 0.020), vec2(-0.085, 0.013), 0.018, 0.013), limb(p, vec2(0.090, 0.020), vec2(0.122, 0.013), 0.018, 0.013)));
  d = smin(d, limb(p, vec2(0.0, 0.80), vec2(-0.004, 0.88), 0.026, 0.024), 0.02);
  d = min(d, oval(p, vec2(-0.006, 0.930), vec2(0.042, 0.056)));
  // Hair past the shoulders, lifted a little by the wind.
  float blow = 0.010 * sin(uTime * 1.3 + p.y * 20.0);
  d = smin(d, oval(p, vec2(-0.002, 0.944), vec2(0.056, 0.058)), 0.012);
  return smin(d, min(limb(p, vec2(0.040, 0.920), vec2(0.074 + blow, 0.735), 0.026, 0.016), limb(p, vec2(-0.044, 0.920), vec2(-0.040 + blow, 0.745), 0.022, 0.018)), 0.02);
}
float player(vec2 p) {
  // A guitar in its bag on the back, one thumb under the strap, one knee loose.
  float d = limb(p, vec2(-0.010, 0.520), vec2(0.0, 0.62), 0.074, 0.074);
  d = smin(d, limb(p, vec2(0.0, 0.62), vec2(0.0, 0.755), 0.074, 0.084), 0.04);
  d = smin(d, limb(p, vec2(-0.080, 0.798), vec2(0.078, 0.804), 0.030, 0.030), 0.05);
  d = smin(d, limb(p, vec2(0.0, 0.81), vec2(-0.002, 0.88), 0.034, 0.030), 0.03);
  d = smin(d, leg(p, vec2(-0.044, 0.50), vec2(-0.050, 0.265), vec2(-0.046, 0.040), -0.034, 1.0), 0.02);
  d = smin(d, leg(p, vec2(0.036, 0.50), vec2(0.078, 0.280), vec2(0.084, 0.045), 0.044, 1.0), 0.02);
  d = smin(d, smin(limb(p, vec2(0.094, 0.788), vec2(0.128, 0.648), 0.033, 0.028), limb(p, vec2(0.128, 0.648), vec2(0.052, 0.732), 0.027, 0.022), 0.012), 0.012);
  d = smin(d, arm(p, vec2(-0.094, 0.780), vec2(-0.120, 0.630), vec2(-0.112, 0.485), 1.0), 0.014);
  d = min(d, smin(oval(p, vec2(-0.004, 0.930), vec2(0.044, 0.058)), oval(p, vec2(-0.004, 0.950), vec2(0.052, 0.050)), 0.01));
  // The bag: a body at the hip, the neck rising past the ear.
  vec2 a = vec2(0.040, 0.48), b = vec2(-0.108, 1.055), u = normalize(b - a);
  float bag = smin(limb(p, a, a + u * 0.14, 0.088, 0.066), limb(p, a + u * 0.18, a + u * 0.28, 0.070, 0.044), 0.03);
  bag = min(bag, limb(p, a + u * 0.24, b, 0.040, 0.030));
  return min(d, bag);
}
float crouched(vec2 p) {
  // Down on the heels at the water's edge, side on to us, one hand out over it. The head is at 0.62.
  float d = limb(p, vec2(0.085, 0.215), vec2(0.045, 0.36), 0.086, 0.080);
  d = smin(d, limb(p, vec2(0.045, 0.36), vec2(-0.028, 0.478), 0.082, 0.058), 0.05);
  d = smin(d, limb(p, vec2(-0.028, 0.478), vec2(-0.062, 0.545), 0.034, 0.028), 0.03);
  d = smin(d, limb(p, vec2(0.090, 0.180), vec2(-0.095, 0.262), 0.066, 0.044), 0.03);
  d = smin(d, limb(p, vec2(-0.095, 0.262), vec2(-0.028, 0.055), 0.042, 0.028), 0.02);
  d = smin(d, limb(p, vec2(-0.020, 0.030), vec2(-0.110, 0.015), 0.024, 0.014), 0.02);
  d = smin(d, smin(limb(p, vec2(-0.020, 0.450), vec2(-0.112, 0.345), 0.036, 0.029), limb(p, vec2(-0.112, 0.345), vec2(-0.240, 0.262), 0.027, 0.018), 0.012), 0.02);
  d = min(d, limb(p, vec2(-0.240, 0.262), vec2(-0.275, 0.232), 0.017, 0.008));
  vec2 h = p - vec2(-0.082, 0.590);
  h = mat2(0.940, 0.342, -0.342, 0.940) * h;
  float head = smin(oval(h, vec2(0.0), vec2(0.045, 0.054)), limb(h, vec2(-0.016, -0.030), vec2(-0.034, -0.044), 0.020, 0.011), 0.015);
  head = min(head, limb(h, vec2(-0.040, 0.004), vec2(-0.054, -0.010), 0.006, 0.006));
  // A mop of curls.
  float curls = oval(h, vec2(0.014, 0.020), vec2(0.056, 0.056)) - 0.010 * noise(h * 70.0);
  return min(d, min(smin(head, curls, 0.01), length(p - vec2(0.112, 0.20)) - 0.075));
}
// All of them on one upright plane, beyond the pool; x grows to the left of the picture.
const float BANK = 1.75;
float four(vec2 x) {
  float d = folded((x - vec2(0.500, 0.010)) / 0.520) * 0.520;
  d = min(d, tall((x - vec2(0.235, 0.010)) / 0.590) * 0.590);
  d = min(d, player((x - vec2(-0.105, 0.010)) / 0.560) * 0.560);
  return min(d, crouched((x - vec2(-0.445, 0.010)) * vec2(-1.0, 1.0) / 0.575) * 0.575);
}
vec3 dusk(vec3 rd) {
  float y = max(rd.y, 0.0);
  vec3 c = mix(srgb(0xd98a8e) * 0.62, srgb(0x6f6a9c) * 0.50, smoothstep(0.0, 0.10, y));
  c = mix(c, srgb(0x2b3a6b) * 0.42, smoothstep(0.08, 0.42, y));
  return c + srgb(0xffb0a0) * 0.10 * smoothstep(0.45, 0.75, fbm(vec2(rd.x * 2.0, rd.y * 14.0) + 2.0, 5)) * smoothstep(0.40, 0.05, y);
}
vec3 scene(vec2 p, vec2 uv) {
  bool band = uV > 0.5;
  vec3 ro = vec3(0.0, 6.0, -1.5), rd = ray(p, ro, vec3(0.0, 0.0, 0.0), 3.35);
  if (band) {
    ro = vec3(0.0, 0.62, -3.0);
    rd = ray(p, ro, vec3(0.0, 0.44, 1.0), 1.95);
    vec3 x = ro + rd * ((BANK - ro.z) / rd.z);
    // Dark against the dusk, a little of the pool's light on their legs.
    const float e = 0.002;
    vec3 near = vec3(1.0);
    if (abs(x.x) < 0.8 && x.y < 0.7) for (int i = 0; i < 3 + KEPT; i++) near[i] = four(x.xy + e * vec2(i == 1, i == 2));
    float d = near.x;
    if (d < 0.0) {
      vec2 up = (near.yz - d) / e;
      vec3 n = normalize(vec3(up * smoothstep(-0.009, 0.0, d) * 1.5, 0.6));
      // The last of the sun along one side of them, the pool's light from below.
      vec3 lit = srgb(0xffb8a0) * 0.42 * pow(max(dot(n, normalize(vec3(0.90, 0.30, 0.0))), 0.0), 2.0) + srgb(0xff9a80) * 0.17 * max(dot(n, normalize(vec3(-0.1, -0.75, 0.30))), 0.0) * smoothstep(0.50, 0.0, x.y);
      return (srgb(0x12142c) * 0.40 + lit * 0.42) * 1.25;
    }
    if (rd.y > -0.022) return dusk(rd) * 1.25;
  }
  // Down to the sand: a few even steps, then a closer look.
  int steps = band ? 110 : 30;
  float t = (0.09 - ro.y) / rd.y, dt = 0.34 / float(steps) / -rd.y;
  float a = t, b = -1.0;
  for (int i = 0; i < steps + 6 + KEPT; i++) {
    vec3 q = ro + rd * t;
    bool in_ = q.y < sand(q.xz);
    if (b < 0.0) { if (in_ || i >= steps) { b = t; a = t - dt; t = 0.5 * (a + b); } else t += dt; }
    else { if (in_) b = t; else a = t; if (b - a < dt * 0.02) break; t = 0.5 * (a + b); }
  }
  vec3 q = ro + rd * b;
  vec2 e = vec2(0.0022, 0.0);
  vec3 n = vec3(0.0, 2.0 * e.x, 0.0);
  for (int i = 0; i < 4 + KEPT; i++) { vec2 way = (i < 2 ? e.xy : e.yx) * (i % 2 == 0 ? 1.0 : -1.0); n.xz -= sign(way) * sand(q.xz + way); }
  n = normalize(n);
  vec2 g = q.xz * 420.0;
  n = normalize(n + 0.09 * vec3(noise(g) - 0.5, 0.0, noise(g + 31.0) - 0.5));

  // The last light, low from the left, and the blue of the sky.
  vec3 sun = normalize(vec3(-0.86, 0.36, 0.42) + 0.05 * randSphere());
  float lit = 1.0;
  float st = 0.003 + 0.004 * rand();
  for (int i = 0; i < 22 + KEPT; i++) { vec3 s = q + sun * st; if (s.y < sand(s.xz)) { lit = 0.0; break; } st += 0.0035 + 0.0012 * float(i); }
  if (band && q.z < BANK) lit *= smoothstep(-0.004, 0.010, four((q + sun * ((BANK - q.z) / sun.z)).xy));
  if (band) for (int i = 0; i < 4; i++) { vec2 o = (q.xz - vec2(i == 0 ? 0.500 : i == 1 ? 0.235 : i == 2 ? -0.105 : -0.445, BANK)) * vec2(9.0, 16.0); lit *= 1.0 - 0.75 * exp(-dot(o, o)); }
  float wet = smoothstep(0.085, 0.012, q.y - LEVEL) * smoothstep(POOL + 0.26, POOL, length(q.xz));
  vec3 grain = mix(srgb(0x5c6b88), srgb(0x93a0b6), 0.5 * noise(q.xz * 160.0) + 0.5 * fbm(q.xz * 3.0, 4));
  vec2 peb = stone(q.xz);
  if (peb.x > 0.0005) grain = mix(srgb(0x2c3346), srgb(0xd9d2cf), step(0.07, peb.y)) * (0.8 + 0.4 * noise(q.xz * 120.0));
  grain = mix(grain, grain * vec3(0.30, 0.34, 0.44), wet);
  vec3 c = grain * (srgb(0xffcdbb) * 1.15 * lit * max(dot(n, sun), 0.0) + srgb(0x3f5c9c) * 0.44 * (0.55 + 0.45 * n.y));
  // The pool's own glow on its banks.
  float r = length(q.xz);
  c += grain * srgb(0xff8a66) * 0.55 * smoothstep(POOL + 0.30, POOL - 0.02, r) * (0.35 + 0.65 * max(dot(n, normalize(vec3(-q.x, 0.4, -q.z))), 0.0));
  float shine = pow(max(dot(n, normalize(sun - rd)), 0.0), 60.0);
  c += srgb(0xffd8cc) * (0.03 + 0.5 * wet) * shine * lit;

  if (q.y < LEVEL) {
    vec3 s = ro + rd * ((LEVEL - ro.y) / rd.y);
    float depth = LEVEL - q.y;
    // Still water: a breath of wind, and one ring still going out.
    vec2 k = s.xz * 7.0 + uTime * 0.05;
    vec2 tilt = 0.012 * (vec2(noise(k), noise(k + 19.0)) - 0.5);
    vec2 o = s.xz - vec2(-0.17, 0.15);
    float d = length(o);
    tilt += normalize(o) * 0.035 * sin(d * 88.0 - uTime * 2.0) * exp(-pow((d - 0.13) * 15.0, 2.0));
    vec3 mirror = morning(s.xz + tilt * 1.6);
    vec3 bed = c * exp(-vec3(26.0, 17.0, 13.0) * depth);
    c = mix(bed, mirror * 1.05, smoothstep(0.0, 0.040, depth) * 0.97);
    // The water's skin where it climbs the sand.
    c += srgb(0xffd9c8) * 0.10 * smoothstep(0.010, 0.0, depth) * smoothstep(0.35, 0.75, noise(s.xz * 9.0));
  }
  if (band) c = mix(c, dusk(vec3(rd.x, 0.0, rd.z)), smoothstep(3.5, 26.0, length(q - ro)));
  return c * 1.25;
}
