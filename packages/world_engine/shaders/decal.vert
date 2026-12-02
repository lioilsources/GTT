// Ground marks of the 3D views: the top-down texture draped over the ground around the car.
uniform VertInfo {
  mat4 mvp;
  vec4 eye;
} vert_info;

in vec3 position;
in vec2 uv;

out vec2 v_uv;

void main() {
  vec3 p = position - (position - vert_info.eye.xyz) * vert_info.eye.w;
  gl_Position = vert_info.mvp * vec4(p, 1.0);
  v_uv = uv;
}
