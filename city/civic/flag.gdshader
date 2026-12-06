shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D design : source_color, filter_nearest;
uniform float cloth_width = 2.5;

void vertex() {
	float free_edge = clamp(VERTEX.x / cloth_width + .5, 0.0, 1.0);
	VERTEX.z += sin(VERTEX.x * 4.0 - TIME * 4.5 + VERTEX.y) * (.084 * cloth_width) * free_edge;
	VERTEX.y += sin(VERTEX.x * 2.2 - TIME * 3.4) * (.04 * cloth_width) * free_edge;
}

void fragment() {
	float folds = .91 + .09 * sin(UV.x * 11.0 - TIME * 4.5 + UV.y);
	ALBEDO = texture(design, UV).rgb * folds;
	ROUGHNESS = .88;
}
