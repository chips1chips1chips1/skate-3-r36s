#ifdef GL_ES
precision highp float;
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita teleporter icon (retail's challenge visual indicator, research b534 to b536): the ribbon mesh placed by
// its model matrix (billboarded on the CPU), the texture's u along the spline, v across the strip.
uniform mat4 viewproj;
uniform mat4 model;

attribute vec3 aPosition;
attribute vec2 aUv;
varying vec2 vUv;
void main() {
	gl_Position = (viewproj * (model * vec4(aPosition, 1.0)));
	vUv = aUv;
}
