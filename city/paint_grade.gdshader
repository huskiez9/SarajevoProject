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
	// Shelter colored accents from the cool grade applied to neutral stone and fog.
	float chroma = max(max(color.r,color.g),color.b) - min(min(color.r,color.g),color.b);
	float muted = 1.0 - smoothstep(.045,.20,chroma);
	float warm = smoothstep(.02,.19,color.r - color.b);
	float shadows = (1.0 - smoothstep(.08,.57,value)) * (1.0 - warm*.72);
	vec3 ink = vec3(.80,.94,1.08);
	color = mix(color, color * ink, shadows * .30);
	float middle = smoothstep(.16,.40,value) * (1.0 - smoothstep(.56,.83,value));
	color += color * vec3(.027,.036,.047) * middle * muted * (1.0 - city_night*.32);
	float lit = smoothstep(.39,.84,value) * (1.0 - city_night*.52);
	color = mix(color,color * vec3(1.041,1.020,.957),lit * (.32 + .25*warm));
	vec2 frame = (SCREEN_UV - .5) * vec2(1.0,.81);
	float edge_shade = smoothstep(.20,.65,length(frame));
	COLOR = vec4(color * (1.0-edge_shade*.10),1.0);
}
