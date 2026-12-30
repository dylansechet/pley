// Signal Lost: a radio array on a high plain under the Milky Way. One dish stands in the red light
// astronomers work by, and something answers from the sky.

const vec3 HERO = vec3(2.45, 0.0, 5.0);          // the lit dish
#define STEP mix(vec3(-3.3, 0.0, 6.2), vec3(-0.5, 0.0, 6.8), uPoster)  // from each dish of its row to the next
const vec3 ROW = vec3(12.0, 0.0, 17.0), GO = vec3(5.0, 0.0, 3.0);  // the second row
const vec3 WHO = vec3(1.17, 0.0, 4.25);          // the astronomer
const vec3 LAMP = HERO + vec3(-0.95, 0.10, -0.62);
const vec3 AIM = normalize(vec3(-0.62, 0.86, 0.34)); // where all of them listen
const float AXLE = 1.42;

mat2 turn(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }
float box(vec3 p, vec3 b) { vec3 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0); }
float rod(vec3 p, vec3 a, vec3 b, float r) { vec3 q = p - a, d = b - a; return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0)) - r; }
float drum(vec3 p, float h, float r) { vec2 q = abs(vec2(length(p.xz), p.y)) - vec2(r, h); return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)); }

// One telescope, its foot at the origin.
float telescope(vec3 p) {
  float far = length(p - vec3(0, 1.4, 0)) - 1.75;
  if (far > 0.6) return far;
  // The foot, its legs and the turning head.
  float d = drum(p - vec3(0, 0.05, 0), 0.06, 0.52);
  vec3 a = vec3(abs(p.x), p.y, abs(p.z));
  d = min(d, rod(a, vec3(0.40, 0.08, 0.40), vec3(0.19, 0.80, 0.19), 0.028));
  d = min(d, rod(a, vec3(0.40, 0.10, 0.0), vec3(0.19, 0.80, 0.19), 0.014));
  d = min(d, rod(a, vec3(0.0, 0.10, 0.40), vec3(0.19, 0.80, 0.19), 0.014));
  d = min(d, rod(a, vec3(0.30, 0.44, 0.0), vec3(0.30, 0.44, 0.30), 0.014));
  d = min(d, rod(a, vec3(0.0, 0.44, 0.30), vec3(0.30, 0.44, 0.30), 0.014));
  d = min(d, drum(p - vec3(0, 0.42, 0), 0.40, 0.09));
  d = min(d, drum(p - vec3(0, 0.86, 0), 0.05, 0.34));
  // The walkway's rail.
  float rail = max(abs(length(p.xz) - 0.36) - 0.004, abs(p.y - 1.02) - 0.004);
  float an = atan(p.z, p.x), cell = 6.2831853 / 18.0; an = mod(an + 0.5 * cell, cell) - 0.5 * cell;
  d = min(d, min(rail, rod(vec3(length(p.xz) * vec2(cos(an), sin(an)), p.y).xzy, vec3(0.36, 0.9, 0), vec3(0.36, 1.02, 0), 0.004)));
  // The dish's own frame: y along its aim, x along the axle.
  vec3 side = normalize(cross(AIM, vec3(0, 1, 0))), up = cross(side, AIM);
  vec3 h = p - vec3(0, AXLE, 0);
  vec3 q = vec3(dot(h, side), dot(h, AIM), dot(h, up));
  vec3 y = vec3(abs(dot(h, side)), h.y, dot(h, normalize(vec3(-side.z, 0, side.x))));
  d = min(d, box(y - vec3(0.27, -0.24, 0.0), vec3(0.035, 0.28, 0.12)));
  d = min(d, rod(vec3(abs(q.x), q.yz), vec3(0), vec3(0.33, 0, 0), 0.07));
  d = min(d, box(q - vec3(0, -0.18, 0), vec3(0.16, 0.16, 0.13)));  // the counterweight
  q.y -= 0.30;
  float r = length(q.xz), bowl = 0.27 * r * r;
  d = min(d, drum(q - vec3(0, -0.13, 0), 0.13, 0.22));
  d = min(d, max(abs(q.y - bowl) / sqrt(1.0 + 0.29 * r * r) - 0.008, r - 1.12));
  d = min(d, length(vec2(r - 1.12, q.y - 0.336)) - 0.016);
  // Ribs behind the bowl, and hoops around them.
  float ra = atan(q.z, q.x), part = 6.2831853 / 20.0; ra = mod(ra + 0.5 * part, part) - 0.5 * part;
  vec3 w = vec3(r * cos(ra), q.y, r * sin(ra));
  d = min(d, rod(w, vec3(0.2, -0.24, 0), vec3(1.10, 0.30, 0), 0.010));
  float bay = clamp(floor((w.x - 0.24) / 0.20), 0.0, 3.0), in_ = 0.24 + 0.20 * bay;
  vec3 foot = vec3(in_ + 0.10, -0.24 + 0.6 * (in_ - 0.10), 0.0);
  d = min(d, min(rod(w, foot, vec3(in_, 0.27 * in_ * in_, 0), 0.0065), rod(w, foot, vec3(in_ + 0.2, 0.27 * (in_ + 0.2) * (in_ + 0.2), 0), 0.0065)));
  d = min(d, length(vec2(r - 0.62, q.y - 0.012)) - 0.010);
  d = min(d, length(vec2(r - 0.94, q.y - 0.204)) - 0.007);
  // The four legs, what they hold, and the horn in the middle.
  vec3 l = vec3(abs(q.x), q.y, abs(q.z)); l.xz = vec2(l.x + l.z, abs(l.x - l.z)) * 0.7071;
  d = min(d, rod(l, vec3(0.66, 0.12, 0), vec3(0.09, 0.98, 0), 0.012));
  d = min(d, drum(q - vec3(0, 1.0, 0), 0.03, 0.15));
  d = min(d, drum(q - vec3(0, 0.16, 0), 0.18, mix(0.10, 0.06, clamp(q.y * 3.0, 0.0, 1.0))));
  return d;
}
// Someone in a long coat, 0.18 tall, looking up.
float astronomer(vec3 p) {
  float far = length(p - vec3(0, 0.09, 0)) - 0.11;
  if (far > 0.08) return far;
  p.xz = turn(0.5) * p.xz; p /= 0.18;
  vec3 q = vec3(abs(p.x), p.y, p.z); float fore = p.x > 0.0 ? 0.03 : -0.03;
  float d = smin(rod(q, vec3(0.042, 0.50, 0), vec3(0.048, 0.26, fore * 0.4), 0.040), rod(q, vec3(0.048, 0.26, fore * 0.4), vec3(0.054, 0.03, fore), 0.026), 0.03);
  float w = mix(0.120, 0.078, clamp((q.y - 0.30) / 0.45, 0.0, 1.0));
  float coat = max(length(q.xz * vec2(1.0, 1.35)) - w, abs(q.y - 0.54) - 0.25) * 0.8;
  coat = smin(coat, rod(q, vec3(0, 0.785, 0), vec3(0.078, 0.778, 0), 0.036), 0.06);
  d = smin(d, coat, 0.03);
  d = smin(d, rod(q, vec3(0.104, 0.76, 0), vec3(0.126, 0.61, 0.01), 0.029), 0.02);
  d = min(d, rod(q, vec3(0.126, 0.61, 0.01), vec3(0.108, 0.47, -0.02), 0.023));
  d = smin(d, rod(q, vec3(0, 0.82, 0), vec3(0, 0.88, 0), 0.027), 0.02);
  d = min(d, length((q - vec3(0, 0.935, 0)) * vec3(1.18, 0.92, 1.0)) - 0.058);
  return d * 0.18;
}
const float WATER = -0.012;                      // rain stands in the low places
float ground(vec2 x) {
  float off = abs(dot(x - HERO.xz, normalize(vec2(STEP.z, -STEP.x))) + 0.95);
  float h = 0.19 * (0.62 * noise(x * vec2(0.55, 0.8) + 2.6) + 0.27 * noise(x * vec2(1.7, 2.4) + 4.0) + 0.11 * noise(x * 6.0)) - 0.095;
  // A wide pool between the eye and the lit dish.
  float side = (x.x - 0.12 * x.y) / (0.72 * x.y + 0.5);
  h -= 0.085 * exp(-side * side * side * side) * smoothstep(4.2 + 0.25 * x.x, 3.1 + 0.25 * x.x, x.y);
  h = mix(0.004, h, smoothstep(0.35, 1.1, off) * smoothstep(0.1, 0.5, length(x - WHO.xz)));
  float dry = smoothstep(WATER, WATER + 0.03, h) * smoothstep(0.3, 0.7, off);
  return h + dry * (0.05 * noise(x * vec2(47.0, 31.0)) * noise(x * 11.0 + 4.0) + 0.016 * noise(x * vec2(110.0, 60.0)));
}
// Second in the answer: 0 ground, 1 telescope, 2 rail, 3 the astronomer.
vec2 world(vec3 p) {
  vec2 d = vec2(p.y > 0.3 ? p.y - 0.16 : (p.y - ground(p.xz)) * 0.7, 0.0);
  vec3 a = p - HERO, b = p - ROW;
  a -= STEP * clamp(floor(dot(a, STEP) / dot(STEP, STEP) + 0.5), 0.0, 11.0);
  b -= GO * clamp(floor(dot(b, GO) / dot(GO, GO) + 0.5), 0.0, 6.0);
  float t = telescope(dot(a, a) < dot(b, b) ? a : b);
  if (t < d.x) d = vec2(t, 1.0);
  if (p.y < 0.3) {
    // The rails the dishes are moved along.
    vec3 dir = normalize(STEP), q = p - HERO; float u = dot(q, dir), v = dot(q, vec3(dir.z, 0, -dir.x)) + 0.95;
    float rails = min(max(abs(abs(v) - 0.11) - 0.010, abs(p.y - 0.05) - 0.016), box(vec3((fract(u * 3.4) - 0.5) / 3.4, p.y - 0.022, v), vec3(0.045, 0.014, 0.19)));
    if (rails < d.x) d = vec2(rails, 2.0);
    vec3 w = p - WHO; w.y -= 0.012;
    float man = astronomer(w);
    if (man < d.x) d = vec2(man, 3.0);
  }
  return d;
}

// The galaxy over the plain, in the picture's own plane.
vec3 heaven(vec2 p, float points) {
  vec2 mid = mix(vec2(0.42, 0.30), vec2(-0.02, 0.50), uPoster);
  vec2 q = turn(mix(-0.96, -1.16, uPoster)) * (p - mid);     // along the band, across it
  q.y += 0.10 * q.x * q.x - 0.03;
  vec2 warp = vec2(fbm(q * 2.3 + 3.0, 5), fbm(q * 2.3 + 11.0, 5)) - 0.47;
  float core = exp(-dot(q * vec2(1.0, 2.6), q * vec2(1.0, 2.6)) * 2.2);
  float width = 0.17 + 0.12 * core;
  float b = q.y + 0.22 * warp.x;
  float band = exp(-b * b / (width * width));
  float cloud = fbm(q * vec2(4.4, 9.0) + 1.6 * warp + 5.0, 8);
  // Dust hides the stars behind it, the blue ones first.
  float lane = ridged(q * vec2(1.7, 4.6) + 1.7 * warp + 2.0, 8), wisps = fbm(q * vec2(5.0, 12.0) - 2.2 * warp + 31.0, 8);
  float dust = 1.9 * lane * exp(-pow((q.y + 0.09 * warp.y) / 0.085, 2.0)) + 4.6 * pow(max(wisps - 0.36, 0.0) * 2.0, 1.5) * band;
  vec3 hue = mix(srgb(0x7f9cf0), srgb(0xffe6cc), clamp(core * 1.2 + 0.25 * warp.y, 0.0, 1.0));
  vec3 c = hue * band * (0.10 + 1.15 * smoothstep(0.22, 0.85, cloud)) * (0.42 + 1.1 * core) * 0.62 * (0.55 + 0.90 * (0.55 * noise(turn(0.7) * p * 310.0) + 0.45 * noise(turn(1.9) * p * 170.0))) * exp(-dust * vec3(0.92, 1.06, 1.22));
  dust = 1.0 - exp(-dust);
  c += srgb(0xff4f7a) * 0.09 * band * smoothstep(0.70, 0.95, noise(q * 21.0 + 3.0)) * (1.0 - dust);
  // Stars: many faint, few bright, more of them along the band.
  float crowd = 0.25 + 1.6 * band * (1.0 - 0.85 * dust);
  for (int k = 0; k < 5; k++) {
    float s = 13.0 + 21.0 * float(k) + 8.0 * float(k * k);
    vec2 g = turn(0.4 + float(k)) * p * s, i = floor(g);
    float h = hash2(i + float(k) * 37.0 + 5.0);
    vec2 o = 0.2 + 0.6 * vec2(hash2(i + 5.3), hash2(i + 9.1));
    float d = length(fract(g) - o) / s, m = pow(max(h - 0.72, 0.0) / 0.28, 11.0 - float(k));
    float size = 0.00085 + 0.0010 * m * step(float(k), 1.5);
    vec3 tint = mix(srgb(0xffc48f), srgb(0xa8c6ff), hash2(i + 2.2));
    c += tint * exp(-d * d / (size * size)) * (0.03 + 3.6 * m) * step(0.72, h) * crowd * points * (0.85 + 0.15 * sin(uTime * 2.0 + h * 90.0));
  }
  return c;
}
vec3 sky(vec2 p, float rise, float points) {
  float y = max(rise, 0.0);
  vec3 c = mix(srgb(0x14405a), srgb(0x050a1e), pow(clamp(y * 1.5, 0.0, 1.0), 0.55)) * 0.32;
  c += srgb(0x3fae9c) * 0.045 * exp(-7.0 * y);                      // airglow
  c += heaven(p, points) * smoothstep(0.0, 0.30, y + 0.02);
  // The signal: one point, and the rings it sends through the starlight.
  vec2 s = p - mix(vec2(0.13, 0.72), vec2(-0.30, 0.74), uPoster);
  float r = length(s);
  float crest = 0.5 + 0.5 * cos(6.2831853 * (r * 4.1 - uTime * 0.10)), toward = 0.30 + 0.70 * smoothstep(-0.2, 0.9, dot(s / r, normalize(vec2(0.45, -0.9))));
  float wave = (0.75 * pow(crest, 260.0) + 0.10 * pow(crest, 8.0)) * exp(-r * 1.9) * smoothstep(0.02, 0.10, r) * toward;
  c += srgb(0x8fe9ff) * (0.10 * wave + 0.000028 / (r * r + 0.000006) + 0.0022 / (r + 0.05));
  return c;
}

vec3 scene(vec2 p, vec2 uv) {
  int none = min(int(uSample), 0);   // keeps the compiler from unrolling the loops
  vec3 ro = vec3(0.0, 0.34, 0.0);
  vec3 to = ro + mix(vec3(0.0, 0.33, 1.0), vec3(0.36, 0.145, 1.0), uPoster);
  float zoom = mix(0.92, 1.02, uPoster);
  vec3 rd = ray(vec2(-p.x, p.y), ro, to, zoom), eye = ro, look = rd;
  vec3 f = normalize(to - ro), right = -normalize(cross(f, vec3(0, 1, 0))), up = cross(f, right);
  vec3 c = vec3(0.0), through = vec3(1.0);
  float first = 1e9;
  // Twice at most: what the eye sees, and what standing water mirrors.
  for (int bounce = none; bounce < 2; bounce++) {
    float t = bounce == 0 ? 0.3 : 0.02, far = 80.0; vec2 h = vec2(1.0, 0.0); bool hit = false;
    float pool = rd.y < 0.0 ? (WATER - ro.y) / rd.y : 1e9;
    for (int i = none; i < 170; i++) {
      h = world(ro + rd * t);
      if (h.x < 0.0007 * t) { hit = true; break; }
      t += h.x;
      if (t > min(far, pool) || (rd.y > 0.0 && ro.y + rd.y * t > 3.4)) break;
    }
    if (bounce == 0) first = min(t, pool);
    if (pool < t && pool < far) {
      vec3 q = ro + rd * pool;
      vec2 w = turn(0.35) * q.xz, x = turn(-0.5) * q.xz;
      vec3 n = normalize(vec3(0.004 * (noise(w * vec2(5.0, 17.0) + uTime * 0.25) - 0.5), 1.0, 0.010 * (noise(x * vec2(4.0, 13.0) - uTime * 0.2) - 0.5) + 0.006 * (noise(w * vec2(9.0, 31.0) + 5.0 - uTime * 0.3) - 0.5)) + vec3(0.0022, 0.0, 0.0050) * randSphere());
      through *= mix(vec3(0.75, 0.9, 1.0), vec3(1.0), 0.4) * (0.03 + 0.97 * pow(1.0 - max(dot(-rd, n), 0.0), 3.6));
      c += srgb(0x0a2230) * 0.02;
      rd = reflect(rd, n); rd.y = max(rd.y, 0.002);
      ro = q;
      continue;
    }
    vec3 lit;
    if (hit) {
      vec3 q = ro + rd * t, n = vec3(0.0);
      float open = 0.0, e = 0.0008 * t + 0.0008;
      for (int i = none; i < 6; i++) {
        vec3 k = vec3(((i + 3) >> 1) & 1, (i >> 1) & 1, i & 1) * 2.0 - 1.0;
        if (i < 4) n += k * world(q + k * e).x;
        else { float a = i == 4 ? 0.12 : 0.4; open += 0.5 * clamp(world(q + normalize(n) * a).x / a, 0.0, 1.0); }
      }
      n = normalize(n);
      vec3 skin = vec3(0.62);
      float gloss = 0.3;
      if (h.y == 0.0) { skin = mix(srgb(0x57503a), srgb(0xb5a878), fbm(q.xz * 5.0, 5)) * (0.35 + 9.0 * clamp(q.y - WATER, 0.0, 0.09)); gloss = 0.0; }
      if (h.y == 1.0) skin *= 0.72 + 0.45 * fbm(q * 6.0, 4);
      if (h.y == 2.0) { skin = vec3(0.13); gloss = 1.0; }
      if (h.y == 3.0) { skin = vec3(0.03); gloss = 0.0; }
      lit = skin * srgb(0x3f78b4) * (h.y == 1.0 ? 0.30 : 0.16) * (0.6 + 0.4 * n.y) * open;
      // Two lights, one tried for each sample: the red lamps at the hero's foot, or the sky's low light on the edges.
      vec3 lamp = LAMP + 0.10 * randSphere() - q; float dd = dot(lamp, lamp);
      bool red = dd < 60.0 && fract(hash2(gl_FragCoord.xy) + uSample * 0.61803399) < 0.6;
      vec3 L = red ? lamp / sqrt(dd) : normalize(vec3(-0.62, 0.55, 0.42) + 0.12 * randSphere());
      float s = max(dot(n, L), 0.0) > 0.0 ? 1.0 : 0.0, u = 0.03, end = red ? sqrt(dd) - 0.12 : 5.0;
      vec3 o = q + n * 0.01;
      if (s > 0.0) for (int i = none; i < 40; i++) { float a = world(o + L * u).x; s = min(s, 12.0 * a / u); u += clamp(a, 0.018, 0.5); if (s < 0.01 || u > end) break; }
      s = clamp(s, 0.0, 1.0) * (red ? 1.0 / 0.6 : dd < 60.0 ? 1.0 / 0.4 : 1.0);
      if (red) lit += skin * srgb(0xff2a14) * 1.7 * max(dot(n, L), 0.0) * s / (dd + 0.12);
      else lit += srgb(0x8fb6ff) * s * (skin * 0.30 * max(dot(n, L), 0.0) + 0.16 * gloss * pow(max(dot(reflect(rd, n), L), 0.0), 12.0));
      lit = mix(lit, srgb(0x14405a) * 0.30, 1.0 - exp(-0.0006 * t * t));
    } else {
      // Far hills, then the sky.
      float az = rd.x / rd.z, top = 0.018 + 0.055 * fbm(vec2(az * 3.0 + 2.0, 1.0), 5) + 0.010 * fbm(vec2(az * 22.0, 4.0), 4);
      lit = sky(vec2(dot(rd, right), dot(rd, up)) / dot(rd, f) * 1.6 * zoom, rd.y, bounce == 0 ? 1.0 : 0.12);
      lit = mix(lit, srgb(0x0c2637) * 0.20, smoothstep(top + 0.0008, top - 0.0008, rd.y));
    }
    c += through * lit;
    break;
  }
  // The lamps' glow in the ground mist.
  vec3 v = LAMP - eye; float b = dot(v, look), D = sqrt(max(dot(v, v) - b * b, 0.0) + 0.004), end = min(first, 80.0);
  c += srgb(0xff3018) * 0.026 * (atan((end - b) / D) + atan(b / D)) / D * exp(-3.0 * max(eye.y + look.y * b, 0.0));
  c += srgb(0xff5030) * 0.00055 / (D * D * D * 6.0 + 0.0006) * step(b, end + 0.1);
  return c * 1.25;
}
