#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita skater, hair: retail's cac_hair_defaultPS keeps its coverage in an opacity map's red, on the second UV set
// (the base colour's alpha is specular data).
uniform sampler2D tex;
uniform sampler2D opacity;
uniform vec4 tint;
uniform float cutoff;

// The colour grade (retail post FX colour matrix, `skate_core::colour_matrix`): near and far 3x4 rows, blended by
// the vertex's depth weight; identity unless a record (the zombie cheat) is on.
uniform vec4 grade[6];
vec3 graded(vec3 c, float w) {
	vec4 x = vec4(c, 1.0);
	vec3 n = vec3(dot(grade[0], x), dot(grade[1], x), dot(grade[2], x));
	vec3 f = vec3(dot(grade[3], x), dot(grade[4], x), dot(grade[5], x));
	return mix(n, f, w);
}

// Retail's character shading (`mode` x 1): the light came halved, `tone` x is 2 x gain x the scene's exposure; the
// colour is linear (albedo squared x a linear tint) and goes through the retail tone curve, as the parks' (park.frag.cg).
uniform vec2 tone;
vec3 shaded(vec3 albedo, vec3 light) {
	if (tone.y < 0.5)
		return albedo * light;
	vec3 x = albedo * albedo * light * tone.x;
	vec3 t = saturate(1.0 - x);
	vec3 tm = max(x * 0.25 + 0.75, 1.0) - t * t;
	return saturate(sqrt(max(tm * 0.5, 0.0)) * 1.41);
}

varying vec2 vTexcoord;
varying vec2 vTexcoord1;
varying vec4 vColor;
void main() {
	if (texture2D(opacity, vTexcoord1).r < cutoff)
		discard;
	vec4 c = texture2D(tex, vTexcoord) * tint;
	{ gl_FragColor = vec4(graded(shaded(c.rgb, vColor.rgb), vColor.a), 1.0); return; }
}
