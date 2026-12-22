shader_type canvas_item;
render_mode unshaded;

uniform float phase = 0.0;
uniform float wing = 0.0;
uniform float voice = 0.0;

void vertex() {
	vec2 p = VERTEX;
	if (wing == 0.0) {
		// A travelling bend propagates from the pelvis to the tip.
		float tail = smoothstep(-85.0, 745.0, p.x);
		float wave = phase * 0.59 - p.x * 0.0048;
		p.y += tail * (102.0 * sin(wave) - 24.0);
		p.x -= tail * (12.0 + 9.0 * cos(wave * 2.0));
		float head = 1.0 - smoothstep(-675.0,-410.0,p.x);
		float jaw = smoothstep(-16.0,32.0,p.y);
		p.y += head * (8.0 * sin(phase - 0.55) - voice * 21.0 + jaw * (voice - 1.0) * 40.0);
	} else {
		// Project a shoulder stroke and a trailing, folding wrist into side view.
		vec2 joint = vec2(-333.0, -3.0);
		vec2 rest = p - joint;
		float wrist = smoothstep(140.0,850.0,rest.x);
		float beat = phase - wrist * 0.64 + wing * 0.13;
		float angle = 0.44 + 0.98 * sin(beat);
		float reach = -rest.y + rest.x * 0.13;
		float depth = reach * cos(angle);
		float downstroke = cos(beat);
		float fold = wrist * (0.5 + 0.5 * downstroke);
		p.x = joint.x + rest.x * (1.0 - 0.12 * fold) + wing * (depth * 0.31 + reach * 0.09);
		p.y = joint.y - reach * sin(angle) + wing * depth * 0.21 + 56.0 * fold;
		COLOR.rgb *= 0.9 + 0.1 * sin(angle);
	}
	VERTEX = p;
}
