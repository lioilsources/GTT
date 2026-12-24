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
  // Surface textures (specs/style.md v3): k of road, sidewalk, roof (0 = off)
  vec4 surf_k;
  // 1 / tile (m) of road, sidewalk, roof
  vec4 surf_tile;
  // x fade start, y fade end (m from the eye)
  vec4 surf_fade;
} frag_info;

uniform sampler2D facade;
// Detail maps: R road, G sidewalk, B roof (white = the colour unchanged), repeated over the world.
uniform sampler2D surface;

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
  // Roof items are cut out by the alpha of the atlas (specs/citylook.md v5); everything else is opaque.
  vec4 wall = texture(facade, v_uv);
  if (wall.a < 0.1) discard;
  float alpha = v_color.a * wall.a;
  vec3 base = v_color.rgb * wall.rgb;
  // A surface vertex has u = −1001 road, −1002 sidewalk, −1003 roof (surface_core.dart); without
  // branches, so the texture derivatives (mipmaps) stay defined: one sample at the kind's tile,
  // its channel picked.
  float kind = -v_uv.x - 1000.0;
  vec3 sel = vec3(step(abs(kind - 1.0), 0.5), step(abs(kind - 2.0), 0.5), step(abs(kind - 3.0), 0.5));
  float d = dot(texture(surface, v_world.xy * dot(sel, frag_info.surf_tile.xyz)).rgb, sel);
  float sk = dot(sel, frag_info.surf_k.xyz) * (1.0 - smoothstep(frag_info.surf_fade.x, frag_info.surf_fade.y, dist));
  base *= 1.0 - sk * (1.0 - d);
  vec3 c = mix(base, frag_info.fog_color.rgb, k * k);
  frag_color = vec4(c * alpha, alpha);
}
