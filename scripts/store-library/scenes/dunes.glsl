// Red Desert: two people on a dune's crest, their footprints and long shadows, the sun low and red.
// x runs to the right of the picture, z away from it, in meters.

vec3 sunDir() { float az = mix(0.50, 0.30, uPoster), el = mix(0.168, 0.205, uPoster); return vec3(sin(az) * cos(el), sin(el), cos(az) * cos(el)); }
/** What lights the sand: the sun, swung round to the side, so the crest parts light from shadow. */
vec3 keyDir() { float az = mix(1.02, 0.95, uPoster), el = 0.215; return vec3(sin(az) * cos(el), sin(el), cos(az) * cos(el)); }

// The great dune's crest, from our feet to its peak: where it runs, and how high it stands there.
float crestX(float z) { if (z < 0.0) return -0.172 - 0.276 * z; return 0.05 * z + (2.4 + 0.085 * z) * sin(3.3 * log(1.0 + z / 19.0) - 3.07) + 0.25 * sin(z * 0.31) + 0.022 * z * sin(z * 0.105 + 1.0); }
float crestY(float z) { float s = smoothstep(22.0, 168.0, z); return 22.0 + 50.0 * s * sqrt(s) - 40.0 * smoothstep(166.0, 300.0, z) + 0.5 * sin(z * 0.13); }
/** A dune's rise and fall over its length: a long windward slope, a sharp crest, a steep lee. */
float saw(float u) { float f = 1.0 - fract(u), s = f < 0.7 ? f / 0.7 : (1.0 - f) / 0.3; return s * s * (1.55 - 0.55 * s); }
float smax(float a, float b, float k) { return -smin(-a, -b, k); }

float height(vec2 x) {
  // The dune sea around it.
  vec2 w = x + 46.0 * vec2(noise(x * 0.0085 + 3.0), noise(x * 0.0085 + 17.0));
  vec2 v = x + 13.0 * vec2(noise(x * 0.031 + 5.0), noise(x * 0.031 + 11.0));
  float far = saw((w.x + 0.42 * w.y) / 190.0) * 46.0 * (0.12 + noise(x * 0.0058 + 31.0));
  far += saw((v.x - 0.3 * v.y) / 44.0) * 5.5 * noise(x * 0.021 + 9.0);
  // The great dune: a windward side that steepens to the peak, and the slip face behind the crest.
  float k = crestX(x.y + 0.5) - crestX(x.y - 0.5);
  float d = (x.x - crestX(x.y)) / sqrt(1.0 + k * k), H = crestY(x.y);
  float steep = mix(0.17, 0.46, smoothstep(35.0, 120.0, x.y));
  float main = d < 0.0 ? H + 0.62 * d : H * exp(-d * steep / H) + 0.8 * (noise(x * 0.09) - 0.5) * smoothstep(0.0, 9.0, d);
  float open = max(smoothstep(30.0, 130.0, abs(d)), smoothstep(170.0, 300.0, x.y));
  return smax(far * mix(0.10, 1.0, open) - 1.0, max(main, -5.0), 3.0);
}

// Where the two walk: just off the crest, on the lit side.
float pathX(float z) { return crestX(z) + 1.2 + 1.7 * smoothstep(12.0, 32.0, z) + 0.10 * sin(z * 0.8); }
vec3 WA, WB;
vec3 walker(float z, float side) { vec2 x = vec2(pathX(z) + side, z); return vec3(x.x, height(x) - 0.03, z); }

float capsule(vec3 p, vec3 a, vec3 b, float r0, float r1) { vec3 ab = b - a; float h = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0); return length(p - a - ab * h) - mix(r0, r1, h); }
float person(vec3 p, float turn, float stride) {
  p.xz = mat2(cos(turn), -sin(turn), sin(turn), cos(turn)) * p.xz;
  // Legs bent at the knee, boots.
  float d = 1e3;
  for (float s = -1.0; s < 2.0; s += 2.0) {
    float go = stride * s;
    vec3 hip = vec3(0.085 * s, 0.90, 0.02), foot = vec3(0.09 * s, 0.07 + 0.05 * max(-go, 0.0), 0.36 * go), knee = mix(hip, foot, 0.5) + vec3(0.0, 0.03, 0.07 + 0.05 * max(-go, 0.0));
    d = min(d, min(capsule(p, hip, knee, 0.088, 0.062), capsule(p, knee, foot, 0.060, 0.046)));
    d = min(d, capsule(p, foot, foot + vec3(0.0, -0.03, 0.13), 0.050, 0.042));
  }
  // A long jacket, belted, leaning into the slope.
  d = smin(d, capsule(p, vec3(0.0, 0.80, 0.0), vec3(0.0, 1.02, 0.03), 0.155, 0.120), 0.06);
  d = smin(d, capsule(p, vec3(0.0, 1.02, 0.03), vec3(0.0, 1.32, 0.10), 0.120, 0.145), 0.05);
  d = smin(d, capsule(p, vec3(-0.13, 1.37, 0.10), vec3(0.13, 1.37, 0.10), 0.068, 0.068), 0.06);
  // The pack, with a bedroll on top.
  vec3 b = abs(p - vec3(0.0, 1.22, -0.13)) - vec3(0.115, 0.190, 0.060);
  d = min(d, length(max(b, 0.0)) + min(max(b.x, max(b.y, b.z)), 0.0) - 0.030);
  d = min(d, capsule(p, vec3(-0.17, 1.47, -0.12), vec3(0.17, 1.47, -0.12), 0.062, 0.062));
  // Arms, one hand on a staff.
  d = min(d, min(capsule(p, vec3(0.18, 1.36, 0.10), vec3(0.25, 1.10, 0.04), 0.054, 0.044), capsule(p, vec3(0.25, 1.10, 0.04), vec3(0.22, 0.88, 0.10 + 0.12 * stride), 0.042, 0.032)));
  d = min(d, min(capsule(p, vec3(-0.18, 1.36, 0.10), vec3(-0.30, 1.12, 0.10), 0.054, 0.044), capsule(p, vec3(-0.30, 1.12, 0.10), vec3(-0.40, 1.14, 0.32), 0.040, 0.032)));
  if (stride > 0.0) d = min(d, capsule(p, vec3(-0.40, 1.56, 0.30), vec3(-0.44, 0.0, 0.36), 0.017, 0.014));
  // A wrapped head.
  d = smin(d, capsule(p, vec3(0.0, 1.45, 0.12), vec3(0.0, 1.55, 0.14), 0.070, 0.062), 0.05);
  d = min(d, length((p - vec3(0.0, 1.665, 0.155)) * vec3(1.12, 0.92, 1.0)) - 0.112);
  return d;
}
float walkers(vec3 q) {
  if (abs(q.z - WA.z) > 14.0 || abs(q.x - WA.x) > 9.0) return 1e3;
  return min(person(q - WA, 0.45, 1.0), person(q - WB, 0.7, -0.85));
}

/** One line of footprints: how deep the sand is pressed at x. */
float prints(vec2 x, float side, float end, float phase) {
  if (x.y > end) return 0.0;
  float d = 0.0, n = floor(x.y / 0.7 + phase);
  for (float i = -1.0; i < 2.0; i++) {
    float k = n + i, z = (k + 0.5 - phase + 0.12 * (hash1(k + side) - 0.5)) * 0.7;
    float c = pathX(z) + side + (mod(k, 2.0) - 0.5) * 0.24 + 0.08 * (hash1(k * 1.7) - 0.5);
    vec2 o = x - vec2(c, z);
    o.x -= o.y * (pathX(z + 0.3) - pathX(z - 0.3)) / 0.6;
    // A boot's sole, deeper at the toe, its edges slumped in; the heel's scuff trails behind it.
    o.x += (mod(k, 2.0) - 0.5) * 0.25 * o.y + 0.018 * (noise(x * 34.0) - 0.5);
    float r = length(vec2(o.x / (0.054 + 0.10 * abs(o.y + 0.02) * step(-0.02, o.y) - 0.10 * max(o.y - 0.08, 0.0)), o.y / 0.165));
    float deep = smoothstep(1.35, 0.55, r) * (0.75 + 1.9 * o.y);
    float rim = exp(-pow((r - 1.55) / 0.28, 2.0)) * (0.16 + 0.5 * max(o.y, 0.0));
    float scuff = 0.22 * exp(-pow(o.x / 0.035, 2.0)) * smoothstep(-0.52, -0.16, o.y) * smoothstep(-0.02, -0.16, o.y);
    d += (0.75 + 0.4 * hash1(k + 9.0)) * (deep - rim + scuff);
  }
  return d;
}
/** The sand's fine shape: wind ripples, which part and join, and the trail. */
float fine(vec2 x, float t) {
  float v = 0.05 * (noise(x * 0.9) - 0.5), fade = 1.0 - smoothstep(50.0, 160.0, t);
  if (fade > 0.0) {
    vec2 y = mat2(0.90, 0.44, -0.44, 0.90) * x;
    float warp = 1.3 * fbm(TURN * y * vec2(0.42, 0.22), 3) + 0.05 * noise(y * vec2(5.0, 2.0));
    float a = 6.2831853 * (y.x + warp) / 0.21, b = 6.2831853 * (y.x * 1.03 + 0.055 * y.y + warp) / 0.21;
    float m = smoothstep(0.42, 0.58, noise(TURN * x * 0.55 + 40.0));
    float s = mix(sin(a + 0.6 * sin(a)), sin(b + 0.6 * sin(b)), m);
    v += 0.0105 * s * fade * (0.25 + 1.1 * noise(x * 0.21 + 20.0));
  }
  if (t < 90.0) v -= 0.06 * (prints(x, 0.65, WA.z, 0.0) + prints(x, 0.0, WB.z, 0.4));
  return v;
}

float map(vec3 q) { return min(0.6 * (q.y - height(q.xz)), walkers(q)); }
float shadow(vec3 q, vec3 l) {
  // The lit side is spared the shadow of dunes far off, which would swallow it.
  float t = 0.05, far = q.x > crestX(q.z) ? 34.0 : 600.0;
  for (int i = 0; i < 120; i++) {
    vec3 s = q + l * t;
    float h = map(s);
    if (h < 0.002) return 0.0;
    t += max(h, 0.018 * t + 0.015);
    if (s.y > 78.0 || t > far) return 1.0;
  }
  return 0.0;
}

vec3 ahead;  // Where the camera looks.
vec3 sky(vec3 rd, bool disc) {
  vec3 l = sunDir();
  float y = max(rd.y, 0.0), mu = max(dot(rd, l), 0.0);
  float side = smoothstep(-0.2, 0.95, dot(normalize(rd.xz), normalize(l.xz)));
  vec3 c = mix(mix(srgb(0xa85560), srgb(0xec8a50), side * side), srgb(0xa83c3c), smoothstep(0.0, 0.26, y));
  c = mix(c, srgb(0x431a30), smoothstep(0.14, 0.75, y)) * 0.62;
  // Thin high cloud, combed by the wind.
  vec2 q = rd.xz / (y + 0.16);
  float ci = fbm(vec2(q.x * 0.55 - q.y * 0.5, q.y * 2.1 + q.x * 0.7) * 1.1 + vec2(uTime * 0.004, 0.0) + 2.0, 6);
  c += srgb(0xff9468) * 0.5 * smoothstep(0.42, 0.85, ci) * smoothstep(0.05, 0.3, y) * (0.3 + mu * mu);
  c += srgb(0xff7430) * (0.5 * pow(mu, 7.0) + 0.8 * pow(mu, 48.0)) + srgb(0xffb060) * 1.2 * pow(mu, 420.0);
  if (disc) { float a = length(rd / dot(rd, ahead) - l / dot(l, ahead)); c += mix(srgb(0xffa040), srgb(0xffd890), smoothstep(0.046, 0.0, a)) * 5.0 * smoothstep(0.046, 0.0435, a) * (1.0 - 0.35 * smoothstep(0.4, 0.7, ci)); }
  return c;
}

/** Sand blown off the crest, lit from behind: fine streamers, and a plume from the summit. */
float spindrift(vec3 q) {
  float k = crestX(q.z) - q.x, peak = smoothstep(120.0, 160.0, q.z) * smoothstep(190.0, 172.0, q.z);
  if (k < -0.6 || k > 60.0) return 0.0;
  float over = q.y - crestY(q.z) + mix(0.20, 0.05, peak) * k;
  float gust = smoothstep(0.35, 0.75, noise(vec2(q.z * 0.05, uTime * 0.05 + 3.0))) * smoothstep(45.0, 90.0, q.z);
  vec3 w = vec3(k * 0.13 - uTime * 0.9, over * 1.1, q.z * 0.55 - 0.12 * k);
  float wisps = smoothstep(0.38, 0.85, 0.65 * noise(w) + 0.35 * noise(w * vec3(2.3, 2.9, 3.1) + 7.0));
  float thick = 0.30 + mix(0.05, 0.13, peak) * max(k, 0.0);
  return (gust * 0.75 + 0.8 * peak * smoothstep(1.0, 12.0, k)) * wisps * exp(-pow(over / thick, 2.0)) * smoothstep(-0.5, 0.8, k) * exp(-max(k, 0.0) * mix(0.20, 0.055, peak)) * 1.3;
}

vec3 shot(vec2 p) {
  WA = walker(38.5, 0.65); WB = walker(30.0, 0.0);
  vec3 L = sunDir(), K = keyDir();
  vec3 ro = vec3(1.6, 0.0, 0.0);
  ro.y = crestY(0.0) + 3.3;
  vec3 to = mix(vec3(1.0, ro.y + 3.4, 40.0), vec3(4.0, ro.y + 7.4, 40.0), uPoster);
  ahead = normalize(to - ro);
  vec3 rd = ray(vec2(-p.x, p.y), ro, to, mix(0.95, 1.1, uPoster));
  // A lens focused on the two of them.
  vec2 a = rand2();
  vec3 at = ro + rd * 34.0;
  ro += 0.022 * sqrt(a.x) * vec3(cos(6.2831853 * a.y), sin(6.2831853 * a.y), 0.0);
  rd = normalize(at - ro);
  float t = 0.3;
  bool hit = true;
  for (int i = 0; i < 260; i++) {
    vec3 q = ro + rd * t;
    float h = map(q);
    if (h < 0.0003 * t) break;
    t += max(h, 0.0011 * t);
    if (t > 2600.0 || (rd.y > 0.0 && q.y > 90.0)) { hit = false; break; }
  }
  vec3 c;
  if (hit) {
    vec3 q = ro + rd * t, n = vec3(0.0);
    vec3 l = normalize(K + 0.02 * randSphere());
    bool man = walkers(q) < 0.02;
    float e = man ? 0.01 : max(0.0009 * t, 0.012);
    for (int i = 0; i < 3; i++) {
      vec3 o = i == 0 ? vec3(e, 0, 0) : i == 1 ? vec3(0, e, 0) : vec3(0, 0, e);
      for (float s = -1.0; s < 2.0; s += 2.0) {
        vec3 x = q + s * o;
        float h = man ? walkers(x) : x.y - height(x.xz) - fine(x.xz, t);
        n += s * h * o;
      }
    }
    n = normalize(n);
    vec3 albedo = srgb(0x2a1a1c);
    if (!man) {
      albedo = mix(srgb(0xa84c2e), srgb(0xc87446), smoothstep(0.25, 0.75, noise(q.xz * 0.05)));
      albedo *= 0.9 + 0.2 * hash2(floor(q.xz * 160.0));
      // Tongues of sand that have slid down the slip face.
      float down = crestX(q.z) - q.x;
      if (down > 0.0) albedo *= 0.62 + 0.75 * smoothstep(0.25, 0.75, fbm(vec2(q.z * 0.55 + 0.9 * noise(q.xz * 0.12), down * 0.05), 4));
    }
    float lit = max(dot(n, l), 0.0);
    float lee = crestX(q.z) - q.x;
    if (!man) lit *= 1.0 - smoothstep(0.0, 0.5, lee) * smoothstep(130.0, 100.0, lee) * smoothstep(210.0, 170.0, q.z);
    // Sand is rough: it stays bright where the light only grazes it.
    lit = lit > 0.0 ? mix(lit, sqrt(lit), 0.35) : 0.0;
    if (lit > 0.0) lit *= shadow(q + n * 0.02, l);
    vec3 sun = srgb(0xffaa6c) * 4.3;
    vec3 dome = srgb(0x7c5494) * 0.50 * (0.40 + 0.60 * n.y) + srgb(0xff8a50) * 0.10 * max(dot(n, normalize(vec3(L.x, 0.15, L.z))), 0.0);
    // The sand at our feet falls away into dusk, so the eye goes to the two of them.
    if (!man) lit *= mix(0.50, 1.0, smoothstep(4.0, 26.0, q.z));
    c = albedo * (sun * lit + dome);
    // Glints off single grains.
    if (!man && lit > 0.0) c += sun * 0.05 * lit * pow(max(dot(n, normalize(l - rd)), 0.0), 24.0);
  } else { c = sky(rd, true); t = 2600.0; }
  // Dust in the air: bright towards the sun, dark where the dune's shadow falls through it.
  if (hit) {
    vec3 haze = sky(normalize(vec3(rd.x, max(rd.y, 0.02), rd.z)), false);
    float k = 0.0025, much = 1.0 - exp(-t * k), at = -log(1.0 - rand() * much) / k;
    c = mix(c, haze * mix(0.42, 1.0, shadow(ro + rd * at, K)), much);
  }
  // What the wind takes off the crest.
  float mu = max(dot(rd, L), 0.0), dust = 0.0;
  for (int i = 0; i < 24; i++) {
    float s = mix(20.0, 210.0, pow((float(i) + rand()) / 24.0, 1.3));
    if (s < t) dust += spindrift(ro + rd * s) * s;
  }
  return mix(c, srgb(0xffb070) * (0.4 + 1.6 * pow(mu, 8.0)), 1.0 - exp(-dust * 0.0052));
}

vec3 scene(vec2 p, vec2 uv) {
  // Several rays to a sample: the dust needs them to come out smooth.
  vec3 c = vec3(0.0);
  int n = 3 + int(min(uTime, 0.0));
  for (int i = 0; i < n; i++) c += shot(p + (rand2() - 0.5) / uRes.y);
  return c / float(n);
}
