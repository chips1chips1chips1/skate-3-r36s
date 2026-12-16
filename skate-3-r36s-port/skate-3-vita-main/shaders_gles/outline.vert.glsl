#ifdef GL_ES
precision highp float;
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita Object Dropper selection outline: the item at its pose, moved by a few pixels on screen (`offset` in clip
// units per w), so the copies around it make its edge.
uniform mat4 viewproj;
uniform mat4 model;
uniform vec2 offset;

attribute vec3 aPosition;
attribute vec2 aUv;
varying vec2 vUv;
void main() {
	vec4 p = (viewproj * (model * vec4(aPosition, 1.0)));
	gl_Position = vec4(p.xy + offset * p.w, p.zw);
	vUv = aUv;
}
