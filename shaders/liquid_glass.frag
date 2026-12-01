#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform float u_radius;
uniform float u_refraction;
uniform float u_dispersion;
uniform float u_vibrancy;
uniform float u_highlight;
uniform float u_is_dark;
uniform sampler2D u_texture;

out vec4 frag_color;

float sdRoundedBox(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + vec2(r);
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

vec2 sdfNormal(vec2 p, vec2 b, float r) {
  float eps = 1.5;
  float dx = sdRoundedBox(p + vec2(eps, 0.0), b, r) - sdRoundedBox(p - vec2(eps, 0.0), b, r);
  float dy = sdRoundedBox(p + vec2(0.0, eps), b, r) - sdRoundedBox(p - vec2(0.0, eps), b, r);
  vec2 n = vec2(dx, dy);
  float l = length(n);
  return l > 0.0001 ? n / l : vec2(0.0);
}

void main() {
  vec2 coord = FlutterFragCoord().xy;
  vec2 uv = coord / max(u_size, vec2(1.0));

  vec2 halfSize = u_size * 0.5;
  vec2 p = coord - halfSize;
  float r = min(u_radius, min(halfSize.x, halfSize.y));

  float sd = sdRoundedBox(p, halfSize, r);
  float distIn = max(0.0, -sd);
  float bevelW = max(8.0, min(halfSize.x, halfSize.y) * 0.42);
  float t = clamp(distIn / bevelW, 0.0, 1.0);

  // Curved glass dome profile (SDF bevel refraction)
  float dome = sqrt(max(0.0, 1.0 - (1.0 - t) * (1.0 - t)));
  float bend = (1.0 - dome) * u_refraction;
  vec2 n = sdfNormal(p, halfSize, r);

  // Sample displacement in UV space with RGB chromatic dispersion
  vec2 disp = (n * bend * 22.0) / max(u_size, vec2(1.0));
  vec2 dispR = disp * (1.0 + u_dispersion * 0.45);
  vec2 dispB = disp * (1.0 - u_dispersion * 0.45);

  vec2 uvR = clamp(uv - dispR, vec2(0.001), vec2(0.999));
  vec2 uvG = clamp(uv - disp, vec2(0.001), vec2(0.999));
  vec2 uvB = clamp(uv - dispB, vec2(0.001), vec2(0.999));

  #ifdef IMPELLER_TARGET_OPENGLES
    uvR.y = 1.0 - uvR.y;
    uvG.y = 1.0 - uvG.y;
    uvB.y = 1.0 - uvB.y;
  #endif

  float cr = texture(u_texture, uvR).r;
  float cg = texture(u_texture, uvG).g;
  float cb = texture(u_texture, uvB).b;
  float ca = texture(u_texture, uvG).a;
  vec3 col = vec3(cr, cg, cb);

  // Vibrancy / saturation boost
  float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
  col = mix(vec3(luma), col, u_vibrancy);

  // Directional specular rim highlight
  float rimMask = smoothstep(bevelW * 0.45, 0.0, distIn);
  vec2 lightDir = normalize(vec2(-0.65, -0.75));
  float spec = pow(max(0.0, dot(n, lightDir)), 2.5);
  float rimGlow = rimMask * (0.28 + 0.72 * spec) * u_highlight;
  col += vec3(rimGlow * (u_is_dark > 0.5 ? 0.42 : 0.65));

  frag_color = vec4(clamp(col, 0.0, 1.0), ca);
}
