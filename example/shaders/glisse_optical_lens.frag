// Independent Flutter adaptation of the SDF/rim concepts documented in
// https://github.com/0kzh/glisse at revision
// 4922c852a6866ee9991d2f8c715bb1cfbe7aa2b9.
// Upstream copyright: (c) Kelvin Zhang. Upstream license: MIT.
// This file is not a copy of upstream source code.
#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform sampler2D u_source;
uniform sampler2D u_backdrop;
uniform vec2 u_tex_size;
uniform vec2 u_tex_origin;
uniform float u_dpr;
uniform vec2 u_lens_center;
uniform vec2 u_lens_size;
uniform float u_radius;
uniform float u_lift;
uniform float u_depth;
uniform float u_dispersion;
uniform float u_debug;
uniform float u_backdrop_enabled;
uniform float u_content_enabled;

out vec4 frag_color;

float rounded_box(vec2 p, vec2 half_size, float radius) {
  vec2 q = abs(p) - half_size + vec2(radius);
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - radius;
}

vec2 lens_normal(vec2 p, vec2 half_size, float radius) {
  const float delta = 1.0;
  float dx = rounded_box(p + vec2(delta, 0.0), half_size, radius) -
      rounded_box(p - vec2(delta, 0.0), half_size, radius);
  float dy = rounded_box(p + vec2(0.0, delta), half_size, radius) -
      rounded_box(p - vec2(0.0, delta), half_size, radius);
  vec2 normal = vec2(dx, dy);
  float length_normal = length(normal);
  return length_normal < 0.0001 ? vec2(0.0, -1.0) : normal / length_normal;
}

vec2 source_uv(vec2 local_pixel) {
  vec2 physical = local_pixel * u_dpr + u_tex_origin;
  return clamp(physical / u_tex_size, vec2(0.001), vec2(0.999));
}

vec4 sample_source(vec2 local_pixel) {
  return texture(u_source, source_uv(local_pixel));
}

vec4 sample_backdrop(vec2 local_pixel) {
  return texture(u_backdrop, source_uv(local_pixel));
}

void main() {
  vec2 local = FlutterFragCoord().xy;
  vec2 center = u_lens_center * u_dpr;
  vec2 half_size = u_lens_size * 0.5 * u_dpr;
  float radius = min(u_radius * u_dpr, min(half_size.x, half_size.y));
  vec2 p = local - center;
  float distance = rounded_box(p, half_size, radius);

  float coverage = 1.0 - smoothstep(0.0, 2.0 * u_dpr, distance);
  float edge_width = max(2.0 * u_dpr, u_depth * u_dpr);
  float edge = smoothstep(-edge_width, 0.0, distance);
  edge *= 1.0 - smoothstep(0.0, 2.0 * u_dpr, distance);
  vec2 normal = lens_normal(p, half_size, radius);

  // The center stays readable. The displacement grows toward the bezel and
  // is coupled to lift, matching Glisse's rim-band optical model.
  float bend = edge * clamp(u_lift, 0.0, 1.0);
  float reach = u_depth * u_dpr * (0.65 + 0.35 * u_lift);
  vec2 pull = normal * bend * reach;
  vec4 red = sample_source((local - pull * (1.0 + 0.22 * u_dispersion)) / u_dpr);
  vec4 green = sample_source((local - pull * (1.0 + 0.10 * u_dispersion)) / u_dpr);
  vec4 blue = sample_source((local - pull) / u_dpr);

  vec3 optical = vec3(red.r, green.g, blue.b);
  float source_alpha = (red.a + green.a + blue.a) / 3.0 * u_content_enabled;
  optical = mix(sample_source(local / u_dpr).rgb, optical, 0.35 + 0.65 * bend);

  vec4 backdrop_center = sample_backdrop(local / u_dpr);
  vec4 backdrop_bent = sample_backdrop((local - pull) / u_dpr);
  vec4 backdrop_soft = backdrop_bent * 0.55;
  backdrop_soft += sample_backdrop((local - pull + vec2(2.0 * u_dpr, 0.0)) / u_dpr) * 0.1125;
  backdrop_soft += sample_backdrop((local - pull - vec2(2.0 * u_dpr, 0.0)) / u_dpr) * 0.1125;
  backdrop_soft += sample_backdrop((local - pull + vec2(0.0, 2.0 * u_dpr)) / u_dpr) * 0.1125;
  backdrop_soft += sample_backdrop((local - pull - vec2(0.0, 2.0 * u_dpr)) / u_dpr) * 0.1125;
  vec3 backdrop_optical = mix(backdrop_center.rgb, backdrop_soft.rgb, 0.25 + 0.75 * bend);
  float backdrop_alpha = u_backdrop_enabled * coverage * 0.72;
  optical = mix(backdrop_optical, optical, source_alpha);

  // A procedural rim catches light without replacing the sampled content.
  vec2 light = normalize(vec2(-0.25, -1.0));
  float facing = max(dot(normal, light), 0.0);
  float rim = pow(max(edge, 0.0), 1.15) * (0.18 + 0.42 * u_lift);
  optical += vec3(1.0, 0.96, 0.92) * (rim * (0.25 + 0.75 * facing));

  vec4 output_color = vec4(
    clamp(optical, 0.0, 1.0),
    max(backdrop_alpha, source_alpha * coverage) + rim
  );
  if (u_debug > 2.5) {
    output_color = vec4(
      normal.x * 0.5 + 0.5,
      normal.y * 0.5 + 0.5,
      0.5,
      coverage
    );
  } else if (u_debug > 1.5) {
    output_color = vec4(
      0.5 + pull.x / max(u_dpr * 8.0, 1.0),
      0.5 + pull.y / max(u_dpr * 8.0, 1.0),
      0.2,
      coverage
    );
  } else if (u_debug > 0.5) {
    output_color = vec4(vec3(coverage), coverage);
  }
  frag_color = output_color;
}
