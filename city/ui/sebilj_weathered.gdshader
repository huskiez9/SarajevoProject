shader_type spatial;

uniform sampler2D steel : source_color, filter_nearest, repeat_enable;
uniform vec4 finish : source_color = vec4(1.0);
uniform float metallic = 0.0;
varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 weights = pow(abs(normalize(local_normal)), vec3(4.0));
	weights /= weights.x + weights.y + weights.z;
	vec3 coords = local_position * 0.66 + vec3(0.14, 0.37, 0.71);
	vec3 corrosion = texture(steel, coords.zy).rgb * weights.x
		+ texture(steel, coords.xz).rgb * weights.y
		+ texture(steel, coords.xy).rgb * weights.z;
	float oxidation = smoothstep(0.009, 0.095, corrosion.r);
	ALBEDO = finish.rgb * mix(vec3(0.72, 0.68, 0.64), vec3(1.14, 0.83, 0.64), oxidation);
	METALLIC = metallic;
	ROUGHNESS = mix(0.63, 0.99, oxidation);
}
