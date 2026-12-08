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
	vec3 horizon = mix(vec3(.61, .65, .65), vec3(.064, .095, .145), night_amount);
	horizon += vec3(.15, .066, .021) * twilight;
	vec3 upper = mix(vec3(.21, .32, .40), vec3(.016, .026, .057), night_amount);
	vec3 sky_color = mix(horizon, upper, pow(height, .57));
	float facing_sun = clamp(dot(view, normalize(sun_direction)), 0.0, 1.0);
	float sun_disk = smoothstep(.99971, .99983, facing_sun);
	vec3 glow = mix(vec3(.12, .13, .13), vec3(.033, .047, .073), night_amount) * pow(facing_sun, 32.0);
	vec3 shade = sky_color + glow;
	float breeze = AT_CUBEMAP_PASS ? 0.0 : TIME * .009;
	vec2 drift = view.xz * (3.1 / max(view.y + .37, .26)) + vec2(breeze, breeze * .36);
	float cloud = haze_noise(drift) * .58 + haze_noise(drift * 2.1) * .25
		+ haze_noise(drift * 4.3) * .11 + haze_noise(drift * 9.3) * .06;
	float billow = smoothstep(.46-overcast*.14, .66-overcast*.10, cloud) * smoothstep(.026, .22, height);
	vec3 cloud_shadow = mix(vec3(.30,.37,.41), vec3(.031,.043,.069), night_amount);
	vec3 cloud_light = mix(vec3(.77,.77,.70), vec3(.087,.107,.145), night_amount);
	float cloud_body = smoothstep(.48,.74,cloud);
	// Broad overlapping cloud shapes with a soft, light-facing painted edge.
	float cloud_rim = smoothstep(.08,.30,cloud - haze_noise(drift + vec2(.16,.10)));
	vec3 cloud_color = mix(cloud_shadow, cloud_light, cloud_body);
	cloud_color += vec3(.083,.063,.032) * cloud_rim * (1.0-night_amount);
	shade = mix(shade, cloud_color, billow*.96);
	vec3 disk = mix(vec3(.54, .51, .41), vec3(.49, .59, .74), night_amount);
	vec3 mist = mix(vec3(.52,.60,.60), vec3(.11,.17,.23), night_amount);
	float horizon_haze = (1.0 - smoothstep(.03, .61, height)) * mix(.19, .10, night_amount);
	COLOR = mix(shade + sun_disk * disk * (1.0 - max(billow, overcast*.64)*.82), mist,
		mix(horizon_haze, .91, low_fog));
}
