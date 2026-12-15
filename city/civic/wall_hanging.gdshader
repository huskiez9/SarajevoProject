shader_type spatial;
render_mode cull_disabled;

uniform sampler2D design : source_color, filter_linear_mipmap;
uniform vec2 hanging_size = vec2(.9, .46);
uniform float motion = .04;
uniform float loose_corner = .0;
uniform float wind_phase = .0;

float lift(vec2 uv, float gust) {
	float free_edge = uv.y * uv.y;
	float loose_end = mix(1.0, smoothstep(.52, 1.0, uv.x), loose_corner);
	float ripple = .75 + .20 * sin(TIME * 2.0 - uv.x * 2.6 - uv.y * 1.4 + wind_phase);
	return free_edge * loose_end * (.002 + motion * gust * ripple);
}

void vertex() {
	float nearby = 1.0 - smoothstep(13.0, 35.0, distance(CAMERA_POSITION_WORLD, NODE_POSITION_WORLD));
	float gust = smoothstep(.30, .94, sin(TIME * .49 + wind_phase)) * nearby;
	float depth = lift(UV, gust);
	VERTEX.z += depth;
	float across = (lift(UV + vec2(.01, .0), gust) - depth) / (.01 * hanging_size.x);
	float down = (lift(UV + vec2(.0, .01), gust) - depth) / (.01 * hanging_size.y);
	NORMAL = normalize(vec3(-across, down, 1.0));
}

void fragment() {
	vec4 ink = texture(design, UV);
	ALBEDO = ink.rgb;
	ALPHA = ink.a;
	ALPHA_SCISSOR_THRESHOLD = .4;
	ROUGHNESS = .94;
}
