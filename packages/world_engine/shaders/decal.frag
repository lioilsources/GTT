uniform sampler2D marks;

in vec2 v_uv;

out vec4 frag_color;

void main() {
  frag_color = texture(marks, v_uv);
}
