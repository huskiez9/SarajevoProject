shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float phase = 0.0;

void vertex() {
	float tip = pow(1.0 - UV.y, 1.65);
	VERTEX.x += tip * (.095 * sin(TIME * 2.1 + phase) + .045 * sin(TIME * 4.7));
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float flicker = sin(TIME * 13.5 + phase + p.y * 11.0)
			+ .53 * sin(TIME * 19.2 - p.y * 22.0 + phase);
	float height = .79 + .13 * sin(TIME * 8.5 + phase);
	float width = .71 * pow(max(1.0 - p.y / height, .0), .76);
	float distance = abs(p.x - flicker * .14 * p.y);
	float outline = (1.0 - smoothstep(width * .81, width + .04, distance))
			* (1.0 - smoothstep(height - .08, height, p.y));
	float hot = (1.0 - smoothstep(.05, max(.09, width * .78), distance))
			* (1.0 - smoothstep(.17, .7, p.y));
	ALBEDO = mix(vec3(1.0,.22,.025), vec3(1.0,.87,.44), hot);
	ALPHA = outline;
}
