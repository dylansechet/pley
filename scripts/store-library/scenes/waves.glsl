// Saltwater: a small fishing boat on a long swell at dawn, the sun low behind the water.
// Meters; the camera looks along +z and the boat lies ahead of it.

// Loops start here, not at a constant, so the shader compiler keeps them loops.
#define ZERO min(0, int(uSample))

const vec3 SUN = vec3(0.2922, 0.0790, 0.9531);
const vec2 BOAT = vec2(4.6, 38.0);

float cloudy(vec2 p, int n) { float a = 0.5, s = 0.0; for (int i = ZERO; i < n; i++) { s += a * noise(p); p = TURN * p * 2.03; a *= 0.5; } return s; }

// The dawn: gold at the sun, blue above, a broken sheet of cloud whose edges burn toward the sun.
vec2 sheet(vec3 d) { vec2 q = d.xz / (max(d.y, 0.0) + 0.11); return vec2(q.x + 0.35 * q.y, q.y * 0.62) * 0.95; }
vec3 sky(vec3 rd, float disc) {
  float y = max(rd.y, 0.0), s = max(dot(rd, SUN), 0.0), side = max(dot(normalize(rd.xz), normalize(SUN.xz)), 0.0);
  vec3 c = mix(srgb(0x7fb2cc) * 0.56, srgb(0x1a4f86) * 0.40, smoothstep(0.02, 0.55, y));
  c = mix(c, srgb(0xffb982) * 0.74, exp(-8.5 * y) * (0.22 + 0.78 * pow(side, 4.0)));
  vec2 q = sheet(rd), to = sheet(SUN) - q, drift = vec2(0.010 * uTime, 3.0);
  to *= 0.16 / (length(to) + 0.4);
  vec2 bend = 0.75 * vec2(cloudy(q * 0.9 + drift, 3), cloudy(q * 0.9 + 7.0 + drift, 3));
  float n = 0.0, m = 0.0;
  for (int i = ZERO; i < 3; i++) {
    float v = cloudy((q + bend + drift) * vec2(1.0, 1.7) + to * float(i), 8);
    if (i == 0) n = v; else m += 0.5 * v;
  }
  // Fine combed streaks in the thin parts.
  float comb = cloudy((q + 0.6 * bend + drift) * vec2(3.2, 11.0) + 4.0, 5) - 0.47;
  n += 0.16 * comb * disc;
  float cloud = smoothstep(0.42, 0.60, n) * smoothstep(0.012, 0.09, y) * mix(0.4, 1.0, disc); // softer in the water's mirror
  float lit = clamp((n - m) * 5.0 + 0.42 + 0.5 * comb - 1.3 * max(n - 0.58, 0.0), 0.0, 1.0);
  vec3 fire = mix(mix(srgb(0xf0b0a0) * 0.62, srgb(0xffb468) * 1.9, pow(side, 5.0)), srgb(0xd9e4ee) * 0.72, smoothstep(0.08, 0.48, y));
  vec3 body = mix(mix(srgb(0x6f86a6) * 0.42, srgb(0x86829c) * 0.50, pow(side, 6.0)), srgb(0x34608c) * 0.32, smoothstep(0.02, 0.24, y));
  c = mix(c, mix(body, fire, lit * lit), cloud * 0.9);
  float veil = 1.0 - 0.75 * cloud * smoothstep(0.35, 0.65, n);
  c += srgb(0xffb45e) * (0.24 * pow(s, 18.0) + 0.95 * pow(s, 150.0));
  // The sun burns out the air around it, so its edge is never quite seen.
  c += disc * veil * (srgb(0xffc070) * 1.6 * pow(s, 700.0) + srgb(0xffd9a0) * 5.0 * pow(s, 5000.0) + srgb(0xffeccb) * 34.0 * smoothstep(0.999900, 0.999985, s));
  return c;
}

float crest(float x) { return 2.0 * exp(sin(x) - 1.0) - 0.93; }
// The long swell, which the boat rides.
float swell(vec2 p) {
  return 1.75 * crest(dot(p, vec2(0.17, -0.985)) * 0.112 + 5.35 + 0.38 * uTime) + 0.50 * crest(dot(p, vec2(-0.55, -0.835)) * 0.205 + 1.2 + 0.55 * uTime);
}
// The wind's waves over it: summed sines that drag each other to sharp crests.
float sea(vec2 p, int n) {
  float f = 0.42, s = 0.0, w = 1.0, a = -1.45, sum = 0.0, v = 0.9, base = swell(p);
  for (int i = ZERO; i < n; i++) {
    vec2 d = vec2(cos(a), sin(a));
    float x = dot(d, p) * f + uTime * v + float(i) * 1.7, k = exp(sin(x) - 1.0);
    p -= d * k * cos(x) * w * 0.13 / f;
    s += k * w; sum += w;
    w *= 0.80; f *= 1.22; v *= 1.08; a += 2.399;
  }
  return base + s / sum * 2.1 - 0.95;
}

float box(vec3 q, vec3 b) { vec3 d = abs(q) - b; return length(max(d, 0.0)) + min(max(d.x, max(d.y, d.z)), 0.0); }
float stick(vec3 q, vec3 a, vec3 b, float r) { q -= a; b -= a; return length(q - b * clamp(dot(q, b) / dot(b, b), 0.0, 1.0)) - r; }
vec2 near(vec2 a, float d, float id) { return d < a.x ? vec2(d, id) : a; }

// The boat's own space: x across, y up from the waterline, z toward the bow; it leans as the swell does.
mat3 hold; vec3 berth;
void moor() {
  float e = 2.2, h = swell(BOAT);
  berth = vec3(BOAT.x, h + 0.02, BOAT.y);
  vec3 up = normalize(vec3(-(swell(BOAT + vec2(e, 0)) - h) / e, 1.0, -(swell(BOAT + vec2(0, e)) - h) / e));
  up = normalize(up + vec3(0.05 * sin(uTime * 0.5 + 1.0), 0.0, 0.0));
  vec3 bow = normalize(vec3(0.93, 0.0, -0.36));
  vec3 across = normalize(cross(up, bow));
  hold = mat3(across, up, cross(across, up));
}
// 1 hull, 2 cabin, 3 dark gear, 4 lit glass, 5 people, 6 floats, 7 net.
vec2 boat(vec3 q) {
  float bound = box(q - vec3(0, 2.4, 0), vec3(1.9, 3.8, 5.4));
  if (bound > 1.5) return vec2(bound, 1.0);
  vec2 o = vec2(1e5, 0.0);
  float z = q.z - 0.42 * max(q.y, -0.5) * smoothstep(0.0, 4.0, q.z), u = z / 4.8;
  float rail = 1.0 + (u > 0.0 ? 0.95 * u * u : 0.22 * u * u);
  float wide = 1.62 * (1.0 - pow(clamp(u, 0.0, 1.0), 2.7)) * (1.0 - 0.14 * pow(clamp(-u, 0.0, 1.0), 2.0));
  wide *= mix(0.62, 1.0, smoothstep(-0.9, 0.8, q.y));
  float side = (abs(q.x) - wide) * 0.85, ends = max(-4.8 - z, z - 4.8);
  float hull = max(max(side, ends), max(q.y - rail, -0.9 - q.y));
  float well = max(max(side + 0.11, ends + 0.12), 0.45 + 0.35 * smoothstep(0.1, 0.9, u) - q.y);
  o = near(o, max(hull, -well) * 0.75, 1.0);
  o = near(o, max(max(side, ends), abs(q.y - rail) - 0.015) * 0.75 - 0.022, 3.0);
  o = near(o, max(max(side, ends), abs(q.y - rail + 0.44) - 0.012) * 0.75 - 0.022, 3.0);
  // The wheelhouse, its roof and its windows.
  vec3 w = q - vec3(0, 1.75, 0.9);
  w.z += 0.10 * w.y;
  float house = box(w, vec3(0.92, 1.25, 1.05)) - 0.04;
  float pane = max(abs(w.y - 0.52) - 0.33, min(max(abs(abs(w.x) - 0.42) - 0.33, 0.9 - abs(w.z)), max(abs(abs(w.z) - 0.48) - 0.38, 0.8 - abs(w.x))));
  o = near(o, max(house, -max(pane, -house - 0.05)), 2.0);
  o = near(o, max(house + 0.04, pane - 0.02), 4.0);
  o = near(o, box(w - vec3(0, 1.36, 0.08), vec3(1.08, 0.05, 1.30)) - 0.03, 3.0);
  o = near(o, box(q - vec3(0, 1.0, 2.85), vec3(0.55, 0.35, 0.95)) - 0.05, 2.0);
  // On the roof a radar and whip aerials; a funnel behind, a life ring on the side.
  o = near(o, box(q - vec3(0, 3.42, 1.15), vec3(0.42, 0.07, 0.07)) - 0.03, 2.0);
  o = near(o, stick(q, vec3(0, 3.1, 1.15), vec3(0, 3.4, 1.15), 0.06), 3.0);
  o = near(o, stick(q, vec3(0.8, 3.1, 0.3), vec3(0.95, 5.2, 0.1), 0.014), 3.0);
  o = near(o, stick(q, vec3(-0.8, 3.1, 1.6), vec3(-0.9, 4.6, 1.5), 0.012), 3.0);
  o = near(o, stick(q, vec3(-0.55, 1.2, -0.45), vec3(-0.55, 3.5, -0.5), 0.10), 3.0);
  o = near(o, length(vec2(length(q.yz - vec2(1.42, 1.35)) - 0.25, abs(q.x) - 1.02)) - 0.065, 6.0);
  // The bow's rail on its posts, old tires hung for fenders.
  float far = smoothstep(2.9, 4.6, q.z), top = 1.98 + 0.30 * far, inset = 1.30 * (1.0 - pow(clamp((q.z - 1.9) / 3.35, 0.0, 1.0), 2.4));
  vec3 g = vec3(abs(q.x) - inset, q.y - top, q.z);
  o = near(o, max(length(g.xy) * 0.6 - 0.008, max(2.3 - q.z, q.z - 5.2)), 3.0);
  g.z -= 0.85 * clamp(floor((q.z - 2.4) / 0.85 + 0.5), 0.0, 3.0) + 2.4;
  o = near(o, max(length(g.xz) * 0.6 - 0.007, max(q.y - top, 1.0 - q.y)), 3.0);
  g = q - vec3(0, 0.62, -0.35); g.z -= 1.9 * clamp(floor(g.z / 1.9 + 0.5), -1.0, 1.0); g.x = abs(g.x) - 1.70;
  o = near(o, length(vec2(length(g.yz) - 0.20, g.x)) - 0.075, 8.0);
  o = near(o, stick(g, vec3(0, 0.2, 0), vec3(-0.06, 0.55, 0), 0.014), 3.0);
  // Mast, boom and stays; a gantry aft with the net's drum.
  o = near(o, stick(q, vec3(0, 3.0, -0.35), vec3(0, 6.9, -0.55), 0.065), 3.0);
  o = near(o, stick(q, vec3(0, 3.4, -0.45), vec3(0, 5.3, -3.7), 0.05), 3.0);
  o = near(o, stick(q, vec3(0, 6.6, -0.5), vec3(0, 2.0, 5.3), 0.016), 3.0);
  o = near(o, stick(q, vec3(0, 6.6, -0.5), vec3(0, 5.3, -3.7), 0.014), 3.0);
  o = near(o, stick(q, vec3(0, 5.3, -3.7), vec3(0, 2.75, -4.1), 0.014), 3.0);
  vec3 m = vec3(abs(q.x), q.yz);
  o = near(o, stick(m, vec3(0, 6.3, -0.5), vec3(1.5, 1.1, -0.9), 0.014), 3.0);
  o = near(o, stick(m, vec3(1.25, 0.6, -4.05), vec3(1.05, 2.8, -4.15), 0.06), 3.0);
  o = near(o, stick(q, vec3(-1.05, 2.8, -4.15), vec3(1.05, 2.8, -4.15), 0.06), 3.0);
  o = near(o, stick(q, vec3(-0.85, 1.25, -3.6), vec3(0.85, 1.25, -3.6), 0.36 + 0.03 * sin(q.x * 16.0)), 7.0);
  // The net, heaped on deck and slung over the rail.
  float heap = length((q - vec3(-0.2, 0.85, -1.7)) / vec3(1.35, 0.62, 0.7)) - 1.0;
  heap = min(heap * 0.62, length((q - vec3(0, 0.95, -3.1)) / vec3(1.72, 0.32, 0.42)) * 0.32 - 0.32);
  o = near(o, heap + 0.05 * sin(q.x * 13.0) * sin(q.z * 15.0) * sin(q.y * 12.0), 7.0);
  // Floats along the side, crates on deck.
  vec3 f = q - vec3(0, 0.62, -0.9); f.z -= 3.4 * clamp(floor(f.z / 3.4 + 0.5), -1.0, 0.0); f.x = abs(f.x) - 1.70;
  o = near(o, length(f * vec3(1, 0.7, 1)) - 0.14, 6.0);
  o = near(o, box(q - vec3(0.7, 0.85, -2.6), vec3(0.32, 0.28, 0.4)) - 0.03, 6.0);
  // The two brothers: one bent to the net, one alone on the fore hatch, a hand on the stay.
  for (int i = ZERO; i < 2; i++) {
    bool aft = i == 0;
    vec3 b = q - (aft ? vec3(-0.45, 0.70, -2.35) : vec3(-0.10, 1.40, 3.42));
    b.xz = b.xz * (aft ? mat2(0.921, -0.389, 0.389, 0.921) : mat2(0.955, 0.296, -0.296, 0.955));
    vec3 hip = vec3(0, 0.88, 0), neck = aft ? vec3(0, 1.36, -0.30) : vec3(0, 1.46, 0.03), m = vec3(abs(b.x), b.yz);
    // Legs in boots, trousers wide over them.
    float stand = b.x > 0.0 ? 0.14 : -0.10;
    float man = stick(m, vec3(0.13, 0.04, stand), vec3(0.09, 0.86, 0), 0.085 - 0.02 * smoothstep(0.35, 0.2, b.y));
    man = min(man, stick(m, vec3(0.13, 0.04, stand), vec3(0.13, 0.04, stand + 0.12), 0.055));
    // A heavy jacket, broad at the shoulder.
    vec3 lean = b - mix(hip, neck, clamp((b.y - 0.88) / (neck.y - 0.88), 0.0, 1.0));
    float chest = length(vec3(lean.x / mix(0.165, 0.215, smoothstep(0.95, 1.35, b.y)), lean.z / 0.125, 0.0)) - 1.0;
    man = smin(man, max(chest * 0.12, abs(b.y - 0.5 * (0.80 + neck.y)) - 0.5 * (neck.y - 0.80)) - 0.012, 0.05);
    vec3 elbow = aft ? vec3(0.30, 1.05, -0.42) : (b.x > 0.0 ? vec3(0.27, 1.32, 0.27) : vec3(0.29, 1.14, -0.08));
    vec3 hand = aft ? vec3(0.17, 0.80, -0.72) : (b.x > 0.0 ? vec3(0.15, 1.56, 0.52) : vec3(0.27, 0.90, 0.06));
    man = smin(man, stick(m, vec3(0.19, neck.y - 0.05, neck.z), elbow, 0.062), 0.05);
    man = smin(man, stick(m, elbow, hand, 0.050), 0.03);
    // The head, and a knitted cap.
    vec3 h = b - neck - (aft ? vec3(0, 0.19, -0.09) : vec3(0, 0.22, 0.02));
    man = min(man, min(length(h * vec3(1.18, 0.92, 1.0)) - 0.105, stick(b, neck - vec3(0, 0.05, 0), neck + vec3(0, 0.11, 0), 0.055)));
    man = min(man, max(length(h - vec3(0, 0.045, -0.012)) - 0.118, 0.02 - h.y));
    o = near(o, man * 0.85, aft ? 5.0 : 5.4);
  }
  return o;
}
// How much of a sight line's way a slab the boat's size stands in.
float blocked(vec3 q, vec3 d) {
  q = (q - berth) * hold; d = d * hold;
  float s = 0.0;
  for (int i = ZERO; i < 2; i++) {
    vec3 at = i == 0 ? vec3(0, 0.4, 0) : vec3(0, 2.0, 0.9), b = i == 0 ? vec3(1.5, 0.9, 4.7) : vec3(0.95, 1.4, 1.1);
    vec3 m = 1.0 / (abs(d) + 1e-4) * sign(d + 1e-6), n = m * (q - at), k = abs(m) * b;
    vec3 a = -n - k, e = -n + k;
    float tn = max(max(a.x, a.y), a.z), tf = min(min(e.x, e.y), e.z);
    s = max(s, smoothstep(0.0, 0.5, tf - max(tn, 0.0)));
  }
  return s;
}

// Foam: a net of bubbles at three sizes, holes torn in it.
float lace(vec2 p) {
  p += 0.5 * vec2(cloudy(p * 1.3, 3), cloudy(p * 1.3 + 9.0, 3));
  float s = 0.0;
  for (int k = ZERO; k < 3; k++) {
    vec2 i = floor(p), f = fract(p);
    float a = 9.0, b = 9.0;
    for (int j = ZERO; j < 9; j++) {
      vec2 g = vec2(j % 3, j / 3) - 1.0;
      float d = length(g + vec2(hash2(i + g), hash2(i + g + 17.0)) - f);
      if (d < a) { b = a; a = d; } else b = min(b, d);
    }
    s += (k == 0 ? 0.44 : (k == 1 ? 0.34 : 0.22)) * (1.0 - smoothstep(0.0, 0.46, b - a));
    p = TURN * p * 2.3 + 5.0;
  }
  return s;
}

// The bow wave: a torn sheet of white water thrown up and back, drops flung off its edge; in the boat's space.
float splash(vec3 q) {
  float back = 5.0 - q.z, side = abs(q.x) - 0.25 - 0.42 * max(back, 0.0) * exp(-0.12 * back), low = q.y + 0.35;
  if (back < -0.7 || back > 5.2 || low < 0.0 || low > 2.8) return 0.0;
  // Its height, ragged along the hull, each jet leaning its own way.
  back += 0.55 * low * (noise(vec2(low * 2.6 + 2.0 * uTime, back * 1.3)) - 0.2) + 0.12 * (noise(vec2(low * 9.0, back * 7.0 + 3.0 * uTime)) - 0.5);
  float x = back - 0.60 * low - 0.9 * uTime;
  float tall = 1.45 * smoothstep(-0.6, 1.5, back) * exp(-0.50 * max(back - 1.3, 0.0)) + 0.25;
  float torn = 0.22 + 1.05 * noise(vec2(x * 1.5, 3.0)) + 0.50 * noise(vec2(x * 6.0, 8.0)) + 0.22 * noise(vec2(x * 19.0, 2.0));
  float h = low / max(tall * torn, 0.05), body = exp(-pow(side / 0.32, 2.0));
  float web = noise(vec3(x * 7.0, low * 4.0 + 2.0 * uTime, side * 5.0)) * 0.6 + 0.4 * noise(vec3(x * 19.0, low * 10.0 + 5.0 * uTime, side * 9.0));
  float torrent = smoothstep(1.05, 0.25, h) * smoothstep(0.30, 0.66, web + 0.30 * (1.0 - h));
  vec3 c = vec3(x * 13.0 + 3.0 * low, low * 13.0 + 7.0 * uTime, side * 7.0), i = floor(c); c -= i;
  float k = hash3(i), drops = step(0.80, k) * smoothstep(0.30, 0.10, length(c - 0.3 - 0.4 * vec3(hash3(i + 3.0), hash3(i + 7.0), 0.5)) + 1.5 * (1.0 - k)) * smoothstep(2.3, 0.6, h);
  return body * (2.4 * torrent + 3.0 * drops);
}

// Gulls that follow the net: how much of a sight line a bird fills, and how lit it is.
vec2 gulls(vec2 p) {
  vec2 s = vec2(0.0);
  for (int i = ZERO; i < 9; i++) {
    float k = float(i), size = 0.020 + 0.034 * pow(hash1(k + 21.0), 2.0) + (i == 0 ? 0.030 : 0.0);
    vec2 at = i == 0 ? vec2(0.02, 0.33) : vec2(-0.12, 0.20) + vec2(0.62 * hash1(k + 3.0) - 0.16, 0.52 * hash1(k + 9.0) - 0.05);
    at += vec2(-0.21, 0.02) * uPoster + 0.014 * vec2(sin(0.3 * uTime + k), cos(0.4 * uTime + 2.0 * k));
    vec2 q = (p - at) / size;
    if (dot(q, q) > 1.7) continue;
    float a = 0.7 * (hash1(k + 5.0) - 0.5); q = mat2(cos(a), -sin(a), sin(a), cos(a)) * q;
    // Seen half from the side: the far wing is shorter, the body lies along the flight.
    float turn = 0.62 + 0.38 * hash1(k + 12.0), flap = 0.5 + 0.5 * sin(1.7 * uTime + k * 2.1), side = q.x > 0.0 ? 1.0 : turn, x = abs(q.x) / side;
    float wrist = mix(0.10, 0.42, flap), tip = mix(-0.22, 0.30, flap);
    float y = x < 0.42 ? wrist * sin(x / 0.42 * 1.5708) : mix(wrist, tip, pow((x - 0.42) / 0.58, 1.4));
    float chord = 0.125 * (1.0 - 0.50 * x) * smoothstep(1.0, 0.78, x) + 0.004;
    float wing = max(abs(q.y - y + 0.30 * chord) - 0.55 * chord, x - 1.0);
    vec2 b = q - vec2(0.05, -0.02); b = mat2(0.97, 0.24, -0.24, 0.97) * b;
    float body = length(b / vec2(0.27, 0.078)) - 1.0, head = length(b - vec2(0.25, 0.035)) - 0.062;
    float tail = (length((b - vec2(-0.27, 0.004)) / vec2(0.15, 0.052)) - 1.0) * 0.05, beak = max(abs(b.y - 0.03) - 0.018, abs(b.x - 0.32) - 0.06);
    float d = min(min(wing, body * 0.08), min(head, min(tail, beak)));
    float on = smoothstep(0.012, -0.012, d);
    if (on > s.x) s = vec2(on, clamp(0.35 + 5.0 * (q.y - (wing < min(body * 0.08, head) ? y - 0.05 : -0.02)), 0.0, 1.0) * (1.0 - 0.75 * smoothstep(0.80, 0.90, x)));
  }
  return s;
}

vec3 scene(vec2 p, vec2 uv) {
  p.x = -p.x;
  moor();
  vec3 ro = vec3(0.0, swell(vec2(0.0)) + 2.3, 0.0);
  vec3 to = ro + mix(vec3(-0.4, 2.6, 38.0), vec3(4.2, 4.0, 38.0), uPoster);
  vec3 rd = ray(p, ro, to, mix(1.75, 1.40, uPoster));
  // A long lens's focus, on the boat.
  vec2 a = rand2(); a = sqrt(a.x) * vec2(cos(a.y * 6.2832), sin(a.y * 6.2832)) * 0.028;
  vec3 sharp = ro + rd * 38.0; ro += vec3(a, 0.0); rd = normalize(sharp - ro);

  // The boat.
  vec3 lo = (ro - berth) * hold, ld = rd * hold;
  float t = 28.0, id = 0.0;
  bool hit = false;
  for (int i = ZERO; i < 110; i++) {
    vec2 m = boat(lo + ld * t);
    if (m.x < 0.0003 * t) { hit = true; id = m.y; break; }
    t += m.x * 0.85;
    if (t > 50.0) break;
  }
  if (!hit) t = 1e5;

  // The sea.
  float ts = 1e5;
  if (rd.y < 0.06) {
    float s = 0.5;
    bool open = false;
    for (int i = ZERO; i < 200; i++) {
      vec3 q = ro + rd * s;
      float d = q.y - sea(q.xz, 9);
      if (d < 0.0015 * s) { ts = s; break; }
      if (q.y > 5.0 && rd.y > 0.0) { open = true; break; }
      s += max(d * 0.55, s * mix(0.004, 0.026, smoothstep(20.0, 90.0, s)));
      if (s > 900.0) { open = true; break; }
    }
    // A sight line that skims the crests for good has met the water too.
    if (ts > 1e4) ts = !open ? s : (rd.y < -0.0005 ? -ro.y / rd.y : ts);
  }

  float end = min(t, ts), share = 1.0, disc = 1.0;
  bool water = ts < t;
  vec3 c = vec3(0.0), n = vec3(0, 1, 0), look = rd, q = ro + rd * min(end, 3000.0);
  if (end < 1e4) {
    float e = water ? 0.006 + 0.0011 * ts : 0.0005 * t;
    int fine = ts < 25.0 ? 30 : (ts < 70.0 ? 24 : 15);
    vec3 g = vec3(0.0);
    for (int i = ZERO; i < 4; i++) {
      vec3 k = 0.5773 * (2.0 * vec3((((i + 3) >> 1) & 1), ((i >> 1) & 1), (i & 1)) - 1.0), v = q + k * e;
      g += k * (water ? v.y - sea(v.xz, fine) : boat((v - berth) * hold).x);
    }
    n = normalize(g);
  }
  vec3 gold = srgb(0xffc98a) * 3.2;
  if (water) {
    n = normalize(mix(n, vec3(0, 1, 0), 1.0 - exp(-ts * 0.0012)));
    float facing = max(dot(-rd, n), 0.0), fr = 0.02 + 0.98 * pow(1.0 - facing, 5.0);
    look = reflect(rd, normalize(n + 0.02 * randSphere())); look.y = abs(look.y) + 0.01 + 0.16 * (1.0 - exp(-ts * 0.006)); look = normalize(look);
    disc = 0.0;
    float hull = blocked(q, look), shade = blocked(q, normalize(SUN * vec3(1, 2.2, 1)));
    // Light through the wave: how much water stands between this point and the sun.
    float thick = 0.0;
    for (int i = ZERO; i < 7; i++) {
      float d = 0.22 * pow(1.62, float(i));
      vec3 v = q - vec3(0, 0.12, 0) + normalize(vec3(SUN.x, 0.10, SUN.z)) * d;
      thick += d * 0.5 * smoothstep(-0.05, 0.25, sea(v.xz, 6) - v.y);
    }
    float through = exp(-0.75 * thick) * (0.25 + 0.75 * pow(max(dot(normalize(rd.xz), normalize(SUN.xz)), 0.0), 2.0));
    c = srgb(0x05344a) * 0.30 + srgb(0x0f6f80) * 0.16 * clamp(0.5 + 0.35 * q.y, 0.0, 1.0);
    c += (srgb(0x1f9c8e) * 0.46 + srgb(0xb8dc8c) * 0.34 * through * through) * through * (1.0 - 0.8 * shade) * smoothstep(-0.6, 1.6, q.y);
    c *= 1.0 - fr;
    vec3 middle = normalize(SUN - rd);
    float tight = mix(900.0, 160.0, 1.0 - exp(-ts * 0.012));
    c += gold * fr * (1.0 - shade) * (tight * 0.055) * exp(-tight * (1.0 - dot(n, middle)));
    // White water: torn off the crests, drifting in rafts, and pushed aside by the hull.
    vec3 b = (q - berth) * hold;
    float high = q.y - swell(q.xz), rafts = cloudy(q.xz * vec2(0.10, 0.22) + 3.0, 4);
    float cover = smoothstep(0.35, 1.05, high) * 0.8 + 0.6 * smoothstep(0.52, 0.72, rafts);
    float wash = length(max(abs(b.xz) - vec2(1.0, 4.2), 0.0));
    cover = max(cover, 1.05 * exp(-1.3 * wash));
    cover = max(cover, smoothstep(1.0, 0.3, abs(b.x) / (1.1 - 0.16 * b.z)) * smoothstep(-3.0, -5.0, b.z) * exp(0.05 * (b.z + 5.0)));
    float net = lace(q.xz * vec2(1.25, 1.6) + 0.5 * n.xz) * 0.8 + 0.30 * cloudy(q.xz * 3.0, 4);
    float foam = smoothstep(0.98 - cover, 1.42 - cover, net) * smoothstep(0.28, 0.60, cover);
    foam *= exp(-ts * 0.004);
    vec3 white = srgb(0xcfe2ee) * 0.55 + gold * 0.22 * max(dot(n, SUN) + 0.15, 0.0) * (1.0 - shade);
    c = mix(c, white, clamp(foam, 0.0, 1.0) * 0.9);
    share = fr * (1.0 - 0.9 * foam) * (1.0 - 0.85 * hull);
    c += fr * hull * srgb(0x24323c) * 0.3;
  } else if (hit) {
    vec3 b = (q - berth) * hold;
    float grime = cloudy(vec2(b.z * 1.3 + b.x, b.y * 0.7) * 2.0, 4), gloss = 0.10;
    vec3 base = srgb(0x23282c);
    if (id < 1.5) {
      float strake = b.y - 0.55 * pow(max(b.z / 4.8, 0.0), 2.0);
      base = mix(srgb(0x1f7c8c), srgb(0xeeeae0), smoothstep(0.50, 0.52, strake));
      base = mix(base, srgb(0xe0b050), step(abs(strake - 0.47), 0.035));
      base = mix(base, srgb(0x7c2a20), smoothstep(0.10, 0.07, b.y));
      base *= 1.0 - 0.25 * smoothstep(0.03, 0.0, abs(fract(strake * 4.5) - 0.5) / 4.5);
      // Rust weeps from the rail, weed at the waterline, bare wood where the nets drag.
      base = mix(base, srgb(0x8a8478), 0.6 * smoothstep(0.50, 0.66, cloudy(vec2(b.z * 2.2, b.y * 5.0) + 7.0, 5)));
      base = mix(base, srgb(0x26352a), 0.8 * smoothstep(0.30, 0.0, b.y + 0.25 * cloudy(b.zz * 3.0, 3) - 0.1));
      base = mix(base, srgb(0x7a4a2c), 0.75 * smoothstep(0.48, 0.72, cloudy(vec2(b.z * 3.5, b.y * 0.6), 4)) * smoothstep(1.5, 0.1, b.y));
      if (n.y > 0.7) base = srgb(0x7d6a52);
    } else if (id < 2.5) base = mix(srgb(0xf0ece0), srgb(0xa89a84), 0.6 * smoothstep(0.45, 0.8, grime));
    else if (id < 3.5) base = srgb(0x2e3234);
    else if (id < 4.5) { base = srgb(0x101a20); gloss = 0.5; }
    else if (id < 5.2) base = b.y > 2.24 ? srgb(0x8a3a26) : (b.y > 2.08 ? srgb(0x9a6a50) : srgb(0xe89a1c)); // yellow oilskins, a red cap
    else if (id < 5.8) base = b.y > 3.08 ? srgb(0x2a3a4a) : (b.y > 2.92 ? srgb(0x9a6a50) : (b.y > 2.24 ? srgb(0x24384e) : srgb(0x2c2a28)));
    else if (id > 7.5) base = srgb(0x15171a);
    else if (id < 6.5) base = srgb(0xb8491f);
    else base = srgb(0x22483e) * (0.6 + 0.8 * noise(b.xz * 14.0));
    vec3 amb = mix(srgb(0x1c4a58) * 0.35, srgb(0x9dbcd4) * 0.62, 0.5 + 0.5 * n.y);
    vec3 key = gold * 1.35 * max(dot(n, SUN), 0.0) + gold * 0.10 * pow(max(1.0 + dot(rd, n), 0.0), 3.0);
    float occ = clamp(boat(b + 0.35 * (n * hold)).x / 0.35, 0.15, 1.0);
    c = base * (amb * occ + key);
    look = reflect(rd, n); disc = 0.0;
    share = gloss * (0.08 + 0.92 * pow(1.0 - max(dot(-rd, n), 0.0), 4.0));
    // Lamplight in the wheelhouse, a sash across each window.
    if (id > 3.5 && id < 4.5) c += srgb(0xffa648) * mix(0.30, 1.25, smoothstep(1.75, 2.65, b.y)) * (0.7 + 0.6 * noise(b * 3.0)) * (abs(b.x) > 0.85 ? step(0.022, abs(abs(b.z - 0.86) - 0.48)) : 1.0);
  }
  c += share * sky(look, disc);
  // Spray at the bow, bright where the sun comes through it.
  for (int i = ZERO; i < 14; i++) {
    float s = 40.2 - (float(i) + rand()) * 0.42;
    if (s > end + 0.2) continue;
    float d = splash((ro + rd * s - berth) * hold);
    c = mix(c, mix(srgb(0xb4c8d6) * 0.62, srgb(0xfff0da) * 1.25, exp(-1.2 * d)), 1.0 - exp(-d * 1.5));
  }
  vec2 bird = gulls(vec2(-p.x, p.y));
  if (end > 1e4) c = mix(c, mix(srgb(0x4a5564) * 0.42, srgb(0xffe6c8) * 0.95, bird.y), bird.x * 0.95);

  // Sea haze, gold toward the sun.
  float g = max(dot(rd, SUN), 0.0);
  float side = max(dot(normalize(rd.xz), normalize(SUN.xz)), 0.0);
  vec3 haze = mix(srgb(0x7fb2cc) * 0.52, srgb(0xffb982) * 0.74, 0.22 + 0.78 * pow(side, 4.0)) + srgb(0xffb45e) * 0.24 * pow(g, 12.0);
  c = mix(c, haze, end > 1e4 ? 0.0 : (1.0 - exp(-pow(end * 0.0026, 1.6))) * 0.92);
  // The masthead light.
  vec3 lamp = berth + hold * vec3(0, 7.05, -0.55) - ro;
  float along = dot(lamp, rd), off = length(lamp - rd * along);
  c += srgb(0xffe0b0) * 0.005 / (off * off + 0.003);
  // Her starboard light.
  lamp = berth + hold * vec3(-1.08, 3.02, 1.7) - ro; along = dot(lamp, rd); off = length(lamp - rd * along);
  if (along < end + 0.4) c += srgb(0x38ff9a) * 0.0028 / (off * off + 0.002);
  return c * 1.1;
}
