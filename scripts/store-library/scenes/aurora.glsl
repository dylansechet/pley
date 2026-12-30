// Northern Lights: the aurora over a frozen fjord, a lit cabin on the shore.

float land(vec2 x) { return 2.6 * ridged(x * 0.11 + 4.0 + uV * 3.7, 7) - 0.2; }
float height(vec2 x) {
  float bowl = smoothstep(3.0, 13.0, length((x - vec2(0.0, 9.0)) * vec2(1.0, 0.45)));
  return land(x) * 2.1 * bowl - 0.25;
}
vec3 curtain(vec3 ro, vec3 rd) {
  vec3 sum = vec3(0.0);
  if (rd.y < 0.02) return sum;
  const int N = 46;
  for (int i = 0; i < N; i++) {
    float t = (float(i) + rand()) / float(N);
    float y = 6.0 + 15.0 * t * t;
    vec3 q = ro + rd * ((y - ro.y) / rd.y);
    vec2 x = q.xz * 0.05;
    x += 0.8 * vec2(noise(x * 1.7 + uV), noise(x * 1.7 + 9.0 + uV)) - 0.4;
    float band = pow(1.0 - abs(2.0 * noise(vec2(x.x * 1.1 + x.y * 0.9, x.y * 0.25) * 1.3 + uV * 2.3) - 1.0), 14.0);
    band += 0.55 * pow(1.0 - abs(2.0 * noise(vec2(x.x * 1.4 - x.y * 0.5, x.y * 0.2) * 1.6 + 20.0 + uV) - 1.0), 18.0);
    float rays = 0.45 + 0.9 * noise(vec2(x.x * 38.0 + x.y * 21.0, 3.0));
    float fade = exp(-3.4 * t) * smoothstep(0.0, 0.05, t) * exp(-0.0011 * dot(q.xz, q.xz) * 0.35);
    vec3 tint = mix(srgb(0x1dffa0), srgb(0x5b3bff), smoothstep(0.12, 0.75, t));
    tint = mix(tint, srgb(0xff4fae), smoothstep(0.6, 1.0, t) * 0.7);
    sum += tint * band * rays * fade * (1.0 + 7.0 * t);
  }
  return sum * 0.17;
}
vec3 sky(vec3 ro, vec3 rd, bool withStars) {
  float y = max(rd.y, 0.0);
  vec3 c = mix(srgb(0x0d3140), srgb(0x01040d), pow(y, 0.42)) * 0.55;
  c += srgb(0x12d18a) * 0.05 * exp(-5.0 * y);
  if (withStars) c += vec3(0.8, 0.9, 1.0) * stars(rd.xz / (rd.y + 0.35) * 1.4, 0.16) * smoothstep(0.03, 0.3, y);
  return c + curtain(ro, rd);
}
vec3 scene(vec2 p, vec2 uv) {
  vec3 ro = vec3(0.0, 0.62, -3.0);
  vec3 to = vec3(0.4 * sin(uV * 1.7), mix(3.6, 5.2, uPoster), 9.0);
  vec3 rd = ray(p, ro, to, mix(0.86, 1.05, uPoster));
  float t = 0.05, h = 1.0;
  bool hit = false;
  for (int i = 0; i < 190; i++) {
    vec3 q = ro + rd * t;
    h = q.y - height(q.xz);
    if (h < 0.0015 * t) { hit = true; break; }
    t += max(0.36 * h, 0.004 * t);
    if (t > 90.0) break;
  }
  float ice = rd.y < 0.0 ? -ro.y / rd.y : 1e9;
  vec3 c;
  if (ice < t) {
    // The frozen water: the sky again, blurred along the ripples, with snow drifted over it.
    vec3 q = ro + rd * ice;
    float drift = smoothstep(0.47, 0.62, fbm(q.xz * vec2(0.55, 1.3) + 3.0, 5));
    vec3 n = normalize(vec3((noise(q.xz * 5.0) - 0.5) * 0.05, 1.0, (noise(q.xz * vec2(3.0, 9.0) + 7.0) - 0.5) * 0.1) + 0.022 * randSphere());
    vec3 rr = reflect(rd, n);
    rr.y = abs(rr.y);
    float tt = 0.1;
    bool shore = false;
    for (int i = 0; i < 60; i++) { vec3 s = q + rr * tt; float d = s.y - height(s.xz); if (d < 0.01) { shore = true; break; } tt += max(0.45 * d, 0.03); if (tt > 60.0) break; }
    vec3 mirror = shore ? srgb(0x06141c) * 0.5 : sky(q, rr, false);
    float f = 0.12 + 0.88 * pow(1.0 - max(dot(-rd, n), 0.0), 4.0);
    c = mix(srgb(0x02121a) * 0.5, mirror, f);
    c = mix(c, srgb(0x9fd8d8) * 0.075 + srgb(0x1dffa0) * 0.035, drift * 0.8);
    c = mix(c, sky(ro, normalize(vec3(rd.x, 0.02, rd.z)), false) * 0.5, 1.0 - exp(-0.0006 * ice * ice));
  } else if (hit) {
    vec3 q = ro + rd * t;
    vec2 e = vec2(0.012 * t * 0.35 + 0.004, 0.0);
    vec3 n = normalize(vec3(height(q.xz - e.xy) - height(q.xz + e.xy), 2.0 * e.x, height(q.xz - e.yx) - height(q.xz + e.yx)));
    float snow = smoothstep(0.42, 0.72, n.y + 0.22 * (fbm(q.xz * 2.3, 4) - 0.5));
    vec3 ground = mix(srgb(0x0b1418), srgb(0xcfe9f2), snow);
    vec3 light = srgb(0x25ff9f) * 0.17 * max(dot(n, normalize(vec3(0.2, 1.0, 0.35))), 0.0) + srgb(0x7c5cff) * 0.1 * max(dot(n, normalize(vec3(-0.8, 0.5, -0.2))), 0.0) + srgb(0x224a66) * 0.09;
    c = ground * light;
    c = mix(c, srgb(0x0c3c40) * 0.16, 1.0 - exp(-0.00045 * t * t));
  } else c = sky(ro, rd, true);

  // The cabin's window, and what it lights.
  vec3 cabin = vec3(-1.05 + 0.5 * sin(uV * 2.0), 0.07, 5.2);
  vec3 to2 = cabin - ro;
  float along = dot(to2, rd);
  float off = length(ro + rd * along - cabin);
  c += srgb(0xffa040) * (0.0016 / (off * off + 0.0007)) * 0.55;
  return c * 1.5;
}
