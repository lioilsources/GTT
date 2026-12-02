uniform FragInfo {
  vec4 fog_color;
  // x fog start, y fog end (m from the eye), z clip radius around the car (0 = none), w: 1 = fade
  vec4 fog;
  // xyz: the car (1 m over its base), w: unused
  vec4 car;
  // xyz: the eye
  vec4 eye;
  // Far ring: a rectangle (x0, y0, x1, y1) drawn near, where the ring is not drawn (x1 < x0: none)
  vec4 mask;
} frag_info;

uniform sampler2D facade;

in vec4 v_color;
in vec3 v_world;
in vec2 v_uv;

out vec4 frag_color;

// 4 × 4 ordered dither threshold of the fragment (0..1).
float bayer(vec2 p) {
  int x = int(mod(p.x, 4.0));
  int y = int(mod(p.y, 4.0));
  int i = x + y * 4;
  float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
  return (m[i] + 0.5) / 16.0;
}

void main() {
  vec4 mk = frag_info.mask;
  if (mk.z > mk.x && v_world.x > mk.x && v_world.x < mk.z && v_world.y > mk.y && v_world.y < mk.w) discard;
  if (frag_info.fog.z > 0.0) {
    vec2 d = v_world.xy - frag_info.car.xy;
    if (dot(d, d) > frag_info.fog.z * frag_info.fog.z) discard;
  }
  if (frag_info.fog.w > 0.5) {
    // Occluder fade (specs/terrain.md): nearer the eye than the car, within 6 m of the eye–car
    // segment and above half the car: 4 × 4 raster at 0.3 coverage.
    vec3 e = frag_info.eye.xyz;
    vec3 v = frag_info.car.xyz - e;
    float l2 = dot(v, v);
    float t = dot(v_world - e, v) / max(l2, 1e-6);
    vec3 q = e + v * t - v_world;
    if (t > 0.0 && t < 1.0 && v_world.z > frag_info.car.z - 0.5 && dot(q, q) <= 36.0) {
      if (bayer(gl_FragCoord.xy) > 0.3) discard;
    }
  }
  float dist = length(v_world - frag_info.eye.xyz);
  float k = clamp((dist - frag_info.fog.x) / max(frag_info.fog.y - frag_info.fog.x, 1.0), 0.0, 1.0);
  vec3 base = v_color.rgb * texture(facade, v_uv).rgb;
  vec3 c = mix(base, frag_info.fog_color.rgb, k * k);
  frag_color = vec4(c * v_color.a, v_color.a);
}
