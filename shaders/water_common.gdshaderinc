// Общий вид воды для берега и открытого моря, чтобы между ними не было шва.
uniform int tier = 1;
uniform float t = 0.0;
uniform float snow = 0.0;
uniform float rain = 0.0;
uniform float motion = 1.0;
uniform bool far_view = false;

vec3 open_water(vec2 p, float deep) {
	vec2 uv = p / 128.0;
	float time = t * motion;
	vec3 col = mix(vec3(0.17, 0.43, 0.49), vec3(0.055, 0.155, 0.265), deep);
	if (tier == 0) {
		return col + (texture(art, uv + vec2(time * 0.010, time * 0.004)).r - 0.5) * 0.20;
	}
	vec3 a = texture(art, uv + vec2(time * 0.022, time * 0.012)).rgb;
	if (far_view) {
		// издалека хватает одной выборки: мелких бликов всё равно не видно
		return col + (a.r - 0.5) * 0.30;
	}
	vec3 b = texture(art, uv * 1.37 - vec2(time * 0.015, time * 0.019)).rgb;
	float h = (a.r + b.r) * 0.5;
	col += (h - 0.5) * (tier == 1 ? 0.42 : 0.50);
	col += vec3(0.05, 0.09, 0.11) * smoothstep(0.55, 0.72, h);
	if (tier == 2) {
		col += vec3(0.10, 0.20, 0.19) * min(a.g, 1.0) * min(b.g + 0.25, 1.0) * (1.0 - deep * 0.82);
		float glint = smoothstep(0.66, 0.80, a.r * 0.55 + b.r * 0.45) * smoothstep(0.35, 0.8, texture(art, uv * 3.1 + vec2(time * 0.05, 0.0)).g);
		col += vec3(0.55, 0.68, 0.70) * glint;
	}
	if (rain > 0.0) {
		vec2 g = p / 17.0;
		vec2 id = floor(g);
		float seed = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
		float phase = fract(t * 1.4 + seed);
		float d = distance(fract(g), vec2(0.3) + 0.4 * vec2(seed, fract(seed * 7.0)));
		col += vec3(0.30, 0.38, 0.42) * smoothstep(0.06, 0.0, abs(d - phase * 0.34)) * (1.0 - phase) * rain;
	}
	return col;
}
