#ifdef GL_ES
precision highp float;
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita retail HUD (APT movie): the movie's stage coordinates to clip space.
// stage = (scale, offset x, offset y) from stage pixels to screen pixels.
uniform vec3 stage;
uniform vec2 screen; // width, height in pixels

attribute vec2 aPosition;
attribute vec2 aTexcoord;
varying vec2 vTexcoord;
void main() {
	vec2 p = aPosition * stage.x + stage.yz;
	gl_Position = vec4(p.x / screen.x * 2.0 - 1.0, 1.0 - p.y / screen.y * 2.0, 0.0, 1.0);
	vTexcoord = aTexcoord;
}
