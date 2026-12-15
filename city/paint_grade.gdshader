shader_type canvas_item;
render_mode unshaded;

global uniform float city_night;
global uniform float city_low_fog;
uniform sampler2D world_screen : hint_screen_texture, filter_nearest, repeat_disable;

uniform float pixel_strength : hint_range(0.0, 1.0, 0.01) = 0.34;

void fragment() {
	vec2 screen_size = 1.0 / SCREEN_PIXEL_SIZE;
	float block = clamp(floor(screen_size.y / 350.0 + .65), 2.0, 4.0);
	vec2 screen_pixel = floor(SCREEN_UV * screen_size);
	vec2 pixel = floor(screen_pixel / block);
	vec2 center = min(pixel * block + floor(block * .5) + .5, screen_size - .5) / screen_size;
	vec3 original = texture(world_screen, SCREEN_UV).rgb;
	vec3 blocked = texture(world_screen, center).rgb;
	vec3 color = mix(original, blocked, mix(pixel_strength, .94, city_low_fog));
	float value = dot(color, vec3(.2126, .7152, .0722));
	// Keep the warm practical lights and strong gameplay colors distinct from the stone and haze.
	float chroma = max(max(color.r, color.g), color.b) - min(min(color.r, color.g), color.b);
	float accent = smoothstep(.08, .28, chroma);
	float warm = smoothstep(.035, .19, color.r - color.b);
	float shadow = (1.0 - smoothstep(.07, .51, value)) * (1.0 - warm * .86);
	float middle = smoothstep(.12, .38, value) * (1.0 - smoothstep(.59, .83, value));
	vec3 muted = mix(vec3(value), color, mix(.68, .98, accent));
	color = mix(muted, color, warm * .88);
	color *= mix(vec3(1.0), vec3(.89, .96, 1.05), shadow * mix(.42, .62, city_night));
	color *= mix(vec3(1.0), vec3(.94, .95, .89), middle * (1.0 - accent) * (1.0 - city_night * .4));
	float highlights = smoothstep(.39, .86, value);
	color *= mix(vec3(1.0), vec3(1.06, 1.014, .92), highlights * warm * .57);
	float grain = fract(52.9829189 * fract(dot(pixel, vec2(.06711056, .00583715)))) - .5;
	float grain_strength = mix(.013, .019, max(city_night, city_low_fog));
	float halftone = mod(pixel.x + 2.0 * mod(pixel.y, 2.0), 4.0) / 4.0 - .375;
	float fog_levels = mix(72.0, 46.0, city_low_fog);
	vec3 bands = floor(color * fog_levels + .5 + halftone * .48) / fog_levels;
	color = mix(color, bands, .16 + city_low_fog * .18);
	color += vec3(grain * grain_strength * smoothstep(.035, .25, value));
	vec2 frame = (SCREEN_UV - .5) * vec2(1.0, .82);
	float edge_shade = smoothstep(.18, .65, length(frame));
	COLOR = vec4(max(vec3(0.0), color * (1.0 - edge_shade * mix(.13, .20, city_night))), 1.0);
}
