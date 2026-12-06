shader_type spatial;

global uniform float city_night;

uniform sampler2D material_tile : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D facade_panel : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D upper_facade_panel : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_tile : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D region_map : filter_nearest, repeat_disable;
uniform sampler2D ground_regions : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D stadium_wall : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D stadium_cover : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_ochre : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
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
uniform vec3 material_color = vec3(1.0);
uniform float material_glow = 0.0;
uniform float window_density = 0.58;
uniform int panel_style = 0;
uniform bool period_facade = false;
uniform int large_style_code = 0;
uniform sampler2D carved_course : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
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
		float worn_turf = coarse_noise(position*.15) * .69 + coarse_noise(position*.72) * .31;
		float goal_wear = (1.0 - smoothstep(1.0, 7.25, abs(p.x-bounds.x)))
			* (1.0 - smoothstep(2.8, 6.5, p.y));
		color *= mix(.87, 1.05, worn_turf);
		color = mix(color, vec3(.37,.30,.20), goal_wear*.42);
		float outline = chalk_line(max(p.x - bounds.x, p.y - bounds.y), aa);
		float halfway = chalk_line(local.x, aa) * step(p.y, bounds.y);
		float center_circle = chalk_line(length(local) - min(9.15, bounds.y * .27), aa);
		float box_depth = min(16.5, bounds.x * .29);
		float box_width = min(20.16, bounds.y * .64);
		float penalty_box = chalk_line(max(abs(p.x - bounds.x + box_depth * .5) - box_depth * .5,
			p.y - box_width), aa) * step(p.x, bounds.x);
		float marking = max(max(outline, halfway), max(center_circle, penalty_box));
		return mix(color, vec3(.70,.67,.55), marking * (.64 + worn_turf*.27));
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

float aperture(vec2 uv, vec2 center, vec2 radius) {
	vec2 edge = radius - abs(uv - center);
	return smoothstep(0.0, .027, min(edge.x, edge.y));
}

vec3 lit_pane(vec2 uv, vec2 cell, float wall, float alpha) {
	float selector = coarse_noise(cell * vec2(9.13, 16.4) + vec2(wall * 1.71, wall * 2.37));
	float chosen = step(.68, selector);
	float pane = aperture(uv, vec2(.50,.51), vec2(.163,.229));
	float muntin = .48 + .52 * smoothstep(.019,.052,abs(uv.x-.5));
	vec3 warmth = mix(vec3(1.00,.38,.10), vec3(.83,.73,.48), clamp((selector-.68)*2.75,0.0,1.0));
	return warmth * chosen * pane * muntin * alpha * smoothstep(.16,.83,city_night) * 1.20;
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
		base = mix(base, textile, detail_strength * .68);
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
	// The Old Town district tint belongs on modeled paving, not the
	// terrain between houses or behind garden walls.
	bool paving_region = zone == 1.0 || zone == 8.0 || zone == 13.0;
	bool unpaved_ground = surface_role == 1 && (zone == 0.0 || paving_region);
	if (surface_role == 1 || surface_role == 5) {
		if (unpaved_ground) {
			float exposed_slope = 1.0 - smoothstep(.56, .88, axes.y);
			base = mix(base, region_texture(7.0, plan, footprint), exposed_slope * .66);
		}
		if (zone > 0.0 && !unpaved_ground) {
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
	float grass_mask = float(surface_role == 1 && (zone == 2.0 || zone == 3.0 || zone == 4.0));
	float grass_grain = coarse_noise(plan * 2.8);
	float grass_patches = coarse_noise(plan * .22 + vec2(21.0, 7.0));
	vec3 grass_colors = mix(vec3(.70,.92,.73), vec3(1.00,1.11,.94), grass_patches);
	base *= mix(vec3(1.0), grass_colors * (.94 + grass_grain * .10), grass_mask);
	if (unpaved_ground) {
		float hillside = smoothstep(51.0, 145.0, world_position.y);
		float vegetation = coarse_noise(plan * .037) * .72 + coarse_noise(plan * .21) * .28;
		float meadow = smoothstep(.22, .70, vegetation);
		float sheltered = smoothstep(.39, .84, axes.y);
		float outcrop = (1.0 - smoothstep(.57, .86, axes.y)) *
			smoothstep(.48, .78, coarse_noise(plan * .083));
		vec3 turf = region_texture(9.0, plan, footprint) * vec3(.89,1.06,.97);
		base = mix(base, turf, meadow * sheltered * mix(.24, .82, hillside));
		base = mix(base, region_texture(7.0, plan, footprint), hillside * outcrop * .53);
	}
	float stain = coarse_noise(world_position.xz*.12 + world_position.y * .14);
	if (period_facade) {
		float grade = max(UV.y, 0.0);
		float row = fract((grade - .14) / .51);
		float mortar = 1.0 - smoothstep(.024, .071, min(row, 1.0 - row));
		float base_course = 1.0 - smoothstep(2.48, 2.72, grade);
		float joint = 1.0 - smoothstep(.022, .059,
			abs(fract(UV.x / 1.17 + floor(grade / .51) * .5) - .5));
		base *= 1.0 - base_course * max(mortar * .26, joint * .12);
		float belt = 1.0 - smoothstep(.045, .16, abs(grade - 3.0));
		base *= 1.0 + .19 * belt;
	}
	if (surface_role == 2) {
		float grade = max(UV.y, 0.0);
		float weathering = coarse_noise(wall_coord * vec2(.62, .23));
		float low_wall = (1.0 - smoothstep(.38, 2.15, grade)) * .16;
		base *= 1.0 - low_wall * (.45 + weathering);
	}
	float downspout = coarse_noise(coords * vec2(3.1,.26));
	base *= material_color * (.94 + .13 * stain);
	vec3 window_light = vec3(0.0);
	float wall_id = floor(dot(plan, normalize(world_normal.xz + vec2(.00001))) * .53 + .5);
	int building_style = large_style_code;
	if (panel_style != 0 && !stadium && building_style == 0) {
		float story_height = panel_style == 3 ? 3.8 : (panel_style == 4 ? 2.72 : 3.05);
		vec2 unit = vec2(UV.x / 3.5, UV.y / story_height);
		vec2 window_uv = fract(unit);
		window_uv.x = (window_uv.x - .5) * 1.20 + .5;
		vec4 trim = texture(facade_panel, window_uv);
		if (panel_style == 4 && UV.y > story_height) {
			trim = texture(upper_facade_panel, window_uv);
			float per_bay = coarse_noise(vec2(floor(unit.x) + floor(plan.x * .11), floor(plan.y * .09)));
			trim.a *= mix(.24, .89, step(.38, per_bay));
		}
		float shadows = 1.0 - smoothstep(.08,.70,UV.y);
		vec3 weather = mix(vec3(1.08,.97,.90),vec3(.88,1.04,1.10),coarse_noise(world_position.xz*.042));
		base *= (.91 + downspout * .16) * (1.0 - shadows*.17) * weather;
		float row = floor(unit.y);
		float bay = floor(unit.x);
		float bay_pattern = coarse_noise(vec2(bay, row * 13.0 + float(panel_style) * 61.0));
		float density = window_density - (row < 0.5 && panel_style == 1 ? .21 : 0.0);
		float in_frame = step(0.0, window_uv.x) * step(window_uv.x, 1.0);
		float present = period_facade ? step(.08, bay_pattern) : step(1.0 - density, bay_pattern);
		float visual_weight = present * step(0.0, UV.y) * in_frame * .90;
		base = mix(base, trim.rgb, trim.a * visual_weight);
		window_light = lit_pane(window_uv, vec2(bay, row), wall_id, trim.a * visual_weight);
		if (panel_style == 2) {
			float band = smoothstep(.075,.11,fract(unit.y)) * (1.0-smoothstep(.12,.145,fract(unit.y)));
			base *= 1.0 + band*.12;
		}
	}
	if (!stadium && building_style > 0) {
		float level = max(UV.y, 0.0);
		float pace = building_style == 1 ? 3.45 : (building_style == 3 ? 3.12 : 3.84);
		vec2 bay_uv = vec2(UV.x / 3.5, level / pace);
		float bay = floor(bay_uv.x);
		float story = floor(bay_uv.y);
		vec2 pos = fract(bay_uv);
		vec3 tints[4] = vec3[4](vec3(1.15,1.09,.94),vec3(.91,1.02,1.10),
			vec3(1.07,1.00,.89),vec3(1.17,.91,.86));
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
		} else if ((story > .0 || divider > 1.0) && coarse_noise(vec2(bay, story * 11.0)) > .43) {
			base = mix(base, window.rgb, window.a * .75);
			window_light = lit_pane(pos, vec2(bay, story), wall_id, window.a * .83);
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
	if (period_facade) {
		float brightness = dot(base, vec3(.2126, .7152, .0722));
		vec3 cool_stone = brightness * mix(vec3(.91,.94,.98), vec3(.90,.98,1.08), stain);
		base = mix(base, cool_stone, .79) * .78;
	}
	// Place string courses between the baked window rows on upper storeys.
	if (surface_role == 2 && !stadium && (panel_style > 0 || building_style > 0) && UV.y > 11.0) {
		float storey = panel_style == 3 ? 3.8 : (panel_style == 4 ? 2.72 : 3.05);
		if (building_style > 0) {
			storey = building_style == 1 ? 3.45 : (building_style == 3 ? 3.12 : 3.84);
		}
		float level = UV.y / storey;
		float wall_plane = dot(plan, normalize(world_normal.xz + vec2(.00001)));
		float design = coarse_noise(vec2(floor(wall_plane * .11 + .5), 23.0));
		float tiers = design < .45 ? 3.0 : 4.0;
		float upper = smoothstep(11.0, 15.0, UV.y);
		float line = fract((level - .13) / tiers + .5) - .5;
		float aa = max(fwidth(level) / tiers, .002);
		float molding = 1.0 - smoothstep(.015, .015 + aa, abs(line));
		float shadow = 1.0 - smoothstep(.014, .014 + aa, abs(line - .031));
		float tier = mod(floor(level / tiers), 3.0);
		float pilaster = 1.0 - smoothstep(.058,.076,abs(fract(UV.x / 3.5)-.11));
		vec3 tier_tint = tier < 1.0 ? vec3(.90,.94,.98) : (tier < 2.0 ? vec3(1.08,1.06,1.00) : vec3(.97,1.00,1.04));
		base *= mix(vec3(1.0), tier_tint * (1.0 + .23*molding - .20*shadow + pilaster*.13*design), upper);
	}
	ALBEDO = base;
	EMISSION = base * material_glow + window_light;
	ROUGHNESS = roughness;
}
