shader_type spatial;
render_mode specular_disabled;

global uniform float city_night;

void fragment() {
	ALBEDO = vec3(.28,.29,.28);
	EMISSION = vec3(.75,.85,.86) * smoothstep(.14,.83,city_night) * 1.25;
	ROUGHNESS = .62;
}
