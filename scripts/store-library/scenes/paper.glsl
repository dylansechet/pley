// Paper Moons: a stage of cut card, sheet behind sheet, around a lit paper moon, where a girl meets the fox she folded.
// Every sheet is real: it has a place, a thickness and a cut edge, and light is traced between them.

const float D = 5.0;        // from the lens to the plane z = 0, where a sheet's point is the picture's point
const float CARD = 0.028;   // the card's thickness
const float FAR = 1e4;
const int SHEETS = 23;
// Front to back.
const float Z[SHEETS] = float[](-1.5, -0.74, -0.56, -0.42, -0.20, 0.0, 0.17, 0.34, 0.52, 0.7, 0.76, 0.9, 0.98, 1.05, 1.13, 1.24, 1.35, 1.47, 1.60, 1.76, 1.87, 1.93, 2.12);
const int LEAVES = 0, HILL1 = 1, HILL2 = 2, HILL3 = 3, HUNG1 = 4, CREST = 5, GIRL = 6, KNOLL = 7, WOOD = 8, HUNG2 = 9, VILLAGE = 10, PEAKS = 11, CLOUD1 = 12, CLOUD2 = 13, SKY = 14, MOON = 19, MARE = 20, DISC = 21, GLOW = 22;
const int FOX = 40, CRANE = 50;

int part; vec4 more;         // what cut() found at its point: which part of a figure, and where on it
vec2 M; float R;            // the moon, in the picture
vec3 foxAt; float foxSize;
int O;                      // always 0, which the shader's compiler can't know, so it leaves loops as loops

void stage() {
  O = int(min(uSample, 0.0));
  M = mix(vec2(0.60, 0.20), vec2(0.0, 0.245), uPoster);
  R = mix(0.57, 0.435, uPoster);
  foxSize = mix(0.355, 0.275, uPoster);
}
float deep(int i) { return (Z[i] + D) / D; }

// ---- Shapes ----
float box(vec2 p, vec2 b) { vec2 d = abs(p) - b; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0); }
float cone(vec2 p, float w, float h) { p.x = abs(p.x); return max(dot(p - vec2(0.0, h), normalize(vec2(h, w))), -p.y); }
float seg(vec2 p, vec2 a, vec2 b, float ra, float rb) { vec2 pa = p - a, ba = b - a; float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0); return length(pa - ba * h) - mix(ra, rb, h); }
float leaf(vec2 p, float w, float h) { float b = 0.5 * h; p.y -= b; float r = (b * b + w * w) / (2.0 * w); return length(vec2(abs(p.x) + r - w, p.y)) - r; }
float star5(vec2 p, float r) {
  const vec2 k1 = vec2(0.809016994, -0.587785252), k2 = vec2(-0.809016994, -0.587785252);
  p.x = abs(p.x); p -= 2.0 * max(dot(k1, p), 0.0) * k1; p -= 2.0 * max(dot(k2, p), 0.0) * k2;
  p.x = abs(p.x); p.y -= r;
  vec2 ba = 0.5 * vec2(-k1.y, k1.x) - vec2(0, 1);
  float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
  return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}
float crescent(vec2 p, float r) { return max(length(p) - r, 0.86 * r - length(p - vec2(0.42, 0.16) * r)); }
float cloud(vec2 p, float s) {
  p /= s;
  float d = min(min(length(p - vec2(-0.55, 0.12)) - 0.26, length(p - vec2(-0.14, 0.27)) - 0.38), min(length(p - vec2(0.36, 0.17)) - 0.3, length(p - vec2(0.76, 0.06)) - 0.19));
  d = min(d, length(p - vec2(-0.88, 0.05)) - 0.16);
  return max(d, -p.y - 0.02) * s;
}

// ---- The land ----
// Each hill: its height, two waves over it, and how far and how fast it falls away from the moon. Wide, then poster.
const vec4 LAND[14] = vec4[](
  vec4(-0.83, 0.07, 1.9, 2.2), vec4(-0.66, 0.09, 1.5, 4.6), vec4(-0.50, 0.10, 1.25, 2.9), vec4(-0.385, 0.0, 1.0, 0.0), vec4(-0.355, 0.0, 1.0, 0.0), vec4(-0.37, 0.10, 2.2, -2.89), vec4(-0.31, 0.09, 1.7, -2.09),
  vec4(-0.80, 0.06, 3.1, 0.5), vec4(-0.64, 0.07, 3.4, 3.4), vec4(-0.47, 0.055, 4.2, 1.1), vec4(-0.22, 0.0, 1.0, 0.0), vec4(-0.195, 0.0, 1.0, 0.0), vec4(-0.19, 0.08, 3.2, -1.57), vec4(-0.13, 0.07, 2.7, -1.07));
const vec4 ROLL[14] = vec4[](
  vec4(0.03, 4.1, 0.0, 0.0), vec4(0.025, 3.7, 0.0, 0.0), vec4(0.02, 4.3, 0.0, 0.0), vec4(0.012, 5.0, 0.20, 1.3), vec4(0.014, 4.0, 0.17, 1.0), vec4(0.03, 5.1, 0.0, 0.0), vec4(0.02, 6.3, 0.0, 0.0),
  vec4(0.02, 6.1, 0.0, 0.0), vec4(0.02, 7.7, 0.0, 0.0), vec4(0.015, 8.3, 0.0, 0.0), vec4(0.008, 9.0, 0.17, 3.0), vec4(0.01, 8.0, 0.14, 2.4), vec4(0.02, 9.1, 0.0, 0.0), vec4(0.014, 11.0, 0.0, 0.0));
int row(int i) { return (i <= HILL3 ? i - 1 : i == CREST ? 3 : i == KNOLL ? 4 : i == WOOD ? 5 : 6) + (uPoster > 0.5 ? 7 : 0); }
float hill(int i, float x) {
  int k = row(i);
  vec4 a = LAND[k], b = ROLL[k];
  float c = x - M.x;
  return a.x + a.y * sin(x * a.z + a.w) + b.x * sin(x * b.y) - b.z * (1.0 - exp(-c * c * b.w));
}
// A row of trees on a hill: pines of cut tiers, and leaf-shaped ones with their veins cut out.
float flowers(vec2 s, int i) {
  float cell = floor(s.x / 0.075), h = hash1(cell * 3.7 + float(i) * 11.0), x = (cell + 0.3 + 0.4 * hash1(cell * 1.3 + float(i))) * 0.075;
  float tall = 0.05 + 0.05 * hash1(cell * 9.1), y = hill(i, x) - 0.01;
  vec2 q = s - vec2(x, y);
  if (h > 0.34) return 1.0;
  q.x += 0.1 * q.y * sin(cell);
  float d = min(max(abs(q.x) - 0.0026, max(-q.y, q.y - tall)), leaf(TURN * vec2(abs(q.x), q.y - 0.3 * tall) * vec2(1, 1), 0.006, 0.026));
  if (d < 0.0) part = 4;
  q.y -= tall;
  float a = atan(q.y, q.x) + cell, e = length(q) - 0.0165 * (0.78 + 0.22 * cos(a * 5.0));
  if (e < d) { d = e; part = length(q) < 0.005 ? 3 : h < 0.13 ? 1 : 2; }
  return d;
}
float trees(vec2 s, int i, float every, float size, float clear) {
  float cell = floor(s.x / every), h = hash1(cell * 7.3 + float(i) * 19.0);
  float x = (cell + 0.5 + 0.36 * (hash1(cell * 3.1 + float(i)) - 0.5)) * every;
  if (h < 0.24 || abs(x - M.x) < clear) return 1.0;
  float tall = size * (0.65 + 0.7 * hash1(cell * 5.7 + float(i) * 3.0));
  vec2 q = vec2(s.x - x, s.y - hill(i, x) + 0.02 * size);
  float d = box(q - vec2(0.0, 0.1 * tall), vec2(0.022 * tall, 0.12 * tall));
  if (h < 0.72) {
    for (int k = O; k < 4; k++) { float f = float(k); d = min(d, cone(q - vec2(0.0, tall * (0.16 + 0.19 * f)), tall * (0.235 - 0.043 * f), tall * (0.33 - 0.025 * f))); }
  } else {
    float l = leaf(q - vec2(0.0, 0.14 * tall), 0.2 * tall, 0.86 * tall);
    float y = q.y / tall, vein = abs(fract((y - abs(q.x) / tall * 0.9) * 11.0) - 0.5) / 11.0 * tall - 0.007 * tall;
    vein = max(vein, max(l + 0.035 * tall, 0.014 * tall - abs(q.x)));
    d = min(d, max(l, -vein));
  }
  return d;
}
const vec3 HOUSES[5] = vec3[](vec3(-0.17, 0.052, 0.075), vec3(-0.055, 0.045, 0.115), vec3(0.055, 0.055, 0.07), vec3(0.165, 0.04, 0.095), vec3(0.255, 0.045, 0.06));
vec2 village() { return mix(vec2(1.36, 0.0), vec2(0.47, 0.0), uPoster); }
float houses(vec2 s) {
  float d = 1.0;
  vec2 v = village();
  for (int k = O; k < 5; k++) {
    vec3 h = HOUSES[k] * mix(1.0, 0.7, uPoster);
    vec2 q = s - vec2(v.x + h.x, hill(VILLAGE, v.x + h.x) - 0.02);
    float wall = box(q - vec2(0.0, 0.5 * h.z), vec2(h.y * 0.8, 0.5 * h.z)), roof = min(cone(q - vec2(0.0, h.z), h.y * 1.15, h.y * (k == 1 ? 2.6 : 1.3)), box(q - vec2(h.y * 0.45, h.z + 0.6 * h.y), vec2(0.007, 0.028)));
    float pane = min(box(vec2(abs(q.x) - h.y * 0.36, q.y - h.z * 0.62), vec2(h.y * 0.17, h.z * 0.17)), box(q - vec2(0.0, h.z + h.y * 0.3), vec2(h.y * 0.13)));
    float e = min(wall, roof);
    if (e < d) { d = e; part = pane < 0.0 ? 1 : roof < 0.0 ? 2 : 3; }
  }
  return d;
}
float peaks(vec2 s) {
  float d = 1.0;
  for (int k = O; k < 7; k++) {
    float f = float(k), x = mix(-1.75 + 0.6 * f, -0.75 + 0.25 * f, uPoster) + 0.12 * (hash1(f * 3.7) - 0.5);
    float h = mix(0.28, 0.16, uPoster) * (0.75 + 0.8 * hash1(f * 9.1 + 2.0));
    vec2 q = s - vec2(x, M.y - R - 0.06);
    float t = cone(q, h * 1.15, h);
    if (t < d) { d = t; more = vec4(q / h, f, 0.0); part = q.x + 0.05 * h * sin(q.y * 9.0 / h) - 0.12 * (h - q.y) < 0.0 ? 0 : 1; }
  }
  return d;
}

// ---- What hangs on threads: folded stars and little moons. x, y, size, kind (0 star, 1 moon) ----
const int HANGING = 7;
const vec4 HUNG[28] = vec4[](
  vec4(-0.60, 0.50, 0.060, 0), vec4(1.56, 0.34, 0.058, 0), vec4(-0.17, 0.62, 0.105, 1), vec4(-1.42, 0.36, 0.062, 1), vec4(9), vec4(9), vec4(9),
  vec4(-1.02, 0.66, 0.040, 0), vec4(-0.36, 0.22, 0.034, 0), vec4(1.49, 0.76, 0.050, 1), vec4(0.16, 0.86, 0.034, 0), vec4(-0.78, 0.10, 0.028, 0), vec4(1.70, 0.74, 0.03, 0), vec4(-1.62, 0.74, 0.036, 0),
  vec4(-0.53, 0.50, 0.050, 0), vec4(0.55, 0.36, 0.044, 0), vec4(0.33, 0.83, 0.075, 1), vec4(9), vec4(9), vec4(9), vec4(9),
  vec4(-0.19, 0.84, 0.042, 1), vec4(0.10, 0.88, 0.028, 0), vec4(-0.60, 0.08, 0.030, 0), vec4(0.57, 0.68, 0.030, 0), vec4(9), vec4(9), vec4(9));
float hanging(vec2 s, int i) {
  float d = 1.0; part = 0;
  int from = (i == HUNG1 ? 0 : HANGING) + (uPoster > 0.5 ? 2 * HANGING : 0);
  for (int k = O; k < HANGING; k++) {
    vec4 h = HUNG[from + k];
    if (h.x > 5.0) break;
    float swing = 0.02 * sin(uTime * 0.6 + h.x * 9.0), turn = 0.25 * h.x + 0.5 * sin(uTime * 0.35 + h.y * 17.0 + h.x * 5.0);
    vec2 o = s - h.xy; o.x -= swing * h.z * 3.0;
    float thread = max(abs(o.x + (h.w > 0.5 ? 0.55 * h.z : 0.0)) - 0.0010, h.z * 0.82 - o.y);
    if (thread < d) { d = thread; part = 0; }
    vec2 f = vec2(o.x / cos(turn), o.y);
    float e = h.w > 0.5 ? crescent(TURN * f, h.z) : star5(f, h.z);
    if (e < d) { d = e; part = h.w > 0.5 ? 1 : 2; more = vec4(f / h.z, turn, 0.0); }
  }
  return d;
}

// ---- The girl, about one unit tall, her hand held up to the fox: paper on paper, from the back to the front ----
// 0 scarf's end, 1 legs, 2 boots, 3 coat, 4 face, 5 hair, 6 scarf, 7 sleeves, 8 hands
vec3 girlAt;
const vec2 HEAD = vec2(0.035, 0.805);
vec2 nod(vec2 q) { q -= HEAD + vec2(-0.02, -0.10); return vec2(0.956 * q.x + 0.292 * q.y, -0.292 * q.x + 0.956 * q.y) + vec2(-0.02, -0.10); } // looking up
float piece(vec2 q, int k) {
  if (k == 0) { float a = 0.03 * sin(uTime); return min(seg(q, vec2(-0.05, 0.665), vec2(-0.32, 0.635 + a), 0.026, 0.044), seg(q, vec2(-0.05, 0.655), vec2(-0.25, 0.535 + 0.6 * a), 0.024, 0.038)); }
  if (k == 1) return min(seg(q, vec2(-0.065, 0.06), vec2(-0.05, 0.3), 0.030, 0.034), seg(q, vec2(0.075, 0.06), vec2(0.05, 0.3), 0.030, 0.034));
  if (k == 2) { q.x = q.x > 0.012 ? q.x - 0.142 : q.x; return max(min(seg(q, vec2(-0.066, 0.115), vec2(-0.066, 0.03), 0.041, 0.040), seg(q, vec2(-0.066, 0.026), vec2(-0.010, 0.022), 0.036, 0.032)), -q.y - 0.006); }
  if (k == 3) { float y = clamp((q.y - 0.19) / 0.47, 0.0, 1.0); return max(abs(q.x + 0.012 * (1.0 - y)) - mix(0.225, 0.082, pow(y, 0.85)), max(0.19 + 0.010 * cos(q.x * 26.0) - q.y, q.y - 0.67)) * 0.94 - 0.008; }
  if (k == 4) { q = nod(q); return smin(length(q) - 0.128, length(q - vec2(0.131, -0.012)) - 0.013, 0.02); }
  if (k == 5) {
    // A bob that hugs her face like a crescent moon, and a bun.
    q = nod(q);
    float cap = max(length(q - vec2(-0.006, 0.008)) - 0.146, 0.118 - length(q - vec2(0.068, -0.045)));
    cap = min(cap, seg(q, vec2(-0.105, 0.0), vec2(-0.088, -0.095), 0.036, 0.030));
    return min(cap, length(q - vec2(-0.115, 0.158)) - 0.064);
  }
  if (k == 6) return seg(q, vec2(-0.075, 0.672), vec2(0.105, 0.668), 0.034, 0.030);
  if (k == 7) return min(seg(q, vec2(0.045, 0.585), vec2(0.225, 0.815), 0.050, 0.037), seg(q, vec2(-0.060, 0.585), vec2(-0.165, 0.405), 0.046, 0.036));
  return min(seg(q, vec2(0.245, 0.842), vec2(0.268, 0.872), 0.029, 0.024), length(q - vec2(-0.180, 0.378)) - 0.027);
}
float girl(vec2 q) {
  float d = 9.0;
  for (int k = O; k < 9; k++) { float e = piece(q, k); if (e < d || e < 0.0) { d = min(d, e); part = k; } }
  return d;
}

// ---- A sheet's cut: how far the point is outside it ----
float ring(vec2 s, int k) {
  float f = float(k);
  vec2 o = s - M;
  vec2 a = normalize(o);
  float r = R + mix(1.0, 0.43, uPoster) * (0.09 + 0.155 * f + 0.042 * f * f);
  r += mix(1.0, 0.75, uPoster) * (0.035 + 0.05 * f) * (noise(a * (1.7 + 0.2 * f) + 7.0 + f * 5.3) * 2.0 - 1.0) + (0.012 + 0.008 * f) * sin(atan(o.y, o.x) * (5.0 + f) + f * 2.0);
  return r - length(o);
}
const vec3 CRATERS[13] = vec3[](vec3(-0.38, 0.36, 0.19), vec3(0.26, 0.50, 0.12), vec3(0.44, 0.06, 0.16), vec3(-0.04, 0.12, 0.085), vec3(-0.62, -0.06, 0.09), vec3(0.0, 0.76, 0.06), vec3(0.68, 0.38, 0.055), vec3(-0.16, -0.32, 0.13), vec3(-0.08, 0.47, 0.04), vec3(0.16, 0.26, 0.035), vec3(-0.70, 0.30, 0.045), vec3(0.72, -0.18, 0.07), vec3(-0.30, 0.68, 0.05));
float craters(vec2 q, float grow) {
  float d = 9.0;
  for (int k = O; k < 13; k++) {
    vec3 c = CRATERS[k];
    vec2 o = q - c.xy;
    d = min(d, length(o) - c.z * grow * (1.0 + 0.055 * sin(atan(o.y, o.x) * 3.0 + float(k) * 2.0)));
  }
  return d;
}
// Clouds: where they lie from the moon, their size, and which way they face.
const vec4 CLOUDS[12] = vec4[](
  vec4(-0.70, -0.26, 0.25, 1), vec4(0.74, 0.16, 0.25, 1), vec4(-1.52, -0.06, 0.27, -1), vec4(0.60, 0.50, 0.15, -1), vec4(-0.52, 0.36, 0.15, 1), vec4(9, 0, 0.1, 1),
  vec4(-0.43, -0.17, 0.160, 1), vec4(0.45, 0.10, 0.150, 1), vec4(-0.50, 0.34, 0.12, -1), vec4(0.36, 0.33, 0.100, -1), vec4(-0.33, 0.18, 0.085, 1), vec4(9, 0, 0.1, 1));
float cut(int i, vec2 s) {
  if (i == LEAVES) {
    // Sprays of leaves out of focus in the near corners.
    float d = 1.0, side = s.x < 0.0 ? -1.0 : 1.0, size = mix(1.0, 0.6, uPoster);
    vec2 q = (vec2(abs(s.x) - mix(1.86, 0.70, uPoster), s.y + mix(1.16, 1.10, uPoster))) / size;
    for (int k = O; k < 5; k++) {
      float f = float(k), a = -0.25 + 0.36 * f + 0.12 * side + 0.015 * sin(uTime * 0.7 + f), c = cos(a), n = sin(a), long_ = 0.70 - 0.09 * abs(f - 1.4 - 0.5 * side);
      vec2 u = vec2(c * q.x + n * q.y, -n * q.x + c * q.y);
      float l = leaf(u, 0.095, long_), vein = abs(fract((u.y - abs(u.x) * 0.9) * 13.0) - 0.5) / 13.0 - 0.006;
      l = max(l, -max(vein, max(l + 0.018, 0.009 - abs(u.x))));
      if (l < 0.0) part = 2 * k + (u.x < 0.0 ? 0 : 1);
      d = min(d, l);
    }
    return d * size;
  }
  if (i <= HILL3 || i == CREST || i == KNOLL || i == WOOD) {
    float d = (s.y - hill(i, s.x)) * 0.94;
    vec3 t = i == HILL2 ? mix(vec3(0.24, 0.27, 0.3), vec3(0.24, 0.17, 0.3), uPoster) : i == HILL3 ? mix(vec3(0.17, 0.2, 0.62), vec3(0.17, 0.15, 0.36), uPoster) : mix(vec3(0.12, 0.16, 0.6), vec3(0.085, 0.1, 0.42), uPoster);
    part = 0;
    if (d < 0.0 || i == CREST || i == KNOLL) return d;
    float e = i == HILL1 || d > 1.4 * t.y ? 1.0 : trees(s, i, t.x, t.y, t.z);
    if (e < 0.0) return e;
    if (i <= HILL2 && d < 0.13) d = min(d, flowers(s, i));
    return min(d, e);
  }
  if (i == HUNG1 || i == HUNG2) return hanging(s, i);
  if (i == GIRL) return girl((s - girlAt.xy) / girlAt.z) * girlAt.z;
  if (i == VILLAGE) { float d = (s.y - hill(i, s.x)) * 0.94, e = houses(s); if (d < e || d < 0.0) part = 0; return min(d, e); }
  if (i == PEAKS) return peaks(s);
  if (i == CLOUD1 || i == CLOUD2) {
    float d = 1.0;
    for (int k = O; k < 3; k++) {
      vec4 c = CLOUDS[k + (i == CLOUD2 ? 3 : 0) + (uPoster > 0.5 ? 6 : 0)];
      vec2 q = s - M - c.xy; q.x = (q.x + 0.02 * sin(uTime * 0.2 + c.x * 9.0)) * c.w;
      float e = cloud(q, c.z);
      if (e < d) { d = e; more = vec4(q / c.z, c.z, c.w); }
    }
    return d;
  }
  if (i >= SKY && i < SKY + 5) return ring(s, SKY + 4 - i);
  vec2 q = (s - M) / R;
  float round_ = length(q) - 1.0 - 0.006 * sin(atan(q.y, q.x) * 9.0);
  if (i == MOON || i == MARE) return max(round_ + (i == MARE ? 0.03 : 0.0), -craters(q, i == MARE ? 0.62 : 1.0)) * R;
  if (i == DISC) return (round_ + 0.05) * R;
  return -1.0;
}

// ---- Folded animals: triangles, the near half of each; the far half is its mirror ----
const vec3 W = vec3(-0.22, 0.97, 0.0), B = vec3(0.10, 0.89, 0.0), H = vec3(0.40, 0.95, 0.0), Sh = vec3(-0.18, 0.60, -0.24), Be = vec3(0.09, 0.55, -0.17), Hs = vec3(0.38, 0.60, -0.25), U = vec3(0.09, 0.45, 0.0), Rp = vec3(0.62, 0.76, 0.0), Rb = vec3(0.56, 0.46, 0.0),
  C1 = vec3(-0.49, 0.62, 0.0), C2 = vec3(-0.27, 0.36, 0.0), Cr = vec3(-0.50, 1.23, 0.0), Fo = vec3(-0.85, 1.09, 0.0), No = vec3(-1.27, 0.71, 0.0), Ch = vec3(-0.98, 0.62, 0.0), Ck = vec3(-0.72, 0.84, -0.30), Jr = vec3(-0.42, 0.85, -0.08), Tf = vec3(-0.50, 0.60, -0.24),
  T0 = vec3(0.50, 0.84, 0.0), P1 = vec3(0.80, 1.03, 0.0), P2 = vec3(1.00, 1.36, 0.0), L1 = vec3(0.86, 0.58, 0.0), L2 = vec3(1.36, 0.98, 0.0), Tt = vec3(1.16, 1.86, 0.0), M1 = vec3(0.86, 0.80, -0.22), M2 = vec3(1.17, 1.16, -0.26);
const int FOXES = 34, CRANES = 11;
const vec3 FOLDS[(FOXES + CRANES) * 3] = vec3[](
  W, B, Sh, B, Be, Sh, B, Hs, Be, B, H, Hs,                                        // 0-3 the body
  Sh, Be, C2, Be, U, C2, Be, Hs, U,                                                // 4-6 underneath
  W, Sh, Jr, Sh, C1, Jr, C1, C2, Sh, W, Jr, Cr,                                    // 7-10 the neck; 8, 9 the bib
  Cr, Fo, Ck, Fo, No, Ck, No, Ch, Ck, Ch, Tf, Ck, Cr, Ck, Jr, Ck, Tf, Jr,          // 11-16 the head
  vec3(-0.80, 1.12, -0.06), vec3(-0.45, 1.13, -0.18), vec3(-0.45, 1.72, -0.23),    // 17 the ear
  vec3(-0.71, 1.15, -0.12), vec3(-0.53, 1.15, -0.18), vec3(-0.475, 1.55, -0.235),  // 18 its lining
  T0, P1, M1, T0, M1, L1, P1, P2, M2, P1, M2, M1, L1, M1, M2, L1, M2, L2, P2, Tt, M2, L2, M2, Tt, // 19-26 the tail; 25, 26 its tip
  vec3(-0.37, 0.60, -0.15), vec3(-0.04, 0.57, -0.205), vec3(-0.21, 0.0, -0.18), vec3(-0.21, 0.0, -0.18), vec3(-0.20, 0.12, -0.16), vec3(-0.34, 0.0, -0.21), // 27, 28 a front leg
  vec3(0.13, 0.63, -0.275), vec3(0.58, 0.80, -0.22), vec3(0.54, 0.26, -0.28), vec3(0.58, 0.38, -0.265), vec3(0.37, 0.42, -0.285), vec3(0.47, 0.0, -0.24), vec3(0.47, 0.0, -0.24), vec3(0.48, 0.12, -0.22), vec3(0.34, 0.0, -0.27), // 29-31 a hind leg
  H, Rp, Hs, Rp, Rb, Hs,                                                           // 32, 33 the rump
  // The crane.
  vec3(0.26, 0.0, 0.0), vec3(0.0, 0.13, 0.0), vec3(0.0, -0.02, -0.09), vec3(0.0, 0.13, 0.0), vec3(-0.26, 0.0, 0.0), vec3(0.0, -0.02, -0.09),
  vec3(0.26, 0.0, 0.0), vec3(0.0, -0.02, -0.09), vec3(0.0, -0.17, 0.0), vec3(-0.26, 0.0, 0.0), vec3(0.0, -0.17, 0.0), vec3(0.0, -0.02, -0.09),
  vec3(0.10, 0.05, -0.03), vec3(0.16, -0.09, -0.02), vec3(0.66, 0.36, 0.0),        // the neck
  vec3(0.655, 0.372, 0.0), vec3(0.575, 0.275, -0.01), vec3(0.83, 0.255, 0.0),          // the head
  vec3(-0.10, 0.05, -0.03), vec3(-0.16, -0.09, -0.02), vec3(-0.78, 0.34, 0.0),     // the tail
  // a wing, laid out flat: y runs along it, bent up by the flap
  vec3(0.22, 0.0, -0.05), vec3(0.0, 0.0, 0.04), vec3(0.04, 0.5, 0.05), vec3(-0.22, 0.0, -0.05), vec3(0.0, 0.0, 0.04), vec3(-0.17, 0.5, -0.02),
  vec3(0.0, 0.0, 0.04), vec3(0.04, 0.5, 0.05), vec3(-0.17, 0.5, -0.02), vec3(0.04, 0.5, 0.05), vec3(-0.17, 0.5, -0.02), vec3(-0.20, 1.0, 0.0));
const int FLOCK = 5;
// Where each crane flies: x, y in the picture, z, size; and its heading, bank and the color of its paper.
const vec4 PLACES[10] = vec4[](
  vec4(-0.20, 0.27, 0.25, 0.25), vec4(1.24, 0.46, 0.45, 0.19), vec4(-0.62, 0.05, 0.45, 0.13), vec4(0.94, 0.80, 0.62, 0.12), vec4(1.56, 0.10, 0.7, 0.10),
  vec4(-0.33, 0.62, 0.3, 0.19), vec4(0.40, 0.60, 0.5, 0.125), vec4(-0.53, 0.22, 0.4, 0.095), vec4(0.56, 0.16, 0.6, 0.08), vec4(-0.02, 0.86, 0.7, 0.07));
vec4 craneAt(int k) { return PLACES[k + (uPoster > 0.5 ? 5 : 0)]; }
const vec3 FLY[FLOCK] = vec3[](vec3(0.62, 0.22, 0.95), vec3(-0.75, 0.30, 0.8), vec3(0.45, 0.10, 1.1), vec3(0.8, 0.25, 0.7), vec3(-0.55, 0.25, 1.0));

mat3 spin(vec3 a) {
  vec3 c = cos(a), s = sin(a);
  return mat3(c.x, 0, s.x, 0, 1, 0, -s.x, 0, c.x) * mat3(c.y, s.y, 0, -s.y, c.y, 0, 0, 0, 1) * mat3(1, 0, 0, 0, c.z, s.z, 0, -s.z, c.z);
}
vec3 wing(vec3 v, float c, float s) { return vec3(v.x, 0.05 + v.y * s + v.z * c - 0.16 * v.y * v.y, -0.02 - v.y * c + v.z * s); }
struct Hit { float t; int id; int tri; vec3 n; vec3 w; vec3 q; int part; vec4 more; };
void tri(vec3 ro, vec3 rd, vec3 a, vec3 b, vec3 c, int id, int k, inout Hit h) {
  vec3 e = b - a, f = c - a, g = cross(rd, f);
  float det = dot(e, g);
  if (abs(det) < 1e-7) return;
  vec3 o = ro - a, r = cross(o, e);
  float u = dot(o, g) / det, v = dot(rd, r) / det, t = dot(f, r) / det;
  if (u < 0.0 || v < 0.0 || u + v > 1.0 || t < 1e-4 || t > h.t) return;
  h.t = t; h.id = id; h.tri = k; h.n = normalize(cross(e, f)); h.w = vec3(1.0 - u - v, u, v); h.q = ro + rd * t;
}
bool near(vec3 ro, vec3 rd, vec3 c, float r) { vec3 o = c - ro; float b = max(dot(o, rd) / dot(rd, rd), 0.0); o -= rd * b; return dot(o, o) < r * r; }

/** The first thing a ray meets before t = far. rd isn't normalized. */
Hit trace(vec3 ro, vec3 rd, float far) {
  Hit h = Hit(far, -1, 0, vec3(0, 0, -1), vec3(0), vec3(0), 0, vec4(0));
  // The fox, then the cranes.
  for (int c = O; c < 1 + FLOCK; c++) {
    bool fox = c == 0;
    float f = float(c - 1), size = foxSize, flap = 0.0;
    vec3 at_ = foxAt, turn = vec3(-0.30, 0.0, 0.0);
    if (!fox) {
      vec4 a = craneAt(c - 1);
      size = a.w;
      at_ = vec3(a.xy * (a.z + D) / D + a.w * vec2(0.12 * sin(uTime * 0.3 + f), 0.16 * sin(uTime * 0.7 + f * 2.0)), a.z);
      turn = FLY[c - 1].xyz; flap = turn.z + 0.3 * sin(uTime * 1.4 + f * 1.7); turn.z = 0.22;
    }
    if (!near(ro, rd, at_ + (fox ? vec3(0.0, 0.90, 0.0) * size : vec3(0)), (fox ? 1.52 : 1.06) * size)) continue;
    mat3 m = spin(turn);
    vec3 o = (ro - at_) * m / size, d = rd * m / size;
    float cf = cos(flap), sf = sin(flap), was = h.t;
    for (int j = fox ? O : 2 * FOXES; j < (fox ? 2 * FOXES : 2 * (FOXES + CRANES)); j++) {
      int k = j >> 1;
      vec3 side = vec3(1, 1, j % 2 == 0 ? 1 : -1), a = FOLDS[k * 3], b = FOLDS[k * 3 + 1], e = FOLDS[k * 3 + 2];
      if (k > FOXES + 6) { a = wing(a, cf, sf); b = wing(b, cf, sf); e = wing(e, cf, sf); }
      if (k > 26 && k < 32 && j % 2 == 1) { float s = k < 29 ? -0.13 : -0.19; a.x += s; b.x += s; e.x += s; } // the far legs step
      if (k > 18 && k < 27) { float s = 0.05 * sin(uTime * 0.8); a.x += s * (a.x - 0.5); b.x += s * (b.x - 0.5); e.x += s * (e.x - 0.5); }
      tri(o, d, a * side, b * side, e * side, fox ? FOX : CRANE + c - 1, k, h);
    }
    if (h.t < was) h.n = m * h.n;
  }
  // The sheets, nearest first: is the point in the card's near face, and if not, does the ray meet its cut edge?
  // Then, where it did, which way the edge faces.
  bool in_ = rd.z > 0.0;
  float lean = length(rd.xy / rd.z) * CARD, d0 = 0.0;
  int j = O, look = 0;
  vec2 g = vec2(0);
  for (int turn = O; turn < 2 * SHEETS + 4; turn++) {
    if (j >= SHEETS) break;
    int i = in_ ? j : SHEETS - 1 - j;
    float t = ((in_ == (look == 0) ? Z[i] : Z[i] + CARD) - ro.z) / rd.z, k = deep(i);
    if (look == 0 && t > h.t) break;
    if (look == 0 && t < 1e-4) { j++; continue; }
    vec2 a = (ro.xy + rd.xy * t) / k, w = look == 2 ? vec2(1, 0) : look == 3 ? vec2(0, 1) : look == 4 ? vec2(-1, 0) : vec2(0, -1);
    if (look > 1) a = h.q.xy + 0.002 * w;
    float d = cut(i, a) * k;
    if (look > 1) {
      g += w * d;
      if (look == 5) { h.n = normalize(vec3(g, 1e-9)); break; }
      look++;
    } else if (d < 0.0 && !(look == 1 && part == 0 && (i == HUNG1 || i == HUNG2))) {
      if (look == 1) t -= CARD / abs(rd.z) * d / (d - d0);
      if (t > h.t) break;
      h = Hit(t, i, look, vec3(0, 0, in_ ? -1 : 1), vec3(0), vec3((ro.xy + rd.xy * t) / k, d), part, more);
      if (look == 0) break;
      look = 2;
    } else if (look == 0 && d < lean) { look = 1; d0 = d; } else { look = 0; j++; }
  }
  return h;
}

// ---- Paper ----
/** The card's tooth, and how it leans the surface. */
float tooth(vec2 q) { return fbm(q * 95.0, 3) + 0.35 * noise(q * vec2(35.0, 260.0)) + 0.35 * noise(q * vec2(240.0, 40.0) + 9.0); }
float fibers(vec2 q) {
  float s = 0.0;
  for (int k = O; k < 2; k++) {
    vec2 u = q * (13.0 + 8.0 * float(k)) + float(k) * 17.0, i = floor(u);
    float a = 6.28 * hash2(i + 4.0);
    vec2 f = fract(u) - 0.3 - 0.4 * vec2(hash2(i), hash2(i + 9.0)), d = vec2(cos(a), sin(a));
    float x = dot(f, d), y = dot(f, vec2(-d.y, d.x)) + 0.6 * x * x;
    s += smoothstep(0.022, 0.0, abs(y)) * smoothstep(0.24, 0.12, abs(x)) * (hash2(i + 2.0) - 0.4);
  }
  return s;
}
/** The color of what was hit, and the light it gives of its own. */
const vec3 CRANE_PAPER[FLOCK] = vec3[](vec3(1.0, 0.94, 0.84), vec3(1.0, 0.18, 0.13), vec3(0.20, 0.74, 0.64), vec3(0.35, 0.38, 1.0), vec3(1.0, 0.62, 0.13));
const vec3 CLOUDY = vec3(1.0, 0.86, 0.84), CREAM = vec3(1.0, 0.86, 0.64), GOLD = vec3(1.0, 0.64, 0.11);
const vec3 GIRLS[9] = vec3[](vec3(0.85, 0.53, 0.09), vec3(0.042, 0.015, 0.14), vec3(0.013, 0.37, 0.33), vec3(0.86, 0.028, 0.076), vec3(1.0, 0.58, 0.35), vec3(0.056, 0.014, 0.042), GOLD, vec3(0.95, 0.07, 0.12), vec3(1.0, 0.58, 0.35));
vec3 paint(Hit h, out vec3 own) {
  own = vec3(0);
  int i = h.id, k = h.tri;
  vec2 s = h.q.xy;
  vec3 cream = srgb(0xfff0d2), orange = srgb(0xff7a24), dark = srgb(0x4a1d3a), gold = srgb(0xffd25e);
  if (i >= CRANE) {
    vec3 col = CRANE_PAPER[i - CRANE];
    if (k == FOXES + 5) col = i == CRANE + 1 ? cream : srgb(0xff6f61);
    return col * (0.86 + 0.2 * hash1(float(k) * 3.3 + float(i)));
  }
  if (i == FOX) {
    vec3 col = orange;
    if (k >= 4 && k <= 6 || k == 8 || k == 9 || k == 13 || k == 14 || k == 25 || k == 26) col = cream;
    if (k == 7 || k == 10 || k == 15 || k == 16) col = srgb(0xe85f1a);
    if (k == 18) col = srgb(0x7c2f4a);
    if (k >= 27 && k < 32) col = mix(dark, orange, smoothstep(0.235, 0.245, h.q.y + 0.03 * sin(h.q.x * 40.0)));
    if (k == 17) col = mix(orange, dark, smoothstep(1.43, 1.44, h.q.y));
    if (k == 12 || k == 13) {
      col = mix(dark * 0.5, col, smoothstep(0.075, 0.083, length(s - vec2(-1.26, 0.715))));
      vec2 e = s - vec2(-0.90, 0.875); // the eye, shut in a smile
      if (e.y < 0.01) col = mix(dark * 0.5, col, smoothstep(0.0, 0.006, abs(length(e * vec2(1.0, 1.15)) - 0.06) - 0.012));
    }
    vec3 n = h.n.z > 0.0 ? -h.n : h.n;
    return col * (0.70 + 0.16 * hash1(float(k) * 5.1) + 0.42 * max(dot(n, vec3(-0.48, 0.70, -0.53)), 0.0));
  }
  if (i == LEAVES) return srgb(0x1f7f94) * (0.45 + 0.13 * float(h.part / 2)) * (h.part % 2 == 0 ? 1.0 : 0.66); // each folded down its middle
  if (i <= HILL2 && h.part > 0) return h.part == 1 ? srgb(0xff6f61) : h.part == 2 ? srgb(0xffe9d2) : h.part == 3 ? gold : srgb(0x2f9a94);
  if (i == HILL2 && abs(hill(i, s.x) - s.y - 0.032) < 0.0024 && fract(s.x * 24.0) < 0.62) return srgb(0xc9a8ff); // a line of stitches
  if (i == HILL1) return srgb(0x2a1f7c);
  if (i == HILL2) return srgb(0x3b2598);
  if (i == HILL3) return srgb(0x4f2cac);
  if (i == CREST) return srgb(0x6a36c4);
  if (i == KNOLL) return srgb(0x8a44d0);
  if (i == WOOD) return srgb(0xb052cc);
  if (i == VILLAGE) {
    if (h.part == 1) own = srgb(0xffc65c) * 1.5; // lamplight in the windows of home
    return h.part == 1 ? srgb(0xffd890) : h.part == 2 ? srgb(0xf0668c) : h.part == 3 ? srgb(0xffdcb8) : srgb(0xbb58c0);
  }
  if (i == PEAKS) return h.part == 0 ? srgb(0xf09cc8) : srgb(0xc068b8);
  if (i == CLOUD1 || i == CLOUD2) return CLOUDY;
  if (i == HUNG1 || i == HUNG2) return h.part == 0 ? srgb(0xd8c8f0) : gold;
  if (i == GIRL) return GIRLS[h.part];
  if (i >= SKY && i < SKY + 5) {
    int k = SKY + 4 - i;
    if (k >= 3) {
      // Stars pricked through with a pin.
      vec2 u = s * 11.0 + float(k) * 3.7, c = floor(u);
      float r = 0.012 + 0.028 * pow(hash2(c + 5.0), 3.0);
      if (hash2(c) > 0.45 && length(fract(u) - 0.2 - 0.6 * vec2(hash2(c + 1.0), hash2(c + 2.0))) < r) own = srgb(0xffe0a0) * 2.2;
    }
    return k == 0 ? srgb(0xff9a6e) : k == 1 ? srgb(0xf2598c) : k == 2 ? srgb(0xa83cc0) : k == 3 ? srgb(0x5528b4) : srgb(0x281c80);
  }
  // The moon is a lantern, lit from inside: whitest at its heart, and warmer where fewer sheets lie over the light.
  float r = length(s - M) / R, heart = smoothstep(1.25, 0.0, length(s - M - vec2(-0.12, 0.10) * R) / R), pulp = 0.86 + 0.28 * fbm(s * 9.0, 4);
  own = i == MOON ? mix(srgb(0xffb478) * 0.66, srgb(0xfff0d2) * 1.05, heart) : i == MARE ? mix(srgb(0xff9a64) * 0.50, srgb(0xffc894) * 0.66, heart) : i == DISC ? mix(srgb(0xff7450) * 0.46, srgb(0xff9a68) * 0.58, heart) : srgb(0xff9a58) * 1.25 * exp(2.4 - 2.4 * r);
  if (i == MOON) { float sea = fbm((s - M) / R * 1.7 + 5.3, 3) - 0.50; pulp *= mix(1.0, 0.84, smoothstep(-0.004, 0.004, sea)) * (1.0 + 0.22 * smoothstep(0.012, 0.0, abs(sea + 0.006))); } // seas, a thin sheet laid over
  own *= pulp;
  return i == GLOW ? srgb(0xffa060) * 0.7 : cream * vec3(0.34, 0.32, 0.27);
}

// ---- What is cut into the sheets and laid over them: how much brighter or darker it makes a point ----
const vec2 LIT = vec2(-0.6, 0.8); // which way the lamp is, over a sheet
/** A hill's card: a second and a third sheet along its slope, with ferns cut into them. */
vec3 land(int i, vec2 s) {
  float f = float(i), h = hill(i, s.x) - s.y;
  if (h < 0.0) return vec3(1.0 + 0.7 * smoothstep(0.0, 0.3, -h)); // the trees reach into the light
  float c = mix(1.22, 0.62, smoothstep(0.0, 0.42, h));
  if (i <= HILL3) {
    vec2 u = vec2(s.x + 0.07 * f, h - 0.035) / vec2(0.17, 0.125), n = floor(u); u.x += 0.5 * mod(n.y, 2.0); n = floor(u);
    vec2 q = (fract(u) - vec2(0.5, 0.86)) * vec2(0.17, 0.125) - 0.05 * vec2(hash2(n + 1.0) - 0.5, -0.4 * hash2(n + 2.0));
    float size = 0.75 + 0.5 * hash2(n + 3.0), turn = (hash2(n + 5.0) - 0.5) * 0.7; q /= size; q = mat2(cos(turn), sin(turn), -sin(turn), cos(turn)) * vec2(q.x, -q.y);
    float at = clamp(floor(q.y / 0.013 - 0.35), 0.0, 4.0); vec2 l = vec2(abs(q.x), q.y - 0.013 * at - 0.006);
    float fern = min(max(abs(q.x) - 0.0011, max(-q.y, q.y - 0.078)), min(leaf(vec2(0.62 * l.x - 0.78 * l.y, 0.78 * l.x + 0.62 * l.y), 0.0040, 0.027 - 0.0035 * at), leaf(q - vec2(0.0, 0.066), 0.0040, 0.022)));
    if (n.y >= 0.0 && hash2(n + f * 17.0) < 0.62) c *= 1.0 + 0.42 * smoothstep(0.0010, -0.0010, fern * size);
  }
  for (int k = O; k < 2; k++) {
    float e = h - (k == 0 ? 0.085 + 0.022 * sin(s.x * 4.3 + f * 2.0) : 0.215 + 0.035 * sin(s.x * 2.9 + f * 3.1));
    c *= e < 0.0 ? 1.0 - 0.42 * exp(e * 60.0) : 0.93;
    c *= 1.0 + 1.1 * smoothstep(0.0022, 0.0008, abs(e - 0.001));
  }
  return vec3(c);
}
/** A rosy cloud with a smaller, whiter one on it. */
vec3 cloudy(vec2 q, float way) {
  float e = cloud((q - vec2(0.06, 0.0)) / 0.76, 0.76);
  if (e < 0.0) return vec3(1.0 + 0.3 * smoothstep(-0.018, 0.0, e));
  e = cloud((q + LIT * vec2(way, 1.0) * 0.07 - vec2(0.06, 0.0)) / 0.76, 0.76);
  return vec3(0.90, 0.52, 0.74) * mix(vec3(0.62, 0.45, 0.66), vec3(1), smoothstep(-0.05, 0.05, e));
}
/** The girl's face, her buttons and her pocket, and the shadow each of her pieces throws on those under it. */
vec3 dressed(vec2 q, int k) {
  vec2 f = nod(q);
  vec3 was = GIRLS[k], col = was;
  if (k == 3) {
    if (abs(q.y - 0.247) < 0.015) col = CREAM;
    if (min(length(q - vec2(0.082, 0.50)), length(q - vec2(0.098, 0.385))) < 0.017) col = GOLD;
    if (abs(length(max(abs(q - vec2(-0.055, 0.345)) - vec2(0.030, 0.026), 0.0)) - 0.012) < 0.005) col *= 0.62;
  } else if (k == 4) {
    col = mix(col, vec3(1.0, 0.21, 0.19), 0.65 * smoothstep(0.036, 0.018, length(f - vec2(0.052, -0.050))));
    if (min(length((f - vec2(0.050, -0.004)) * vec2(1.35, 1.0)), length((f - vec2(0.108, -0.004)) * vec2(1.5, 1.0))) < 0.0175) col = vec3(0.03, 0.006, 0.016);
    if (abs(length(f - vec2(0.094, -0.040)) - 0.020) < 0.0045 && f.y < -0.046) col = vec3(0.39, 0.042, 0.065);
  } else if (k == 5) {
    col *= 1.0 + 1.5 * smoothstep(0.012, 0.0, abs(length(f - vec2(0.01, 0.0)) - 0.118)) * smoothstep(0.0, 0.1, f.y - f.x);
    if (abs(dot(f - vec2(-0.082, 0.112), vec2(-0.6, 0.8))) < 0.011 && length(f - vec2(-0.082, 0.112)) < 0.05) col = GOLD;
  }
  float over = 1.0, edge = 0.0;
  for (int j = O; j < 9; j++) {
    float e = piece(q + (j > k ? LIT * 0.030 : vec2(0)), j);
    if (j > k) over = min(over, smoothstep(-0.014, 0.020, e));
    if (j == k) edge = smoothstep(-0.012, -0.002, e);
  }
  return (col * mix(vec3(0.52, 0.36, 0.55), vec3(1), over) * (1.0 + 0.35 * edge) + 0.05 * edge) / was;
}
vec3 detail(Hit h) {
  int i = h.id;
  if (i == GIRL) return dressed((h.q.xy - girlAt.xy) / girlAt.z, h.part);
  if (i == CLOUD1 || i == CLOUD2) return cloudy(h.more.xy, h.more.w);
  if (i == PEAKS) { vec2 q = h.more.xy; float a = q.y - 0.68 - 0.05 * abs(fract(q.x * 4.5 + 0.3 * h.more.z) * 4.0 - 2.0); return mix(vec3(mix(0.80, 1.05, q.y)), h.part == 0 ? vec3(1.15, 1.9, 1.3) : vec3(1.35, 2.3, 1.5), smoothstep(-0.006, 0.006, a)) * (1.0 - 0.3 * smoothstep(-0.10, 0.0, a) * step(a, 0.0)); }
  if ((i >= HILL1 && i <= HILL3 || i == CREST || i == KNOLL || i == WOOD) && h.part == 0) return land(i, h.q.xy);
  return vec3(1);
}

// ---- Light ----
const vec3 LAMP = vec3(-3.9, 3.9, -7.0);  // a big warm lamp, up and to the left
const vec3 WARM = vec3(1.0, 0.80, 0.58) * 1.7;
vec3 room(vec3 d) { return mix(vec3(0.34, 0.18, 0.46), vec3(0.95, 0.66, 0.62), smoothstep(-0.6, 1.0, d.y - 0.35 * d.x)) * 0.80; }
/** Even scatterings for sample after sample, so 48 of them are enough. */
vec2 even(int k) {
  vec2 o = vec2(hash2(gl_FragCoord.xy + float(k) * 37.1), hash2(gl_FragCoord.yx + float(k) * 91.7 + 11.0));
  const vec2 A[8] = vec2[](vec2(0.7548777, 0.5698403), vec2(0.4142136, 0.7320508), vec2(0.2360680, 0.6457513), vec2(0.3166248, 0.6055513), vec2(0.1231056, 0.3588989), vec2(0.7958315, 0.3851648), vec2(0.5677644, 0.0827625), vec2(0.4031242, 0.5574385));
  return fract(o + uSample * A[k]);
}
vec3 around(vec3 n, vec2 u) { float a = 6.2831853 * u.x, z = 2.0 * u.y - 1.0; return normalize(n + 0.999 * vec3(sqrt(1.0 - z * z) * vec2(cos(a), sin(a)), z)); }

vec3 scene(vec2 p, vec2 uv) {
  stage();
  float fz = Z[CREST] + 0.09;
  foxAt = vec3((M.x + mix(0.09, 0.055, uPoster)) * (fz + D) / D, 0.0, fz);
  foxAt.y = (hill(KNOLL, foxAt.x) - 0.028) * (fz + D) / D;
  girlAt = vec3(M.x + mix(-0.432, -0.350, uPoster), 0.0, mix(0.325, 0.255, uPoster));
  girlAt.y = hill(CREST, girlAt.x) - 0.002;

  // The camera drifts a little around the fox, through an open lens.
  vec2 u = even(0);
  vec2 lens = sqrt(u.x) * vec2(cos(6.2831853 * u.y), sin(6.2831853 * u.y)) * 0.026;
  vec3 from = vec3(lens + vec2(0.16 * sin(uTime * 0.25), 0.05 * sin(uTime * 0.19)), -D);
  vec3 to = vec3(p * (0.2 + D) / D, 0.2);

  const int BOUNCES = 3;
  vec3 c = vec3(0), o = from, d = to - from, at, n, col, own, tint;
  Hit a, b;
  float far = FAR, weight = 0.0;
  // One ray a turn: what's seen, the lamp's shadow, the moon through the paper, then light bounced off the rest.
  for (int k = O; k < 3 + 2 * BOUNCES; k++) {
    bool bounce = k > 2 && k % 2 == 1;
    if (k == 1) {
      vec3 l = LAMP + 1.1 * around(vec3(0), even(1)) - at;
      weight = max(dot(n, normalize(l)), 0.0);
      o = at + n * 0.003; d = l; far = 1.0;
      if (weight <= 0.0) continue;
    } else if (k == 2) {
      if (a.id == LEAVES || a.id >= MOON && a.id <= GLOW) continue;
      vec2 e = even(2);
      vec3 m = vec3((M + R * sqrt(e.x) * vec2(cos(6.2831853 * e.y), sin(6.2831853 * e.y))) * deep(MOON), Z[MOON] - 0.01);
      vec3 l = m - at;
      float r = dot(l, l);
      weight = min(abs(dot(n, normalize(l))) * l.z / sqrt(r) * R * R / (r + 0.05), 1.6);
      o = at - n * (a.id < FOX ? CARD + 0.003 : 0.004); d = l; far = 1.0;
      if (a.tri == 1 && a.id < FOX) { o = at + n * 0.003; }
    } else if (bounce) {
      o = at + n * 0.003; d = around(n, even(3 + (k - 3) / 2)); far = FAR;
    } else if (k > 0) {
      if (b.id < 0) continue;
      vec3 q = o + d * b.t, l = LAMP + 1.1 * randSphere() - q, m = dot(b.n, d) > 0.0 ? -b.n : b.n;
      weight = max(dot(m, normalize(l)), 0.0);
      o = q + m * 0.003; d = l; far = 1.0;
      if (weight <= 0.0) continue;
    }
    Hit h = trace(o, d, far);
    vec3 hue, glow;
    if (h.id >= 0 && (k == 0 || bounce)) hue = paint(h, glow);
    if (k == 0) {
      a = h;
      if (h.id < 0) return vec3(0);
      at = o + d * h.t;
      n = dot(h.n, d) > 0.0 ? -h.n : h.n;
      col = hue; own = glow;
      // The tooth of the paper, its fibers, its worn folds and pale cut edges.
      vec2 g = h.id >= FOX ? h.q.xy * (h.id >= CRANE ? craneAt(h.id - CRANE).w : foxSize) + float(h.tri) * 3.1 : h.q.xy + float(h.id) * 5.3;
      vec3 grain = vec3(0);
      for (int j = O; j < 3; j++) grain[j] = tooth(g + 0.0022 * vec2(j == 1, j == 2));
      float g0 = grain.x;
      vec3 lean = vec3(grain.yz - g0, 0.0) * 0.36;
      if (h.id < FOX && h.tri == 1) { col = mix(col, vec3(1), 0.25) * 1.1; n = h.n; }
      else {
        n = normalize(n - lean + vec3(0.09 * (noise(g * 2.3 + 4.0) - 0.5), 0.09 * (noise(g * 2.1 + 14.0) - 0.5), 0.0));
        if (h.id < LEAVES + 1 || h.id >= CREST && h.id < MOON && h.id != HUNG2 && h.id != GIRL) col += (col * 0.45 + 0.03) * smoothstep(-0.0042, -0.0010, h.q.z);
        col *= 0.90 + 0.16 * g0 + 0.10 * (fbm(g * 5.0, 3) - 0.5);
        col = max(col + fibers(g) * 0.10 * (col + 0.03), 0.0);
        if (h.id >= FOX) { float w = min(h.w.x, min(h.w.y, h.w.z)); col = mix(col, col * 0.6 + 0.35, smoothstep(0.02, 0.0, w) * 0.4); }
        if ((h.id == HUNG1 || h.id == HUNG2) && h.part == 2) {
          // The stars' folds.
          float f = floor(atan(h.more.x, h.more.y) / 6.2831853 * 10.0), fa = (f + 0.5) * 0.6283185;
          n = normalize(vec3(0.75 * vec2(sin(fa), cos(fa)) + (mod(f, 2.0) < 1.0 ? 0.4 : -0.4) * vec2(cos(fa), -sin(fa)), -1.0) + vec3(h.more.z, 0, 0));
        }
        if (h.id == PEAKS) n = normalize(n + vec3(h.part == 0 ? -0.5 : 0.5, 0.0, 0.0));
      }
      c = own * (0.86 + 0.2 * g0);
      // Thin folds let the room's light through, and the moon's spills over what stands near it.
      if (h.id >= FOX) c += col * sqrt(col) * vec3(0.20, 0.17, 0.17);
      float off = length(at.xy / (at.z + D) * D - M) - R;
      c += srgb(0xffb070) * (0.05 + 0.10 * smoothstep(0.3, 1.6, at.z)) * exp(-3.2 * max(off, 0.0)) * (h.id >= MOON && h.id < FOX ? 0.3 : 1.0);
      if (h.id >= SKY && h.id < MOON) c += col * col * 0.9 * exp(-2.2 * max(off, 0.0));
      tint = col * sqrt(col);
    } else if (k == 1) { if (h.id < 0) c += col * WARM * weight * 0.55; }
    else if (k == 2) { if (h.id < 0) c += mix(col, tint, 0.5) * srgb(0xffd49a) * weight * 1.5; }
    else if (bounce) { b = h; if (h.id < 0) c += col * room(d) / float(BOUNCES); else { tint = hue; c += col * (glow * 1.4 + tint * 0.05) / float(BOUNCES); } }
    else if (h.id < 0) c += col * tint * WARM * weight * 0.55 / float(BOUNCES);
  }
  c *= 1.3 * (a.id < FOX && a.tri == 0 ? detail(a) : vec3(1));
  return pow(c / 0.45, vec3(1.12)) * 0.45;
}
