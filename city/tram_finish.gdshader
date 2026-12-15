shader_type spatial;

uniform sampler2D finish : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 paint : source_color = vec4(1.0);
uniform float weathering = .5;
uniform float metal = 0.0;
uniform float tile_meters = 1.0;
varying vec3 panel_position;
varying vec3 panel_normal;

void vertex() {
	panel_position = VERTEX;
	panel_normal = NORMAL;
}

vec3 sample_finish(vec2 uv, vec2 dx, vec2 dy) {
	float footprint = max(length(dx), length(dy)) * 128.0;
	vec2 blocks = (floor(uv * 128.0) + .5) / 128.0;
	return textureGrad(finish, mix(blocks, uv, smoothstep(.55, 1.4, footprint)), dx, dy).rgb;
}

void fragment() {
	vec3 weight = abs(normalize(panel_normal));
	weight /= weight.x + weight.y + weight.z;
	vec3 coords = panel_position / tile_meters + vec3(.33, .47, .12);
	vec3 dx = dFdx(coords);
	vec3 dy = dFdy(coords);
	vec3 detail;
	// The flat faces of the tram and shelter need only one texture projection.
	if (weight.x > .995) {
		detail = sample_finish(coords.zy, dx.zy, dy.zy);
	} else if (weight.y > .995) {
		detail = sample_finish(coords.xz, dx.xz, dy.xz);
	} else if (weight.z > .995) {
		detail = sample_finish(coords.xy, dx.xy, dy.xy);
	} else {
		detail = sample_finish(coords.zy, dx.zy, dy.zy) * weight.x
			+ sample_finish(coords.xz, dx.xz, dy.xz) * weight.y
			+ sample_finish(coords.xy, dx.xy, dy.xy) * weight.z;
	}
	float wear = dot(detail, vec3(.2126, .7152, .0722));
	vec3 oxidized = paint.rgb * mix(vec3(.47, .37, .28), vec3(1.31, 1.24, 1.12), smoothstep(.04, .52, wear));
	ALBEDO = mix(paint.rgb, oxidized, weathering);
	ROUGHNESS = mix(.45, .92, weathering * (1.0 - wear));
	METALLIC = metal;
}
