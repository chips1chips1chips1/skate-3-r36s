#ifdef GL_ES
precision highp float;
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita 2D UI: pixel coordinates (origin top left) to clip space.
uniform vec2 screen; // width, height in pixels

attribute vec2 aPosition;
attribute vec2 aTexcoord;
attribute vec4 aColor;
varying vec2 vTexcoord;
varying vec4 vColor;
void main() {
	gl_Position = vec4(aPosition.x / screen.x * 2.0 - 1.0,
	                     1.0 - aPosition.y / screen.y * 2.0, 0.0, 1.0);
	vTexcoord = aTexcoord;
	vColor = aColor;
}
