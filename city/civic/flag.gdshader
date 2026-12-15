shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D design : source_color, filter_linear_mipmap_anisotropic;
uniform float cloth_width = 2.5;

float wave(vec2 position) {
	float edge = smoothstep(-cloth_width*.5,cloth_width*.5,position.x);
	return (sin(position.x*4.1 - TIME*3.6 + position.y*1.9) * .077
		+ sin(position.x*8.3 - TIME*5.0 - position.y*2.5) * .021) * cloth_width * edge;
}

void vertex() {
	vec2 p = VERTEX.xy;
	float edge = clamp(p.x / cloth_width + .5,0.0,1.0);
	float depth = wave(p);
	float dx = (wave(p + vec2(.009,0.0))-depth)/.009;
	float dy = (wave(p + vec2(0.0,.009))-depth)/.009;
	VERTEX.z += depth;
	VERTEX.y += sin(p.x*2.2 - TIME*3.1) * (.030*cloth_width) * edge;
	NORMAL = normalize(vec3(-dx,-dy,1.0));
}

void fragment() {
	vec2 margin = min(UV,1.0-UV);
	float stitched_edge = 1.0 - smoothstep(.002,.014,min(margin.x,margin.y));
	float weave = sin(UV.x*735.0) * sin(UV.y*362.0);
	float fade = 1.0 - smoothstep(.25,1.20,max(fwidth(UV.x)*735.0,fwidth(UV.y)*362.0));
	vec2 blocks = (floor(UV * vec2(164, 104)) + .5) / vec2(164, 104);
	float footprint = length(fwidth(UV) * vec2(164, 104));
	vec3 ink = textureGrad(design, mix(blocks, UV, smoothstep(.5, 1.35, footprint)), dFdx(UV), dFdy(UV)).rgb;
	float fiber = dot(ink, vec3(.2126, .7152, .0722));
	ALBEDO = mix(ink, fiber * vec3(1.03, 1.0, .93), .13)
		* (1.0 - stitched_edge * .18 + weave * fade * .035);
	ROUGHNESS = .91;
}
