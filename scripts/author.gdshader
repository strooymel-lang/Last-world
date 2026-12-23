shader_type canvas_item;

// Screen-space metallic gold bands and a soft specular sweep over the font.
uniform bool metallic = true;
uniform float age = 0.0;
uniform float fit = 1.0;
uniform vec2 canvas_size = vec2(1280.0, 576.0);
uniform float sweep = -600.0;
uniform float gleam : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (SCREEN_UV - vec2(0.5)) * canvas_size;
	float y = clamp((p.y + 35.0) / 117.0, 0.0, 1.0);
	vec3 metal = mix(vec3(1.0, 0.91, 0.66), vec3(0.78, 0.48, 0.15), smoothstep(0.14, 0.54, y));
	metal = mix(metal, vec3(1.0, 0.80, 0.41), smoothstep(0.53, 0.66, y));
	metal = mix(metal, vec3(0.60, 0.31, 0.085), smoothstep(0.83, 1.0, y));
	float d = p.x + p.y * 0.66 - sweep;
	float broad = exp(-d * d / (81.0 * 81.0)) * gleam;
	float sharp = exp(-d * d / (19.0 * 19.0)) * gleam;
	metal = mix(metal, vec3(1.0, 0.95, 0.77), broad * 0.55 + sharp * 0.45);
	float arrival = 1.10 + (p.x / max(0.1, fit) + 319.0) * 0.00205;
	float formed = smoothstep(arrival, arrival + 0.22, age);
	if (metallic) {
		COLOR.rgb = mix(vec3(1.0, 0.93, 0.69), metal, smoothstep(arrival + 0.20, arrival + 0.55, age));
	}
	COLOR.a *= formed;
}
