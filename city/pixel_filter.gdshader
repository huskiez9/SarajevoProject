shader_type canvas_item;
render_mode unshaded;

global uniform float city_low_fog;

uniform sampler2D world_screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float target_height : hint_range(240.0, 720.0, 1.0) = 416.0;
uniform float strength : hint_range(0.0, 1.0, 0.05) = 0.90;

void fragment() {
	vec2 screen_size = 1.0 / SCREEN_PIXEL_SIZE;
	float height = min(screen_size.y, mix(target_height, 222.0, city_low_fog));
	vec2 grid = vec2(round(height * screen_size.x / screen_size.y), height);
	vec2 pixel = floor(SCREEN_UV * grid);
	vec2 center = (pixel + vec2(0.5)) / grid;
	float amount = mix(strength, 1.0, city_low_fog);
	vec3 color = texture(world_screen, center).rgb;
	if (amount < .999) {
		color = mix(texture(world_screen, SCREEN_UV).rgb, color, amount);
	}
	float luma = dot(color, vec3(.2126, .7152, .0722));
	color = mix(vec3(luma), color, .90) * vec3(1.014, 1.0, .986);
	float steps = mix(48.0, 30.0, city_low_fog);
	float dither = mod(pixel.x + 2.0 * mod(pixel.y, 2.0), 4.0) * .25;
	vec3 bands = floor(color * steps + .5 + (dither - .375) * .63) / steps;
	COLOR = vec4(mix(color, bands, mix(.28, .53, city_low_fog)), 1.0);
}
