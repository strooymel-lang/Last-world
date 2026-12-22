shader_type canvas_item;

uniform float sweep = -240.0;
uniform float width = 1280.0;

void fragment() {
	float x = (SCREEN_UV.x - 0.5 + (SCREEN_UV.y - 0.5) * 0.23 * SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y) * width;
	float d = x - sweep;
	float edge = smoothstep(-90.0, 28.0, d);
	float glint = 1.0 - smoothstep(0.0, 58.0, abs(d));
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.68, 0.24), glint);
	COLOR.rgb += vec3(0.14, 0.28, 0.52) * (1.0 - smoothstep(0.0, 13.0, abs(d)));
	COLOR.a *= 1.0 - 0.8 * edge;
}
