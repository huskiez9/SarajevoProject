shader_type spatial;
render_mode specular_disabled;

global uniform float city_night;
uniform bool relay_closed = true;

void fragment() {
	ALBEDO = vec3(.63, .42, .22);
	EMISSION = vec3(1.0, .53, .19) * smoothstep(.12, .86, city_night) * (relay_closed ? 3.0 : 0.0);
	ROUGHNESS = .85;
}
