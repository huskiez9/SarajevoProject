shader_type sky;

uniform vec3 sun_direction = vec3(-0.764, 0.469, -0.441);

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
	vec2 screen_grid = vec2(640.0, 320.0);
	vec2 uv = vec2(atan(-EYEDIR.x, -EYEDIR.z) / TAU + .5,
		acos(clamp(EYEDIR.y, -1.0, 1.0)) / PI);
	vec2 pixel = (floor(uv * screen_grid) + .5) / screen_grid;
	float theta = (pixel.x - .5) * TAU;
	float phi = pixel.y * PI;
	vec3 view = normalize(vec3(-sin(theta) * sin(phi), cos(phi), -cos(theta) * sin(phi)));
	float height = max(view.y, 0.0);
	vec3 horizon = vec3(.72, .50, .38);
	vec3 upper = vec3(.19, .35, .52);
	vec3 daylight = mix(horizon, upper, pow(height, .59));
	float facing_sun = clamp(dot(view, normalize(sun_direction)), 0.0, 1.0);
	float sun_disk = smoothstep(.99971, .99983, facing_sun);
	vec3 glow = vec3(.64, .28, .08) * pow(facing_sun, 24.0);
	vec3 shade = daylight + glow;
	float breeze = AT_CUBEMAP_PASS ? 0.0 : TIME * .009;
	vec2 drift = view.xz * (3.1 / max(view.y + .37, .26)) + vec2(breeze, breeze * .36);
	float cloud = haze_noise(drift) * .61 + haze_noise(drift * 2.1) * .25 + haze_noise(drift * 5.4) * .14;
	float billow = smoothstep(.54, .67, cloud) * smoothstep(.026, .22, height);
	vec3 cloud_shadow = vec3(.58,.51,.55);
	vec3 cloud_light = vec3(.90,.76,.65) + glow * .25;
	shade = mix(shade, mix(cloud_shadow, cloud_light, smoothstep(.56,.73,cloud)), billow*.78);
	COLOR = shade + sun_disk * vec3(1.28, .94, .46) * (1.0 - billow*.65);
}
