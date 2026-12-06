shader_type spatial;
render_mode cull_disabled;
uniform sampler2D water_tile : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 river_tint : source_color = vec4(0.59, 0.75, 0.70, 1.0);
uniform vec2 downstream = vec2(-0.7, 0.0);
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 first = world.xz / vec2(5.2, 2.7) - downstream * TIME*.12;
	vec2 second = world.zx / vec2(3.1, 5.7) + downstream.yx * TIME*.072;
	vec3 ripple = texture(water_tile, first).rgb;
	vec3 cross_ripple = texture(water_tile, second).rgb;
	float scallops = sin(first.x*24.0 + sin(second.x*18.0))*sin(first.y*13.0);
	float viewing = pow(1.0-max(dot(normalize(NORMAL),normalize(VIEW)),0.0),3.0);
	vec3 colored = mix(ripple, cross_ripple, .36) * river_tint.rgb;
	ALBEDO = colored * (.88 + scallops * .08) + viewing * vec3(.048,.061,.055);
	ROUGHNESS = .34;
	SPECULAR = .47;
}
