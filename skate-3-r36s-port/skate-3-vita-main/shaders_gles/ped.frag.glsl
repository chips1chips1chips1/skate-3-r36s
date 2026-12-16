#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita pedestrian (L1e): every ped material in one program. The body (`paint` 1) takes the
// retail ped shader rule (`skate_core::living_world::peds::colorize`, the same as the cars'): lin =
// diffuse^2; a texel with G^2 < 0.001225 becomes R^2 x red (tint A) + B^2 x blue (tint B), sqrt at
// the end. Masked materials (hair) keep their cutoff; `fade` is the draw / spawn fade opacity.
uniform sampler2D tex;
uniform vec4 tint;
uniform vec4 red;
uniform vec4 blue;
uniform float paint;
uniform float cutoff;
uniform float fade;

// The colour grade (retail post FX colour matrix, `skate_core::colour_matrix`): near and far 3x4 rows, blended by
// the vertex's depth weight; identity unless a record (the zombie cheat) is on.
uniform vec4 grade[6];
vec3 graded(vec3 c, float w) {
	vec4 x = vec4(c, 1.0);
	vec3 n = vec3(dot(grade[0], x), dot(grade[1], x), dot(grade[2], x));
	vec3 f = vec3(dot(grade[3], x), dot(grade[4], x), dot(grade[5], x));
	return mix(n, f, w);
}

varying vec2 vTexcoord;
varying vec4 vColor;
void main() {
	vec4 c = texture2D(tex, vTexcoord) * tint;
	if (c.a < cutoff)
		discard;
	vec3 rgb = c.rgb;
	if (paint > 0.5) {
		vec3 lin = rgb * rgb;
		if (lin.g < 0.001225)
			lin = lin.r * red.rgb + lin.b * blue.rgb;
		rgb = sqrt(lin);
	}
	{ gl_FragColor = vec4(graded(rgb * vColor.rgb, vColor.a), fade); return; }
}
