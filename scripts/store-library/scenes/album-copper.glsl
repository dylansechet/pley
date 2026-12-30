// Copper Sun: a beaten copper disc for a sun, going down behind dry hills and a field of marigolds.
// Variant 1, The Marigolds' picture: three sisters in the field, close against the sun.

const vec3 DISC = vec3(0.6, 7.6, 40.0);
const float BIG = 8.4;
// Loops that count to a uniform are kept as loops, which compiles far faster than one long shader.
#define KEPT int(min(uTime, 0.0))

// The hammer's marks: shallow bowls, laid roughly in rings.
vec2 dents(vec2 x, float size, float salt) {
  x /= size;
  vec2 i = floor(x), best = vec2(0.0);
  float d1 = 9.0, d2 = 9.0;
  vec2 o1 = vec2(0.0), o2 = vec2(0.0);
  for (int a = -1; a <= 1; a++) for (int b = -1; b <= 1; b++) {
    vec2 g = i + vec2(a, b), c = g + 0.5 + 0.7 * (vec2(hash2(g + salt), hash2(g + salt + 57.0)) - 0.5), o = x - c;
    float d = dot(o, o);
    if (d < d1) { d2 = d1; o2 = o1; d1 = d; o1 = o; } else if (d < d2) { d2 = d; o2 = o; }
  }
  // Blend across the ridges so they catch light as a line, not a step.
  float k = smoothstep(0.0, 0.22, d2 - d1);
  return mix(0.5 * (o1 + o2), o1, k);
}
vec3 behindUs(vec3 r) {
  // What the metal reflects: the eastern dusk over dark ground.
  vec3 c = mix(srgb(0xffd08a) * 2.3, srgb(0xf08a4a) * 1.5, smoothstep(0.0, 0.40, r.y));
  c = mix(c, srgb(0x6a5a5e) * 0.8, smoothstep(0.35, 1.0, r.y));
  c = mix(srgb(0x6a2a12) * 0.7, c, smoothstep(-0.62, 0.02, r.y));
  c += srgb(0xffeec8) * 6.0 * pow(max(dot(r, normalize(vec3(-0.44, 0.40, -0.80))), 0.0), 38.0);
  return c;
}
vec3 disc(vec2 q, vec3 rd) {
  float r = length(q);
  vec2 out_ = q / max(r, 1e-3);
  // Beaten all over, domed a little, with a rolled rim and a raised ring inside it, like a gong.
  vec2 g = 0.27 * dents(q, 0.112, 3.0) + 0.05 * dents(q + 5.0, 0.050, 11.0) + 0.05 * (vec2(noise(q * 3.0), noise(q * 3.0 + 9.0)) - 0.5);
  g += q * 0.24 + out_ * (1.0 * smoothstep(0.950, 0.976, r) - 2.0 * smoothstep(0.978, 1.0, r));
  g += out_ * 0.45 * (smoothstep(0.012, 0.0, abs(r - 0.900)) - smoothstep(0.012, 0.0, abs(r - 0.922)));
  // Turned on a lathe, so its lights are smeared a little outward.
  g += out_ * (0.13 * (rand() + rand() - 1.0) + 0.07 * (noise(vec2(r * 210.0, 2.0 * atan(q.y, q.x))) - 0.5));
  vec3 n = normalize(vec3(g, -1.0));
  vec3 c = behindUs(reflect(rd, n));
  float age = smoothstep(0.52, 0.80, fbm(q * 3.4 + 2.0, 5) + 0.24 * smoothstep(0.55, 1.0, r));
  vec3 metal = mix(srgb(0xf59a5c), srgb(0xc65f33), smoothstep(0.25, 0.75, fbm(q * 4.0 + 30.0, 4)));
  c *= metal * (0.88 + 0.24 * noise(vec2(r * 330.0, 3.0)));
  return mix(c, srgb(0x4f9c8c) * (0.30 + 0.35 * noise(q * 60.0)), age * 0.38);
}
float hills(vec2 x) {
  float h = 3.4 * smoothstep(15.0, 34.0, x.y) * pow(noise(x * vec2(0.085, 0.10) + vec2(2.3, 5.0)), 1.4) + 2.0 * smoothstep(9.0, 22.0, x.y) * noise(x * vec2(0.19, 0.24) + 7.0);
  h *= 0.45 + 0.55 * smoothstep(3.0, 14.0, abs(x.x + 1.0));
  return h + 0.10 * fbm(x * 0.8, 4) - 0.20;
}
vec3 sky(vec3 rd) {
  float y = max(rd.y, 0.0);
  // Apricot at the ground, verdigris overhead.
  vec3 c = mix(srgb(0xf6b465), srgb(0xeec58d), smoothstep(0.0, 0.16, y));
  c = mix(c, srgb(0x9fb69a), smoothstep(0.12, 0.34, y));
  c = mix(c, srgb(0x3f8078), smoothstep(0.28, 0.55, y));
  c = mix(c, srgb(0x174a4c), smoothstep(0.48, 0.80, y));
  float dust = fbm(vec2(rd.x * 2.4, rd.y * 11.0) + 3.0, 5);
  return c * (0.62 + 0.30 * dust);
}
// The marigold heads: ruffled petals in rings, from the crown (0) down. Answers how far a point is from its
// petal's lip (0 in the gap between petals, 1 at the lip) and which petal it is.
vec2 petal(vec3 o, float id) {
  float up = acos(clamp(o.y, -1.0, 1.0)), a = atan(o.z, o.x) / 6.2831853 + id;
  float r = up * 3.1 + 0.16 * sin(a * 6.2831853 * 3.0 + id * 40.0) + 0.55 * (noise(o * 3.4 + id) - 0.5), ring = floor(r), many = floor(5.0 + 4.0 * ring);
  float u = a * many + 0.5 * mod(ring, 2.0), s = abs(fract(u) - 0.5) * 2.0;
  // Each lip is an arc, crimped along its edge.
  float f = fract(r) + 0.42 * s * s + 0.07 * sin(u * 31.0) + 0.30 * (hash1(ring * 5.1 + floor(u) * 2.3 + id) - 0.5) + 0.22 * (noise(o * 13.0 + id) - 0.5);
  return vec2(smoothstep(0.0, 0.85, f) * smoothstep(1.22, 1.06, f), hash1(ring * 3.3 + floor(u) * 1.7 + id * 9.0));
}
vec3 flower(vec3 o, vec3 l, vec3 rd, float id, vec2 leaf) {
  float kind = hash1(id * 3.1);
  vec3 tint = kind < 0.20 ? srgb(0xffa81a) : kind < 0.82 ? srgb(0xff7a08) : srgb(0xe85608);
  tint *= 0.72 + 0.5 * leaf.y;
  float back = pow(clamp(1.0 - abs(dot(o, -rd)), 0.0, 1.0), 2.4) * (0.35 + 0.65 * smoothstep(-0.2, 0.9, o.y));
  float top = max(o.y, 0.0), lip = leaf.x * leaf.x * leaf.x;
  // Deep color in the folds, light through the thin lips.
  vec3 deep = tint * mix(srgb(0xb83808), vec3(1.0), leaf.x);
  return deep * (0.05 + 0.34 * top * leaf.x) + srgb(0xffc873) * tint * (0.52 * lip * (0.25 + 0.75 * top) + 1.7 * back * (0.25 + 0.75 * leaf.x));
}
float limb(vec2 p, vec2 a, vec2 b, float ra, float rb) { vec2 q = p - a, d = b - a; float h = clamp(dot(q, d) / dot(d, d), 0.0, 1.0); return length(q - d * h) - mix(ra, rb, h); }
float oval(vec2 p, vec2 at, vec2 r) { return (length((p - at) / r) - 1.0) * min(r.x, r.y); }
// A sister from behind in a summer dress, one unit tall, her hand in the next one's: 0 with her hair up and a
// hat in her free hand, 1 the youngest with a plait, her head on a shoulder, 2 with curls and an armful of
// flowers.
float sister(vec2 p, int id) {
  // The skirt, gathered at the waist and blown a little to one side.
  float down = clamp((0.612 - p.y) / 0.56, 0.0, 1.0), wind = 0.055 * down * down * (1.0 + 0.4 * sin(uTime * 1.1 + float(id)));
  float wide = mix(0.056, id == 1 ? 0.175 : 0.160, pow(down, 0.70)) + 0.007 * down * sin(p.y * 26.0 + float(id) * 2.0 + uTime);
  float d = max(abs(p.x + wind) - wide, abs(p.y - 0.33) - 0.285) * 0.9;
  // Waist, back, shoulders, neck.
  d = smin(d, limb(p, vec2(0.0, 0.612), vec2(0.0, 0.725), 0.054, 0.068), 0.022);
  d = smin(d, limb(p, vec2(-0.052, 0.782), vec2(0.052, 0.782), 0.030, 0.030), 0.05);
  vec2 head = id == 1 ? vec2(-0.030, 0.908) : id == 0 ? vec2(0.004, 0.914) : vec2(-0.004, 0.912);
  d = smin(d, limb(p, vec2(0.0, 0.795), mix(vec2(0.0, 0.86), head, 0.35), 0.028, 0.025), 0.030);
  d = min(d, oval(p, head, vec2(0.044, 0.056)));
  float hair;
  if (id == 0) {
    hair = min(oval(p, head + vec2(0.0, 0.010), vec2(0.048, 0.050)), length(p - head - vec2(0.010, 0.066)) - 0.026);
    hair = min(hair, limb(p, head + vec2(0.030, -0.02), head + vec2(0.040, -0.062), 0.006, 0.002));
  } else if (id == 1) {
    // The plait, swinging.
    hair = oval(p, head + vec2(0.0, 0.006), vec2(0.049, 0.054));
    for (int i = 0; i < 6 + KEPT; i++) { float f = float(i); hair = smin(hair, oval(p, head + vec2(0.006 + 0.0025 * f * f * 0.5 + 0.004 * sin(uTime + f), -0.050 - 0.030 * f), vec2(0.021 - 0.0016 * f, 0.021)), 0.006); }
  } else hair = min(oval(p, head + vec2(0.0, 0.004), vec2(0.066, 0.062)) - 0.007 * noise(p * 95.0), oval(p, head + vec2(0.004, -0.030), vec2(0.058, 0.040)) - 0.007 * noise(p * 95.0));
  d = smin(d, hair, 0.006);
  // The arms toward her sisters, meeting low; then the free one.
  if (id != 2) d = smin(d, smin(limb(p, vec2(-0.074, 0.778), vec2(-0.112, 0.640), 0.026, 0.020), limb(p, vec2(-0.112, 0.640), id == 0 ? vec2(-0.172, 0.480) : vec2(-0.190, 0.534), 0.020, 0.014), 0.012), 0.016);
  if (id != 0) d = smin(d, smin(limb(p, vec2(0.074, 0.778), vec2(0.112, 0.640), 0.026, 0.020), limb(p, vec2(0.112, 0.640), id == 2 ? vec2(0.167, 0.464) : vec2(0.190, 0.534), 0.020, 0.014), 0.012), 0.016);
  if (id == 0) {
    d = smin(d, smin(limb(p, vec2(0.074, 0.778), vec2(0.106, 0.635), 0.026, 0.020), limb(p, vec2(0.106, 0.635), vec2(0.118, 0.500), 0.020, 0.013), 0.012), 0.016);
    // A straw hat by its brim.
    vec2 h = p - vec2(0.108, 0.424);
    h = mat2(0.88, 0.47, -0.47, 0.88) * h;
    d = min(d, min(oval(h, vec2(0.0), vec2(0.020, 0.092)), oval(h, vec2(0.022, 0.0), vec2(0.036, 0.044))));
  }
  if (id == 2) {
    d = smin(d, smin(limb(p, vec2(-0.074, 0.778), vec2(-0.124, 0.655), 0.026, 0.020), limb(p, vec2(-0.124, 0.655), vec2(-0.060, 0.690), 0.020, 0.015), 0.012), 0.016);
    // Marigolds past her elbow.
    for (int i = 0; i < 6 + KEPT; i++) { float f = float(i); vec2 at = vec2(-0.096 - 0.052 * hash1(f * 3.3 + 1.0), 0.715 + 0.080 * hash1(f * 7.1)); d = min(d, min(length(p - at) - 0.015, limb(p, at, vec2(-0.084, 0.670), 0.007, 0.006))); }
  }
  return d;
}
float sisters(vec2 x) {
  float d = 1e9;
  for (int i = 0; i < 3 + KEPT; i++) {
    float tall = i == 0 ? 1.80 : i == 1 ? 1.62 : 1.86;
    vec2 m = vec2(0.42 - 0.605 * float(1 - i) - x.x, x.y) / tall;
    if (abs(m.x) < 0.35) d = min(d, sister(m, i) * tall);
  }
  return d;
}
// The farmhouse on the hill, a bare tree by it, a lamp in the porch: what is dark, and the lamp.
vec2 farm(vec2 p) {
  float d = max(abs(p.x) - 0.50, abs(p.y - 0.25) - 0.32), roof = max(abs(p.x) * 0.55 + p.y - 0.98, 0.52 - p.y);
  d = min(d, roof * 0.85);
  d = min(d, max(abs(p.x - 0.22) - 0.055, abs(p.y - 0.86) - 0.22));
  // The porch, on thin posts.
  d = min(d, max(abs(p.x + 0.78) - 0.34, abs(p.y - 0.46 + 0.14 * (p.x + 0.78) * -1.0) - 0.030));
  d = min(d, max(abs(abs(p.x + 0.80) - 0.24) - 0.018, abs(p.y - 0.20) - 0.28));
  // The tree.
  vec2 t = p - vec2(1.75, 0.0);
  d = min(d, limb(t, vec2(0.0, -0.1), vec2(0.06, 0.75), 0.055, 0.036));
  for (int i = 0; i < 9 + KEPT; i++) {
    float f = float(i), up = 0.55 + 0.055 * f, side = i % 2 == 0 ? 1.0 : -1.0;
    vec2 a = vec2(0.045, up * 0.9), b = a + vec2(side * (0.44 - 0.030 * f), 0.36 + 0.05 * hash1(f)), c = b + vec2(side * 0.13 * hash1(f * 3.0), 0.30);
    d = min(d, min(limb(t, a, b, 0.024, 0.012), min(limb(t, b, c, 0.012, 0.004), limb(t, mix(a, b, 0.6), mix(a, b, 0.6) + vec2(side * 0.02, 0.34), 0.010, 0.003))));
  }
  return vec2(d, length(p - vec2(-0.80, 0.30)));
}
vec3 scene(vec2 p, vec2 uv) {
  vec3 ro = vec3(0.0, 1.45, -3.0), to = vec3(0.0, 4.35, 30.0), rd;
  bool band = uV > 0.5;
  if (band) { ro = vec3(0.25, 1.15, -3.0); to = vec3(0.45, 4.55, 30.0); }
  rd = ray(p, ro, to, band ? 2.0 : 1.25);
  vec3 focus = ro + rd * 15.0;
  float a = rand() * 6.2831853, s = 0.0075 * sqrt(rand());
  ro += vec3(cos(a) * s, sin(a) * s, 0.0);
  rd = normalize(focus - ro);
  vec3 l = normalize(vec3(0.02, 0.20, 1.0));

  vec3 c = sky(rd);
  float t = (DISC.z - ro.z) / rd.z;
  vec2 q = (ro + rd * t - DISC).xy / BIG;
  float r = length(q);
  c += srgb(0xffa24d) * 0.50 * exp(-2.6 * max(r - 1.0, 0.0)) * step(1.0, r);
  c = mix(c, disc(q, rd), smoothstep(1.0, 0.997, r));
  float seen = 60.0;
  vec3 haze = srgb(0xf0a256) * 0.62;

  // The hills.
  float h = 0.0, m = 6.0;
  for (int i = 0; i < 110 + KEPT; i++) {
    vec3 x = ro + rd * m;
    h = x.y - hills(x.xz);
    if (h < 0.002 * m || m > 39.0) break;
    m += max(0.45 * h, 0.02);
  }
  if (m < 39.0) {
    vec3 x = ro + rd * m;
    float e = 0.02 * m * 0.3;
    vec3 n = normalize(vec3(hills(x.xz - vec2(e, 0)) - hills(x.xz + vec2(e, 0)), 2.0 * e, hills(x.xz - vec2(0, e)) - hills(x.xz + vec2(0, e))));
    float grass = fbm(x.xz * vec2(5.0, 1.6), 5);
    vec3 g = mix(srgb(0x6b3a16), srgb(0xc98a35), grass);
    float rim = pow(clamp(1.0 + dot(rd, n), 0.0, 1.0), 3.0);
    c = g * (0.13 + 0.50 * max(dot(n, l), 0.0) + 1.3 * rim);
    c = mix(c, haze, 1.0 - exp(-0.0011 * m * m));
    seen = m;
  }
  // The farm, on the shoulder of the hill to the left.
  float tf = (26.0 - ro.z) / rd.z;
  vec2 f = farm(((ro + rd * tf).xy - vec2(10.6, hills(vec2(10.6, 26.0)) - 0.08)) / 1.05);
  if (tf < seen + 1.0 && !band) {
    if (f.x < 0.0) { c = mix(srgb(0x2a140a) * 0.42, haze, 0.40); seen = tf; }
    c += srgb(0xffd48a) * 0.010 / (f.y * f.y + 0.004) * step(tf, seen + 1.0);
  }
  if (band) {
    float ts = (9.6 - ro.z) / rd.z;
    vec2 x = (ro + rd * ts).xy;
    float d = abs(x.x - 0.42) < 1.3 && x.y < 2.1 ? sisters(x) : 1.0;
    if (ts < seen && d < 0.0) {
      // Dark against the sun, which burns through their edges and the thin of the skirts.
      c = mix(srgb(0x2a0f08) * 0.40, haze, 0.08) + srgb(0xffa050) * (0.42 * smoothstep(-0.012, 0.0, d) * smoothstep(-0.012, 0.0, d) + 0.05 * smoothstep(1.1, 0.3, x.y));
      seen = ts;
    }
  }
  // The field, walked square by square.
  const float CELL = 0.34;
  if (rd.y < 0.12) {
    float n = rd.y < -1e-4 ? max((0.75 - ro.y) / rd.y, 0.0) : 0.0;
    vec3 x = ro + rd * n;
    vec2 i = floor(x.xz / CELL), st = sign(rd.xz), dt = abs(CELL / rd.xz), next = ((i + 0.5 + 0.5 * st) * CELL - ro.xz) / rd.xz;
    float ground = rd.y < 0.0 ? -ro.y / rd.y : 1e9;
    for (int k = 0; k < 110 + KEPT; k++) {
      float id = hash2(i + 13.0);
      vec2 at = (i + 0.5 + 0.38 * (vec2(id, hash2(i + 71.0)) - 0.5)) * CELL;
      float tall = 0.40 + 0.26 * hash2(i + 5.0) + 0.06 * sin(uTime * 0.8 + at.x), rad = 0.082 + 0.070 * hash2(i + 29.0) * hash2(i + 43.0) + 0.025 * hash2(i + 59.0);
      vec3 w = ro - vec3(at.x, tall, at.y);
      // The petals' lips, and behind them the head they grow from.
      vec3 z = vec3(1.0, 1.42, 1.0), wo = w * z, wd = rd * z;
      float aa = dot(wd, wd), b = dot(wo, wd), th = -1.0;
      vec2 leaf = vec2(0.0);
      for (int shell = 0; shell < 3 + KEPT && th < 0.0; shell++) {
        float ra = rad * (1.0 - 0.10 * float(shell)), d = b * b - aa * (dot(wo, wo) - ra * ra);
        if (d < 0.0) break;
        float tt = (-b - sqrt(d)) / aa;
        leaf = petal(normalize(wo + wd * tt), id * 91.0);
        if (leaf.x > 0.62 - 0.31 * float(shell)) th = tt;
      }
      if (th > 0.3 && th < seen) { vec3 o = normalize(wo + wd * th); c = flower(o, l, rd, id * 91.0, leaf); c = mix(c, haze, 1.0 - exp(-0.0011 * th * th)); seen = th; break; }
      // Its stem and leaves.
      float ts = dot(at - ro.xz, rd.xz) / dot(rd.xz, rd.xz);
      vec3 y = ro + rd * ts;
      float wide = 0.009 + 0.085 * noise(vec2(y.y * 26.0 + id * 40.0, id * 9.0)) * smoothstep(tall, tall - 0.12, y.y);
      if (ts > 0.3 && ts < seen && y.y < tall && y.y > 0.0 && length(y.xz - at) < wide) { c = mix(srgb(0x2f3a12), srgb(0x8a8a24), noise(y.xz * 90.0 + y.y * 40.0)) * (0.08 + 0.75 * y.y * y.y) ; c = mix(c, haze, 1.0 - exp(-0.0011 * ts * ts)); seen = ts; break; }
      float go = min(next.x, next.y);
      if (go > seen || go > ground + 0.2 || go > 34.0) break;
      if (next.x < next.y) { next.x += dt.x; i.x += st.x; } else { next.y += dt.y; i.y += st.y; }
    }
    if (ground < seen) { vec3 y = ro + rd * ground; c = srgb(0x2a1c0a) * (0.10 + 0.2 * noise(y.xz * 9.0)); c = mix(c, haze, 1.0 - exp(-0.0011 * ground * ground)); }
  }
  return c * 1.35;
}
