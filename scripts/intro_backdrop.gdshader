shader_type canvas_item;

// Animated amber ribbons, like light through smoke, kept below the lettering.
uniform float phase = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;

float gaussian(float x) {
	return exp(-x * x);
}

void fragment() {
	vec2 uv = UV;
	vec2 p = uv - vec2(0.5, 0.5);
	float t = phase;
	float width = 0.069 + 0.018 * sin(t * 0.75);
	float wave = 0.73 + 0.083 * sin(uv.x * 7.6 - t * 1.15)
		+ 0.035 * sin(uv.x * 14.0 + t * 0.87);
	float wave2 = 0.90 + 0.08 * sin(uv.x * 5.4 + t * 0.93)
		+ 0.035 * cos(uv.x * 11.0 - t * 1.08);
	float strand = gaussian((uv.y - wave) / width);
	float mist = gaussian((uv.y - wave) / 0.19);
	float low = gaussian((uv.y - wave2) / 0.09);
	float stretch = 0.68 + 0.32 * sin(uv.x * 8.0 - t * 0.92);
	float center = exp(-dot(p * vec2(2.05, 2.7), p * vec2(2.05, 2.7)));
	float vignette = 1.0 - smoothstep(0.38, 0.78, length(p * vec2(1.07, 0.90)));
	vec3 base = vec3(0.021, 0.014, 0.012);
	vec3 gold = vec3(0.85, 0.49, 0.095);
	vec3 copper = vec3(0.27, 0.115, 0.025);
	vec3 light = copper * mist * 0.64 + gold * strand * stretch * 0.50
		+ vec3(0.42, 0.22, 0.044) * low * 0.43;
	light += vec3(0.12, 0.065, 0.022) * center;
	float title_glow = gaussian(p.x * 2.8) * gaussian((p.y - 0.06) * 10.0);
	light += vec3(0.12, 0.063, 0.015) * title_glow;
	COLOR = vec4(base + light * intensity * vignette, 1.0);
}
