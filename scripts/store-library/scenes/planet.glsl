// Orbit: a ringed giant at half phase, its rings and their shadows, and the ship that has to swing around it.

const vec3 POLE = normalize(vec3(-0.40, 1.0, 0.20));
const vec3 SUN = normalize(vec3(0.90, 0.25, -0.14));
const float RING_IN = 1.32, RING_OUT = 2.55;

vec3 polar(vec3 v) { vec3 a = normalize(cross(POLE, vec3(0, 0, 1))), b = cross(a, POLE); return vec3(dot(v, a), dot(v, POLE), dot(v, b)); }
mat2 turn(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }

// How much of the ring's ice is in the way at radius r, 0 to 1; [fine] 0 leaves out its thinnest ringlets.
float ice(float r, float fine) {
  if (r < RING_IN || r > RING_OUT) return 0.0;
  float x = (r - RING_IN) / (RING_OUT - RING_IN);
  float d = mix(0.10, 0.42, smoothstep(0.02, 0.2, x));                       // the thin inner ring
  d = mix(d, 0.93, smoothstep(0.22, 0.27, x));                               // the bright one
  d *= mix(1.0, 0.03, smoothstep(0.615, 0.622, x) * smoothstep(0.685, 0.672, x));  // the wide gap
  d = mix(d, 0.62, smoothstep(0.67, 0.69, x));                               // the outer one
  d *= 1.0 - 0.95 * smoothstep(0.0035, 0.002, abs(x - 0.89));
  d *= smoothstep(1.0, 0.985, x) * smoothstep(0.0, 0.03, x);
  float grain = 0.55 * noise(vec2(r * 26.0, 1.0)) + 0.4 * noise(vec2(r * 83.0, 2.0)) + mix(0.285, 0.32 * noise(vec2(r * 260.0, 3.0)) + 0.25 * noise(vec2(r * 800.0, 4.0)), fine);
  return clamp(d * (0.42 + 0.78 * grain), 0.0, 1.0);
}

// The cloud tops at a direction from the center, the pole up.
vec3 clouds(vec3 d) {
  d.xz = turn(uTime * 0.006 + 2.1) * d.xz;
  // A great storm, and two smaller ones in its wake.
  float eye = 0.0, collar = 0.0;
  for (int i = 0; i < 4; i++) {
    float lon = i == 0 ? -1.16 : i == 1 ? -0.86 : i == 2 ? -1.45 : -0.98, lat = i == 0 ? 0.40 : i == 1 ? 0.47 : i == 2 ? 0.62 : -0.10, size = i == 0 ? 0.095 : 0.03;
    vec2 o = vec2(atan(d.z, d.x) - lon, asin(clamp(d.y, -1.0, 1.0)) - lat);
    o.x = (mod(o.x + 3.14159, 6.28318) - 3.14159) * cos(lat);
    vec2 u = o * vec2(0.52, 1.0) / size;
    float r = length(u);
    if (r > 2.6) continue;
    u += 0.16 * (vec2(noise(u * 2.3 + lat * 90.0), noise(u * 2.3 + lat * 90.0 + 31.0)) - 0.5) * smoothstep(2.6, 1.2, r);
    r = length(u);
    u = turn((i == 0 ? 7.5 : 4.0) * exp(-r * r * 1.15)) * u;
    o = u * size / vec2(0.52, 1.0);
    float la = lat + o.y * mix(1.0, 1.7, exp(-r * r)), lo = lon + o.x / cos(lat);
    d = normalize(mix(d, vec3(cos(la) * cos(lo), sin(la), cos(la) * sin(lo)), smoothstep(2.6, 1.7, r)));
    if (i == 0) { eye = smoothstep(1.15, 0.25, r); collar = smoothstep(0.55, 0.0, abs(r - 1.22)); }
    else eye = max(eye, 0.6 * smoothstep(1.2, 0.2, r));
  }
  vec3 q = d;
  float f = 2.6, a = 0.052, curl = 0.0;
  for (int i = 0; i < 9; i++) {
    vec3 s = vec3(q.x, q.y * 3.2, q.z) * f + float(i) * 17.3;
    float n = noise(s) - 0.5, m = noise(s + 41.7) - 0.5;
    q.y += a * n;
    q.xz = turn(a * 5.5 * m) * q.xz;
    curl += abs(n) * a;
    f *= 1.9; a *= 0.635;
  }
  float y = q.y;
  float wide = noise(vec2(y * 7.5 + 3.0, 0.5)), mid = noise(vec2(y * 21.0, 7.5)), thin = noise(vec2(y * 64.0, 3.5));
  float k = 0.58 * wide + 0.34 * mid + 0.18 * thin;
  vec3 c = mix(srgb(0x7a3517), srgb(0xc07a3c), smoothstep(0.22, 0.45, k));
  c = mix(c, srgb(0xe9c78f), smoothstep(0.42, 0.62, k));
  c = mix(c, srgb(0xfbeed2), smoothstep(0.62, 0.8, k));
  c = mix(c, srgb(0x8d3a1e), 0.65 * smoothstep(0.62, 0.8, noise(vec2(y * 12.0, 19.5))));
  c = mix(c, srgb(0x55607f), 0.75 * smoothstep(0.62, 0.95, abs(y) + 0.12 * (mid - 0.5)));
  c *= 0.70 + 0.74 * fbm(vec3(q.x * 11.0, q.y * 58.0, q.z * 11.0), 6);
  c *= 0.86 + 5.0 * curl;
  c = mix(c, srgb(0xfbe9cc) * (0.55 + 0.6 * thin), 0.55 * collar);
  c = mix(c, srgb(0xc23f1c) * (0.45 + 0.85 * wide + 0.5 * thin), 0.70 * eye);
  return c;
}

// A cratered moon, seen at m with radius r.
vec4 moon(vec2 p, vec2 m, float r) {
  vec2 x = (p - m) / r;
  float l = dot(x, x);
  if (l > 1.0) return vec4(0.0);
  vec3 n = vec3(x, sqrt(1.0 - l));
  float h = fbm(n * 4.0 + m.x * 9.0, 6), g = fbm(n * 4.0 + m.x * 9.0 + SUN * 0.06, 6);
  float day = clamp(dot(n, SUN) + 5.0 * (h - g), 0.0, 1.0) * smoothstep(-0.05, 0.15, dot(n, SUN));
  return vec4(vec3(0.72, 0.68, 0.66) * (0.5 + h) * day * 1.5 + vec3(0.004, 0.003, 0.003), smoothstep(1.0, 0.96, l));
}

// How much sun reaches a point: the planet's own shadow, with its reddened edge.
vec3 sunAt(vec3 q) {
  float along = dot(q, SUN);
  if (along > 0.0) return vec3(1.0);
  float miss = length(q - SUN * along);
  return mix(vec3(1.0), smoothstep(vec3(0.988, 0.994, 0.999), vec3(1.010, 1.022, 1.036), vec3(miss)), smoothstep(0.0, -0.22, along));
}

// A dense band of far stars and the dust in front of it, and single stars.
vec3 space(vec3 rd) {
  vec3 c = srgb(0x060a1c) * 0.10;
  vec3 up = normalize(vec3(-0.80, -0.48, 0.35));
  float b = dot(rd, up);
  float cloud = fbm(rd * 5.0 + 4.0, 6), dust = fbm(rd * 9.0 + 11.0, 6);
  float band = exp(-b * b * 22.0);
  c += mix(srgb(0x2a3a8c), srgb(0x7b4bb0), cloud) * band * pow(cloud, 2.6) * 0.55 * smoothstep(0.62, 0.36, dust);
  for (int k = 0; k < 4; k++) {
    float s = 26.0 + 44.0 * float(k);
    vec2 g = rd.xy / abs(rd.z) * s, i = floor(g);
    float h = hash2(i + float(k) * 37.0);
    vec2 o = 0.2 + 0.6 * vec2(hash2(i + 5.3), hash2(i + 9.1));
    float d = length(fract(g) - o) / s, m = pow(max(h - 0.8, 0.0) / 0.2, 22.0);
    float size = 0.00030 + 0.00050 * m;
    vec3 hue = mix(srgb(0xffc79a), srgb(0xa9c4ff), hash2(i + 2.2));
    c += hue * exp(-d * d / (size * size)) * (0.045 + 5.0 * m) * step(0.8, h) * (0.35 + 5.0 * band * cloud * cloud);
  }
  return c;
}

// The ship, along x with its engines at -x. What it answers second is the material:
// 0 hull, 1 radiator, 2 foil, 3 lit window, 4 bare metal.
float capsule(vec3 p, vec3 a, vec3 b, float r) { vec3 q = p - a, d = b - a; return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0)) - r; }
float box(vec3 p, vec3 b) { vec3 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0); }
float tube(vec3 p, float h, float r) { vec2 q = abs(vec2(length(p.yz), p.x)) - vec2(r, h); return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)); }
vec2 near2(vec2 a, vec2 b) { return a.x < b.x ? a : b; }
vec2 craft(vec3 p) {
  // The crew's module and its nose, with a row of windows.
  float nose = mix(0.125, 0.06, smoothstep(1.0, 1.22, p.x));
  vec2 d = vec2(tube(p - vec3(0.98, 0, 0), 0.24, nose) * 0.8, 0.0);
  d = near2(d, vec2(tube(p - vec3(0.97, 0, 0), 0.012, 0.128), 3.0));
  d = near2(d, vec2(tube(p - vec3(0.86, 0, 0), 0.02, 0.137), 4.0));
  d = near2(d, vec2(tube(p - vec3(0.62, 0, 0), 0.10, 0.10) - 0.01, 0.0));
  vec3 k = p - vec3(0.62, 0, 0); k.yz = abs(k.yz);
  d = near2(d, vec2(box(k - vec3(0.0, 0.10, 0.02), vec3(0.06, 0.03, 0.03)), 4.0));
  // A dish on its mast.
  vec3 a = p - vec3(0.42, 0.26, 0.0);
  d = near2(d, vec2(max(abs(length(a - vec3(0.05, 0.09, 0)) - 0.12) - 0.004, a.y + 0.0), 0.0));
  d = near2(d, vec2(capsule(p, vec3(0.42, 0.05, 0), vec3(0.42, 0.24, 0), 0.006), 4.0));
  // The spine: four rails and their braces.
  vec3 s = p; s.yz = abs(s.yz);
  d = near2(d, vec2(max(length(s.yz - 0.045) - 0.007, abs(p.x + 0.05) - 0.75), 4.0));
  float cell = (fract(p.x * 11.0) - 0.5) / 11.0;
  d = near2(d, vec2(max(box(vec3(cell, p.yz), vec3(0.004, 0.05, 0.05)), abs(p.x + 0.05) - 0.75), 4.0));
  // Two rows of foil-wrapped tanks.
  vec3 t = p; t.x = abs(t.x - 0.02) - 0.135; t.yz = turn(0.5) * t.yz; t.yz = abs(t.yz);
  d = near2(d, vec2(length(t - vec3(0.0, 0.10, 0.10)) - 0.098, 2.0));
  // Radiators, ribbed.
  vec3 w = p - vec3(-0.48, 0, 0); w.yz = turn(0.3) * w.yz; w.y = abs(w.y);
  d = near2(d, vec2(box(w - vec3(0.0, 0.47, 0.0), vec3(0.17 - 0.10 * smoothstep(0.1, 0.8, w.y), 0.37, 0.006)), 1.0));
  // The reactor's shield, the engine block and its three bells.
  d = near2(d, vec2(tube(p - vec3(-0.70, 0, 0), 0.015, 0.16) - 0.006, 0.0));
  d = near2(d, vec2(tube(p - vec3(-0.80, 0, 0), 0.07, 0.10) - 0.01, 4.0));
  vec3 b = p; float an = atan(b.z, b.y), third = 2.0943951; an = mod(an + 0.5 * third, third) - 0.5 * third;
  b.yz = length(b.yz) * vec2(cos(an), sin(an)); b.y -= 0.075;
  float bell = mix(0.025, 0.066, pow(clamp((-0.88 - p.x) / 0.16, 0.0, 1.0), 0.6));
  d = near2(d, vec2(max(abs(length(b.yz) - bell) - 0.005, abs(p.x + 0.965) - 0.085), 4.0));
  return d;
}

vec3 scene(vec2 p, vec2 uv) {
  vec3 ro = vec3(0.0, 0.0, 3.15);
  vec2 center = mix(vec2(0.66, 0.22), vec2(0.12, 0.30), uPoster);
  float zoom = mix(1.46, 1.12, uPoster);
  vec3 rd = normalize(vec3(p - center, -1.6 * zoom));
  vec3 c = vec3(0.0);

  // The planet and the ring's plane.
  float b = dot(ro, rd), disc = b * b - dot(ro, ro) + 1.0;
  float ball = disc > 0.0 ? -b - sqrt(disc) : 1e9;
  float plane = -dot(ro, POLE) / dot(rd, POLE);
  if (plane < 0.0) plane = 1e9;

  vec3 ring = vec3(0.0); float cover = 0.0;
  if (plane < 1e8) {
    vec3 q = ro + rd * plane;
    float r = length(q), d = ice(r, 1.0);
    if (d > 0.0) {
      // Seen from the side away from the sun: thin ice glows as the light comes through, thick ice stays dark.
      vec3 hue = mix(srgb(0xffc67e), srgb(0x8f86c4), smoothstep(1.45, 2.35, r) * 0.85 + 0.25 * noise(vec2(r * 9.0, 5.0)));
      float thick = -log(1.0 - 0.97 * d), m = max(dot(rd, SUN), 0.0);
      vec3 sun = sunAt(q + 0.014 * randSphere());
      ring = hue * sun * thick * exp(-1.5 * thick) * (0.6 + 12.0 * m * m);
      ring += srgb(0x7f86c0) * sun * d * 0.07;
      ring *= mix(1.0, mix(0.20, 0.30, uPoster), smoothstep(0.15, mix(-0.85, -1.0, uPoster), p.y));
      // What the lit clouds give back to the ice.
      ring += hue * d * srgb(0xe59a4e) * 0.16 * max(dot(normalize(q), SUN) + 0.75, 0.0) / (r * r * r);
      cover = 1.0 - pow(1.0 - d, 2.4);
    }
  }
  vec3 back = ball < 1e8 ? vec3(0.0) : space(rd) * mix(1.0, smoothstep(-0.62, -0.25, p.y), uPoster);  // no stars behind the title
  vec4 m1 = moon(p, mix(vec2(-0.24, 0.74), vec2(-0.47, 0.80), uPoster), 0.030), m2 = moon(p, mix(vec2(1.60, 0.40), vec2(0.60, 0.93), uPoster), 0.013);
  back = mix(mix(back, m1.rgb, m1.a), m2.rgb, m2.a);
  if (ball < 1e8) {
    vec3 q = ro + rd * ball, n = q;
    float mu = max(dot(n, -rd), 0.0), mu0 = dot(n, SUN);
    float day = pow(smoothstep(-0.16, 1.0, mu0), 1.25);
    vec3 light = vec3(1.0, 0.95, 0.88) * day * exp(-0.060 * vec3(0.3, 1.3, 2.4) / (day + 0.03)) * 2.5;
    // The rings' shadow: where the way to the sun crosses them.
    vec3 s = normalize(SUN + 0.007 * randSphere());
    float k = -dot(q, POLE) / dot(s, POLE);
    if (k > 0.0) light *= 1.0 - 0.94 * pow(ice(length(q + s * k), 0.0), 0.8);
    vec3 top = clouds(polar(n));
    back = top * light * pow(mu, 0.28);
    // Ringshine on the night side.
    back += top * mix(srgb(0x6a78d8), srgb(0xe0a080), smoothstep(-0.5, 0.1, mu0)) * 0.050 * smoothstep(-0.3, 0.5, dot(n, POLE)) * smoothstep(-1.0, 0.2, mu0 + 0.3);
    // Lightning, deep in the clouds of the night side.
    for (int i = 0; i < 3; i++) {
      vec3 flash = normalize(i == 0 ? vec3(-0.50, 0.46, 0.74) : i == 1 ? vec3(-0.20, 0.62, 0.77) : vec3(-0.44, 0.52, 0.72));
      float o = length((n - flash) * vec3(1.0, 1.9, 1.0)) / (i == 0 ? 0.045 : 0.024);
      back += srgb(0x7f9cff) * pow(dot(top, vec3(0.6)), 2.5) * exp(-o * o) * 1.3 * (0.6 + 0.4 * sin(uTime * 2.6 + float(i) * 2.1));
    }
  }
  // Haze over the edge, lit through from behind.
  float near = -b, miss = length(ro + rd * near);
  if (miss < 1.09) {
    float shell = 1.09, half_ = sqrt(shell * shell - miss * miss), t0 = near - half_, t1 = min(near + half_, ball);
    vec3 haze = vec3(0.0); float depth = 0.0;
    const int N = 14;
    for (int i = 0; i < N; i++) {
      vec3 q = ro + rd * mix(t0, t1, (float(i) + rand()) / float(N));
      float h = length(q) - 1.0, step_ = (t1 - t0) / float(N);
      float low = exp(-h / 0.0085) * step_, high = exp(-h / 0.020) * step_;
      depth += low;
      haze += srgb(0x4f6fff) * high * 0.11;   // the night's own glow, all round the edge
      haze += (srgb(0xffb060) * low * 5.0 + srgb(0x5f86ff) * high * 1.7) * sunAt(q) * smoothstep(-0.30, 0.12, dot(normalize(q), SUN)) * exp(-depth * 5.0);
    }
    float m = max(dot(rd, SUN), 0.0);
    back = back * exp(-depth * vec3(1.2, 1.8, 2.6)) + haze * (0.7 + 1.6 * m) * (ball < 1e8 ? (plane < ball ? 0.3 : 1.0) : mix(0.3, 1.0, smoothstep(-0.9, 0.0, plane - near)));
  }
  c = plane < ball ? back * (1.0 - cover) + ring : back;

  // The ship, its plume and its lights.
  vec2 at = mix(vec2(0.13, 0.42), vec2(-0.27, 0.06), uPoster);
  vec3 dir = normalize(vec3(at - center, -1.6 * zoom));
  vec3 spot = ro + dir * 1.3;
  float size = mix(0.112, 0.100, uPoster);
  vec3 nose = normalize(vec3(0.80, 0.26, -0.52)), side = normalize(cross(nose, vec3(0.35, 1.0, 0.2))), up = cross(side, nose);
  mat3 frame = mat3(nose, up, side);
  vec3 o = (ro - spot) * frame / size, d = rd * frame;
  // The plume: the way the ray passes the thrust's axis.
  float dx = d.x, along = (-dot(o.yz, d.yz)) / max(dot(d.yz, d.yz), 1e-4);
  vec3 pass = o + d * along;
  float s = -1.03 - pass.x, away = length(pass.yz);
  {
    float behind = max(s, 0.0), w = 0.05 + 0.06 * sqrt(behind) + 0.03 * behind;
    float flow = exp(-behind * 0.85) * smoothstep(-0.05, 0.02, s) * (0.92 + 0.08 * sin(behind * 9.0 - uTime * 6.0));
    c += (srgb(0xbfe6ff) * 5.0 * exp(-away * away / (w * w * 0.16)) * exp(-behind * 1.5) + srgb(0x4f8dff) * 0.9 * exp(-away * away / (w * w))) * flow;
    c += srgb(0x5a9bff) * 0.05 / (0.05 + dot(vec2(s, away), vec2(s, away)) * 4.0) * exp(-1.4 * length(vec2(s, away)));
  }
  float mid = -dot(o, d), off = length(o + d * mid);
  if (off < 1.35) {
    float t = mid - 1.4; vec2 h;
    bool hit = false;
    for (int i = 0; i < 130; i++) { h = craft(o + d * t); if (h.x < 0.0006) { hit = true; break; } t += h.x * 0.85; if (t > mid + 1.4) break; }
    if (hit) {
      vec3 q = o + d * t;
      vec2 e = vec2(0.0015, 0);
      vec3 n = normalize(vec3(craft(q + e.xyy).x - craft(q - e.xyy).x, craft(q + e.yxy).x - craft(q - e.yxy).x, craft(q + e.yyx).x - craft(q - e.yyx).x));
      vec3 L = normalize(SUN + vec3(0.0, 0.25, 0.0)) * frame;
      float lit = 1.0, tt = 0.012;
      for (int i = 0; i < 40; i++) { float g = craft(q + L * tt).x; lit = min(lit, 20.0 * g / tt); tt += clamp(g, 0.006, 0.1); if (lit < 0.01 || tt > 1.8) break; }
      lit = clamp(lit, 0.0, 1.0);
      float panel = 0.75 + 0.35 * hash2(floor(vec2(q.x * 17.0, atan(q.z, q.y) * 3.0)));
      vec3 skin = vec3(0.46, 0.45, 0.43) * panel;
      float shine = 0.5, tight = 30.0;
      if (h.y == 1.0) { skin = vec3(0.045, 0.045, 0.055); shine = 0.5; tight = 60.0; }
      if (h.y == 2.0) { skin = srgb(0x8f7a66) * (0.6 + 0.4 * noise(q * 40.0)); shine = 0.7; tight = 12.0; }
      if (h.y == 4.0) { skin = vec3(0.13); shine = 1.2; tight = 20.0; }
      float gloss = pow(max(dot(reflect(d, n), L), 0.0), tight) * shine;
      c = (skin * max(dot(n, L), 0.0) * 3.0 + gloss * 2.0) * lit * vec3(1.0, 0.93, 0.82);
      vec3 bounce = normalize(vec3(0.75, -0.1, 0.0) - spot) * frame;
      c += skin * srgb(0xffa65c) * 0.16 * max(dot(n, bounce) + 0.25, 0.0) + skin * srgb(0x3d4a80) * 0.04;
      vec3 jet = vec3(-1.12, 0, 0) - q;
      c += skin * srgb(0x79b4ff) * 0.05 * max(dot(n, normalize(jet)), 0.0) / (dot(jet, jet) + 0.01);
      // The radiators, still glowing with the reactor's heat.
      if (h.y == 1.0) { float y = length(q.yz); c += srgb(0xff5a20) * 0.17 * pow(smoothstep(0.88, 0.0, y), 2.2) * (0.6 + 0.4 * smoothstep(0.10, 0.20, abs(fract(y * 12.0) - 0.5))); }
      if (h.y == 3.0) c += srgb(0xffc070) * 3.0 * step(0.45, fract(atan(q.z, q.y) * 5.0));
      if (q.x < -0.9 && length(q.yz) < 0.13 && dot(n, vec3(-1, 0, 0)) > -0.2 && h.y == 4.0) c += srgb(0x9fd0ff) * 1.5 * smoothstep(-0.9, -1.05, q.x);
    }
  }
  return c;
}
