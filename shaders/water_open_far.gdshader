shader_type canvas_item;
// Открытая вода при отдалённой камере: маска глубины и один узор, без смешивания.
render_mode blend_disabled;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform sampler2D art : filter_linear_mipmap, repeat_enable;
uniform float t = 0.0;
uniform float snow = 0.0;
uniform float motion = 1.0;
varying vec2 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	float deep = smoothstep(0.08, 0.92, textureLod(mask, p / (32.0 * vec2(textureSize(mask, 0))), 0.0).g);
	vec3 col = mix(vec3(0.17, 0.43, 0.49), vec3(0.055, 0.155, 0.265), deep);
	col += (textureLod(art, p / 128.0 + vec2(t * motion * 0.022, t * motion * 0.012), 1.0).r - 0.5) * 0.28;
	col = mix(col, vec3(0.40, 0.52, 0.60), snow * 0.34);
	COLOR = vec4(col, 1.0);
}
