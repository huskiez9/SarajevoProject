shader_type spatial;
render_mode specular_disabled;

global uniform float city_night;

void fragment() {
	ALBEDO = vec3(.63, .42, .22);
	EMISSION = vec3(1.0, .53, .19) * smoothstep(.14, .80, city_night) * 2.2;
	ROUGHNESS = .85;
}
