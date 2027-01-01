shader_type canvas_item;

// Screen-space pearl white bands and a soft specular sweep over the font.
uniform vec2 canvas_size = vec2(1280.0, 576.0);
uniform float sweep = -600.0;
uniform float gleam : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (SCREEN_UV - vec2(0.5)) * canvas_size;
	float y = clamp((p.y - 30.0) / 50.0, 0.0, 1.0);
	vec3 silver = mix(vec3(1.0,0.98,0.91),vec3(0.57,0.67,0.82),smoothstep(0.24,0.58,y));
	silver += vec3(0.24)*smoothstep(0.58,0.94,y);
	float d = p.x + (p.y-55.0)*0.42 - sweep;
	float halo = exp(-d*d/2900.0);
	float core = exp(-d*d/86.0);
	float echo = exp(-(d+25.0)*(d+25.0)/55.0);
	vec3 pearl = mix(silver,vec3(1.0,0.72,0.31),halo*0.92*gleam);
	COLOR.rgb = mix(pearl,vec3(1.0),gleam*(core+echo*0.45));
}
