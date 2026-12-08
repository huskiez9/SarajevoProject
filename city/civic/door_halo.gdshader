shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform bool vertical = false;
uniform vec3 halo_low : source_color = vec3(1.0, .54, .07);
uniform vec3 halo_high : source_color = vec3(1.0, .88, .39);
varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	float radius = length((UV - vec2(.5)) * 2.0);
	float rim = abs(radius - .68);
	float edge = 1.0 - smoothstep(.015, .044, rim);
	float glow = 1.0 - smoothstep(.025, .25, rim);
	float pulse = .84 + .16 * sin(TIME * 2.0);
	ALBEDO = mix(halo_low, halo_high, edge);
	ALPHA = (edge * .90 + glow * .38) * pulse;
	if (vertical) {
		float height = clamp(local_position.y / .64 + .5, 0.0, 1.0);
		float angle = atan(local_position.z, local_position.x);
		float sweep = .5 + .5 * cos(angle * 2.0 - TIME * 3.1 + height * 2.15);
		float streak = smoothstep(.48, .97, sweep);
		float veil = pow(1.0 - height, 1.6) * smoothstep(.0, .08, height);
		float lip = smoothstep(.90, .98, height) * (1.0 - smoothstep(.985, 1.0, height));
		ALBEDO = mix(halo_low, halo_high, streak);
		ALPHA = veil * (.07 + .27 * streak) + lip * (.14 + .48 * streak);
	}
}
