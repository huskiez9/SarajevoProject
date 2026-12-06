shader_type spatial;

uniform vec4 color : source_color = vec4(0.55, 0.51, 0.43, 1.0);
uniform int surface_type = 0;

varying vec3 world_position;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float mottling(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x),
		f.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 plane = world_position.xz;
	if (surface_type == 6) {
		plane = vec2(abs(world_normal.x) > abs(world_normal.z) ? world_position.z : world_position.x,
			world_position.y);
	}
	float weather = mottling(plane * 0.19) - 0.5;
	float grain = mottling(plane * 8.0) - 0.5;
	vec3 base = color.rgb * (1.0 + 0.32 * weather + 0.14 * grain);
	ROUGHNESS = 0.91;
	if (surface_type == 2) {
		float ripple = sin(plane.x * 0.85 + sin(plane.y) * 2.0 + TIME * 0.7);
		base *= 1.0 + ripple * 0.04;
		ROUGHNESS = 0.24;
		SPECULAR = 0.65;
	} else if (surface_type == 4 || surface_type == 6) {
		vec2 repeat_size = surface_type == 4 ? vec2(1.45, 1.15) : vec2(2.7, 3.1);
		vec2 units = plane / repeat_size;
		vec2 cell = fract(units);
		float detail = 1.0 - clamp(max(fwidth(units.x), fwidth(units.y)), 0.0, 1.0);
		if (surface_type == 4) {
			float joint = min(min(cell.x, 1.0-cell.x), min(cell.y, 1.0-cell.y));
			base *= 1.0 - 0.29 * (1.0 - smoothstep(0.0, 0.027, joint)) * detail;
			base *= 0.91 + hash(floor(units)) * 0.17;
		} else {
			float window = step(0.26, cell.x) * step(cell.x, 0.74) *
				step(0.23, cell.y) * step(cell.y, 0.83);
			float glass = step(0.31, cell.x) * step(cell.x, 0.69) *
				step(0.29, cell.y) * step(cell.y, 0.77);
			float sill = step(0.19, cell.y) * step(cell.y, 0.23) *
				step(0.21, cell.x) * step(cell.x, 0.79);
			base = mix(base, base * 0.63, window * detail);
			base = mix(base, vec3(0.032, 0.040, 0.043), glass * detail * 0.92);
			base += base * sill * detail * 0.26;
		}
	}
	ALBEDO = base;
}
