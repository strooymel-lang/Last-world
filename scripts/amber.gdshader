shader_type canvas_item;
// One pass on the world only. No screen copy or extra texture lookups.
void fragment() {
	vec3 base = COLOR.rgb;
	float luma = dot(base, vec3(0.299, 0.587, 0.114));
	vec3 grade = mix(vec3(0.91, 0.99, 1.09), vec3(1.09, 1.025, 0.93), smoothstep(0.10, 0.75, luma));
	COLOR.rgb = clamp(mix(vec3(luma), base, 1.08) * grade, 0.0, 1.0);
}
