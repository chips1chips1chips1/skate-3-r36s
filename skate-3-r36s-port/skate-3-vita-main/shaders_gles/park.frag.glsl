#ifdef GL_ES
// LOW_PRECISION (settings.txt shader_precision = low): half precision colour maths. The texture coordinates always
// stay full precision where the GPU has it, or big repeating textures would blur and swim.
#if defined(GL_FRAGMENT_PRECISION_HIGH) && !defined(LOW_PRECISION)
precision highp float;
#else
precision mediump float;
#endif
#ifdef GL_FRAGMENT_PRECISION_HIGH
#define HP highp
#else
#define HP mediump
#endif
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita retail park, opaque: the reference's lightmapped look (retail_world.wgsl,
// retail_tone.wgsl): lin = lm^2 * albedo^2 * kd * exposure, then the retail tone curve,
// which already ends in display space. Faded into the horizon colour by fog.
uniform sampler2D albedo;
uniform sampler2D lightmap;
uniform vec4 tint;
uniform float scale;     // kd * exposure
uniform vec3 horizon;  // display space

// The colour grade (retail post FX colour matrix, `skate_core::colour_matrix`): near and far 3x4 rows, blended by
// the vertex's depth weight; identity unless a record (the zombie cheat) is on.
uniform vec4 grade[6];
uniform float gradeOn; // 0 when the grade is the identity: skip its maths
vec3 graded(vec3 c, float w) {
	vec4 x = vec4(c, 1.0);
	vec3 n = vec3(dot(grade[0], x), dot(grade[1], x), dot(grade[2], x));
	vec3 f = vec3(dot(grade[3], x), dot(grade[4], x), dot(grade[5], x));
	return mix(n, f, w);
}

varying HP vec2 vUv;
varying HP vec2 vLightmapUv;
varying vec2 vFog;
void main() {
	vec4 a = texture2D(albedo, vUv) * tint;
	vec3 lm = texture2D(lightmap, vLightmapUv).rgb;
	vec3 x = lm * lm * a.rgb * a.rgb * scale;
	vec3 t = saturate(1.0 - x);
	vec3 tm = max(x * 0.25 + 0.75, 1.0) - t * t;
	vec3 c = saturate(sqrt(max(tm * 0.5, 0.0)) * 1.41);
	vec3 shown = mix(horizon, c, vFog.x);
	if (gradeOn > 0.5) { shown = graded(shown, vFog.y); }
	{ gl_FragColor = vec4(shown, 1.0); return; }
}
