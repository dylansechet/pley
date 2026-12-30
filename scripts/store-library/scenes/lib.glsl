// What every scene can use. A scene file has one function to write:
//   vec3 scene(vec2 p, vec2 uv)
// p is the point, y from -1 (bottom) to 1 (top) and x as far as the picture is wide; uv is 0 to 1.
// It answers light, not a screen color: 1 is bright, the sun may be 40. shade.mjs averages many samples,
// so rand() may pick a point on a lens, a light or along a ray, and the noise goes.

uint state;
void seed(vec2 px, float s) { state = uint(px.x) * 1973u + uint(px.y) * 9277u + uint(s) * 26699u + 1u; state = (state ^ 61u) ^ (state >> 16u); state *= 9u; state ^= state >> 4u; state *= 0x27d4eb2du; state ^= state >> 15u; }
float rand() { state ^= state << 13u; state ^= state >> 17u; state ^= state << 5u; return float(state >> 8u) / 16777216.0; }
vec2 rand2() { return vec2(rand(), rand()); }
vec3 randSphere() { float z = rand() * 2.0 - 1.0, a = rand() * 6.2831853; return vec3(sqrt(1.0 - z * z) * vec2(cos(a), sin(a)), z); }

float hash1(float n) { return fract(sin(n) * 43758.5453); }
float hash2(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float hash3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }

float noise(vec2 x) {
  vec2 i = floor(x), f = fract(x);
  f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
  return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}
float noise(vec3 x) {
  vec3 i = floor(x), f = fract(x);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
    mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
const mat2 TURN = mat2(0.8, -0.6, 0.6, 0.8);
float fbm(vec2 p, int octaves) { float a = 0.5, s = 0.0; for (int i = 0; i < octaves; i++) { s += a * noise(p); p = TURN * p * 2.03; a *= 0.5; } return s; }
float fbm(vec3 p, int octaves) { float a = 0.5, s = 0.0; for (int i = 0; i < octaves; i++) { s += a * noise(p); p = p * 2.02 + vec3(13.1, 7.7, 5.3); p.xz = TURN * p.xz; a *= 0.5; } return s; }
/** Sharp-crested noise, for ridges and waves. */
float ridged(vec2 p, int octaves) { float a = 0.5, s = 0.0, w = 1.0; for (int i = 0; i < octaves; i++) { float n = 1.0 - abs(2.0 * noise(p) - 1.0); n *= n * w; s += a * n; w = clamp(n * 2.0, 0.0, 1.0); p = TURN * p * 2.07; a *= 0.5; } return s; }

/** Stars over a direction or a plane, brighter ones rarer. */
float stars(vec2 p, float density) {
  float s = 0.0;
  for (int k = 0; k < 3; k++) {
    vec2 q = p * (38.0 + 34.0 * float(k)), i = floor(q);
    float h = hash2(i + float(k) * 71.0);
    vec2 o = vec2(hash2(i + 3.1), hash2(i + 7.7)) * 0.6 + 0.2;
    float d = length(fract(q) - o), b = smoothstep(1.0 - density, 1.0, h);
    s += b * b * b * smoothstep(0.11, 0.0, d) * 3.2;
  }
  return s;
}

/** A camera at [from] looking at [to]; zoom 1 is a wide lens, 2 a portrait's. */
vec3 ray(vec2 p, vec3 from, vec3 to, float zoom) {
  vec3 f = normalize(to - from), r = normalize(cross(f, vec3(0, 1, 0))), u = cross(r, f);
  return normalize(p.x * r + p.y * u + 1.6 * zoom * f);
}
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }
vec3 srgb(int hex) { vec3 c = vec3((hex >> 16) & 255, (hex >> 8) & 255, hex & 255) / 255.0; return pow(c, vec3(2.2)); }
