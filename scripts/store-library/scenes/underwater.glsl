// Deep Blue: a reef wall falling into the dark, a humpback passing over it, and one diver whose lamp finds its colors.
// Meters; the surface is y = 0, the camera looks along +z, and the wall is on its right.

// Loops start here, not at a constant, so the shader compiler keeps them loops.
#define ZERO min(0, int(uSample))

const vec3 SUN = vec3(0.05, 0.868, 0.494);   // the sun's direction in the water
const vec3 EYE = vec3(0.0, -27.0, 0.0);
const vec3 CLEAR = vec3(0.070, 0.0235, 0.0150); // what a meter of water takes of red, green and blue
const vec3 DIVER = vec3(0.62, -25.75, 8.6);

float cloudy(vec2 p, int n) { float a = 0.5, s = 0.0; for (int i = ZERO; i < n; i++) { s += a * noise(p); p = TURN * p * 2.03; a *= 0.5; } return s; }
float rough(vec3 p, int n) { float a = 0.5, s = 0.0; for (int i = ZERO; i < n; i++) { s += a * noise(p); p = p * 2.02 + vec3(13.1, 7.7, 5.3); p.xz = TURN * p.xz; a *= 0.5; } return s; }
float smax(float a, float b, float k) { return -smin(-a, -b, k); }
mat2 spin(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }
float stick(vec3 q, vec3 a, vec3 b, float r) { q -= a; b -= a; return length(q - b * clamp(dot(q, b) / dot(b, b), 0.0, 1.0)) - r; }
/** A flat fin: s along it, k off its middle line, h off its plane; [wide] and [thick] are halves. */
float fin(float s, float k, float h, float len, float wide, float thick) {
  vec3 e = vec3(max(-s, s - len), abs(k) - wide, abs(h) - thick * sqrt(max(1.0 - k * k / (wide * wide), 0.0)));
  return length(max(e, 0.0)) + min(max(e.x, max(e.y, e.z)), 0.0) - 0.015;
}

// Daylight at a point: focused by the waves into moving shafts.
float shafts(vec3 q) {
  vec2 x = q.xz - SUN.xz / SUN.y * q.y;
  x += 0.6 * vec2(noise(x * 0.4 + 0.12 * uTime), noise(x * 0.4 + 9.0 - 0.1 * uTime));
  float v = noise(x * 0.42 + vec2(0.05 * uTime, 0.0)) * 0.6 + noise(x * 1.15 - vec2(0.0, 0.08 * uTime)) * 0.4;
  return 0.12 + 3.4 * pow(smoothstep(0.38, 0.86, v), 1.6);
}
vec3 depth(float y) { return exp(min(y, 0.0) * vec3(0.105, 0.046, 0.030)); }

// Off the wall's face, in meters: buttresses and ledges, before anything grows on it.
float face(vec3 q) {
  float x = 6.6 + 4.6 * (noise(vec2(q.z * 0.085 + 3.4, q.y * 0.050)) - 0.5);
  x -= 3.0 * pow(noise(vec2(q.z * 0.23 + 1.0, q.y * 0.08 + 8.0)), 2.0);
  x += 0.75 * sin(q.y * 0.62 + 5.0 * noise(vec2(q.z * 0.14, q.y * 0.15)));
  x -= 0.05 * (q.y + 27.0);
  float d = (x - q.x) * 0.78, brow = q.y + 7.5 - 4.0 * noise(vec2(q.z * 0.11, 3.0)) + 0.05 * (q.x - 6.0);
  return smax(d, brow, 1.2);
}
// Knobs on knobs: what a reef's crust is built of. [mark] tells one lump from the next.
float mark;
float knobs(vec3 p) {
  vec3 i = floor(p), f = p - i;
  float d = 1e5;
  for (int j = ZERO; j < 8; j++) {
    vec3 c = vec3(j & 1, (j >> 1) & 1, (j >> 2) & 1);
    float h = hash3(i + c), e = length(f - c) - 0.52 * h;
    if (e < d) { d = e; mark = h; }
  }
  return d;
}
const mat3 TWIST = mat3(0.0, 0.8, 0.6, -0.8, 0.36, -0.48, -0.6, -0.48, 0.64);
float patchy;
float crust(vec3 q, float d) {
  float s = 1.5;
  vec3 p = q / s;
  for (int i = ZERO; i < 5; i++) {
    float n = smax(s * knobs(p), d - 0.17 * s * smoothstep(0.25, 0.75, noise(q * 1.4 + 5.0 * float(i))), 0.3 * s);
    if (i == 2) patchy = mark;
    d = smin(n, d, 0.25 * s);
    p = TWIST * p * 2.05 + 3.7; s /= 2.05;
  }
  return d;
}
// A stem forking into ever finer twigs: flat, a gorgonian; turning at each fork, a soft coral.
float tree(vec3 p, float len, float r, float bend, float turn, int n) {
  float d = 1e5;
  for (int i = ZERO; i < n; i++) {
    float y = clamp(p.y, 0.0, len);
    d = min(d, length(p - vec3(0.0, y, 0.0)) - r);
    p.y -= len; p.x = abs(p.x);
    p.xy = spin(-bend) * p.xy;
    p.xz = spin(turn) * p.xz;
    len *= 0.80; r *= 0.74;
  }
  return d;
}
float edge; // how far to the next colony's plot, which a sight line must not jump
float tint; // which color a colony grew in
// 1 crust, 2 gorgonian, 3 soft coral, 4 tube sponge, 5 table coral, 6 brain coral.
vec2 reef(vec3 q) {
  float base = face(q);
  edge = 1e5;
  if (base > 2.4) return vec2(base - 1.5, 1.0);
  vec2 o = vec2(crust(q, base) * 0.85, 1.0);
  for (int k = ZERO; k < 3; k++) {
    float size = k == 0 ? 2.3 : (k == 1 ? 1.2 : 0.62);
    vec2 g = q.zy / size + vec2(0.37, 0.61) * float(k), i = floor(g), f = (g - i - 0.5) * size;
    edge = min(edge, 0.5 * size - max(abs(f.x), abs(f.y)));
    float a = hash2(i + float(k) * 40.0), b = hash2(i + 7.3 + float(k) * 11.0), kind = fract(a * 7.0), d = 1e5, id = 2.0;
    vec3 p = vec3(base - 0.12, f.x - 0.14 * size * (b - 0.5), f.y + 0.40 * size); // out of the wall, along it, up
    if (k == 0) kind = kind < 0.60 ? 0.0 : 0.7; // only fans and tables grow this large
    if (kind < 0.54) {
      bool level = kind < 0.34;
      float grow = 0.35 + 0.5 * b;
      vec3 l = vec3(spin(-grow) * p.zx, p.y + 0.35 * (b - 0.5) * p.x);
      l.xy += 0.13 * size * (vec2(noise(l.xy * 3.4 / size + a * 60.0), noise(l.xy * 3.4 / size + a * 60.0 + 9.0)) - 0.5);
      l.xy += 0.03 * size * (vec2(noise(l.xy * 12.0 / size + a * 60.0), noise(l.xy * 12.0 / size + a * 30.0)) - 0.5);
      id = level ? 2.0 : 3.0;
      d = tree(l, size * (level ? 0.215 : 0.17), size * (level ? 0.017 : 0.045), level ? 0.40 : 0.52, level ? 0.0 : 1.25, level ? 7 : 6);
      if (!level) d -= 0.010 * size * noise(q * 60.0);
    } else if (kind < 0.69) {
      // Tubes in a clump, open at the top.
      id = 4.0;
      for (int j = ZERO; j < 4; j++) {
        float w = 1.9 * float(j) + a * 9.0, tall = size * (0.42 + 0.36 * fract(a * 13.0 + 0.37 * float(j)));
        vec2 off = 0.13 * size * vec2(cos(w), sin(w));
        vec3 s = p - vec3(0.20 * size + off.x, off.y, 0.0);
        s.xy -= off * s.z * 1.6 / size;
        float thick = size * 0.058 * (0.8 + 0.5 * s.z / tall + 0.10 * sin(s.z * 46.0 / size)), wall = length(s.xy) - thick;
        d = min(d, max(max(wall, -s.z), max(s.z - tall, -max(wall + 0.022 * size, 0.55 * tall - s.z))) * 0.8);
      }
    } else if (kind < 0.90) {
      // Tables of staghorn, one over another, their rims in fingers.
      id = 5.0;
      for (int j = ZERO; j < 2; j++) {
        vec3 s = p - size * vec3(0.30 - 0.08 * float(j), 0.0, 0.26 + 0.27 * float(j));
        float far = length(s.xy), w = atan(s.y, s.x), wide = size * (0.36 - 0.10 * float(j));
        wide *= 0.70 + 0.45 * noise(vec2(w * 1.3 + a * 40.0, float(j))) + 0.16 * noise(vec2(w * 7.0 + a * 90.0, far * 9.0 / size));
        float top = s.z - 0.45 * far * far / size - 0.05 * size * (noise(s.xy * 5.0 / size + a * 20.0) - 0.5);
        d = min(d, max(far - wide, abs(top) - 0.013 * size - 0.014 * size * noise(s.xy * 34.0 / size)) * 0.7);
        d = min(d, stick(s, vec3(0), size * vec3(-0.34, 0.0, -0.22), size * 0.045));
      }
    } else {
      id = 6.0;
      d = length(p - size * vec3(0.10, 0.0, 0.36)) - 0.30 * size;
      d += 0.020 * smoothstep(0.16, 0.0, abs(noise(q * 15.0 + 1.5 * noise(q * 6.0)) - 0.5));
      d *= 0.8;
    }
    if (d < o.x) { o = vec2(d, id); tint = b; }
  }
  return o;
}

// The humpback, thirteen meters: z toward the head, y up in its own space.
vec3 WHALE;
mat3 swim;
float whale(vec3 q) {
  float beat = 0.35 * sin(0.45 * uTime + 0.6), u = clamp((6.5 - q.z) / 12.4, 0.0, 1.0);
  q.y -= 0.85 - 2.7 * (u - 0.42) * (u - 0.42) - (0.35 + beat) * u * u * u * 1.6;
  vec3 m = vec3(abs(q.x), q.yz);
  // Slim head, deep chest, a long taper to the tail.
  float wide = 1.42 * pow(smoothstep(-0.015, 0.36, u), 0.55) * (1.0 - 0.90 * pow(smoothstep(0.34, 1.02, u), 0.9));
  float up = wide * mix(0.74, 1.0, smoothstep(0.10, 0.42, u)), down = wide * (1.0 + 0.24 * smoothstep(0.02, 0.16, u) * smoothstep(0.55, 0.22, u));
  up = mix(up, wide * 1.35, smoothstep(0.7, 1.0, u)); down = mix(down, wide * 1.35, smoothstep(0.7, 1.0, u));
  vec2 r = vec2(wide, q.y > 0.0 ? up : down), e = q.xy / max(r, 0.02);
  float body = max((length(e) - 1.0) * min(r.x, r.y) * 0.8, abs(q.z) - 6.5);
  // The throat's pleats, and the knobs along the jaw.
  float under = smoothstep(0.05, -0.45, e.y) * smoothstep(0.50, 0.40, u) * smoothstep(0.02, 0.07, u);
  body += 0.035 * under * sin(atan(q.x, -q.y - 0.02) * 30.0);
  vec3 b = vec3(abs(m.x - 0.55 * wide), q.y - 0.62 * up, mod(q.z, 0.55) - 0.275);
  if (u < 0.22 && u > 0.02) body = smin(body, length(b) - 0.07, 0.10);
  // Its long arms, swept back, knobbed along the leading edge.
  vec3 f = m - vec3(0.85, -0.75, 2.3);
  const vec3 reach = vec3(0.745, -0.60, -0.29), fore = vec3(0.24, -0.165, 0.957);
  float s = dot(f, reach), k = dot(f, fore) + 0.075 * s * s - 0.10 * s, h = dot(f, cross(reach, fore)) + 0.022 * s * s;
  float x = clamp(s / 4.5, 0.0, 1.0), broad = 0.03 + 0.64 * sqrt(1.0 - x * x * x * x) * mix(1.0, 0.55, x);
  if (k > 0.0) broad += 0.05 * sin(s * 8.0) * smoothstep(0.4, 1.0, s);
  float arms = fin(s, k, h, 4.5, broad, 0.15 * (1.0 - 0.6 * x));
  // The flukes, pitched into the stroke: swept tips, a notch in the middle.
  x = clamp(m.x / 2.5, 0.0, 1.0);
  float front = -5.30 - 0.42 * m.x - 0.13 * m.x * m.x, rear = -6.38 - 0.62 * x + 0.30 * smoothstep(0.35, 0.0, m.x) - 0.30 * sin(3.14159 * x);
  float flukes = fin(m.x, q.z - 0.5 * (front + rear), (q.y + 0.04 * m.x * m.x - 0.62 * (q.z + 5.5)) * 0.85, 2.42, max(0.5 * (front - rear), 0.02), 0.11 * (1.0 - 0.7 * x));
  // A small hooked fin on its hump.
  float hook = q.y - up; x = clamp(hook / 0.42, 0.0, 1.0);
  float back = fin(hook, q.z + 1.75 + 0.75 * hook, q.x, 0.42, 0.42 * (1.0 - x) + 0.03, 0.07);
  return smin(smin(smin(body, arms, 0.45), flukes, 0.30), back, 0.35);
}

// The diver, lying in the water, a lamp held out toward the wall.
mat3 lie;
float diver(vec3 q) {
  float kick = 0.10 * sin(1.1 * uTime), side = q.x > 0.0 ? 1.0 : -1.0;
  vec3 m = vec3(abs(q.x), q.yz);
  float d = smin(stick(q, vec3(0, 0.02, 0.24), vec3(0, 0.03, 0.02), 0.155), stick(q, vec3(0, 0.0, 0.0), vec3(0, -0.02, -0.28), 0.125), 0.1);
  d = smin(d, stick(q, vec3(0, 0.05, 0.36), vec3(0, 0.08, 0.40), 0.06), 0.06);
  // Head and mask, the tank and its valve, the hose.
  d = min(d, length((q - vec3(0, 0.11, 0.53)) * vec3(1.05, 1.0, 0.9)) - 0.115);
  d = min(d, length(max(abs(q - vec3(0, 0.08, 0.63)) - vec3(0.07, 0.04, 0.02), 0.0)) - 0.02);
  d = min(d, stick(q, vec3(0, 0.27, -0.30), vec3(0, 0.29, 0.22), 0.088));
  d = min(d, stick(q, vec3(0, 0.29, 0.22), vec3(0, 0.30, 0.34), 0.035));
  // One leg drawn up for the next kick.
  float bend = 0.07 + side * (0.09 + kick);
  vec3 knee = vec3(0.13, -0.02 - bend, -0.72), foot = vec3(0.12, 0.03 + side * (0.09 - kick), -1.14);
  d = smin(d, stick(m, vec3(0.09, -0.03, -0.30), knee, 0.078), 0.05);
  d = smin(d, stick(m, knee, foot, 0.055), 0.03);
  vec3 f = m - foot; float back = clamp(-f.z / 0.62, 0.0, 1.0);
  f.y -= side * 0.13 * back - side * 0.05 * back * back - 0.02 * back;
  vec3 e = vec3(abs(f.x) - 0.055 - 0.065 * back, abs(f.y) - 0.012, max(f.z, -f.z - 0.62));
  d = min(d, length(max(e, 0.0)) + min(max(e.x, max(e.y, e.z)), 0.0) - 0.012);
  // Both arms out in front, to the lamp.
  d = smin(d, stick(m, vec3(0.17, 0.02, 0.24), vec3(0.22, -0.15, 0.48), 0.050), 0.05);
  d = min(d, stick(m, vec3(0.22, -0.15, 0.48), vec3(0.05, -0.10, 0.80), 0.042));
  return min(d, stick(q, vec3(0, -0.09, 0.78), vec3(0, -0.09, 0.94), 0.055));
}

// Fish: sheets of them at several distances, turning together; orange ones keep close to the coral.
float fish(vec3 ro, vec3 rd, float end, out vec3 on) {
  on = vec3(0.0);
  for (int k = ZERO; k < 20; k++) {
    bool close = k < 7;
    float z = close ? 6.4 + 0.52 * float(k) : 9.8 + 1.3 * float(k - 7), t = z / rd.z;
    if (t > end) break;
    vec3 q = ro + rd * t;
    vec2 g = q.xy + vec2((close ? 0.05 : 0.16) * uTime, 0.05 * sin(0.4 * uTime + float(k)));
    vec2 home = close ? vec2(3.0, -25.1) : vec2(2.5 + 1.2 * sin(z * 0.45), -20.2 + 2.0 * cos(z * 0.33));
    float cell = close ? 0.24 : 0.40;
    float school = close ? 0.55 * smoothstep(1.9, 0.3, length((q.xy - home) * vec2(1.0, 0.8))) : smoothstep(4.0, 0.5, length((q.xy - home) * vec2(0.85, 1.0))) * smoothstep(0.35, 0.75, noise(g * 0.55 + float(k) * 3.0) + 0.14);
    vec2 c = g / cell, i = floor(c), f = c - i - 0.5;
    float h = hash2(i + float(k) * 13.0);
    if (h > school * 0.85) continue;
    f -= 0.44 * vec2(hash2(i + 3.0 + float(k)) - 0.5, hash2(i + 5.0) - 0.5);
    // Each turns a little its own way, so some are seen nearly head-on.
    float a = 0.30 + 1.0 * (noise(g * 0.3 + float(k)) - 0.5) + 0.35 * (hash2(i + 9.0) - 0.5), turn = 0.45 + 0.55 * hash2(i + 17.0);
    f = spin(a) * f / (0.17 + 0.09 * hash2(i + 11.0)) / vec2(turn, 1.0);
    f.y += 0.05 * sin(f.x * 3.0 + 4.0 * uTime + h * 40.0);
    float x = f.x, body = abs(f.y + 0.03) - 0.27 * sqrt(max(1.0 - x * x, 0.0)) * (0.78 - 0.32 * x) - 0.02;
    if (abs(x) > 1.0) body = 1.0;
    float tail = max(abs(abs(f.y) - 0.62 * (x - 0.86)) - 0.075, abs(x - 1.10) - 0.26);
    float dorsal = max(abs(f.y - 0.25 + 0.10 * abs(x)) - 0.07, abs(x - 0.05) - 0.42);
    if (min(min(body, tail), dorsal) < 0.0) { on = vec3(f, close ? 1.0 : 0.0); return t; }
  }
  return 1e5;
}

// The diver's breath: silver beads that swell and flatten as they climb.
float bubbles(vec3 ro, vec3 rd, float end, out vec2 where) {
  where = vec2(0.0);
  float best = 1e5, t0 = DIVER.z / rd.z;
  vec3 q = ro + rd * t0 - DIVER;
  if (abs(q.x - 0.7) > 2.2 || q.y < -0.3 || q.y > 9.5) return best;
  for (int k = ZERO; k < 70; k++) {
    float a = hash1(float(k) + 2.0), puff = floor(a * 4.0) / 4.0 + 0.16 * hash1(float(k) + 5.0), life = fract(puff + 0.045 * uTime), up = life * 9.0;
    float small = hash1(float(k) + 91.0), size = (0.010 + 0.040 * small * small * small) * (1.0 + 0.10 * up);
    vec3 at = DIVER + vec3(0.62 + 0.014 * up * up, 0.20 + up + 0.4 * size, -0.05);
    float spread = 0.05 + 0.055 * up;
    at.xz += spread * 2.0 * (vec2(hash1(float(k) + 31.0), hash1(float(k) + 57.0)) - 0.5) + 0.07 * vec2(sin(up * 2.0 + uTime + a * 9.0), cos(up * 1.7 + a * 5.0));
    float s = dot(at - ro, rd);
    vec3 off = ro + rd * s - at;
    vec2 e = vec2(off.x + 0.3 * off.z, off.y * mix(1.1, 1.9, small)) / size;
    e.y += 0.35 * e.x * e.x * small; // the big ones are caps
    if (dot(e, e) < 1.0 && s < end && s < best) { best = s; where = e; }
  }
  return best;
}

// The surface from below: sky through its round window, the deep mirrored beyond it.
vec3 surface(vec3 q, vec3 rd) {
  vec2 e = vec2(0.05, 0.0), x = q.xz * 0.40 + 0.08 * uTime;
  x += 0.35 * vec2(noise(x * 0.8), noise(x * 0.8 + 5.0));
  float h = cloudy(x, 6);
  vec3 n = normalize(vec3((h - cloudy(x + e, 6)) * 2.6, 1.0, (h - cloudy(x + e.yx, 6)) * 2.6) + 0.02 * randSphere());
  vec3 up = refract(rd, -n, 1.333);
  vec3 deep = srgb(0x0b5c96) * 0.42;
  if (dot(up, up) < 0.1) return deep;
  float c = dot(up, n), fr = 0.02 + 0.98 * pow(1.0 - max(c, 0.0), 5.0);
  vec3 day = srgb(0xbfe6ff) * 1.15 + srgb(0xfff2d8) * 26.0 * pow(max(dot(up, normalize(vec3(0.07, 0.70, 0.71))), 0.0), 60.0);
  return mix(day, deep, fr);
}

vec3 scene(vec2 p, vec2 uv) {
  p.x = -p.x;
  vec3 z = normalize(vec3(-0.84, 0.10, -0.40)), x = normalize(cross(vec3(0.05, 1.0, -0.22), z));
  swim = mat3(x, cross(z, x), z);
  WHALE = mix(vec3(-4.7, -13.0, 22.0), vec3(-2.3, -11.0, 25.0), uPoster);
  z = normalize(vec3(0.95, 0.06, -0.20)); x = normalize(cross(vec3(0, 1, 0), z));
  lie = mat3(x, cross(z, x), z);
  vec3 ro = EYE, to = ro + mix(vec3(0.2, 4.6, 16.0), vec3(2.2, 2.6, 16.0), uPoster);
  vec3 rd = ray(p, ro, to, mix(0.84, 0.74, uPoster));

  // Fish, and the diver's breath.
  vec3 scale;
  vec2 air;
  float tf = fish(ro, rd, 60.0, scale), tb = bubbles(ro, rd, 40.0, air);

  // The wall, the whale and the diver in turn, then the nearest one's slope and shade: one loop for all, since
  // each call to a shape is compiled anew.
  float t = 1e5, id = 0.0, occ = 1.0;
  vec3 n = -rd, q = ro, g = vec3(0.0);
  int one = 0;
  for (int k = ZERO; k < 4; k++) {
    if (k == 3) {
      if (tf < t) { t = tf; id = 9.0; }
      if (tb < t && rand() < 0.30 + 0.70 * dot(air, air)) { t = tb; id = 10.0; }
      if (id < 0.5 || id > 8.5 || t > 130.0) break;
      q = ro + rd * t;
    } else one = k;
    if (k == 3) one = id < 6.5 ? 0 : (id < 7.5 ? 1 : 2);
    mat3 frame = one == 0 ? mat3(1.0) : (one == 1 ? swim : lie);
    vec3 at = one == 0 ? vec3(0.0) : (one == 1 ? WHALE : DIVER), lo = ((k == 3 ? q : ro) - at) * frame, ld = rd * frame, a;
    float u = 1.5, last = 90.0, e = 0.0007 * t + 0.001;
    if (k == 1 || k == 2) {
      float size = k == 1 ? 8.2 : 2.1, b = dot(lo, ld), h = b * b - dot(lo, lo) + size * size;
      if (h < 0.0) continue;
      u = max(-b - sqrt(h), 0.0); last = -b + sqrt(h);
    }
    for (int i = ZERO; i < 190; i++) {
      float far = i == 7 ? 0.0 : 0.10 * float((i - 3) * (i - 3));
      vec3 way = 0.5773 * (2.0 * vec3((((i + 3) >> 1) & 1), ((i >> 1) & 1), (i & 1)) - 1.0);
      if (k == 3 && i == 4) n = normalize(g);
      a = k < 3 ? lo + ld * u : lo + (i < 4 ? way * e : n * far);
      vec2 m = one == 0 ? reef(a) : vec2(one == 1 ? whale(a) : diver(a), 6.0 + float(one));
      if (k == 3) {
        if (i < 4) g += way * m.x; else occ -= max(far - m.x, 0.0) * 0.6 / (0.6 + far);
        if (i == 7) break;
        continue;
      }
      if (m.x < 0.0006 * u) { if (u < t) { t = u; id = m.y; } break; }
      u += one == 0 ? max(min(m.x * 0.75, edge + 0.03 + 0.004 * u), 0.0012 * u) : m.x * 0.75;
      if (u > min(last, t)) break;
    }
    if (k == 3) { n = frame * n; occ = clamp(occ, 0.08, 1.0); }
  }

  float roof = rd.y > 0.001 ? -ro.y / rd.y : 1e5, end = min(min(t, roof), 130.0);
  vec3 c = vec3(0.0);
  q = ro + rd * end;
  vec3 lampAt = DIVER + lie * vec3(0, -0.09, 0.96), lampTo = normalize(vec3(0.95, -0.03, -0.22));
  if (t < roof && t < 130.0) {
    vec3 base = srgb(0x1a2a34);
    float gain = 1.0, soft = 0.0;
    if (id < 6.5) {
      // True colors, which only the lamp can show: a patchwork of crusts under the colonies.
      float a = rough(q * 1.1 + 0.5 * patchy, 4), b = rough(q * 1.5 + 30.0, 4), fleck = noise(q * 38.0);
      base = mix(srgb(0x6e543c), srgb(0xb05468), smoothstep(0.40, 0.56, a));
      base = mix(base, srgb(0x7c5a94), 0.8 * smoothstep(0.42, 0.34, a) * smoothstep(0.4, 0.5, b));
      base = mix(base, srgb(0xe06a2c), 0.9 * smoothstep(0.55, 0.61, b));
      base = mix(base, srgb(0x8a8a50), 0.7 * smoothstep(0.38, 0.32, b));
      base *= 0.6 + 0.8 * patchy;
      if (id > 1.5) {
        vec3 one = id < 2.5 ? srgb(0xd8282c) : (id < 3.5 ? srgb(0xe85a92) : (id < 4.5 ? srgb(0xf0c040) : (id < 5.5 ? srgb(0xd8a878) : srgb(0xd0a868))));
        vec3 two = id < 2.5 ? srgb(0xf49a30) : (id < 3.5 ? srgb(0xf4784a) : (id < 4.5 ? srgb(0xb070c0) : (id < 5.5 ? srgb(0x9c8ac8) : srgb(0x9a9860))));
        base = mix(one, two, step(0.55, tint));
        soft = id < 3.5 ? 0.45 : 0.10;
      }
      base *= 0.55 + 0.75 * fleck;
    } else if (id < 7.5) {
      // Slate above, white pleats below, the arms pale underneath, scarred all over.
      vec3 l = (q - WHALE) * swim, m = n * swim;
      float marks = rough(l * vec3(1.6, 1.6, 0.9), 5), belly = smoothstep(0.15, -0.55, m.y + 0.9 * (marks - 0.5));
      base = mix(srgb(0x2b3640), srgb(0x4a5a66), smoothstep(0.45, 0.7, marks));
      base = mix(base, srgb(0xeef4f4), belly * 0.9);
      base = mix(base, srgb(0xd4dee0), 0.7 * smoothstep(1.6, 2.4, abs(l.x)) * smoothstep(0.35, 0.6, marks + 0.15));
      base = mix(base, srgb(0xe8eeee), 0.6 * smoothstep(0.70, 0.78, noise(l * 5.0)));
      gain = 2.6;
    } else if (id < 8.5) { vec3 l = (q - DIVER) * lie; base = l.y > 0.19 && l.z < 0.24 ? srgb(0xe8d040) : srgb(0x20262c); gain = 1.5; }
    else if (id < 9.5) { base = scale.z > 0.5 ? mix(srgb(0xffa048), srgb(0xff5a3a), smoothstep(-0.2, 0.2, scale.y)) : mix(srgb(0xa8c4d0), srgb(0x24343c), smoothstep(-0.16, 0.06, scale.y)); n = normalize(vec3(-0.45, 0.35 + 2.0 * scale.y, -0.8)); }
    vec3 sun = srgb(0xdff4ff) * 1.5 * max(dot(n, SUN), 0.0) * shafts(q);
    vec3 amb = mix(srgb(0x06304c) * 0.42, srgb(0x4aa8dc) * 0.55, 0.5 + 0.5 * n.y) + srgb(0x3f96cc) * 0.40 * max(dot(n, normalize(vec3(-0.9, 0.2, 0.3))), 0.0);
    // By daylight at this depth every color has gone to blue-gray.
    vec3 gray = mix(vec3(dot(base, vec3(0.4, 0.4, 0.2))), base, 0.22);
    float shade = id < 6.5 ? mix(0.55, 1.0, smoothstep(5.0, 15.0, t)) : 1.0;
    c = gray * gain * (sun * 0.6 * mix(occ, 1.0, 0.4) + amb * occ * occ) * depth(q.y) * shade;
    vec3 v = q - lampAt; float far = length(v); v /= far;
    float cone = pow(smoothstep(0.58, 0.98, dot(v, lampTo)), 1.5);
    c += base * srgb(0xffe6c0) * 46.0 * cone * mix(max(dot(n, -v), 0.0), 0.6, soft) / (3.0 + far * far) * exp(-CLEAR * far) * mix(occ, 1.0, 0.25);
    if (id > 9.5) c = srgb(0xa8e4ff) * (0.10 + 0.95 * smoothstep(0.1, 0.8, air.y + 0.25 * length(air)) + 0.22 * smoothstep(0.7, 1.0, length(air))) * 0.55 + srgb(0xffe6c0) * 0.25 * smoothstep(0.0, -0.8, air.y) * exp(-max(q.y - DIVER.y, 0.0));
  } else if (roof < 130.0) c = surface(q, rd);
  c *= exp(-CLEAR * end);

  // The water itself: light scattered toward us all the way along, brighter where the shafts are.
  float ahead = max(dot(rd, SUN), 0.0), phase = 0.10 + 1.5 * pow(ahead, 9.0) + 0.42 * pow(ahead, 2.5);
  vec3 sum = vec3(0.0);
  const int N = 44;
  for (int i = ZERO; i < N; i++) {
    float a = (float(i) + rand()) / float(N), s = end * a * sqrt(a), ds = end * 1.5 * sqrt(a) / float(N);
    vec3 w = ro + rd * s;
    if (w.y > 0.0) break;
    float beam = mix(1.0, shafts(w), 0.75 * exp(w.y * 0.012));
    sum += exp(-CLEAR * s) * depth(w.y) * beam * ds;
  }
  c += sum * vec3(0.008, 0.019, 0.031) * phase * 1.25;

  // The lamp, and its light in the water.
  vec3 v = lampAt - ro; float along = dot(v, rd), off = length(v - rd * along);
  if (along < end + 0.3) c += srgb(0xffe6c0) * exp(-CLEAR * along) * (0.008 / (off * off + 0.0016) + 0.012 / (off + 0.05));
  float b = dot(rd, lampTo), e = dot(lampTo, -v), f = dot(rd, -v), k = max(1.0 - b * b, 1e-3);
  float s = clamp((e - b * f) / k, 0.0, 5.0), mid = dot(lampAt + lampTo * s - ro, rd), wide = 0.05 + 0.30 * s;
  if (mid < end) {
    float r = length(ro + rd * mid - lampAt - lampTo * s);
    c += srgb(0xffe2b8) * exp(-CLEAR * mid) * 0.05 * exp(-r * r / (wide * wide) * 1.6) / (wide + 0.12) * exp(-0.35 * s);
  }
  return c * 2.2;
}
