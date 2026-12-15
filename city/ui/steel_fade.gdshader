shader_type canvas_item;

uniform float coverage : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float oxide = dot(COLOR.rgb, vec3(.2126, .7152, .0722));
	vec2 pixel = floor(FRAGCOORD.xy / 3.0);
	float grit = fract(52.9829189 * fract(dot(pixel, vec2(.06711056, .00583715))));
	float threshold = clamp(oxide * 1.35 + (grit - .5) * .12, 0.0, 1.0);
	float wear = smoothstep(threshold - .30, threshold + .30, coverage * 1.60 - .30);
	float opacity = mix(coverage, wear, .34 * sin(coverage * 3.14159265));
	COLOR = vec4(COLOR.rgb * .74, opacity);
}
