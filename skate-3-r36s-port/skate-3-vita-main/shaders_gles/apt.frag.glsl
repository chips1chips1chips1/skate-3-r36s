#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif
#endif
#define saturate(x) clamp((x), 0.0, 1.0)
// skate vita retail HUD (APT movie): clamp(texture * multiply + add, 0, 1), as the
// reference's hud_render.wgsl, with the colour maths in linear light: the HUD textures
// are sRGB (the reference samples them as Rgba8UnormSrgb into an sRGB target).
uniform sampler2D atlas;
uniform vec4 colorMultiply;
uniform vec4 colorAdd;

varying vec2 vTexcoord;
void main() {
	vec4 t = texture2D(atlas, vTexcoord);
	vec4 linear = vec4(t.rgb * t.rgb, t.a);
	vec4 c = clamp(linear * colorMultiply + colorAdd, 0.0, 1.0);
	{ gl_FragColor = vec4(sqrt(max(c.rgb, vec3(0.0))), c.a); return; }
}
