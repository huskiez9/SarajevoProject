shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D sprite : source_color, filter_nearest_mipmap;
uniform float sway = 0.15;
uniform float bend_base = 0.0;
uniform float fade_start = 110.0;
uniform float fade_end = 156.0;
varying float camera_distance;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 to_camera = MAIN_CAM_INV_VIEW_MATRIX[3].xyz - origin;
	camera_distance = length(to_camera);
	vec3 forward = normalize(vec3(to_camera.x + .00001, 0.0, to_camera.z));
	vec3 right = vec3(forward.z, 0.0, -forward.x);
	vec3 up = vec3(0.0, 1.0, 0.0);
	mat4 billboard = mat4(vec4(right * length(MODEL_MATRIX[0].xyz), 0.0),
			vec4(up * length(MODEL_MATRIX[1].xyz), 0.0),
			vec4(forward, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX) * mat3(right, up, forward);
	float wind = sin(TIME * 1.6 + dot(origin.xz, vec2(.11,.074)))
			+ .37 * sin(TIME * 3.7 + origin.z * .18);
	float above_base = clamp((1.0 - UV.y - bend_base) / (1.0 - bend_base), 0.0, 1.0);
	VERTEX.x += wind * sway * pow(above_base, 1.8);
}

void fragment() {
	vec4 leaf = texture(sprite, UV);
	ALBEDO = leaf.rgb * COLOR.rgb;
	ALPHA = leaf.a * (1.0 - smoothstep(fade_start, fade_end, camera_distance));
	ALPHA_SCISSOR_THRESHOLD = .45;
	ROUGHNESS = .95;
}
