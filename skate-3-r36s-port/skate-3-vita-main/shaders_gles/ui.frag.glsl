#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita 2D UI: vertex colour times the atlas (font glyphs; cell 0 is solid white).
uniform sampler2D atlas;

varying vec2 vTexcoord;
varying vec4 vColor;
void main() {
	{ gl_FragColor = vColor * texture2D(atlas, vTexcoord); return; }
}
