#ifdef GL_ES
precision highp float;
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita session-marker return dissolve: a full-screen quad, uv 0..1.
attribute vec2 aPosition;
attribute vec2 aTexcoord;
varying vec2 vTexcoord;
void main() {
	gl_Position = vec4(aPosition, 0.0, 1.0);
	vTexcoord = aTexcoord;
}
