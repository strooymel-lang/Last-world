shader_type canvas_item;
// Вода и берег. Форма берега берётся из маски клеток с плавной выборкой,
// поэтому квадратных стыков нет. Проходимость и глубина в игре не меняются.
uniform sampler2D mask : filter_linear, repeat_disable;
uniform sampler2D art : filter_linear_mipmap, repeat_enable;
uniform int tier = 1;
uniform float t = 0.0;
uniform float snow = 0.0;
uniform float rain = 0.0;
uniform float motion = 1.0;
varying vec2 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	vec2 cell = p / 32.0;
	vec2 warp = vec2(texture(art, cell / 9.0).b, texture(art, cell.yx / 7.0 + vec2(0.37, 0.61)).b) - 0.5;
	vec2 at = cell + warp * (tier == 0 ? 0.35 : 0.75);
	vec4 m = texture(mask, at / 120.0);
	float wet = m.r;
	float own = texelFetch(mask, ivec2(cell), 0).r;
	if (wet < 0.28 && own < 0.5) discard;

	vec2 uv = cell / 4.0;
	float time = t * motion;
	vec3 sand = mix(vec3(0.56, 0.49, 0.34), vec3(0.85, 0.88, 0.92), snow);
	sand *= 0.94 + texture(art, cell / 2.0).b * 0.12;
	if (wet <= 0.5) {
		float damp = smoothstep(0.28, 0.5, wet);
		vec3 ground = sand * (1.0 - damp * 0.28);
		COLOR = vec4(ground, own < 0.5 ? smoothstep(0.28, 0.42, wet) * 0.92 : 1.0);
	} else {
		float deep = smoothstep(0.08, 0.92, m.g);
		vec3 col = mix(vec3(0.17, 0.43, 0.49), vec3(0.055, 0.155, 0.265), deep);
		float shore = 1.0 - smoothstep(0.5, 0.72, wet);
		if (tier == 0) {
			float w = texture(art, uv + vec2(time * 0.010, time * 0.004)).r;
			col += (w - 0.5) * 0.20;
			col = mix(col, vec3(0.62, 0.76, 0.76), step(wet, 0.565) * 0.55);
		} else {
			vec3 a = texture(art, uv + vec2(time * 0.022, time * 0.012)).rgb;
			vec3 b = texture(art, uv * 1.37 - vec2(time * 0.015, time * 0.019)).rgb;
			float h = (a.r + b.r) * 0.5;
			col += (h - 0.5) * (tier == 1 ? 0.42 : 0.50);
			col += vec3(0.05, 0.09, 0.11) * smoothstep(0.55, 0.72, h);
			// мелководье чуть просвечивает дном
			col = mix(col, sand * 0.8, shore * (tier == 1 ? 0.30 : 0.42));
			float wave = 0.5 + 0.5 * sin(time * 1.6 + a.b * 9.0);
			if (tier == 1) {
				float foam = (1.0 - smoothstep(0.52, 0.60 + wave * 0.035, wet));
				col = mix(col, vec3(0.80, 0.90, 0.90), foam * 0.62);
			} else {
				float caust = min(a.g, 1.0) * min(b.g + 0.25, 1.0);
				col += vec3(0.10, 0.20, 0.19) * caust * (1.0 - deep * 0.82);
				float glint = smoothstep(0.66, 0.80, a.r * 0.55 + b.r * 0.45) * smoothstep(0.35, 0.8, texture(art, uv * 3.1 + vec2(time * 0.05, 0.0)).g);
				col += vec3(0.55, 0.68, 0.70) * glint;
				float lace = texture(art, uv * 2.6 + vec2(sin(time * 0.6) * 0.03, time * 0.008)).g;
				float edge = 1.0 - smoothstep(0.505, 0.575 + wave * 0.045, wet);
				float ring = smoothstep(0.05, 0.0, abs(wet - (0.60 + 0.11 * fract(time * 0.22 + a.b * 0.25))));
				ring *= 1.0 - fract(time * 0.22 + a.b * 0.25);
				float foam = clamp(edge * (0.45 + lace * 0.8) + ring * (0.3 + lace), 0.0, 1.0);
				col = mix(col, vec3(0.90, 0.96, 0.95), foam * 0.85);
			}
			if (rain > 0.0) {
				vec2 g = p / 17.0;
				vec2 id = floor(g);
				float seed = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
				float phase = fract(t * 1.4 + seed);
				float d = distance(fract(g), vec2(0.3) + 0.4 * vec2(seed, fract(seed * 7.0)));
				col += vec3(0.30, 0.38, 0.42) * smoothstep(0.06, 0.0, abs(d - phase * 0.34)) * (1.0 - phase) * rain;
			}
		}
		col = mix(col, vec3(0.40, 0.52, 0.60), snow * 0.34);
		COLOR = vec4(col, 1.0);
	}
}
