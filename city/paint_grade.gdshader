shader_type canvas_item;
render_mode unshaded;

global uniform float city_night;
uniform sampler2D world_screen : hint_screen_texture, filter_linear, repeat_disable;

uniform float pixel_strength : hint_range(0.0, 1.0, 0.01) = 0.34;

void fragment() {
	// Anchor two-pixel blocks to the viewport, including at odd viewport sizes.
	vec2 screen_pixel = floor(SCREEN_UV / SCREEN_PIXEL_SIZE);
	vec2 block_center = floor(screen_pixel / 2.0) * 2.0 + 1.0;
	vec2 block_uv = min(block_center * SCREEN_PIXEL_SIZE, 1.0 - SCREEN_PIXEL_SIZE * .5);
	vec3 original = texture(world_screen, SCREEN_UV).rgb;
	vec3 blocked = texture(world_screen, block_uv).rgb;
	vec3 color = mix(original, blocked, pixel_strength);
	float value = dot(color, vec3(.2126, .7152, .0722));
	// Keep the warm practical lights and strong gameplay colors distinct from the stone and haze.
	float chroma = max(max(color.r, color.g), color.b) - min(min(color.r, color.g), color.b);
	float accent = smoothstep(.08, .28, chroma);
	float warm = smoothstep(.035, .19, color.r - color.b);
	float shadow = (1.0 - smoothstep(.07, .51, value)) * (1.0 - warm * .86);
	float middle = smoothstep(.12, .38, value) * (1.0 - smoothstep(.59, .83, value));
	vec3 muted = mix(vec3(value), color, mix(.81, 1.0, accent));
	color = mix(muted, color, warm * .88);
	color *= mix(vec3(1.0), vec3(.81, .92, 1.075), shadow * mix(.42, .62, city_night));
	color *= mix(vec3(1.0), vec3(.96, .994, .975), middle * (1.0 - accent) * (1.0 - city_night * .4));
	float highlights = smoothstep(.39, .86, value);
	color *= mix(vec3(1.0), vec3(1.06, 1.014, .92), highlights * warm * .57);
	float grain = fract(52.9829189 * fract(dot(screen_pixel, vec2(.06711056, .00583715)))) - .5;
	color += vec3(grain * mix(.009, .013, city_night) * smoothstep(.035, .25, value));
	vec2 frame = (SCREEN_UV - .5) * vec2(1.0, .82);
	float edge_shade = smoothstep(.18, .65, length(frame));
	COLOR = vec4(max(vec3(0.0), color * (1.0 - edge_shade * mix(.075, .12, city_night))), 1.0);
}
