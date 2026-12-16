#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita world: vertex colour faded into the sky colour by fog.
uniform vec3 fogColor;

// The colour grade (retail post FX colour matrix, `skate_core::colour_matrix`): near and far 3x4 rows, blended by
// the vertex's depth weight; identity unless a record (the zombie cheat) is on.
uniform vec4 grade[6];
vec3 graded(vec3 c, float w) {
	vec4 x = vec4(c, 1.0);
	vec3 n = vec3(dot(grade[0], x), dot(grade[1], x), dot(grade[2], x));
	vec3 f = vec3(dot(grade[3], x), dot(grade[4], x), dot(grade[5], x));
	return mix(n, f, w);
}

varying vec4 vColor;
varying vec2 vFog;
void main() {
	{ gl_FragColor = vec4(graded(mix(fogColor, vColor.rgb, vFog.x), vFog.y), 1.0); return; }
}
