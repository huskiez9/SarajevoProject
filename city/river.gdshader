shader_type spatial;
render_mode cull_disabled;

uniform sampler2D water_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 river_tint : source_color = vec4(0.53, 0.61, 0.57, 1.0);
uniform vec2 downstream = vec2(-0.7, 0.0);
varying vec3 world;

float water_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	vec2 basis = vec2(113.5, 71.7);
	vec4 corners = vec4(dot(cell, basis), dot(cell + vec2(1.0, 0.0), basis),
			dot(cell + vec2(0.0, 1.0), basis), dot(cell + vec2(1.0), basis));
	vec4 values = fract(sin(corners) * 23758.5);
	return mix(mix(values.x, values.y, blend.x), mix(values.z, values.w, blend.x), blend.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 along = normalize(downstream);
	vec2 across = vec2(-along.y, along.x);
	vec2 flow = vec2(dot(world.xz, along), dot(world.xz, across));
	vec2 drift = vec2(TIME * .47, 0.0);
	vec2 broad = (flow - drift) / vec2(8.0, 2.8);
	vec2 fine = (flow - drift * .68) / vec2(1.7, .38);
	fine.y += water_noise(broad * .78) * 1.8;

	vec3 tile = texture(water_tile, broad).rgb;
	float broad_shading = water_noise(broad);
	float ripples = water_noise(fine);
	float ripple_detail = 1.0 - smoothstep(.18, .85, length(fwidth(fine)));
	float viewing = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 base = mix(vec3(.095, .18, .17), tile, .13) * river_tint.rgb;
	float wash = smoothstep(.24,.71,broad_shading);
	float streak = smoothstep(.49,.80,ripples) * ripple_detail;
	vec3 reflected_sky = vec3(.15,.21,.22);
	ALBEDO = base * (.79 + wash*.40) + reflected_sky
		* (viewing * .34 + streak * (.036 + viewing*.17));
	float wave_slope = (water_noise(fine + vec2(0.0, .20)) - ripples) * .19 * ripple_detail;
	vec3 across_view = (VIEW_MATRIX * vec4(across.x, 0.0, across.y, 0.0)).xyz;
	NORMAL = normalize(NORMAL + across_view * wave_slope);
	ROUGHNESS = .32 + ripples * .13;
	SPECULAR = .43;
}
