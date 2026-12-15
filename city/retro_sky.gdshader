shader_type sky;

uniform vec3 sun_direction = vec3(-0.53, 0.68, -0.51);
uniform float night_amount = 0.0;
uniform float low_fog = 0.0;
uniform float overcast = .55;

float hash_cell(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * .1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float haze_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash_cell(i), hash_cell(i + vec2(1, 0)), f.x),
		mix(hash_cell(i + vec2(0, 1)), hash_cell(i + vec2(1, 1)), f.x), f.y);
}

void sky() {
	vec3 view = normalize(EYEDIR);
	float height = max(view.y, 0.0);
	float twilight = 4.0 * night_amount * (1.0 - night_amount);
	vec3 horizon = mix(vec3(.49, .51, .47), vec3(.071, .090, .123), night_amount);
	horizon += vec3(.16, .070, .025) * twilight;
	vec3 upper = mix(vec3(.205, .245, .262), vec3(.016, .024, .041), night_amount);
	vec3 sky_color = mix(horizon, upper, pow(height, .48));
	float facing_sun = max(0.0, dot(view, normalize(sun_direction)));
	float sun_disk = smoothstep(.99973, .99988, facing_sun);
	vec3 glow = mix(vec3(.17, .124, .067), vec3(.040, .054, .088), night_amount) * pow(facing_sun, 26.0);
	float breeze = AT_CUBEMAP_PASS ? 0.0 : TIME * .005;
	vec2 drift = view.xz * (3.0 / max(view.y + .43, .30)) + vec2(breeze, -breeze * .27);
	vec2 stretched = vec2(drift.x * .69 + drift.y * .18, drift.y * 1.56);
	float bank = haze_noise(stretched) * .62 + haze_noise(stretched * 2.2) * .28 + haze_noise(stretched * 5.0) * .10;
	float cloud = smoothstep(.51 - overcast * .18, .68 - overcast * .13, bank) * smoothstep(.006, .16, height);
	float light_edge = smoothstep(.025, .17, bank - haze_noise(stretched + vec2(-.13, .10)));
	vec3 dark_cloud = mix(vec3(.20, .230, .221), vec3(.024, .034, .054), night_amount);
	vec3 light_cloud = mix(vec3(.44, .455, .414), vec3(.066, .085, .117), night_amount);
	vec3 cloud_color = mix(dark_cloud, light_cloud, smoothstep(.45, .82, bank));
	cloud_color += mix(vec3(.11, .086, .046), vec3(.013, .020, .031), night_amount) *
		light_edge * (.38 + .62 * pow(facing_sun, 4.0));
	vec3 shade = mix(sky_color + glow, cloud_color, cloud * .92);
	vec3 disk = mix(vec3(.46, .36, .23), vec3(.43, .53, .69), night_amount);
	vec3 mist = mix(vec3(.45, .475, .438), vec3(.091, .123, .165), night_amount);
	float horizon_haze = (1.0 - smoothstep(.005, .51, height)) * mix(.25, .18, night_amount);
	COLOR = mix(shade + sun_disk * disk * (1.0 - max(cloud, overcast * .56) * .83),
		mist, mix(horizon_haze, .89, low_fog));
}
