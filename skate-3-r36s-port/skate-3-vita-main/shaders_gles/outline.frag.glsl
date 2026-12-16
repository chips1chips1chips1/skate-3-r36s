#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita Object Dropper selection outline: flat colour, the alpha-tested materials' holes kept.
uniform sampler2D albedo;
uniform vec4 colour;
uniform float cutoff;

varying vec2 vUv;
void main() {
	if (texture2D(albedo, vUv).a < cutoff)
		discard;
	{ gl_FragColor = colour; return; }
}
