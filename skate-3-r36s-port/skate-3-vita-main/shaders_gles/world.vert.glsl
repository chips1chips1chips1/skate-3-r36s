#ifdef GL_ES
precision highp float;
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita world (procedural Course): baked per-face lighting in the vertex colour,
// linear distance fog (PLAN.md §6.2).
uniform mat4 viewproj;
uniform vec3 eye;
uniform vec2 fog; // start, end distance in metres
uniform vec2 gradeDepth; // the grade's near distance and 1 / (far - near)

attribute vec3 aPosition;
attribute vec4 aColor;
varying vec4 vColor;
varying vec2 vFog;
void main() {
	gl_Position = (viewproj * vec4(aPosition, 1.0));
	vColor = aColor;
	float d = distance(aPosition, eye);
	vFog = vec2(saturate((fog.y - d) / (fog.y - fog.x)), saturate((gl_Position.w - gradeDepth.x) * gradeDepth.y));
}
