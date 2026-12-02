// World mesh of the 3D views (specs/camera.md v2 "Klient F (3D)"): position, layer, colour.
uniform VertInfo {
  mat4 mvp;
  // xyz: eye, w: depth bias per layer (fraction of the distance to the eye)
  vec4 eye;
} vert_info;

in vec4 position;  // xyz metres, w layer (ground decals stack towards the eye)
in vec4 color;
in vec2 uv;        // facade texture (walls: windows; elsewhere a plain wall pixel)

out vec4 v_color;
out vec3 v_world;
out vec2 v_uv;

void main() {
  vec3 p = position.xyz;
  v_world = p;
  p -= (p - vert_info.eye.xyz) * (position.w * vert_info.eye.w);
  gl_Position = vert_info.mvp * vec4(p, 1.0);
  v_color = color;
  v_uv = uv;
}
