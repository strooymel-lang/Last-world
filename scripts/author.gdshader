shader_type canvas_item;

// Screen-space metallic gold bands and a soft specular sweep over the font.
uniform vec2 canvas_size = vec2(1280.0, 576.0);
uniform float sweep = -600.0;
uniform float gleam : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (SCREEN_UV - vec2(0.5)) * canvas_size;
	float y = clamp((p.y - 34.0) / 48.0, 0.0, 1.0);
	vec3 base = mix(vec3(1.0, 0.94, 0.81), vec3(0.91, 0.67, 0.34), y);
	float d = p.x + p.y * 0.26 - sweep;
	float beam = exp(-d*d/850.0) * gleam;
	COLOR.rgb = mix(base, vec3(1.0, 1.0, 0.97), beam);
}
