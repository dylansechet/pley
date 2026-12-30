// The Glass Harbor: The Salt Road's picture again by moonlight. The water has lain still as a mirror for a
// hundred years between towers of glass; only the boats that have set out leave a winding road of ripples.

const float HIGH = 4.6;
const vec3 MOON = vec3(0.0, 0.112, 1.0);

float road(float z) { return z * 0.175 * sin(2.45 * log(z) - 2.35) * smoothstep(120.0, 24.0, z); }

// The moonlit night in any direction: straight ahead as the picture shows it, darker all round.
vec3 sky(vec3 rd, float detail) {
  vec2 a = rd.xy / max(rd.z, 0.05);
  float y = rd.z > 0.05 ? max(a.y, 0.0) : abs(rd.y) * 1.4, ahead = smoothstep(-0.2, 0.7, rd.z);
  vec3 c = mix(srgb(0xa5e3cf), srgb(0x2f9a9a), smoothstep(0.0, 0.20, y));
  c = mix(c, srgb(0x0f4f66), smoothstep(0.14, 0.46, y));
  c = mix(c, srgb(0x071c38), smoothstep(0.40, 0.86, y));
  c *= 0.50 * mix(0.22, 1.0, ahead);
  if (rd.z < 0.05) return c;
  float d = length(a - MOON.xy);
  c += srgb(0x9ff0dc) * 0.34 * exp(-4.2 * max(d - 0.160, 0.0));
  float band = fbm(vec2(a.x * 1.3 + uTime * 0.004, a.y * 17.0) + 2.0, 5);
  float dim = smoothstep(0.44, 0.70, band) * smoothstep(0.42, 0.02, y);
  if (d < 0.17) {
    // Its seas, and two bright young craters.
    vec2 mm = TURN * (a - MOON.xy) / 0.160;
    vec2 w = mm + 0.35 * vec2(noise(mm * 2.6 + 8.0), noise(mm * 2.6 + 17.0));
    float sea = smoothstep(0.44, 0.60, fbm(w * 1.15 + 7.3, 6)) * smoothstep(1.05, 0.55, length(mm - vec2(-0.15, 0.15)));
    float rays = 0.25 * exp(-9.0 * length(mm - vec2(0.12, -0.62))) + 0.16 * exp(-11.0 * length(mm - vec2(-0.45, -0.05)));
    vec3 face = mix(srgb(0xf6ffee), srgb(0x86bdb4), sea * 0.80) * (1.02 + rays) * (0.90 + 0.16 * noise(mm * 18.0)) * (1.0 - 0.16 * dot(mm, mm));
    c = mix(c, face, smoothstep(0.1615, 0.1595, d) * (1.0 - 0.55 * dim));
  }
  c = mix(c, srgb(0x2f8f90) * 0.42, dim * 0.45);
  return c + detail * vec3(0.8, 1.0, 0.95) * 0.5 * stars(a * 1.5 + 4.0, 0.10) * smoothstep(0.35, 0.8, a.y) * step(0.2, d);
}

// The towers: great six-sided crystals in two stands, one on each side of the way in.
const int TOWERS = 18;
// Loops that count to a uniform are kept as loops, which compiles far faster than one long shader.
#define KEPT int(min(uTime, 0.0))
struct Crystal { vec3 at; mat3 turn; float r, h, neck; vec2 tip; };
Crystal crystal(int i) {
  float f = float(i), s = i % 2 == 0 ? 1.0 : -1.0, k = floor(f * 0.5);
  Crystal c;
  c.at = vec3(s * (14.2 + 4.1 * k + 2.4 * hash1(f * 1.7)), -1.0, 78.0 + 16.0 * hash1(f * 4.1));
  c.r = 1.5 + 1.9 * hash1(f * 2.9);
  // Tallest by the gate, then a second rise farther out.
  c.h = (k < 1.0 ? 27.5 : k < 2.0 ? 16.0 : k < 3.0 ? 26.0 : k < 4.0 ? 12.5 : 10.0 + 14.0 * hash1(f * 6.3)) * (s > 0.0 ? 1.0 : 0.86);
  c.neck = c.h * (0.66 + 0.14 * hash1(f * 3.7));
  c.tip = vec2(0.30, -0.18) * (hash1(f * 9.9) - 0.2) * c.r;
  vec3 up = normalize(vec3(s * 0.075 * (hash1(f * 5.1) - 0.25) * (1.0 + 0.4 * k), 1.0, 0.0));
  float a = 1.05 * hash1(f * 8.7);
  vec3 side = normalize(vec3(cos(a), -up.x * cos(a), sin(a)));
  c.turn = mat3(side, up, cross(side, up));
  return c;
}
// One of its twelve faces, as a plane: six sides swelling a little, six more closing to a point.
vec4 plane(Crystal c, int k) {
  float a = 1.0471976 * float(k % 6) + 0.5235988;
  vec2 d = vec2(cos(a), sin(a));
  if (k < 6) return vec4(vec3(d.x, -0.14 * c.r / c.neck, d.y), 0.86 * c.r) / length(vec2(1.0, 0.14 * c.r / c.neck));
  float slope = c.r / (c.h - c.neck);
  return vec4(vec3(d.x, slope, d.y), slope * c.h + dot(d, c.tip)) / length(vec2(1.0, slope));
}
bool meet(vec3 ro, vec3 rd, out float t, out int which) {
  t = 1e9;
  if (rd.z <= 0.0) return false;
  for (int i = 0; i < TOWERS + KEPT; i++) {
    Crystal c = crystal(i);
    vec3 o = (ro - c.at) * c.turn, d = rd * c.turn;
    float in_ = 0.0, out_ = 1e9;
    for (int k = 0; k < 12 + KEPT; k++) {
      vec4 p = plane(c, k);
      float n = dot(p.xyz, d), h = (p.w - dot(p.xyz, o)) / n;
      if (n < 0.0) in_ = max(in_, h); else out_ = min(out_, h);
    }
    if (in_ < out_ && in_ > 0.0 && in_ < t && ro.y + rd.y * in_ > 0.0) { t = in_; which = i; }
  }
  return t < 1e8;
}
// What lies beyond a tower: the sky, or the sky again in the water.
vec3 beyond(vec3 rd) {
  // A little deeper than the open sky, so the glass stands out from it.
  float m = rd.y < 0.0 ? 0.50 : 0.86;
  rd.y = abs(rd.y);
  return sky(rd, 0.0) * m;
}
vec3 glass(vec3 q, vec3 rd, int i) {
  Crystal c = crystal(i);
  vec3 x = (q - c.at) * c.turn, d = rd * c.turn, n = vec3(0.0);
  float near = 1e9, second = 1e9;
  for (int k = 0; k < 12 + KEPT; k++) {
    vec4 p = plane(c, k);
    float h = p.w - dot(p.xyz, x);
    if (h < near) { second = near; near = h; n = p.xyz; } else second = min(second, h);
  }
  // Edges are ground a little, and catch the moon as a line of light.
  float edge = smoothstep(0.16, 0.02, second);
  float f = 0.05 + 0.95 * pow(1.0 - max(dot(-d, n), 0.0), 5.0);
  vec3 sum = beyond(c.turn * reflect(d, n)) * min(f * 1.3, 1.0) + srgb(0xd8fff2) * edge * 0.42 * (0.5 + 0.5 * smoothstep(1.0, 0.0, abs(q.x) / 60.0));
  vec3 through = vec3(1.0 - f);
  d = refract(d, n, 0.68);
  for (int b = 0; b < 4 + KEPT; b++) {
    float t = 1e9;
    for (int k = 0; k < 12 + KEPT; k++) {
      vec4 p = plane(c, k);
      float m = dot(p.xyz, d), h = (p.w - dot(p.xyz, x)) / m;
      if (m > 0.0 && h > 0.004 && h < t) { t = h; n = p.xyz; }
    }
    if (t > 1e8) break;
    // Old growth inside: veils that scatter a little moonlight, thicker at the foot.
    vec3 m = x + d * t * rand();
    float veil = smoothstep(0.50, 0.80, noise(vec3(m.x * 1.1 + m.y * 0.32, m.y * 0.16, m.z * 1.1) + float(i) * 5.0));
    float haze = 1.0 - exp(-t * (0.020 + 0.11 * veil + 0.10 * exp(-max(m.y, 0.0) * 0.30)));
    sum += through * haze * mix(srgb(0x2c9c9c), srgb(0xbdfff0), veil) * mix(0.16, 0.52, veil);
    through *= (1.0 - haze) * exp(-t * vec3(0.20, 0.062, 0.058));
    // Somebody's lamp, a long way in.
    vec3 g = vec3(2.1, 1.9, 2.1), id = floor((x + d * t * 0.5) / g), at = (id + 0.5) * g;
    if (b == 0 && at.y > 1.0 && at.y < c.h * 0.55 && hash3(id + float(i)) > 0.55) {
      vec3 w = at - x;
      float off = length(w - d * clamp(dot(w, d), 0.0, t));
      sum += through * srgb(0xffa548) * 0.045 / (off * off + 0.014);
    }
    x += d * t;
    float cs = dot(d, n), k = 1.0;
    vec3 o = refract(d, -n, 1.47);
    if (dot(o, o) > 0.0) { k = 0.05 + 0.95 * pow(1.0 - clamp(dot(o, n), 0.0, 1.0), 5.0); sum += through * (1.0 - k) * beyond(c.turn * o); }
    through *= k;
    if (through.g < 0.03) break;
    d = reflect(d, n);
  }
  sum += through * srgb(0x0d5560) * 0.35;
  // Mist on the water at their feet.
  float mist = exp(-max(q.y, 0.0) * 0.42) * (0.55 + 0.6 * noise(vec2(q.x * 0.22, q.y * 0.6 + uTime * 0.05)));
  return mix(sum, srgb(0x93dccf) * 0.46, clamp(mist + 0.10, 0.0, 1.0));
}
float limb(vec2 p, vec2 a, vec2 b, float ra, float rb) { vec2 q = p - a, d = b - a; float h = clamp(dot(q, d) / dot(d, d), 0.0, 1.0); return length(q - d * h) - mix(ra, rb, h); }
// A side of a sail, from [a] to [b], bellied by [out_].
float side(vec2 q, vec2 a, vec2 b, float out_) {
  vec2 d = b - a;
  float len = length(d), h = clamp(dot(q - a, d) / (len * len), 0.0, 1.0);
  d /= len;
  return dot(q - a, vec2(d.y, -d.x)) - out_ * 4.0 * h * (1.0 - h);
}
// A small boat with a long slanting yard, q in meters from its waterline: what is wood, and what is cloth.
vec2 boat(vec2 q) {
  float x = q.x + 0.15, rail = 0.62 + 0.085 * x * x + 0.05 * x, keel = 0.115 * x * x - 0.30;
  float wood = max(max(q.y - rail, keel - q.y), abs(x) - 2.75);
  wood = min(wood, limb(q, vec2(0.35, 0.4), vec2(0.15, 4.1), 0.065, 0.040));
  // The yard; the sail hangs from it.
  vec2 a = vec2(2.05, 1.25), b = vec2(-1.35, 6.1), c = vec2(-1.95, 1.15);
  wood = min(wood, limb(q, a - (b - a) * 0.03, b + (b - a) * 0.05, 0.050, 0.030));
  float cloth = max(max(side(q, a, b, 0.0), side(q, b, c, 0.32)), side(q, c, a, 0.10));
  // Two people in it.
  wood = min(wood, smin(limb(q, vec2(-1.55, 0.6), vec2(-1.50, 1.30), 0.17, 0.13), length(q - vec2(-1.47, 1.56)) - 0.125, 0.05));
  wood = min(wood, smin(limb(q, vec2(1.10, 0.6), vec2(1.12, 1.05), 0.17, 0.13), length(q - vec2(1.16, 1.30)) - 0.120, 0.05));
  return vec2(wood, cloth);
}
const int BOATS = 4;
vec3 place(int i) { float z = i == 0 ? 25.5 : i == 1 ? 38.0 : i == 2 ? 53.0 : 71.0; return vec3(road(z) + (i == 1 ? 0.5 : 0.0), 0.0, z); }
vec4 boats(vec3 ro, vec3 rd) {
  // Color, and how much it covers.
  vec4 c = vec4(0.0);
  for (int i = BOATS - 1 + KEPT; i >= 0; i--) {
    vec3 at = place(i);
    float t = (at.z - ro.z) / rd.z;
    if (t < 0.0) continue;
    vec3 x = ro + rd * t - at;
    float way = i == 1 ? -1.0 : 1.0, soft = 0.0009 * at.z, s = 0.78;
    vec2 q = vec2(x.x * way, x.y) / s, d = boat(q) * s;
    float haze = 1.0 - exp(-0.00011 * at.z * at.z), dry = smoothstep(-soft, soft, x.y);
    // The moon comes through the cloth, between its seams.
    float seam = smoothstep(0.03, 0.0, abs(fract(dot(q, vec2(0.80, 0.56)) * 1.7) - 0.5));
    vec3 cloth = mix(srgb(0x1a5a62), srgb(0x79cfc2), smoothstep(1.0, 5.0, q.y)) * (0.40 - 0.12 * seam), wood = srgb(0x04141b) * 0.7, air = srgb(0x7fd0c4) * 0.42;
    c = mix(c, vec4(mix(cloth, air, haze), 1.0), smoothstep(soft, -soft, d.y) * dry);
    c = mix(c, vec4(mix(wood, air, haze), 1.0), smoothstep(soft, -soft, d.x) * dry);
    vec2 l = x.xy - vec2(-2.05 * way, 1.30) * s;
    c.rgb += srgb(0xffa648) * (0.016 / (dot(l, l) + 0.006) + 0.010 / (dot(l, l) + 0.12)) * dry;
  }
  return c;
}
vec3 far(vec3 ro, vec3 rd) {
  float t; int i;
  vec3 c = meet(ro, rd, t, i) ? glass(ro + rd * t, rd, i) : sky(rd, 1.0);
  vec4 b = boats(ro, rd);
  return mix(c, vec3(0.0), b.a) + b.rgb;
}
vec3 scene(vec2 p, vec2 uv) {
  vec3 ro = vec3(0.0, HIGH, 0.0), rd = normalize(vec3(p.x, p.y + 0.30, 1.75));
  if (rd.y > -0.0012) return far(ro, rd) * 1.3;
  vec3 q = ro + rd * (-HIGH / rd.y);
  float t = length(q - ro), front;
  int i;
  vec4 b = boats(ro, rd);
  if (meet(ro, rd, front, i) && front < t) return (mix(glass(ro + rd * front, rd, i), vec3(0.0), b.a) + b.rgb) * 1.3;
  // The road of ripples behind the boats; past its edge the water only breathes.
  float edge = 0.7 * (noise(vec2(q.z * 0.30, 3.0)) - 0.5) + 0.25 * (noise(q.xz * vec2(1.5, 0.9)) - 0.5);
  float off = abs(q.x - road(q.z)) - edge, wake = smoothstep(2.0, 0.7, off) * smoothstep(76.0, 60.0, q.z);
  vec2 k = q.xz * vec2(0.9, 2.3) + vec2(0.0, uTime * 0.35);
  float e = 0.05;
  vec2 g = vec2(fbm(k + vec2(e, 0), 4) - fbm(k - vec2(e, 0), 4), fbm(k + vec2(0, e), 4) - fbm(k - vec2(0, e), 4)) / (2.0 * e);
  vec2 slow = vec2(noise(q.xz * vec2(0.20, 0.5) + 5.0) - 0.5, noise(q.xz * vec2(0.20, 0.5) + 15.0 + uTime * 0.05) - 0.5);
  vec3 n = normalize(vec3(-g.x * 0.16 * wake - slow.x * 0.004, 1.0, -g.y * 0.24 * wake - slow.y * 0.007));
  vec3 r = reflect(rd, n);
  r.y = abs(r.y) + 0.001;
  float f = 0.44 + 0.56 * pow(1.0 - max(dot(-rd, n), 0.0), 4.0);
  vec3 c = mix(srgb(0x04242f) * 0.40, far(q, r), f * mix(1.0, 0.86, wake));
  // A thin line of light where the ripples begin.
  c += srgb(0xb8fff0) * 0.05 * exp(-pow((off - 1.75) * 4.0, 2.0)) * noise(q.xz * vec2(2.0, 5.0)) * smoothstep(76.0, 60.0, q.z);
  c = mix(c, srgb(0x8fdccd) * 0.48, 1.0 - exp(-0.00006 * t * t));
  return (mix(c, vec3(0.0), b.a) + b.rgb) * 1.3;
}
