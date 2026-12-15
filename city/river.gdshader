shader_type spatial;
render_mode cull_disabled;

global uniform float city_night;
global uniform float city_low_fog;

uniform sampler2D water_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 river_tint : source_color = vec4(0.53, 0.61, 0.57, 1.0);
uniform vec2 downstream = vec2(-0.7, 0.0);
uniform float current_speed = .47;
uniform float sediment = .42;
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
	float channel = water_noise(flow / vec2(15.0, 3.8));
	vec2 drift = vec2(TIME * current_speed, 0.0);
	vec2 broad = (flow - drift) / vec2(8.0, 2.8);
	vec2 fine = (flow - drift * .68) / vec2(1.7, .38);
	fine.y += channel * 1.4 + water_noise(broad * .78) * .78;
	vec2 riffle = (flow - drift * 1.18) / vec2(3.75, .62);
	riffle.y += channel * 2.3;

	vec2 blocks = (floor(broad * 160.0) + .5) / 160.0;
	float footprint = length(fwidth(broad)) * 160.0;
	vec3 tile = textureGrad(water_tile, mix(blocks, broad, smoothstep(.5, 1.35, footprint)),
		dFdx(broad), dFdy(broad)).rgb;
	float broad_shading = water_noise(broad);
	float ripples = water_noise(fine);
	float ripple_detail = 1.0 - smoothstep(.18, .85, length(fwidth(fine)));
	float viewing = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 deep_tone = vec3(.075, .135, .133);
	vec3 silt_tone = vec3(.163, .183, .132);
	float suspended_silt = sediment * smoothstep(.17, .84, broad_shading);
	vec3 base = mix(mix(deep_tone, silt_tone, suspended_silt), tile, .24) * river_tint.rgb;
	float wash = smoothstep(.24,.71,broad_shading);
	float streak = smoothstep(.49,.80,ripples) * ripple_detail;
	float riffle_detail = 1.0 - smoothstep(.22, .86, length(fwidth(riffle)));
	float current_line = smoothstep(.63, .83, water_noise(riffle)) * riffle_detail;
	current_line *= smoothstep(.31, .78, channel) * mix(.66, .23, city_low_fog);
	vec3 reflected_sky = mix(vec3(.143, .163, .157), vec3(.053, .072, .089), city_night);
	reflected_sky = mix(reflected_sky, vec3(.18, .179, .154), city_low_fog * .58);
	streak *= mix(1.0, .58, city_low_fog);
	ALBEDO = base * (.79 + wash*.40) + reflected_sky
		* (viewing * .34 + (streak + current_line * .59) * (.036 + viewing*.17));
	float wave_slope = (water_noise(fine + vec2(0.0, .20)) - ripples) * .19 * ripple_detail;
	vec3 across_view = (VIEW_MATRIX * vec4(across.x, 0.0, across.y, 0.0)).xyz;
	NORMAL = normalize(NORMAL + across_view * wave_slope);
	ROUGHNESS = .32 + ripples * .13 + city_low_fog * .065;
	SPECULAR = .43;
}
