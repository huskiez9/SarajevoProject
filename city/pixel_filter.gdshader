shader_type canvas_item;
render_mode unshaded;

uniform sampler2D world_screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float target_height : hint_range(240.0, 720.0, 1.0) = 416.0;
uniform float strength : hint_range(0.0, 1.0, 0.05) = 0.90;

void fragment() {
	vec2 screen_size = 1.0 / SCREEN_PIXEL_SIZE;
	float height = min(screen_size.y, target_height);
	vec2 grid = vec2(round(height * screen_size.x / screen_size.y), height);
	vec2 center = (floor(SCREEN_UV * grid) + vec2(0.5)) / grid;
	vec3 original = texture(world_screen, SCREEN_UV).rgb;
	vec3 pixelated = texture(world_screen, center).rgb;
	COLOR = vec4(mix(original, pixelated, strength), 1.0);
}
