#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita session-marker return dissolve: the noise contribution of the reference's
// effect.wgsl (postfx_basictex_fisheye_noisePS). rgb = value, alpha = the hold progress.
uniform sampler2D noise;
uniform vec4 scroll;
uniform vec4 firstWeights;
uniform vec4 secondWeights;
uniform float fade;
uniform float ratio;

varying vec2 vTexcoord;
void main() {
	vec4 a = texture2D(noise, vTexcoord * vec2(10.0, ratio) + scroll.xy);
	vec4 b = texture2D(noise, vTexcoord * vec2(11.0, ratio + 1.0) + scroll.zw);
	float v = clamp(2.0 * (dot(a, firstWeights) + dot(b, secondWeights)) - 2.0, 0.0, 1.0);
	{ gl_FragColor = vec4(v, v, v, fade); return; }
}
