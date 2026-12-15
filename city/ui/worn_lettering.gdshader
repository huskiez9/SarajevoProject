shader_type canvas_item;

uniform sampler2D steel : filter_nearest, repeat_enable;
varying vec2 letter_position;

void vertex() {
	letter_position = VERTEX;
}

void fragment() {
	vec2 chip = floor(letter_position / 1.55);
	float grit = fract(52.9829189 * fract(dot(chip, vec2(.06711056, .00583715))));
	vec3 oxide = texture(steel, chip / 96.0).rgb;
	vec2 patch = floor(letter_position / vec2(5.0, 2.5));
	float scuff = fract(52.9829189 * fract(dot(patch, vec2(.047, .0091))));
	float pits = smoothstep(.83, 1.07, scuff * .77 + grit * .26 + oxide.r * .37);
	float abrasion = .94 + grit * .07;
	COLOR.rgb *= abrasion * mix(vec3(1.0), vec3(.42, .35, .29), pits);
	COLOR.a *= 1.0 - pits * .63;
}
