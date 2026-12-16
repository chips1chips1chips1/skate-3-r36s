#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita teleporter icon pass: the texture times `scale` (retail's two passes, b536: the background
// `spline_darkenPS` rgb = tex x I.y, alpha = sqrt(tex.a x I.y x fade), the bake storing sqrt(tex.a); the front
// `spline_defaultPS` rgb = tex x I.x x fade, added).
uniform sampler2D tex;
uniform vec4 scale;

varying vec2 vUv;
void main() {
	{ gl_FragColor = texture2D(tex, vUv) * scale; return; }
}
