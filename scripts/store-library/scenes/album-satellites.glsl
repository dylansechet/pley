// Satellites: chrome and lacquer moons on thin orbits round one great mirrored ball, in a studio dusk.

const int MOONS = 12;
const int RINGS = 5;
// One tilted plane for every orbit, like the moons of one planet.
const vec3 AXIS = vec3(0.2857, 0.8913, -0.3523);
float orbit(int k) { return k == 0 ? 1.34 : k == 1 ? 1.66 : k == 2 ? 2.06 : k == 3 ? 2.56 : 3.20; }

// Where each moon is: its orbit, its place on it, its size.
vec4 moon(int i) {
  vec3 m = i == 0 ? vec3(0, 2.05, 0.060) : i == 1 ? vec3(0, 5.45, 0.085) : i == 2 ? vec3(1, 3.70, 0.120) : i == 3 ? vec3(1, 0.55, 0.070)
    : i == 4 ? vec3(2, 4.75, 0.175) : i == 5 ? vec3(2, 1.35, 0.110) : i == 6 ? vec3(2, 2.75, 0.055) : i == 7 ? vec3(3, 5.62, 0.235)
    : i == 8 ? vec3(3, 3.30, 0.150) : i == 9 ? vec3(3, 0.95, 0.090) : i == 10 ? vec3(4, 4.05, 0.330) : vec3(4, 0.35, 0.200);
  float r = orbit(int(m.x)), a = m.y + 0.12 * uTime / (r * sqrt(r));
  vec3 u = normalize(cross(AXIS, vec3(0.0, 0.0, 1.0))), v = cross(AXIS, u);
  return vec4((u * cos(a) + v * sin(a)) * r, m.z);
}
// The studio the chrome sees: a burning horizon, a violet dark, two soft boxes.
vec3 studio(vec3 rd) {
  float y = rd.y;
  vec3 c = mix(srgb(0xff5a3c) * 1.35, srgb(0xff3f8e) * 0.8, smoothstep(0.0, 0.22, y));
  c = mix(c, srgb(0x5a2bd6) * 0.55, smoothstep(0.16, 0.55, y));
  c = mix(c, srgb(0x0b0a33) * 0.7, smoothstep(0.5, 1.0, y));
  vec3 low = mix(srgb(0x1b0838) * 0.5, srgb(0x4a1fb0) * 0.42, smoothstep(-0.12, -0.62, y));
  low = mix(low, srgb(0xff3f7a) * 0.55, smoothstep(-0.60, -0.98, y));
  c = mix(low, c, smoothstep(-0.018, 0.018, y));
  c += srgb(0xff9a5c) * 1.1 * exp(-abs(y) * 16.0);
  vec3 b = normalize(vec3(-0.55, 0.72, -0.62)), s = normalize(cross(b, vec3(0, 1, 0))), t = cross(s, b);
  vec2 q = vec2(dot(rd, s), dot(rd, t)) / max(dot(rd, b), 1e-3);
  c += srgb(0xfff2ea) * 5.0 * smoothstep(0.03, 0.0, max(abs(q.x) - 0.34, abs(q.y) - 0.20)) * step(0.0, dot(rd, b));
  b = normalize(vec3(0.95, 0.15, -0.35)); s = normalize(cross(b, vec3(0, 1, 0))); t = cross(s, b);
  q = vec2(dot(rd, s), dot(rd, t)) / max(dot(rd, b), 1e-3);
  c += srgb(0x6fd9ff) * 2.6 * smoothstep(0.03, 0.0, max(abs(q.x) - 0.07, abs(q.y) - 0.62)) * step(0.0, dot(rd, b));
  return c;
}
vec3 backdrop(vec2 uv) {
  float g = uv.y + 0.10 * (uv.x - 0.5);
  vec3 c = mix(srgb(0xff7a45), srgb(0xff4b7d), smoothstep(0.0, 0.38, g));
  c = mix(c, srgb(0x9a3fd6), smoothstep(0.32, 0.70, g));
  c = mix(c, srgb(0x35208f), smoothstep(0.64, 1.05, g));
  return c * 0.62;
}
float ball(vec3 ro, vec3 rd, vec4 s) {
  vec3 o = ro - s.xyz;
  float b = dot(o, rd), c = dot(o, o) - s.w * s.w, h = b * b - c;
  if (h < 0.0) return -1.0;
  h = -b - sqrt(h);
  return h > 1e-3 ? h : -1.0;
}
// What a ray meets: 0 nothing, 1 the great ball, 2 a moon.
int meet(vec3 ro, vec3 rd, out float t, out vec3 n, out int which) {
  int what = 0;
  t = 1e9;
  float h = ball(ro, rd, vec4(0.0, 0.0, 0.0, 1.0));
  if (h > 0.0) { t = h; what = 1; n = ro + rd * t; }
  for (int i = 0; i < MOONS; i++) {
    vec4 s = moon(i);
    h = ball(ro, rd, s);
    if (h > 0.0 && h < t) { t = h; what = 2; which = i; n = (ro + rd * t - s.xyz) / s.w; }
  }
  return what;
}
// The orbits before [far], bands of polished wire: their light, and how much they cover. Out of focus they are
// drawn wider and fainter, not left to chance.
vec4 wires(vec3 ro, vec3 rd, float far, float blur) {
  float h = -dot(ro, AXIS) / dot(rd, AXIS);
  if (h < 1e-3 || h > far) return vec4(0.0);
  vec3 q = ro + rd * h;
  float soft = blur * abs(h - 8.1) / 8.1, wide = 0.0095 + soft;
  for (int k = 0; k < RINGS; k++) {
    float d = (length(q) - orbit(k)) / wide;
    if (abs(d) > 1.35) continue;
    vec3 n = normalize(AXIS * -sign(dot(rd, AXIS)) + normalize(q) * clamp(d, -1.0, 1.0) * 0.45 * 0.0095 / wide);
    float a = smoothstep(1.35, 0.65, abs(d)) * 0.0105 / wide;
    return vec4((min(studio(reflect(rd, n)), vec3(1.6)) * 0.85 + 0.16) * a, a);
  }
  return vec4(0.0);
}
vec3 lacquer(int i) {
  int m = i % 5;
  return m == 0 ? srgb(0xff5a1f) : m == 1 ? srgb(0xf4ecdf) : m == 2 ? srgb(0x3b1fd0) : m == 3 ? srgb(0xff2f7a) : srgb(0x12b5c9);
}
vec3 soft(vec3 q, vec3 n) {
  // Light from the soft boxes and the glowing horizon, shaded by the great ball.
  float a = max(dot(n, normalize(vec3(-0.55, 0.72, -0.62))), 0.0), b = max(dot(n, normalize(vec3(0.95, 0.15, -0.35))), 0.0);
  float shade = 1.0;
  vec3 l = normalize(vec3(-0.55, 0.72, -0.62) + 0.16 * randSphere());
  if (length(q) > 1.01 && ball(q, l, vec4(0.0, 0.0, 0.0, 1.0)) > 0.0) shade = 0.12;
  return srgb(0xfff2ea) * 1.55 * a * shade + srgb(0x6fd9ff) * 0.35 * b + srgb(0xff6a55) * 0.30 * (0.6 - 0.4 * n.y) + srgb(0x6a48ff) * 0.14 * (0.5 + 0.5 * n.y);
}
vec3 scene(vec2 p, vec2 uv) {
  vec3 ro = vec3(0.0, 0.35, -9.0), to = vec3(0.0, -0.17, 0.0), rd = ray(p, ro, to, 2.45);
  // A little depth of field: the ball's face is sharp, the near and far moons drift out.
  vec3 focus = ro + rd * 8.1;
  float a = rand() * 6.2831853, r = 0.075 * sqrt(rand());
  ro += vec3(cos(a) * r, sin(a) * r, 0.0);
  rd = normalize(focus - ro);
  vec3 sum = vec3(0.0), left = vec3(1.0);
  for (int bounce = 0; bounce < 5; bounce++) {
    float t; vec3 n; int which;
    int what = meet(ro, rd, t, n, which);
    vec4 w = wires(ro, rd, t, bounce == 0 ? 0.060 : 0.004);
    sum += left * w.rgb;
    left *= 1.0 - w.a;
    if (what == 0) { sum += left * (bounce == 0 ? backdrop(uv) : studio(rd)); break; }
    vec3 q = ro + rd * t;
    float f = pow(1.0 - max(dot(-rd, n), 0.0), 5.0);
    if (what == 2 && which % 3 != 0) {
      float k = 0.045 + 0.955 * f;
      sum += left * (1.0 - k) * lacquer(which) * soft(q, n);
      left *= k;
    } else left *= mix(vec3(0.80, 0.78, 0.83), vec3(1.0), f);
    ro = q + n * 2e-3;
    rd = normalize(reflect(rd, n) + 0.006 * randSphere());
  }
  return sum * 1.35;
}
