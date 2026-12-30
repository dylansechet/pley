// Glass Weather: a storm kept in a block of clear glass, standing in the shallows of a pale, foggy sea.

const float SIDE = 0.66;
const vec3 BLOCK = vec3(0.0, 0.66, 0.0);
const mat2 YAW = mat2(0.848, 0.530, -0.530, 0.848);

// The open air: fog without a horizon, a little warm where the sun would be.
vec3 air(vec3 rd) {
  float y = rd.y;
  vec3 c = mix(srgb(0xf2c9b8), srgb(0x9fb0c8), smoothstep(-0.02, 0.34, y));
  c = mix(c, srgb(0x5d7396), smoothstep(0.25, 1.0, y));
  float sun = max(dot(rd, normalize(vec3(0.62, 0.20, 0.75))), 0.0);
  c += srgb(0xffc9a0) * (0.32 * pow(sun, 5.0) + 0.5 * pow(sun, 60.0));
  // A soft bank of light behind the camera, for the glass to catch.
  c += srgb(0xfff1e6) * 0.9 * smoothstep(0.55, 0.8, dot(rd, normalize(vec3(-0.75, 0.55, -0.6))));
  return c * 0.62;
}
// Which way the water leans at a point.
vec3 shallows(vec3 q) {
  float far = length(q.xz);
  // Ripples run out from the block and die away.
  float ring = sin(far * 34.0 - uTime * 2.2 + 1.5 * noise(q.xz * 2.0)) * exp(-1.1 * max(far - 0.7, 0.0)) * 0.030;
  vec2 g = 0.018 * (vec2(noise(q.xz * vec2(5.0, 11.0) + uTime * 0.2), noise(q.xz * vec2(5.0, 11.0) + 31.0 - uTime * 0.2)) - 0.5);
  vec3 n = normalize(vec3(g.x, 1.0, g.y) + vec3(q.x, 0.0, q.z) / max(far, 0.1) * ring);
  return n;
}
vec3 world(vec3 ro, vec3 rd) {
  if (rd.y > -0.004) return air(rd);
  vec3 q = ro - rd * (ro.y / rd.y);
  vec3 n = shallows(q);
  vec3 r = reflect(rd, n);
  r.y = abs(r.y);
  float f = 0.05 + 0.95 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0);
  vec3 c = mix(srgb(0x3d5368) * 0.45, air(r), clamp(f * 1.5, 0.0, 1.0));
  return mix(c, air(vec3(rd.x, 0.0, rd.z)), 1.0 - exp(-0.09 * max(length(q - ro) - 4.0, 0.0)));
}

// The storm, in the block's own space, -1 to 1.
float storm(vec3 x) {
  vec3 w = x - vec3(0.0, 0.30, 0.0);
  float shape = 1.0 - length(w * vec3(1.18, w.y > 0.0 ? 1.75 : 3.6, 1.18));
  if (shape < -0.35) return 0.0;
  float billow = fbm(x * 2.6 + vec3(uTime * 0.03, 1.7, 4.0), 5);
  return clamp((shape * 0.95 + (billow - 0.50) * 1.9) * 4.2, 0.0, 1.0);
}
// The stroke's corners, from inside the cloud (0) down to the block's floor (14).
vec3 joint(int i) {
  float f = float(i), loose = step(0.5, f);
  vec2 wander = 0.26 * (vec2(noise(vec2(f * 0.42, 3.0)), noise(vec2(f * 0.42, 9.0))) - 0.5) + 0.085 * (vec2(hash1(f * 3.7 + 2.0), hash1(f * 9.1 + 1.0)) - 0.5);
  return vec3(0.14 + 0.020 * f + loose * wander.x, 0.20 - 0.0855 * f, -0.30 + loose * wander.y);
}
// How close a stretch of the ray passes to a stroke of lightning.
float near(vec3 ro, vec3 rd, float len, vec3 a, vec3 b) {
  vec3 u = b - a, w = ro - a;
  float uu = dot(u, u), ud = dot(u, rd), uw = dot(u, w), dw = dot(rd, w), den = max(uu - ud * ud, 1e-5);
  float s = clamp((uw - ud * dw) / den, 0.0, 1.0);
  float t = clamp(dot(a + u * s - ro, rd), 0.0, len);
  s = clamp(dot(ro + rd * t - a, u) / uu, 0.0, 1.0);
  return length(ro + rd * t - a - u * s);
}
const vec3 FLASH = vec3(0.16, 0.24, -0.25);
// Light and what is left of the view (w) through a stretch of the block.
vec4 inside(vec3 ro, vec3 rd, float len) {
  vec3 sum = vec3(0.0);
  float left = 1.0;
  vec3 key = normalize(vec3(-0.6, 0.75, -0.45));
  const int N = 26;
  float dt = len / float(N);
  for (int i = 0; i < N; i++) {
    vec3 x = ro + rd * (float(i) + rand()) * dt;
    float d = storm(x);
    if (d > 0.01) {
      float shade = 0.0;
      for (int k = 0; k < 4; k++) shade += storm(x + key * (0.07 + 0.11 * float(k)));
      float to = length(x - FLASH);
      vec3 light = srgb(0xffe9da) * 1.35 * exp(-2.3 * shade) + srgb(0x46608f) * (0.13 + 0.30 * smoothstep(-0.2, 0.9, x.y));
      light += srgb(0xb9a2ff) * 0.16 / (to * to + 0.02) * exp(-2.2 * to);
      float take = 1.0 - exp(-d * 15.0 * dt);
      sum += left * take * light * srgb(0xb6c0d2);
      left *= 1.0 - take;
      if (left < 0.01) break;
    } else if (x.y < 0.2) {
      // Rain under the cloud.
      float under = smoothstep(0.85, 0.35, length(x.xz)) * smoothstep(0.25, 0.0, x.y);
      float streak = smoothstep(0.60, 0.95, noise(vec3(x.x * 30.0 + x.y * 4.0, x.y * 1.3 + uTime * 5.0, x.z * 30.0)));
      float rain = under * (0.18 + 3.0 * streak);
      float take = 1.0 - exp(-rain * 1.9 * dt);
      sum += left * take * (srgb(0x9fb6dc) * 0.80 + srgb(0xb9a2ff) * 0.07 / (dot(x - FLASH, x - FLASH) + 0.06));
      left *= 1.0 - take;
    }
  }
  return vec4(sum, left);
}
vec3 bolt(vec3 ro, vec3 rd, float len) {
  // The main stroke thins as it falls; two branches leave it.
  float d = 9.0;
  vec3 a = joint(4), b = joint(8);
  for (int i = 0; i < 14; i++) d = min(d, near(ro, rd, len, joint(i), joint(i + 1)) + 0.00022 * float(i) + 0.0075 * max(1.0 - 0.4 * float(i), 0.0));
  for (int i = 0; i < 5; i++) {
    float f = float(i);
    vec3 u = vec3(-0.052, -0.060, 0.02) * (0.8 + 0.5 * hash1(f + 4.0)), w = vec3(0.050, -0.052, -0.01) * (0.8 + 0.5 * hash1(f + 9.0));
    u.x *= 0.4 + 1.3 * hash1(f * 5.0); w.x *= 0.3 + 1.4 * hash1(f * 7.0 + 1.0);
    d = min(d, near(ro, rd, len, a, a + u) + 0.0030 + 0.0007 * f);
    if (i < 3) d = min(d, near(ro, rd, len, b, b + w) + 0.0036 + 0.0009 * f);
    a += u; b += w;
  }
  return srgb(0xeae2ff) * 9.0 * smoothstep(0.0088, 0.0030, d) + srgb(0x8f72ff) * (0.0010 / (d * d + 0.0011)) * 0.85;
}

vec3 toBlock(vec3 v) { v.xz = YAW * v.xz; return v; }
vec3 toWorld(vec3 v) { v.xz = v.xz * YAW; return v; }
bool hitBlock(vec3 ro, vec3 rd, out float t0, out float t1) {
  vec3 m = 1.0 / rd, k = abs(m), a = -m * ro - k, b = -m * ro + k;
  t0 = max(max(a.x, a.y), a.z);
  t1 = min(min(b.x, b.y), b.z);
  return t1 > max(t0, 0.0) && t0 > 0.0;
}
// The face's normal, turned a little where the edges are ground off.
vec3 face(vec3 x) {
  vec3 a = abs(x), n = step(vec3(0.9999), a) * sign(x);
  vec3 soft = smoothstep(vec3(0.962), vec3(1.0), a) * sign(x);
  return normalize(n + soft * 0.9 + 1e-5);
}
vec3 block(vec3 ro, vec3 rd, float t0) {
  vec3 x = ro + rd * t0, n = face(x);
  float f = 0.04 + 0.96 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0);
  vec3 r = toWorld(reflect(rd, n));
  vec3 c = f * world(BLOCK + SIDE * toWorld(x) + vec3(0.0, 0.002, 0.0), r);
  vec3 through = vec3(1.0 - f);
  rd = refract(rd, n, 1.0 / 1.47);
  for (int i = 0; i < 5; i++) {
    x = clamp(x, vec3(-0.9999), vec3(0.9999));
    vec3 m = 1.0 / rd, b = -m * x + abs(m);
    float t = min(min(b.x, b.y), b.z);
    vec4 s = inside(x, rd, t);
    c += through * s.rgb;
    c += through * bolt(x, rd, t) * mix(0.35, 1.0, s.w);
    through *= s.w * exp(-t * vec3(0.10, 0.045, 0.035));
    x += rd * t;
    n = -face(x);
    vec3 o = refract(rd, n, 1.47);
    float k = 1.0;
    if (dot(o, o) > 0.0) {
      k = 0.04 + 0.96 * pow(1.0 - max(dot(o, -n), 0.0), 5.0);
      vec3 w = BLOCK + SIDE * toWorld(x);
      vec3 out_ = x.y < -0.999 ? srgb(0x2b4058) * 0.35 : world(vec3(w.x, max(w.y, 0.002), w.z), toWorld(o));
      c += through * (1.0 - k) * out_;
    }
    through *= k;
    if (max(through.r, through.b) < 0.02) break;
    rd = reflect(rd, n);
  }
  return c;
}

vec3 scene(vec2 p, vec2 uv) {
  vec3 ro = vec3(0.0, 1.62, -5.4), rd = ray(p, ro, vec3(0.0, 0.50, 0.0), 1.95);
  float t0, t1;
  vec3 c;
  if (hitBlock(toBlock((ro - BLOCK) / SIDE), toBlock(rd) / SIDE, t0, t1)) return block(toBlock((ro - BLOCK) / SIDE), toBlock(rd), t0 / SIDE) * 1.25;
  c = world(ro, rd);
  if (rd.y < 0.0) {
    // The block again in the water it stands in.
    vec3 q = ro - rd * (ro.y / rd.y), n = shallows(q), r = reflect(rd, n);
    r.y = abs(r.y);
    float f = 0.05 + 0.95 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0);
    if (hitBlock(toBlock((q - BLOCK) / SIDE), toBlock(r), t0, t1)) c = mix(srgb(0x33485e) * 0.45, block(toBlock((q - BLOCK) / SIDE), toBlock(r), t0), clamp(f * 1.5 + 0.18, 0.0, 1.0));
    // Contact with the water, and the storm's flash on it.
    vec3 l = toBlock(q - BLOCK) / SIDE;
    float d = length(max(abs(l.xz) - 1.0, 0.0));
    c *= 1.0 - 0.45 * exp(-d * 6.0);
    c += srgb(0xb29cff) * 0.10 * exp(-d * 2.4);
  }
  return c * 1.25;
}
