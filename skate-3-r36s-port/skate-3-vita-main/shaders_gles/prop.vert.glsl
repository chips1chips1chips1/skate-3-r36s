#ifdef GL_ES
precision highp float;
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita movable props (L1b): the park shader's inputs placed by a model matrix (the prop's
// pose), fogged by the world position.
uniform mat4 viewproj;
uniform mat4 model;
uniform vec3 eye;
uniform vec2 fog; // start, end distance in metres
uniform vec2 gradeDepth; // the grade's near distance and 1 / (far - near)

attribute vec3 aPosition;
attribute vec2 aUv;
attribute vec2 aLightmapUv;
varying vec2 vUv;
varying vec2 vLightmapUv;
varying vec2 vFog;
void main() {
	vec4 world = (model * vec4(aPosition, 1.0));
	gl_Position = (viewproj * world);
	vUv = aUv;
	vLightmapUv = aLightmapUv;
	vFog = vec2(saturate((fog.y - distance(world.xyz, eye)) / (fog.y - fog.x)), saturate((gl_Position.w - gradeDepth.x) * gradeDepth.y));
}
