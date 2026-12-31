shader_type canvas_item;
// Берег при отдалённой камере: две выборки искажения (та же форма берега, что вблизи),
// маска и один узор. Ветвлений нет — на телефоне и в программном рендере они дороги.
uniform sampler2D mask : filter_linear, repeat_disable;
uniform sampler2D art : filter_linear_mipmap, repeat_enable;
uniform int tier = 1;
uniform float t = 0.0;
uniform float snow = 0.0;
uniform float motion = 1.0;
varying highp vec2 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	vec2 cell = p / 32.0;
	vec2 warp = vec2(textureLod(art, cell / 9.0, 1.0).b, textureLod(art, cell.yx / 7.0 + vec2(0.37, 0.61), 1.0).b) - 0.5;
	vec4 m = textureLod(mask, (cell + warp * (tier == 0 ? 0.35 : 0.48)) / vec2(textureSize(mask, 0)), 0.0);
	float wet = m.r;
	float own = texelFetch(mask, ivec2(cell), 0).r;
	float time = t * motion;
	vec3 col = mix(vec3(0.17, 0.43, 0.49), vec3(0.055, 0.155, 0.265), smoothstep(0.08, 0.92, m.g));
	col += (textureLod(art, p / 128.0 + vec2(time * 0.022, time * 0.012), 1.0).r - 0.5) * 0.28;
	col = mix(col, vec3(0.80, 0.90, 0.90), (1.0 - smoothstep(0.52, 0.62, wet)) * 0.55);
	col = mix(col, vec3(0.40, 0.52, 0.60), snow * 0.34);
	vec3 sand = mix(vec3(0.46, 0.40, 0.28), vec3(0.78, 0.81, 0.85), snow);
	col = mix(sand, col, smoothstep(0.46, 0.52, wet));
	COLOR = vec4(col, max(smoothstep(0.28, 0.42, wet) * 0.92, step(0.5, own)));
}
