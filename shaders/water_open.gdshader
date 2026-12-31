shader_type canvas_item;
// Открытая вода вдали от берега: без расчёта берега и без смешивания — дешевле.
render_mode blend_disabled;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform sampler2D art : filter_linear_mipmap, repeat_enable;
#include "res://shaders/water_common.gdshaderinc"
varying vec2 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	float deep = smoothstep(0.08, 0.92, texture(mask, p / (32.0 * vec2(textureSize(mask, 0)))).g);
	vec3 col = open_water(p, deep);
	col = mix(col, vec3(0.40, 0.52, 0.60), snow * 0.34);
	COLOR = vec4(col, 1.0);
}
