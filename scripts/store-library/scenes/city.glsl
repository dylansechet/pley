// Neon Rain: a drowned street between towers at night, a courier standing in a skiff under an umbrella,
// and the ring of neon she is heading for, hanging in the haze.

const float CELL = 16.0, HALF = 7.75, STOREY = 2.8, HAZE = 0.0085, SPEED = 9.0;
const vec3 RING = vec3(1.0, 20.0, 82.0);
const float RING_R = 13.0;
// The skiff is nearer on a wide picture, where all is smaller.
#define SKIFF mix(vec3(1.87, 0.0, 12.5), vec3(2.03, 0.0, 14.0), uPoster)
const mat2 HEADING = mat2(0.94, -0.342, 0.342, 0.94);
#define LAMP (SKIFF + vec3(-0.742, 0.98, 2.04))
const vec3 MAGENTA = vec3(1.0, 0.03, 0.34), CYAN = vec3(0.02, 0.62, 0.9), VIOLET = vec3(0.3, 0.07, 1.0), AMBER = vec3(1.0, 0.42, 0.1);

/** Two numbers from 0 to 1 that fill the square evenly over a pixel's samples, for its place, the lens and the water. */
vec2 even(int n) {
  vec2 turn = vec2(hash2(gl_FragCoord.xy + float(n) * 37.0), hash2(gl_FragCoord.yx + float(n) * 91.0 + 13.0));
  return fract(turn + (uSample + 1.0) * (n == 0 ? vec2(0.898654, 0.807578) : n == 1 ? vec2(0.725733, 0.652184) : vec2(0.586088, 0.526690)));
}

int what;      // what map() found nearest: 1 wall, 2 trim, 3 hanging sign, 4 wall sign, 5 skiff, 6 coat, 7 umbrella, 8 planks, 9 light tube, 11 lamp, 12 and 13 the ring, 14 small sign, 15 the skiff's line of light
float soften;  // how wide the water blurs what it mirrors, in meters: 0 for what is seen straight
float house;   // the building map() is in, even on the left of the street

float pick(float id, float n) { return hash2(vec2(id * 1.37 + n * 17.3 + 5.0, n * 3.1 + id * 0.71 + 9.0)); }
float box(vec3 p, vec3 b) { vec3 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0); }
float box(vec2 p, vec2 b) { vec2 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0); }
float rod(vec3 p, vec3 a, vec3 b, float r) { vec3 q = p - a, d = b - a; return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0)) - r; }
void join(inout float d, float e, int id) { if (e < d) { d = e; what = id; } }

/** How far a building's front stands from the middle of the street, which widens toward the ring; past the ring the street opens to a basin. */
float front(float id) { return id < 9.5 ? 11.6 + 2.4 * pick(id, 1.0) + 1.4 * max(floor(id * 0.5) - 1.0, 0.0) : id < 13.5 ? 17.0 : 3.5 + 13.0 * pick(id, 1.0); }
float tall(float id) { float h = pick(id, 2.0); return id < 9.5 ? 34.0 + 60.0 * h * h : 34.0 + 110.0 * h; }
float bays(float id) { return id < 9.5 ? 9.0 + floor(5.0 * pick(id, 23.0)) : 14.0 + floor(8.0 * pick(id, 23.0)); }
/** A building's sign: 0 hangs out over the water, 1 is flat on the front above the shops. */
void placard(float id, float which, out vec3 at, out vec3 size, out vec3 tint, out float power) {
  float a = pick(id, 3.0 + which * 40.0), b = pick(id, 4.0 + which * 40.0), c = pick(id, 5.0 + which * 40.0), e = pick(id, 6.0 + which * 40.0), h = pick(id, 7.0 + which * 40.0);
  if (which < 0.5) {
    size = vec3(mix(0.7, id > 3.5 ? 1.0 : 1.7, a), mix(2.6, 6.8, b), 0.13);
    at = vec3(front(id) - 1.35 - size.x, mix(9.5, 22.0, c), mix(-6.0, 5.4, e));
  } else {
    size = vec3(0.12, mix(0.8, 1.9, a), mix(2.0, 4.8, b));
    at = vec3(front(id) - 1.4, 5.4 + 1.6 * c, mix(-2.0, 2.0, e));
  }
  tint = h < 0.44 ? CYAN : h < 0.84 ? MAGENTA : h < 0.93 ? VIOLET : AMBER;
  power = pick(id, 8.0 + which * 40.0) < 0.12 + 0.12 * which || id < 0.5 || id > 9.5 ? 0.0 : 1.0;
}

/** The umbrella's own axes, from the skiff's. */
vec3 umbrella(vec3 q) {
  vec3 u = q - vec3(0.10, 1.55, -0.24);
  u.xy = mat2(0.985, 0.174, -0.174, 0.985) * u.xy;
  u.yz = mat2(0.985, -0.174, 0.174, 0.985) * u.yz;
  return u;
}
/** The skiff, its cargo, and who stands in it. */
float courier(vec3 p) {
  vec3 q = p - SKIFF;
  q.xz = HEADING * q.xz;
  float near = length(q - vec3(0.0, 1.0, 0.0)) - 3.1;
  if (near > 0.6) return near;
  q.y -= 0.03 * sin(uTime * 0.9);
  float d = 1e9;
  // The hull: a raised, pointed bow, a flat stern, sides that lean out, and a line of light under the rail.
  float along = q.z / 2.9, fore = max(along, 0.0), aft = max(-along, 0.0);
  float wide = 0.56 * (1.0 - pow(fore, 2.2)) * (1.0 - 0.22 * aft * aft), rim = 0.30 + 0.46 * fore * fore + 0.05 * aft * aft;
  float side = abs(q.x) - wide * (0.86 + 0.30 * q.y), stern = -2.35 - 0.12 * q.y - q.z;
  float hull = max(max(max(side, stern), q.y - rim), -q.y - 0.3);
  hull = max(hull, -max(max(max(side, stern) + 0.05, q.y - rim - 1.0), 0.10 - q.y)) * 0.7;
  join(d, hull, 5);
  join(d, max(max(abs(side - 0.004) - 0.012, abs(q.y - rim + 0.09) - 0.012), max(stern + 0.1, q.z - 2.6)) * 0.7, 15);
  // Its motor, a bench, the case she carries, and the lamp on the bow.
  join(d, min(box(q - vec3(0.0, 0.50, -2.52), vec3(0.07, 0.09, 0.12)) - 0.05, box(q - vec3(0.0, 0.1, -2.54), vec3(0.04, 0.35, 0.05))), 5);
  join(d, min(box(q - vec3(0.0, 0.26, 1.1), vec3(0.46, 0.03, 0.14)), box(q - vec3(-0.06, 0.33, -1.35), vec3(0.24, 0.20, 0.17)) - 0.02), 5);
  join(d, box(q - vec3(-0.06, 0.42, -1.35), vec3(0.265, 0.008, 0.195)), 15);
  join(d, rod(q, vec3(0.0, 0.4, 2.17), vec3(0.0, 0.92, 2.17), 0.016), 5);
  join(d, length(q - vec3(0.0, 0.98, 2.17)) - 0.075, 11);
  // She stands with her feet apart, a long coat blown to one side, its collar up.
  vec3 b = q - vec3(0.0, 0.12, -0.35);
  float legs = min(rod(b, vec3(-0.15, 0.0, 0.05), vec3(-0.08, 0.7, 0.0), 0.05), rod(b, vec3(0.14, 0.0, -0.08), vec3(0.08, 0.7, 0.0), 0.05));
  legs = min(legs, min(box(b - vec3(-0.15, 0.03, 0.10), vec3(0.03, 0.03, 0.10)) - 0.02, box(b - vec3(0.15, 0.03, -0.03), vec3(0.03, 0.03, 0.10)) - 0.02));
  float y = clamp((b.y - 0.34) / 1.08, 0.0, 1.0), low = 1.0 - smoothstep(0.0, 0.62, y);
  vec2 c = b.xz + vec2(0.13 * low * low + 0.015 * sin(b.y * 11.0 + uTime) * low, -0.05 * low * low);
  float turn = atan(c.y, c.x), girth = 0.125 + 0.125 * pow(low, 0.8) + 0.055 * smoothstep(0.60, 0.92, y);
  float hem = 0.36 + 0.10 * b.x + 0.03 * sin(turn * 3.0 + 1.0);
  float coat = max(length(c * vec2(1.0, 1.3)) - girth - 0.018 * sin(turn * 6.0 + b.y * 3.0) * low, max(hem - b.y, b.y - 1.40));
  coat = max(coat, 0.02 * low - abs(c.x + 0.03) - step(0.0, c.y)) * 0.7;
  coat = smin(coat, rod(b, vec3(-0.15, 1.36, 0.0), vec3(0.15, 1.36, 0.0), 0.062), 0.10);
  coat = min(coat, max(abs(length(b.xz * vec2(1.0, 1.1) - vec2(0.0, 0.02)) - 0.088 - 0.10 * (b.y - 1.44)) - 0.012, max(1.38 - b.y, b.y - 1.545 - 0.2 * b.z)) * 0.8);
  // One arm down to a pocket, the other bent to the umbrella.
  coat = smin(coat, rod(b, vec3(-0.19, 1.35, 0.0), vec3(-0.285, 1.08, -0.05), 0.047), 0.05);
  coat = smin(coat, rod(b, vec3(-0.285, 1.08, -0.05), vec3(-0.20, 0.86, 0.05), 0.043), 0.04);
  coat = smin(coat, rod(b, vec3(0.19, 1.35, 0.0), vec3(0.285, 1.10, 0.08), 0.047), 0.05);
  coat = smin(coat, rod(b, vec3(0.285, 1.10, 0.08), vec3(0.185, 1.24, 0.24), 0.038), 0.04);
  // Her head, and hair to the jaw.
  float head = length((b - vec3(0.0, 1.62, 0.01)) * vec3(1.18, 0.92, 1.0)) - 0.105;
  vec3 k = b - vec3(-0.012, 1.60, -0.015);
  head = min(head, max(length(k * vec3(0.98, 0.86, 0.95)) - 0.118 - 0.006 * sin(atan(k.z, k.x) * 9.0), 1.50 + 0.25 * k.x - b.y));
  head = min(head, rod(b, vec3(0.0, 1.40, 0.0), vec3(0.0, 1.56, 0.0), 0.045));
  join(d, min(legs, min(coat, head)), 6);
  // The umbrella leans on her shoulder: a shallow dome of eight panels.
  vec3 u = umbrella(q);
  join(d, rod(u, vec3(0.0, -0.62, 0.0), vec3(0.0, 0.62, 0.0), 0.010), 5);
  float rib = abs(sin(atan(u.z, u.x) * 4.0));
  float dome = length(u - vec3(0.0, -0.13, 0.0)) - 0.73 + 0.022 * rib;
  join(d, max(abs(dome) - 0.006, 0.26 - u.y + 0.055 * rib) * 0.8, 7);
  return d;
}

float map(vec3 p) {
  float right = p.x < 0.0 ? 0.0 : 1.0, x = abs(p.x), k = floor(p.z / CELL), z = p.z - (k + 0.5) * CELL;
  float id = k * 2.0 + right, d = min(x + (k < 5.0 ? 5.0 : 3.0), 40.0);
  what = 0;
  house = id;
  if (k > -3.0 && k < 15.0) {
    float f = front(id), high = tall(id), w = f - x;
    // A block, with a narrower tower on top of it.
    float shoulder = min(high, 13.0 + 14.0 * pick(id, 20.0)), back = 1.5 + 2.5 * pick(id, 21.0);
    float body = min(box(vec3(x - f - 12.0, p.y - shoulder * 0.5, z), vec3(12.0, shoulder * 0.5 + 0.5, HALF)),
      box(vec3(x - f - back - 12.0, p.y - high * 0.5, z), vec3(12.0, high * 0.5, 6.6)));
    join(d, body > 3.0 ? body - 2.1 : body, 1);
    if (body < 3.0) {
      float up = p.y > shoulder + 0.5 ? back : 0.0, v = w + up, kind = pick(id, 22.0);
      float storey = floor(p.y / STOREY), ys = p.y - round(p.y / STOREY) * STOREY, yy = p.y - (storey + 0.5) * STOREY;
      float bay = 15.5 / bays(id), zi = floor((z + HALF) / bay), zs = z + HALF - round((z + HALF) / bay) * bay, zz = z + HALF - (zi + 0.5) * bay;
      float ends = abs(z) - (up > 0.0 ? 6.6 : HALF), top = p.y - (up > 0.0 ? high : shoulder);
      // Ledges and piers, and here and there the machine that cools a room.
      float trim = box(vec2(v, ys), vec2(kind > 0.5 ? 0.38 : 0.16, 0.11));
      if (id < 9.5) trim = min(trim, box(vec2(v, zs), vec2(kind > 0.5 ? 0.16 : 0.34, 0.13)));
      float h = pick(id + zi * 7.0, storey + 30.0);
      if (h > 0.68 && id < 9.5) trim = min(trim, box(vec3(v - 0.32, yy + 0.95, zz - 0.2 * bay * (h - 0.84) * 5.0), vec3(0.34, 0.27, 0.38)) - 0.02);
      // Balconies on some, with a rail.
      if (kind > 0.55 && h < 0.42 && id < 9.5) {
        trim = min(trim, box(vec3(v - 0.6, yy + STOREY * 0.5 - 0.07, zz), vec3(0.62, 0.07, bay * 0.46)));
        trim = min(trim, box(vec2(length(vec2(v - 1.16, yy + 0.4)) - 0.03, zz), vec2(0.0, bay * 0.46)));
        trim = min(trim, max(length(vec2(v - 1.16, mod(zz, 0.2) - 0.1)) - 0.012, abs(yy + 0.9) - 0.5));
      }
      // Pipes down the front.
      trim = min(trim, min(length(vec2(v - 0.32, z + 6.2)) - 0.13, length(vec2(v - 0.26, z + 5.8)) - 0.07));
      join(d, max(max(trim, ends), top), 2);
      // The next bay's things are not in sight from this one: never step far past its edge.
      d = min(d, max(bay * 0.54 - abs(zz), 0.16));
      if (id < 9.5) {
        // Tubes of light: up a corner of some buildings, along a ledge of others.
        float edge = pick(id, 26.0);
        if (edge > 0.6) join(d, max(length(vec2(v - 1.25, z - (edge > 0.8 ? 7.5 : -7.5) * (up > 0.0 ? 0.86 : 1.0))) - 0.045, max(top, 4.5 - p.y)), 9);
        else if (edge > 0.35) join(d, max(length(vec2(v - 1.25, p.y - STOREY * (edge > 0.47 ? 5.0 : 4.0) - 0.2)) - 0.045, ends), 9);
        // Small signs over the walk.
        if (storey > 0.5 && storey < 3.5 && h > 0.45 && h < 0.56 && id > 1.5 && id != 3.0 && top < -2.0)
          join(d, box(vec3(v - 1.65, yy, zz), vec3(0.34, 0.5 + 6.0 * (h - 0.45), 0.06)) - 0.02, 14);
      }
    }
    if (id < 9.5) {
      vec3 at, size, tint;
      float power;
      for (int i = 0; i < 2; i++) {
        placard(id, float(i), at, size, tint, power);
        vec3 q = vec3(x, p.y, z) - at;
        if (i == 0 || power > 0.5) join(d, box(q, size) - 0.03, 3 + i);
        if (i == 0) join(d, box(vec3(q.x - size.x - 0.7, abs(q.y) - size.y * 0.7, q.z), vec3(0.8, 0.05, 0.05)), 2);
      }
      // The walk of planks along the shops, just out of the water, and its posts.
      float post = mod(z, 2.6) - 1.3;
      join(d, min(box(vec2(w - 0.9, p.y - 0.32), vec2(1.0, 0.05)), max(length(vec2(w - 1.85, post)) - 0.07, p.y - 0.95 - 0.25 * pick(id + floor(z / 2.6), 40.0))), 8);
      // Cables over the street.
      float c = pick(k, 50.0);
      vec2 one = vec2(p.y - 10.0 - 8.0 * c - 0.012 * p.x * p.x - 0.12 * (c - 0.5) * p.x, z - 5.0 * (c - 0.5));
      vec2 two = vec2(p.y - 14.5 - 7.0 * c - 0.02 * p.x * p.x + 0.2 * (c - 0.5) * p.x, z + 3.0 * c - 0.12 * p.x);
      join(d, min(length(one), length(two) * 0.95) - 0.02, 2);
    }
  }
  // The ring: a thick tube in lengths, a thin one inside it, and the frame that carries them.
  vec3 r = p - RING;
  float off = length(r.xy) - RING_R;
  if (abs(r.z) < 4.0) {
    float turn = (atan(r.y, r.x) / 6.2831853 + 0.5) * 12.0, gap = (0.5 - abs(fract(turn) - 0.5)) * 6.2831853 / 12.0 * RING_R;
    join(d, max(length(vec2(off, r.z)) - 0.26, 0.10 - gap), 12);
    join(d, max(length(vec2(off + 1.35, r.z)) - 0.07, 0.25 - gap), 13);
    float hold = min(box(vec2(gap, r.z - 0.4), vec2(0.16, 0.5)), box(vec2(abs(fract(turn * 2.0) - 0.5) * 6.2831853 / 24.0 * RING_R, r.z - 0.9), vec2(0.1, 0.1)));
    float frame = min(box(vec2(abs(off) - 1.7, r.z - 0.9), vec2(0.13, 0.2)), max(hold, abs(off) - 1.7));
    frame = min(frame, max(box(vec2(abs(r.y) - 5.2, r.z - 1.0), vec2(0.18)), 1.5 - off));
    join(d, frame * 0.9, 2);
  } else d = min(d, max(abs(r.z) - 2.6, 0.5));
  int before = what;
  float c = courier(p);
  if (c < d) d = c; else what = before;
  return d;
}

/** The ray's way to what it meets, or [far]. It stops at each building's edge, so none is jumped over. */
float march(vec3 ro, vec3 rd, float far, int steps) {
  float t = 0.02;
  for (int i = 0; i < steps; i++) {
    vec3 q = ro + rd * t;
    float d = map(q), edge = (floor(q.z / CELL) + (rd.z > 0.0 ? 1.0 : 0.0)) * CELL;
    if (d < 0.0004 * t + 0.0006) return t;
    float over = abs(rd.z) > 1e-4 ? (edge - q.z) / rd.z + 0.004 : 1e3;
    t += min(d * 0.92, max(over, 0.004));
    if (t > far) break;
  }
  return far;
}
vec3 normalAt(vec3 q, float t) {
  vec3 n = vec3(0.0);
  float e = 0.0009 * t + 0.0015;
  for (int i = 0; i < 4; i++) {
    vec3 k = vec3(((i + 3) >> 1) & 1, (i >> 1) & 1, i & 1) * 2.0 - 1.0;
    n += k * map(q + k * e);
  }
  return normalize(n);
}

/** How far a point of a sign is from its nearest tube of neon: a frame, and shapes one over another in it. */
float tubes(vec2 q, vec2 b, float id) {
  float d = abs(box(q, b - 0.17) - 0.05);
  bool upright = b.y > b.x;
  vec2 a = upright ? q : q.yx, s = upright ? b : b.yx;
  float n = max(floor((s.y - 0.2) / s.x), 1.0), size = (s.y - 0.2) / n;
  float i = clamp(floor((a.y + s.y - 0.2) / (2.0 * size)), 0.0, n - 1.0);
  vec2 c = vec2(a.x, a.y + s.y - 0.2 - (2.0 * i + 1.0) * size) / min(size, s.x);
  float h = pick(id + i * 0.37, 60.0) * 10.0, l = length(c), e;
  if (h < 1.0) e = abs(l - 0.52);
  else if (h < 2.0) e = min(abs(l - 0.58), abs(l - 0.3));
  else if (h < 3.0) e = abs(max(abs(c.x) * 0.866 + c.y * 0.5, -c.y) - 0.34);
  else if (h < 4.0) e = min(abs(abs(c.x) + abs(c.y) - 0.62), abs(abs(c.x) + abs(c.y) - 0.3)) * 0.7;
  else if (h < 5.0) e = max(abs(mod(c.x + c.y + 0.18, 0.36) - 0.18) * 0.7, max(abs(c.x), abs(c.y)) - 0.56);
  else if (h < 6.0) e = max(abs(mod(c.y + 0.14 * sin(c.x * 7.0) + 0.17, 0.34) - 0.17) * 0.8, max(abs(c.x) - 0.6, abs(c.y) - 0.5));
  else if (h < 6.6) e = max(abs(mod(c.y - abs(c.x) * 0.8 + 0.17, 0.34) - 0.17) * 0.78, max(abs(c.x) - 0.55, abs(c.y) - 0.6));
  else if (h < 7.7) e = abs(max(l - 0.6, 0.5 - length(c - vec2(0.28, 0.12))));
  else if (h < 8.8) e = max(abs(length(mod(c + 0.225, 0.45) - 0.225) - 0.09), max(abs(c.x), abs(c.y)) - 0.66);
  else e = min(abs(max(length(c - vec2(0.0, 0.42)), length(c + vec2(0.0, 0.42))) - 0.72), abs(l - 0.16));
  return min(d, e * min(size, s.x));
}
/** What a sign gives off: neon tubes on a painted board, a lit box with shapes cut from it, or a screen. */
vec3 shine(vec2 q, vec2 b, vec3 tint, float id) {
  float d = tubes(q, b, id), w = min(soften, 0.3), style = pick(id, 61.0), inner = step(box(q, b - 0.36), 0.0);
  vec3 other = pick(id, 62.0) < 0.6 ? (tint.r > tint.b ? CYAN : MAGENTA) : mix(tint, vec3(1.0), 0.5);
  if (style < 0.55) {
    vec3 color = mix(tint, other, inner * step(0.5, pick(id, 63.0)));
    return mix(color, vec3(1.0), 0.32) * smoothstep(0.038 + w, 0.016 - w, d) * 8.0 * 0.027 / (0.027 + 0.7 * w) + color * (0.035 / (d + 0.035)) * smoothstep(0.6, 0.0, d) * 0.9 + tint * 0.03;
  }
  if (style < 0.8) {
    // Tubes stand behind the panel, and it is dirtier at the edges.
    float even = 0.6 + 0.4 * cos(q.x / b.x * 9.42), edge = smoothstep(0.0, -0.3, box(q, b));
    return mix(tint, vec3(1.0), 0.16) * even * mix(0.35, 1.0, edge) * (0.7 + 0.3 * noise(q * 3.0 + id)) * mix(1.0, 0.03, smoothstep(0.10 + w, 0.07 - w, d)) * 1.7;
  }
  // The screen: slow bands of color in rows of lamps.
  float flow = noise(vec3((q + id * 7.0) * vec2(0.8, 0.45), uTime * 0.12)), wave = 0.5 + 0.5 * sin(flow * 13.0 + q.y * 0.7 + uTime * 0.4);
  vec2 lamp = abs(fract(q * 9.0) - 0.5);
  return mix(tint * 0.25, mix(tint, other, 0.5) * 2.4, wave * wave) * smoothstep(0.5, 0.36, max(lamp.x, lamp.y)) * smoothstep(0.0, 0.03, -box(q, b - 0.05)) * 1.3;
}

/** A lit room behind a window: its walls, floor and ceiling lamp, from where the ray comes in. */
float room(vec2 at, vec2 size, vec3 rd, float h) {
  vec3 r = vec3(rd.xy, max(rd.z, 0.05));
  vec2 far = abs((sign(r.xy) * size - at) / (r.xy + 1e-4));
  float back = 2.6 / r.z, t = min(back, min(far.x, far.y));
  vec3 q = vec3(at, 0.0) + r * t, lamp = q - vec3(0.0, size.y, 1.3);
  float light = 1.6 / (0.6 + dot(lamp, lamp));
  if (t == far.y && r.y > 0.0) light += 3.0 * smoothstep(0.5, 0.2, length(lamp.xz));
  if (t == back) light *= 0.45 + 0.75 * hash2(floor(q.xy * vec2(2.2, 1.7) + h * 40.0)) * step(q.y, 0.3) + 0.4 * step(0.3, q.y);
  return light;
}
/** What a building's front gives off: its windows, some lit, and the shops at the water. */
vec3 windows(vec3 q, vec3 rd, float id, out float glass) {
  float z = q.z - (floor(q.z / CELL) + 0.5) * CELL, bay = 15.5 / bays(id), zi = floor((z + HALF) / bay), zz = z + HALF - (zi + 0.5) * bay;
  float storey = floor(q.y / STOREY), yy = q.y - (storey + 0.5) * STOREY;
  vec2 size = id < 9.5 ? vec2(bay * 0.5 - 0.26, STOREY * 0.5 - 0.46) : vec2(bay * 0.5 - 0.14, STOREY * 0.5 - 0.62), at = vec2(zz, yy - 0.08);
  float h = pick(id + zi * 5.0, storey + 70.0);
  glass = smoothstep(0.02, -0.02, box(at, size));
  bool distant = id > 9.5, shop = storey < 1.0 && !distant;
  if (h > (shop ? 0.7 : distant ? 0.05 + 0.50 * smoothstep(0.48, 0.82, noise(vec2(zi * 0.23, storey * 0.31) + id * 9.0)) : mix(0.12, 0.42, pick(id, 71.0)))) return vec3(0.0);
  float tone = pick(id + zi * 9.0, storey + 80.0), much = shop ? 1.1 : distant ? mix(0.10, 1.7, pow(pick(id + zi, storey + 90.0), 3.0)) : mix(0.1, 1.1, pow(pick(id + zi, storey + 90.0), 1.6));
  vec3 tint = tone < 0.5 ? vec3(1.0, 0.5, 0.2) : tone < 0.82 ? vec3(0.4, 0.8, 1.0) : tone < 0.9 ? vec3(1.0, 0.2, 0.5) : vec3(0.95, 0.85, 0.7);
  float blind = pick(id + zi * 11.0, storey + 95.0), light = room(at, size, vec3(rd.z, rd.y, abs(rd.x)), h);
  // A drawn blind takes the light of the room and shows only itself.
  if (distant) light = 1.0;
  else if (blind < 0.4) light = mix(light, (0.40 + 0.30 * yy) * (1.0 + 0.4 * sin(yy * 70.0)), step(size.y * (blind * 5.0 - 1.0), yy));
  return tint * light * much * glass * (distant ? 1.0 : smoothstep(0.015, 0.03, abs(zz - size.x * 0.3))) * 0.55;
}

/** The haze lit by the whole city: teal, thickest over the water. */
vec3 hazeTint(vec3 rd) { return mix(vec3(0.006, 0.054, 0.084), vec3(0.002, 0.005, 0.018), pow(clamp(rd.y * 1.25, 0.0, 1.0), 0.6)); }
/** One light seen through haze: how much of it the air between here and [far] sends to the eye. */
float glow(vec3 ro, vec3 rd, float far, vec3 at, float soft) {
  vec3 to = at - ro;
  float b = dot(to, rd), h = sqrt(max(dot(to, to) - b * b, 0.0) + soft);
  return (atan((far - b) / h) + atan(b / h)) / h * exp(-HAZE * 0.8 * (max(b, 0.0) + h));
}
/** The air's own light: every sign's glow, and the city's behind it all. */
vec3 air(vec3 ro, vec3 rd, float far) {
  vec3 sum = vec3(0.0), at, size, tint;
  float power;
  for (int i = 0; i < 20; i++) {
    float id = floor(float(i) * 0.5), side = mod(id, 2.0) * 2.0 - 1.0;
    placard(id, mod(float(i), 2.0), at, size, tint, power);
    vec3 b = size * (2.0 * vec3(rand(), rand(), rand()) - 1.0);
    vec3 place = at + b * vec3(0.0, 1.0, size.z > 0.5 ? 1.0 : 0.0) - vec3(size.z > 0.5 ? 0.4 : 0.0, 0.0, 0.0);
    sum += tint * power * size.y * max(size.x, size.z) * glow(ro, rd, far, vec3(place.x * side, place.y, (floor(id * 0.5) + 0.5) * CELL + place.z), 0.35);
  }
  for (int i = 0; i < 4; i++) {
    float a = (float(i) + rand()) * 1.5708;
    vec3 place = RING + vec3(cos(a) * RING_R, sin(a) * RING_R, -0.5), to = place - ro;
    sum += MAGENTA * 13.0 * glow(ro, rd, far, place, 0.3) * exp(-0.05 * length(to - rd * dot(to, rd)));
  }
  sum += AMBER * 1.3 * glow(ro, rd, far, LAMP, 0.02);
  // Steam and thicker haze drift through it.
  vec3 q = ro + rd * min(far, 90.0) * (0.15 + 0.85 * rand());
  float puff = 0.4 + 1.2 * fbm(q * vec3(0.08, 0.12, 0.05) + vec3(uTime * 0.03, -uTime * 0.02, 0.0), 4);
  return (sum * 0.0088 + hazeTint(rd) * (1.0 - exp(-HAZE * far))) * puff * mix(1.0, 0.4, smoothstep(0.12, 0.62, rd.y));
}

/** The light that lands on a surface from the signs near it, and one of them, by its share, to test for shadow. */
vec3 lit(vec3 q, vec3 n, vec3 rd, vec3 paint, float rough, out vec3 chosen) {
  vec3 sum = vec3(0.0), at, size, tint;
  float power, total = 0.0, k0 = floor(q.z / CELL);
  chosen = vec3(0.0, 9.0, 40.0);
  for (int i = 0; i < 16; i++) {
    vec3 place;
    float area;
    if (i > 12) {
      float a = rand() * 6.2831853;
      place = RING + vec3(cos(a) * RING_R, sin(a) * RING_R, -0.6);
      tint = MAGENTA; area = 26.0; power = 1.0;
    } else if (i == 12) {
      place = LAMP; tint = AMBER; area = 0.9; power = 1.0;
    } else {
      float k = k0 + floor(float(i) * 0.25) - 1.0, right = mod(float(i), 2.0), which = mod(floor(float(i) * 0.5), 2.0);
      placard(k * 2.0 + right, which, at, size, tint, power);
      place = vec3((at.x - 0.3 * which) * (right * 2.0 - 1.0), at.y + (1.0 - which) * size.y * (rand() * 2.0 - 1.0), (k + 0.5) * CELL + at.z + which * size.z * (rand() * 2.0 - 1.0));
      area = size.y * max(size.x, size.z) * 2.0;
    }
    vec3 to = place - q;
    float far2 = dot(to, to);
    vec3 l = to / sqrt(far2), halfway = normalize(l - rd);
    float falls = max(dot(n, l), 0.0);
    float gloss = pow(max(dot(n, halfway), 0.0), rough) * (rough + 2.0) * 0.16 * (0.06 + 0.94 * pow(1.0 - max(dot(halfway, l), 0.0), 5.0));
    vec3 add = tint * power * area * exp(-HAZE * sqrt(far2)) / (far2 + 0.4) * falls * (paint * 1.1 + gloss);
    sum += add;
    float share = add.x + add.y + add.z;
    total += share;
    if (rand() * total < share) chosen = place;
  }
  return sum;
}

/** A surface: what it gives off; its paint, and how sharply it shines. */
vec3 surface(vec3 q, vec3 rd, vec3 n, int id, float home, out vec3 paint, out float rough) {
  float z = q.z - (floor(q.z / CELL) + 0.5) * CELL;
  paint = vec3(0.03, 0.03, 0.04);
  rough = 24.0;
  if (id == 11) return vec3(1.0, 0.62, 0.27) * 14.0;
  if (id == 15) return mix(CYAN, vec3(1.0), 0.22) * 3.4;
  if (id == 12 || id == 13) {
    // One length of the ring is failing, another dimmer than the rest.
    float at = floor((atan(q.y - RING.y, q.x - RING.x) / 6.2831853 + 0.5) * 12.0), worn = 0.8 + 0.2 * hash1(at + 2.0);
    if (at == 8.0) worn = id == 13 ? 0.35 : 0.012 + 0.006 * sin(uTime * 2.0);
    return mix(MAGENTA, vec3(1.0, 0.6, 0.85), 0.4) * 10.0 * worn;
  }
  float edge = pick(home, 27.0);
  if (id == 9) return mix(edge < 0.5 ? CYAN : edge < 0.85 ? MAGENTA : VIOLET, vec3(1.0), 0.2) * 4.0;
  if (id == 1 || id == 2) {
    float grime = fbm(vec3(q.x * 0.7, q.y * 0.35, q.z * 0.7) * 1.4, 4), streak = noise(vec2((q.x + q.z) * 5.0, q.y * 0.3));
    paint = mix(vec3(0.05, 0.055, 0.07), vec3(0.2, 0.19, 0.2), grime * 0.7 + 0.3 * streak) * (0.6 + 0.8 * pick(home, 24.0));
    if (id == 1 && (abs(n.x) > 0.5 || home > 9.5 && abs(n.z) > 0.5)) {
      float glass;
      vec3 glows = windows(abs(n.x) > 0.5 ? q : q.zyx, rd, home, glass);
      paint = mix(paint, vec3(0.015), glass);
      rough = mix(24.0, 260.0, glass);
      return glows;
    }
    return vec3(0.0);
  }
  if (id == 3 || id == 4 || id == 14) {
    vec3 at, size, tint, s;
    float power = 1.0, seed = home + (id != 4 ? 0.0 : home == 7.0 ? 53.0 : 31.0), big = 1.0;
    if (id == 14) {
      float storey = floor(q.y / STOREY), bay = 15.5 / bays(home), zi = floor((z + HALF) / bay);
      seed = home + zi * 5.0 + storey * 3.0;
      float h = pick(seed, 44.0);
      tint = h < 0.42 ? CYAN : h < 0.78 ? MAGENTA : h < 0.88 ? AMBER : vec3(0.6, 0.8, 0.9);
      size = vec3(0.34, 0.5 + 6.0 * (pick(home + zi * 7.0, storey + 30.0) - 0.45), 0.0);
      s = vec3(front(home) - abs(q.x) - 1.65, q.y - (storey + 0.5) * STOREY, 0.0);
      big = 2.4;
    } else {
      placard(home, float(id - 3), at, size, tint, power);
      s = vec3(abs(q.x), q.y, z) - at;
    }
    vec3 glows = shine((id == 4 ? s.zy : s.xy) * big, (id == 4 ? size.zy : size.xy) * big, tint, seed);
    return glows * power * step(0.5, abs(id == 4 ? n.x : n.z));
  }
  // What is wet takes the street's colors along its edges.
  vec3 back = reflect(rd, n);
  vec3 edges = (MAGENTA * 0.9 * smoothstep(0.1, 0.95, dot(back, normalize(RING - q))) + CYAN * 0.5 * smoothstep(0.35, 1.0, abs(back.x)) + vec3(0.02, 0.03, 0.06)) * pow(1.0 - max(dot(n, -rd), 0.0), 4.0);
  if (id == 5) { paint = vec3(0.05, 0.045, 0.05); rough = 50.0; return edges * 0.35; }
  if (id == 6) return edges * 0.22;
  if (id == 8) { paint = vec3(0.10, 0.08, 0.07) * (0.6 + 0.8 * noise(q.xz * vec2(1.0, 7.0))); rough = 40.0; }
  // The umbrella's cloth lets the ring's light through.
  if (id == 7) {
    vec3 u = q - SKIFF;
    u.xz = HEADING * u.xz;
    u = umbrella(u);
    float rib = abs(sin(atan(u.z, u.x) * 4.0)), out_ = length(u.xz);
    rough = 60.0;
    return MAGENTA * (0.05 + 0.30 * smoothstep(0.62, 0.2, u.y) * (0.5 + 0.5 * smoothstep(0.0, 0.55, out_))) * mix(0.35, 1.0, smoothstep(0.02, 0.14, rib));
  }
  return vec3(0.0);
}

/** The rings that drops leave on the water: the slope they give it, and the splash of each. */
vec3 drops(vec2 x, float far) {
  vec3 sum = vec3(0.0);
  for (int a = 0; a < 27; a++) {
    float fine = a < 9 ? 0.9 : a < 18 ? 1.7 : 3.1;
    vec2 q = x * fine + fine * 7.0, c = floor(q) + vec2(a % 3 - 1, (a / 3) % 3 - 1);
    float h = hash2(c + fine * 40.0), clock = h * 7.0 + uTime * 0.6, age = fract(clock), born = floor(clock);
    vec2 o = c + vec2(hash2(c + 3.0 + born), hash2(c + 9.0 + born)) - q;
    float l = length(o), w = (l - age * 0.95) * 17.0;
    sum.xy += o / (l + 0.02) * cos(w) * exp(-w * w * 0.09) * (1.0 - age) * (1.0 - age) * 0.2 / (1.0 + far * far * fine * 0.003);
    sum.z += smoothstep(0.06, 0.0, l) * step(age, 0.3);
  }
  return sum;
}
/** Rain in front of what is behind it: thin streaks, sheet after sheet, lit by the haze they fall through. */
float rain(vec3 ro, vec3 rd, float far) {
  float sum = 0.0, depth = 3.4;
  for (int i = 0; i < 8; i++) {
    float at = depth, t = at / rd.z;
    if (t > far) break;
    vec3 q = ro + rd * t;
    vec2 x = vec2(q.x + q.y * 0.09, q.y + uTime * SPEED);
    float wide = 0.10 + 0.010 * depth, col = floor(x.x / wide), h = hash1(col + float(i) * 57.0);
    float drop = x.y / (1.9 + h) + h * 19.0, h2 = hash2(vec2(col, floor(drop) + float(i) * 31.0)), down = fract(drop);
    float across = abs(x.x - (col + 0.2 + 0.6 * h2) * wide), thin = 0.0011 + 0.0005 * at;
    sum += step(0.35, h2) * smoothstep(thin, 0.0, across) * smoothstep(0.0, 0.1, down) * smoothstep(0.42, 0.1, down) * (0.3 + h2) * 0.9 / (1.0 + 0.02 * depth);
    depth *= 1.5;
  }
  return sum;
}

/** The rest of the city: towers behind towers, each row paler, down the street's far end. */
vec3 skyline(vec3 rd) {
  vec2 x = rd.xy / max(rd.z, 0.05);
  vec3 c = mix(vec3(0.42, 0.10, 0.34), vec3(0.03, 0.03, 0.10), smoothstep(0.0, 0.5, x.y));
  for (int i = 0; i < 4; i++) {
    float n = 26.0 - 5.0 * float(i), k = floor(x.x * n + float(i) * 3.7), h = hash1(k + float(i) * 31.0);
    float top = 0.10 + 0.30 * h * h + 0.05 * float(i), body = step(abs(fract(x.x * n + float(i) * 3.7) - 0.5), 0.34 + 0.1 * h) * step(x.y, top);
    vec2 w = vec2(x.x * n * 7.0, x.y * n * 6.0);
    float on = step(0.80, hash2(floor(w) + float(i) * 17.0)) * step(0.3, fract(w.x)) * step(0.45, fract(w.y));
    c = mix(c, mix(vec3(0.30, 0.09, 0.30), vec3(0.03, 0.03, 0.09), 0.25 + 0.2 * float(i)) + on * vec3(0.5, 0.35, 0.3), body);
  }
  return c;
}

vec3 scene(vec2 p, vec2 uv) {
  vec2 o = 2.0 * even(0) - 1.0;
  p = (2.0 * (gl_FragCoord.xy + 0.8 * sign(o) * (1.0 - sqrt(1.0 - abs(o)))) - uRes) / uRes.y;
  // The street's end sits right of center on a wide picture; the lens is shifted, so walls stay upright.
  p += mix(vec2(-0.45, -0.02), vec2(0.0, 0.10), uPoster);
  float zoom = mix(1.3, 1.36, uPoster);
  vec3 ro = vec3(mix(0.7, 1.1, uPoster), 1.7, 0.0), rd = normalize(vec3(p, 1.6 * zoom));
  // A little depth of field, sharp at the skiff.
  vec2 lens = even(1);
  float a = lens.x * 6.2831853, r = 0.03 * sqrt(lens.y);
  vec3 focus = ro + rd * (SKIFF.z / rd.z);
  ro.xy += r * vec2(cos(a), sin(a));
  rd = normalize(focus - ro);

  // Each leg is a way through the air: to a surface or the water, off the water, and last from a surface to a light.
  vec3 c = vec3(0.0), through = vec3(1.0), pending = vec3(0.0);
  bool shadow = false;
  float limit = 205.0;
  for (int leg = 0; leg < 3; leg++) {
    float water = rd.y < 0.0 && !shadow ? -ro.y / rd.y : 1e9, far = min(water, limit);
    float t = march(ro, rd, far, leg == 0 ? 230 : shadow ? 44 : 90);
    if (shadow) { if (t >= far) c += pending; break; }
    int id = what;
    float home = house;
    soften = leg == 0 ? 0.0 : 0.010 * t;
    vec3 haze = air(ro, rd, t);
    c += through * haze;
    if (leg == 0) c += rain(ro, rd, t) * (haze * 4.5 + 0.01);
    through *= exp(-HAZE * t);
    vec3 q = ro + rd * t, n;
    if (t < far) {
      vec3 paint, chosen;
      float rough;
      n = normalAt(q, t);
      c += through * surface(q, rd, n, id, home, paint, rough);
      if (id == 9 || id == 15 || (id > 10 && id < 14)) break;
      c += through * paint * mix(vec3(0.03, 0.012, 0.03), vec3(0.012, 0.028, 0.05), 0.5 + 0.5 * n.y);
      pending = through * lit(q, n, rd, paint, rough, chosen);
      ro = q + n * 0.03;
      limit = length(chosen - ro);
      rd = (chosen - ro) / limit;
      limit -= 0.7;
      shadow = true;
      continue;
    }
    // Past the last towers, the glow of the rest of the city.
    if (water > limit) { c += through * skyline(rd); break; }
    // The water: slow swell, drops' rings, and the street upside down in it.
    float near = 1.0 / (1.0 + 0.004 * t * t);
    vec2 s = vec2(noise(vec3(q.xz * vec2(0.9, 1.6), uTime * 0.5)) - 0.5, noise(vec3(q.xz * vec2(0.9, 1.6) + 40.0, uTime * 0.5)) - 0.5) * 0.10;
    s += (vec2(noise(vec3(q.xz * 4.1, uTime)), noise(vec3(q.xz * 4.1 + 20.0, uTime))) - 0.5) * 0.045;
    vec3 rings = drops(q.xz, t) * near;
    c += through * rings.z * (haze * 7.0 + vec3(0.02, 0.03, 0.04));
    vec2 wet = even(2);
    wet = 0.007 * sqrt(wet.y) * vec2(cos(wet.x * 6.2831853), sin(wet.x * 6.2831853));
    n = normalize(vec3(s.x + rings.x + wet.x, 1.0, s.y + rings.y + wet.y));
    float f = 0.02 + 0.98 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0);
    c += through * (1.0 - f) * vec3(0.002, 0.006, 0.010);
    through *= f;
    rd = reflect(rd, n);
    rd.y = abs(rd.y) + 0.002;
    ro = q;
  }
  // The brightest tubes are held back a little, so their edges stay clean.
  c = max(mix(vec3(dot(c, vec3(0.25, 0.65, 0.10))), c, 1.22), 0.0) * 1.55;
  return c / (1.0 + 0.09 * max(c.r, max(c.g, c.b)));
}
