shader_type spatial;

uniform sampler2D material_tile : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D facade_panel : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D upper_facade_panel : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D detail_tile : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D region_map : filter_nearest, repeat_disable;
uniform sampler2D ground_regions : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D stadium_wall : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D stadium_cover : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D timber_ochre : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D house_colors : filter_nearest, repeat_disable;
uniform bool use_house_colors = false;
uniform int surface_role = 0;
uniform float detail_scale = 1.0;
uniform float detail_strength = 0.0;
uniform int field_count = 0;
uniform vec4 field_boxes[20];
uniform vec4 field_axes[20];
uniform float tile_size = 2.0;
uniform int projection = 0;
uniform int panel_style = 0;
uniform bool large_variation = false;
uniform int large_style_code = 0;
uniform sampler2D large_style_map : filter_nearest, repeat_disable;
uniform sampler2D carved_course : source_color, filter_nearest_mipmap, repeat_enable;
uniform float roughness = 0.86;

varying vec3 world_position;
varying vec3 world_normal;

float coarse_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec2 u = vec2(113.5, 71.7);
	vec4 rnd = fract(sin(vec4(dot(cell,u),dot(cell+vec2(1,0),u),
		dot(cell+vec2(0,1),u),dot(cell+vec2(1),u))) * 23758.5);
	return mix(mix(rnd.x,rnd.y,blend.x),mix(rnd.z,rnd.w,blend.x),blend.y);
}

vec3 region_texture(float zone, vec2 position, float filter_width) {
	vec2 atlas_tile = vec2(mod(zone, 4.0), floor(zone / 4.0));
	float scale = zone == 1.0 ? 2.9 : (zone == 11.0 ? 2.1 : (zone == 5.0 ? 5.6 : 4.4));
	vec2 atlas_uv = atlas_tile * .25 + (vec2(16.0) + fract(position / scale) * 224.0) / 1024.0;
	float mip = clamp(log2(max(1.0, filter_width * 224.0 / scale)), 0.0, 4.0);
	return textureLod(ground_regions, atlas_uv, mip).rgb;
}

float chalk_line(float distance_to_line, float aa) {
	return 1.0 - smoothstep(.05, .05 + aa, abs(distance_to_line));
}

vec3 field_detail(vec3 color, vec2 position, float aa) {
	for (int i = 0; i < field_count; i++) {
		vec4 field = field_boxes[i];
		vec2 delta = position - field.xy;
		if (dot(delta, delta) > dot(field.zw, field.zw) + 230.0) {
			continue;
		}
		vec2 axis = field_axes[i].xy;
		vec2 local = vec2(dot(delta, axis), dot(delta, vec2(-axis.y, axis.x)));
		vec2 p = abs(local);
		vec2 bounds = max(field.zw - vec2(1.2), vec2(1.0));
		if (p.x > field.z || p.y > field.w) {
			continue;
		}
		float dark_band = step(.5, fract((local.x + field.z) / 12.0));
		color *= mix(.93, 1.07, dark_band);
		float outline = chalk_line(max(p.x - bounds.x, p.y - bounds.y), aa);
		float halfway = chalk_line(local.x, aa) * step(p.y, bounds.y);
		float center_circle = chalk_line(length(local) - min(9.15, bounds.y * .27), aa);
		float box_depth = min(16.5, bounds.x * .29);
		float box_width = min(20.16, bounds.y * .64);
		float penalty_box = chalk_line(max(abs(p.x - bounds.x + box_depth * .5) - box_depth * .5,
			p.y - box_width), aa) * step(p.x, bounds.x);
		float marking = max(max(outline, halfway), max(center_circle, penalty_box));
		return mix(color, vec3(.72,.70,.59), marking * .88);
	}
	return color;
}

vec3 aligned_texture(sampler2D image, vec3 position, vec3 axes, float scale) {
	vec3 weight = pow(axes, vec3(7.0));
	weight /= max(.001, weight.x + weight.y + weight.z);
	return texture(image, position.zy / scale).rgb * weight.x
		+ texture(image, position.xz / scale).rgb * weight.y
		+ texture(image, position.xy / scale).rgb * weight.z;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 axes = abs(normalize(world_normal));
	vec2 plan = world_position.xz;
	vec2 wall_coord = vec2(axes.x > axes.z ? world_position.z : world_position.x, world_position.y);
	vec2 coords = plan;
	if (projection == 1) {
		coords = UV;
		if (abs(dFdx(UV.x))+abs(dFdy(UV.x))+abs(dFdx(UV.y))+abs(dFdy(UV.y)) < .00001) {
			coords = axes.y > .72 ? plan : wall_coord;
		}
	} else if (projection == 3) {
		coords = UV;
	} else if (projection == 2) {
		coords = axes.y > .72 ? plan : wall_coord;
	}
	bool project_world = projection == 1 || projection == 2;
	vec3 base = project_world ? aligned_texture(material_tile, world_position, axes, tile_size)
		: texture(material_tile, coords / tile_size).rgb;
	if (detail_strength > 0.0) {
		vec3 textile = project_world ? aligned_texture(detail_tile, world_position, axes, detail_scale)
			: texture(detail_tile, coords / detail_scale).rgb;
		base = mix(base, textile, detail_strength);
	}
	if (use_house_colors) {
		vec2 plot_uv = (plan + vec2(8192.0, 6144.0)) / 12288.0;
		vec3 plot_paint = texture(house_colors, plot_uv).rgb;
		if (any(lessThan(plot_uv, vec2(0.0))) || any(greaterThan(plot_uv, vec2(1.0)))) {
			float district_paint = floor(coarse_noise(floor(plan / 14.0)) * 5.0);
			plot_paint = mix(vec3(1.0,.76,.64),vec3(.62,.78,.91),district_paint / 5.0);
		}
		if (min(plot_paint.r, min(plot_paint.g, plot_paint.b)) < .97) {
			float brightness = dot(base, vec3(.2126, .7152, .0722));
			vec3 painted = brightness * plot_paint * plot_paint * 1.52;
			base = mix(base, painted, .77);
		}
	}
	vec3 district = vec3(0.0);
	if (surface_role != 0) {
		vec2 region_uv = (plan + vec2(15360.0, 9216.0)) / vec2(24576.0, 18432.0);
		district = texture(region_map, region_uv).rgb;
	}
	float zone = round(district.r * 255.0 / 16.0);
	bool stadium = district.g > .60;
	float footprint = max(length(dFdx(plan)), length(dFdy(plan)));
	if (surface_role == 1 || surface_role == 5) {
		if (zone == 0.0 && axes.y < .78 && surface_role == 1) {
			zone = 7.0;
		}
		if (zone > 0.0) {
			vec3 terrain = region_texture(zone, plan, footprint);
			float mixing = surface_role == 1 ? .90 : .54;
			if (zone == 11.0) {
				terrain = field_detail(terrain, plan, max(.12, min(footprint, .78)));
				mixing = 1.0;
			}
			base = mix(base, terrain, mixing);
		}
	} else if (surface_role == 4 && zone == 1.0) {
		base = mix(base, region_texture(zone, plan, footprint), .74);
	}
	if (surface_role == 2 && district.b > .55 && !stadium) {
		float plaster = coarse_noise(plan * .057);
		vec3 ochre = texture(timber_ochre, coords / 2.8).rgb;
		base = mix(base, ochre, smoothstep(.45, .71, plaster) * .25);
	}
	float stain = coarse_noise(world_position.xz*.12 + world_position.y * .14);
	float downspout = coarse_noise(coords * vec2(3.1,.26));
	base *= .88 + .25 * stain;
	int building_style = large_style_code;
	if (large_variation && building_style == 0) {
		vec2 inward = plan - world_normal.xz * 2.1;
		vec2 region_uv = (inward + vec2(15360.0, 9216.0)) / vec2(24576.0, 18432.0);
		building_style = int(round(texture(large_style_map, region_uv).r * 255.0 / 32.0));
	}
	if (panel_style != 0 && !stadium && building_style == 0) {
		float story_height = panel_style == 3 ? 3.8 : (panel_style == 4 ? 2.72 : 3.05);
		vec2 unit = vec2(UV.x/2.50, UV.y/story_height);
		vec4 trim = texture(facade_panel, fract(unit));
		if (panel_style == 4 && UV.y > story_height) {
			trim = texture(upper_facade_panel, fract(unit));
			float per_bay = coarse_noise(vec2(floor(unit.x) + floor(plan.x * .11), floor(plan.y * .09)));
			trim.a *= mix(.24, .89, step(.38, per_bay));
		}
		float shadows = 1.0 - smoothstep(.08,.70,UV.y);
		vec3 weather = mix(vec3(1.08,.97,.90),vec3(.88,1.04,1.10),coarse_noise(world_position.xz*.042));
		base *= (.91 + downspout * .16) * (1.0 - shadows*.17) * weather;
		float row = floor(unit.y);
		float bay = floor(unit.x);
		float gaps = coarse_noise(vec2(bay + floor(plan.x * .04), row + floor(plan.y * .05)));
		float visual_weight = panel_style == 4 ? .82 : .89;
		if (row >= 1.0) {
			visual_weight *= mix(.36, 1.0, step(.31, gaps));
		}
		if (row == 0.0 && panel_style == 1 && gaps < .37) {
			visual_weight *= .26;
		}
		base = mix(base, trim.rgb, trim.a * visual_weight);
		if (panel_style == 2) {
			float band = smoothstep(.075,.11,fract(unit.y)) * (1.0-smoothstep(.12,.145,fract(unit.y)));
			base *= 1.0 + band*.12;
		}
	}
	if (!stadium && building_style > 0) {
		float level = max(UV.y, 0.0);
		float pace = building_style == 1 ? 3.45 : (building_style == 3 ? 3.12 : 3.84);
		vec2 bay_uv = vec2(UV.x / 3.18, level / pace);
		float bay = floor(bay_uv.x);
		float story = floor(bay_uv.y);
		vec2 pos = fract(bay_uv);
		vec3 tints[4] = vec3[4](vec3(1.15,1.09,.94),vec3(.91,1.02,1.10),
			vec3(1.19,.99,.72),vec3(1.17,.91,.86));
		base *= tints[clamp(building_style-1, 0, 3)];
		float plinth = 1.0 - smoothstep(.75, .88, level);
		base *= 1.0 - .34 * plinth;
		float divider = mod(bay + float(building_style), 4.0);
		float bay_panel = step(.19, pos.x) * (1.0 - step(.81, pos.x));
		float mural_zone = step(.26, pos.y) * (1.0 - step(.77, pos.y));
		vec4 window = texture(facade_panel, pos);
		if (divider < 1.0 && story > .0) {
			vec3 stone = texture(carved_course, pos * vec2(1.0,.5)).rgb;
			base = mix(base, stone, bay_panel * mural_zone * (building_style == 3 ? .49 : .24));
		} else if (story > .0 || divider > 1.0) {
			base = mix(base, window.rgb, window.a * .75);
		}
		float course = 1.0 - smoothstep(.055, .13, abs(pos.y - .09));
		float major_course = 1.0 - smoothstep(.09, .23, abs(level - 3.47));
		vec3 carve = texture(carved_course, vec2(UV.x / 2.9, fract(level * .54))).rgb;
		base = mix(base, carve, course * .30 + major_course * .57);
	}

	if (stadium && (surface_role == 2 || surface_role == 3)) {
		vec3 terrace = texture(stadium_wall, (axes.y > .75 ? plan : wall_coord) / 4.1).rgb;
		vec3 cladding = texture(stadium_cover, plan / 4.6).rgb;
		float shadow_course = .83 + .17 * smoothstep(.04, .28, fract(world_position.y / 1.32));
		base = surface_role == 3 ? mix(terrace, cladding, .62) : terrace * shadow_course;
	}
	ALBEDO = base;
	ROUGHNESS = roughness;
}
