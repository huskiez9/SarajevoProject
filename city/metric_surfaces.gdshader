shader_type spatial;

global uniform float city_night;
global uniform float city_low_fog;

uniform sampler2D material_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D region_map : filter_nearest, repeat_disable;
uniform sampler2D ground_regions : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D stadium_wall : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stadium_cover : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_ochre : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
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
uniform int panel_style = 0;
uniform bool period_facade = false;
uniform int large_style_code = 0;
uniform float roughness = 0.86;
uniform float relief_strength = 0.0;
uniform int civic_wall = 0;
uniform bool civic_glazing = false;
uniform bool hall_masonry = false;
uniform sampler2D photo_surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float photo_strength = 0.0;
uniform int finish_profile = 0;
uniform float photo_scale = 2.0;
uniform float street_damp = 0.0;
uniform bool shutter = false;
uniform sampler2D historic_surfaces : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D facade_plots : filter_nearest, repeat_disable;
uniform sampler2D lamp_spill : filter_linear, repeat_disable;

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

float district_falloff(vec2 point, vec2 center, float inner, float outer) {
	vec2 offset = point - center;
	return 1.0 - smoothstep(inner * inner, outer * outer, dot(offset, offset));
}

vec3 district_patina(vec2 location) {
	float bazaar = district_falloff(location, vec2(151.0, -203.0), 85.0, 580.0);
	float civic = district_falloff(location, vec2(-1721.0, 176.0), 110.0, 840.0);
	float west = district_falloff(location, vec2(-5124.0, 850.0), 170.0, 990.0);
	float outer = district_falloff(location, vec2(-9780.0, 2734.0), 180.0, 850.0);
	return vec3(1.0) + bazaar * vec3(.10, .025, -.08) + civic * vec3(.045, .031, .017)
		+ west * vec3(-.061, -.01, .057) + outer * vec3(-.036, .034, -.033);
}

vec3 region_texture(float zone, vec2 position, float filter_width) {
	vec2 atlas_tile = vec2(mod(zone, 4.0), floor(zone / 4.0));
	float scale = zone == 1.0 ? 2.9 : (zone == 11.0 ? 2.1 : (zone == 5.0 ? 5.6 : 4.4));
	vec2 atlas_uv = atlas_tile * .25 + (vec2(16.0) + fract(position / scale) * 224.0) / 1024.0;
	float footprint = filter_width * 224.0 / scale;
	vec2 snapped = (floor(atlas_uv * 512.0) + .5) / 512.0;
	atlas_uv = mix(snapped, atlas_uv, smoothstep(.65, 2.0, footprint));
	float mip = clamp(log2(max(1.0, footprint)), 0.0, 4.0);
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

vec3 aged_texels(sampler2D image, vec2 uv, float density) {
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float footprint = max(length(dx), length(dy)) * density;
	vec2 blocks = (floor(uv * density) + .5) / density;
	return textureGrad(image, mix(blocks, uv, smoothstep(.49, 1.4, footprint)), dx, dy).rgb;
}

vec3 aligned_texture(sampler2D image, vec3 position, vec3 axes, float scale) {
	vec3 weight = pow(axes, vec3(7.0));
	weight /= max(.001, weight.x + weight.y + weight.z);
	return aged_texels(image, position.zy / scale, 128.0) * weight.x
		+ aged_texels(image, position.xz / scale, 128.0) * weight.y
		+ aged_texels(image, position.xy / scale, 128.0) * weight.z;
}

vec3 wear_finish(vec3 base, vec2 p, float footprint, int finish) {
	float close_detail = 1.0 - smoothstep(.020,.12,footprint);
	float medium_detail = 1.0 - smoothstep(.085,.40,footprint);
	float variation = coarse_noise(p*.48+vec2(13.4,5.28));
	if (finish == 1) {
		// Overlapping limewash passes rather than distinct blocks or repeated stains.
		float drag = coarse_noise(p * vec2(1.7,6.1) + vec2(19.6,26.9));
		float dust = coarse_noise(p * 18.0 + vec2(9.1,11.5));
		vec3 glaze = mix(vec3(.87,.96,1.03),vec3(1.07,1.04,.98),variation);
		return base * glaze * (.97 + (drag-.5)*.21*medium_detail + (dust-.5)*.10*close_detail);
	}
	if (finish == 2) {
		// Pale highlights and cool iron-mineral patches on exposed stone.
		float chips = coarse_noise(p * 6.4 + vec2(3.2,21.0));
		float weather = smoothstep(.28,.70,variation);
		vec3 mineral = mix(vec3(.91,.97,1.07),vec3(1.07,1.06,1.00),weather);
		return base * mineral * (.94 + (chips-.5)*.21*medium_detail);
	}
	if (finish == 3) {
		// Along-fibre wear on dark shop timber, without painting over board seams.
		float fibres = coarse_noise(p * vec2(19.0,2.1) + vec2(17.0,6.8));
		return base * (.89 + variation*.23 + (fibres-.5)*.19*close_detail);
	}
	// Minute quartz flecks and broad footfall wear keep setts readable at street height.
	float aggregate = coarse_noise(p * 21.0 + vec2(22.8,8.1));
	float surface = .92 + variation*.20 + (aggregate-.5)*.18*close_detail;
	return base * surface;
}

float paint_strokes(vec2 p, float scale, float footprint) {
	vec2 brush = vec2(p.x + p.y*.32, p.y - p.x*.16) * scale;
	float irregularity = coarse_noise(brush*.55 + vec2(24.1,8.9));
	float broad = coarse_noise(brush * vec2(1.2,5.4) + irregularity*.54);
	float bristle = coarse_noise(brush * vec2(4.2,18.1));
	float fade = 1.0-smoothstep(.024,.16,footprint * scale);
	return (broad-.5)*fade*.78 + (bristle-.5)*fade*.22;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float aperture(vec2 uv, vec2 center, vec2 radius) {
	vec2 edge = radius - abs(uv - center);
	return smoothstep(0.0, .027, min(edge.x, edge.y));
}

vec3 historic_finish(float cell, vec2 p, float world_scale) {
	vec2 tile = vec2(mod(cell,3.0),floor(cell/3.0));
	vec2 mapped = (tile*512.0+16.0+fract(p/world_scale)*480.0)/vec2(1536.0,1024.0);
	float footprint = max(length(dFdx(p)),length(dFdy(p)));
	float mip = clamp(log2(max(1.0,footprint*480.0/world_scale)),0.0,4.0);
	return textureLod(historic_surfaces,mapped,mip).rgb;
}

float plaza_patch(vec2 p, vec2 center, vec2 extent, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	vec2 local = mat2(vec2(c,s),vec2(-s,c)) * (p-center);
	return 1.0-smoothstep(.83,1.0,length(local/extent));
}

float plot_seed(vec2 plan, float wall_id) {
	vec2 inward = -normalize(world_normal.xz + vec2(.00001));
	vec2 ratio = vec2(10240.0,7680.0);
	vec2 uv = (plan + inward * 1.75 + vec2(8000.0,3000.0)) / ratio;
	float value = texture(facade_plots, uv).r;
	if (value < .001) {
		value = texture(facade_plots,uv + inward * 1.15 / ratio).r;
	}
	if (value < .001 || any(lessThan(uv,vec2(0.0))) || any(greaterThan(uv,vec2(1.0)))) {
		value = coarse_noise(vec2(wall_id + 43.0,float(panel_style) * 21.0));
	}
	return value;
}

float facade_opening(vec2 p, vec2 radius, bool arched, float aa) {
	float edge = min(radius.x - abs(p.x),radius.y - abs(p.y));
	if (arched) {
		float spring = radius.y - radius.x * .57;
		vec2 cap = vec2(p.x, max(0.0,p.y-spring)/.57);
		edge = min(edge,radius.x - length(cap));
	}
	return smoothstep(-aa,aa,edge);
}

vec3 facade_window(vec3 wall, vec2 cell, vec2 sample_pos, int design, float seed,
		float coverage, bool ground, float aa, out vec3 warmth) {
	vec2 p = sample_pos - .5;
	bool arched = design == 2 || (design == 0 && ground);
	bool shuttered = design == 1 && !ground;
	bool ribbon = design == 3 && !ground;
	bool shop = design == 4 && ground;
	vec2 size = ribbon ? vec2(.297,.173) : (shop ? vec2(.316,.220) : vec2(.196,.258));
	p.y -= ground ? .025 : .034;
	float trim = facade_opening(p,size + vec2(.055,.046),arched,aa);
	float gap = facade_opening(p,size + vec2(.018,.020),arched,aa);
	float pane = facade_opening(p,size - vec2(.012,.017),arched,aa);
	vec3 frame = mix(wall * vec3(1.29,1.24,1.14),vec3(.51,.47,.39),.34);
	if (ribbon || shop) {
		frame = mix(frame,vec3(.20,.25,.26),.51);
	}
	float selected = step(.70,coarse_noise(cell * vec2(11.92,7.31)+seed*251.0));
	float mullion = 1.0-smoothstep(.012,.012+aa,abs(p.x));
	float transom = 1.0-smoothstep(.009,.012+aa,abs(p.y-.067));
	float division = max(mullion,transom * float(!ribbon));
	float reflected = smoothstep(-.20,.18,p.y)
		* (.72 + coarse_noise(p*vec2(13.0,6.0)+seed*19.0)*.28);
	vec3 glass = mix(vec3(.040,.061,.068),vec3(.144,.207,.223),reflected);
	vec3 room = mix(vec3(.78,.34,.10),vec3(.91,.58,.24),seed);
	warmth = room * selected * smoothstep(.15,.82,city_night)
		* pane * (1.0-division*.94) * coverage * 1.33;
	vec3 wood = mix(vec3(.176,.108,.069),vec3(.175,.26,.26),seed);
	vec3 inset = mix(glass,wood,division*.92);
	float sill = aperture(sample_pos,vec2(.50,.5-size.y-.043),vec2(size.x+.08,.020));
	vec3 finish = mix(wall,frame,trim*.89);
	finish = mix(finish,frame*.30,gap);
	finish = mix(finish,inset,pane);
	finish = mix(finish,frame * 1.26,sill);
	if (shuttered) {
		float shutter_mask = facade_opening(vec2(abs(p.x)-.297,p.y),vec2(.071,.255),false,aa);
		float slats = 1.0 - smoothstep(.0,.15,min(fract(p.y*26.0),1.0-fract(p.y*26.0)));
		finish = mix(finish,wood * (.96-slats*.24), shutter_mask*.96);
	}
	return mix(wall,finish,coverage);
}

vec3 facade_mural(vec3 base, vec2 p, float variation) {
	float silhouette = .38 + sin(p.x*8.4+variation*6.28)*.12 + sin(p.x*17.0)*.039;
	float hills = smoothstep(silhouette-.017,silhouette+.017,p.y);
	float skyline = smoothstep(.25,.78,p.y);
	vec3 paint = mix(vec3(.39,.45,.37),vec3(.71,.62,.44),skyline);
	paint = mix(paint,mix(vec3(.16,.31,.32),vec3(.39,.42,.24),variation),1.0-hills);
	float sun = 1.0 - smoothstep(.079,.088,length((p-vec2(.72,.69))*vec2(1.43,1.0)));
	paint = mix(paint,vec3(.77,.42,.24),sun*.90);
	vec2 bounds = min(p,1.0-p);
	float border = smoothstep(.012,.037,min(bounds.x,bounds.y));
	float chips = smoothstep(.105,.36,coarse_noise(p*vec2(48.0,34.0)));
	return mix(base,paint,border * chips * .76);
}

// Convert a height field into a view-space perturbation without mesh tangents.
vec3 relief_normal(vec3 normal, vec3 position, float relief) {
	vec3 dx = dFdx(position);
	vec3 dy = dFdy(position);
	vec3 rx = cross(dy, normal);
	vec3 ry = cross(normal, dx);
	float area = dot(dx, rx);
	vec3 slope = (dFdx(relief) * rx + dFdy(relief) * ry) * sign(area);
	return normalize(normal - slope / max(abs(area), 0.0000001));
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
		: aged_texels(material_tile, coords / tile_size, 192.0);
	if (detail_strength > 0.0) {
		vec3 textile = project_world ? aligned_texture(detail_tile, world_position, axes, detail_scale)
			: aged_texels(detail_tile, coords / detail_scale, 128.0);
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
	float photo_grain = 1.0;
	if (photo_strength > 0.0) {
		vec3 photo = aligned_texture(photo_surface, world_position, axes, photo_scale);
		vec2 finish_coord = axes.y > .65 ? plan : wall_coord;
		if (finish_profile == 1 || finish_profile == 3) {
			// Vary the phase of the fine albedo without moving modeled joints or windows.
			float drift = smoothstep(.20,.80,coarse_noise(finish_coord*.38+vec2(8.6,4.1)));
			vec3 alternate = aligned_texture(photo_surface, world_position + photo_scale*vec3(.43,.31,.57), axes, photo_scale);
			photo = mix(photo,alternate,drift*.68);
		}
		float value = dot(photo, vec3(.2126, .7152, .0722));
		float original_value = max(.055, dot(base, vec3(.2126, .7152, .0722)));
		photo_grain = mix(1.0, clamp(value / max(.24, original_value), .55, 1.55), photo_strength);
		vec3 color_detail = clamp(photo / max(.08, value), vec3(.72), vec3(1.25));
		base *= mix(vec3(1.0), color_detail, photo_strength * .50) * mix(1.0,photo_grain,.87);
	}
	if (axes.y > .72 && (surface_role == 1 || surface_role == 4 || surface_role == 5)) {
		float old_town = max(
			plaza_patch(plan,vec2(147.0,-171.5),vec2(17.4,23.2),.19),
			plaza_patch(plan,vec2(-37.8,-133.3),vec2(14.0,9.4),-.28));
		float cathedral = plaza_patch(plan,vec2(-324.0,-120.3),vec2(10.2,10.3),.20);
		float hall = plaza_patch(plan,vec2(321.0,-67.1),vec2(28.5,5.9),.27);
		float academy = plaza_patch(plan,vec2(-949.1,201.1),vec2(16.0,5.3),.04);
		float plaza = max(max(cathedral,hall),academy);
		if (old_town > .001 || plaza > .001) {
			vec3 cut_setts = historic_finish(5.0,plan,1.32) * vec3(.77,.75,.69);
			vec3 limestone = historic_finish(5.0,plan*mat2(vec2(.958,.287),vec2(-.287,.958)),2.61);
			base = mix(base,cut_setts,old_town * .84);
			base = mix(base,limestone,plaza*.85);
		}
	}
	if (finish_profile != 0) {
		vec2 finish_coord = axes.y > .65 ? plan : wall_coord;
		float finish_span = max(length(dFdx(finish_coord)), length(dFdy(finish_coord)));
		base = wear_finish(base,finish_coord,finish_span,finish_profile);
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
	if (!stadium && (panel_style > 0 || building_style > 0) && axes.y < .7) {
		float pace = panel_style == 3 ? 3.8 : (panel_style == 4 ? 2.72 : 3.05);
		if (building_style > 0) {
			pace = building_style == 1 ? 3.45 : (building_style == 3 ? 3.12 : 3.84);
		}
		vec2 unit = vec2(UV.x / 3.5, max(UV.y,0.0) / pace);
		vec2 cell = floor(unit);
		vec2 pos = fract(unit);
		vec2 pixel_span = fwidth(unit);
		float edge_aa = clamp(max(pixel_span.x,pixel_span.y)*.68,.003,.047);
		float variant = plot_seed(plan,wall_id);
		int design = min(4,int(floor(variant*5.0)));
		bool ground = cell.y < .5;
		float finish_choice = floor(fract(variant * 13.71 + .23)*6.0);
		if (finish_choice < 5.0) {
			vec2 wall_sample = wall_coord + vec2(variant*8.71,variant*2.33);
			float facade_scale = mix(1.87,3.25,fract(variant*47.1));
			vec3 plaster = historic_finish(finish_choice,wall_sample,facade_scale);
			float damp_patch = 1.0-smoothstep(.12,1.33,max(UV.y,0.0));
			vec3 footing = historic_finish(3.0,wall_sample,1.93);
			base = mix(base,plaster,period_facade ? .23 : .49);
			base = mix(base,footing,damp_patch*(design == 3 ? .70 : .31));
		}
		float bay_group = mod(cell.x + floor(variant*23.0),5.0);
		float wall_theme = coarse_noise(vec2(wall_id,cell.x*.11 + variant*19.0));
		vec3 lower_paint = mix(vec3(.66,.72,.71),vec3(.90,.77,.60),variant);
		if (design == 1 || design == 4) {
			lower_paint = mix(vec3(.57,.79,.76),vec3(.87,.64,.48),variant);
		}
		float ground_change = 1.0-smoothstep(pace-.18,pace+.10,max(UV.y,0.0));
		base *= mix(vec3(1.0),lower_paint,ground_change*.71);
		float seam = 1.0-smoothstep(.025,.105,abs(UV.y-pace));
		base *= 1.0 + seam*.16;
		base *= .91 + downspout*.14;
		// The same vertical bay is retained on successive floors.
		float coverage = 1.0;
		if (ground) {
			coverage = float((design == 4 && bay_group < 4.0)
				|| (design != 4 && bay_group > 1.0 && bay_group < 4.0));
		} else if (!period_facade && design != 2) {
			coverage = float(bay_group != 0.0 || wall_theme > .55);
		}
		if (!period_facade && variant > .48 && variant < .73 && cell.y < 2.0
				&& bay_group < 2.0 && coarse_noise(vec2(wall_id + floor((cell.x + floor(variant*23.0))/5.0),73.0)) > .66) {
			vec2 mural_pos = vec2((bay_group+pos.x)*.5,(cell.y+pos.y)*.5);
			base = facade_mural(base,(mural_pos-vec2(.03,.11))/vec2(.94,.80),variant);
		} else if (UV.y >= 0.0) {
			base = facade_window(base,cell,pos,design,variant,coverage,ground,edge_aa,window_light);
		}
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
		base = mix(base, cool_stone, .55) * .87;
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
	float surface_rough = roughness;
	float relief = 0.0;
	if (relief_strength > 0.0 || civic_wall != 0) {
		vec2 p = axes.y > .65 ? plan : wall_coord;
		float pixel_span = max(length(dFdx(p)), length(dFdy(p)));
		float grain = coarse_noise(p * 32.0);
		float chips = coarse_noise(p * 8.0 + vec2(14.1, 2.7));
		float patches = coarse_noise(p * 1.08 + vec2(9.3, 16.1));
		float close_detail = 1.0 - smoothstep(.012, .047, pixel_span);
		float mid_detail = 1.0 - smoothstep(.047, .18, pixel_span);
		float mineral = (grain - .5) * close_detail + (chips - .5) * mid_detail;
		float strength = civic_wall != 0 ? 1.0 : relief_strength;
		base *= 1.0 + strength * (mineral * .17 + (patches - .5) * .12);
		relief = strength * ((grain - .5) * .0025 * close_detail + (chips - .5) * .009 * mid_detail);
		surface_rough = clamp(roughness + strength * (patches - .5) * .16, .22, .97);
		if (civic_wall != 0) {
			float height = UV.y;
			float course_height = civic_wall == 1 ? .53 : .64;
			float course = floor((height - .10) / course_height);
			float column = UV.x / 1.41 + mod(course, 2.0) * .5;
			vec2 cell = fract(vec2(column, (height - .10) / course_height));
			vec2 edge = min(cell, 1.0 - cell);
			float seams = 1.0 - smoothstep(.011, .031, min(edge.y, edge.x * 1.65));
			float rustication = 1.0 - smoothstep(civic_wall == 1 ? 5.13 : 1.2,
				civic_wall == 1 ? 5.48 : 1.45, height);
			seams *= rustication * mid_detail;
			vec3 stone = civic_wall == 1 ? vec3(.47,.38,.29) : vec3(.57,.55,.48);
			vec3 upper = civic_wall == 1 ? vec3(.68,.49,.31) : vec3(.72,.69,.61);
			float ashlar = coarse_noise(vec2(floor(column), course) + vec2(78.0, 15.0));
			vec3 pigment = mix(upper, stone * (.93 + ashlar*.14), rustication);
			float runoff = coarse_noise(p * vec2(2.2,.24));
			float ground_damp = (1.0-smoothstep(.10,1.1,height)) * (.14 + runoff*.17);
			base = pigment * (.88 + patches*.12 + mineral*.11 - seams*.24 - ground_damp) * mix(1.0, photo_grain, .38);
			relief -= seams*.012;
		}
		if (hall_masonry) {
			float course = floor(p.y / .29);
			vec2 block = vec2(p.x / .74 + mod(course, 2.0) * .5, p.y / .29);
			vec2 cell = fract(block);
			vec2 edge = min(cell, 1.0 - cell);
			float joints = (1.0 - smoothstep(.012, .043, min(edge.y, edge.x * 1.8))) * mid_detail;
			float block_tone = coarse_noise(floor(block) + vec2(19.0, 6.0));
			// Vijećnica’s painted courses read as plaster, distinct from cut ashlar.
			base *= .98 + block_tone*.045 - joints*.075;
			relief -= joints*.0017;
		}
		NORMAL = relief_normal(NORMAL, VERTEX, relief);
	}
	if (civic_glazing) {
		vec2 pane = UV;
		float aa = max(fwidth(pane.x), fwidth(pane.y));
		float bars = max(1.0-smoothstep(.021,.021+aa,abs(pane.x-.5)),
			1.0-smoothstep(.015,.015+aa,abs(pane.y-.54)));
		vec3 glass = mix(vec3(.065,.093,.107),vec3(.16,.23,.25),
			clamp((1.0-pane.y)*.57 + coarse_noise(pane*vec2(4.0,10.0))*.27,0.0,1.0));
		base = mix(glass, vec3(.19,.104,.053), bars);
		surface_rough = mix(.23,.66,bars);
		SPECULAR = mix(.55,.32,bars);
	}
	float pavement_moisture = 0.0;
	if (street_damp > 0.0 && axes.y > .55) {
		float drainage = coarse_noise(plan * vec2(.65, .42)) * .67
			+ coarse_noise(plan * .086) * .33;
		pavement_moisture = smoothstep(.52 - city_low_fog * .24, .76, drainage) * street_damp;
		base *= 1.0 - pavement_moisture * .32;
		surface_rough = mix(surface_rough, .34, pavement_moisture);
		SPECULAR = mix(.35, .52, pavement_moisture);
	}
	if (shutter && axes.y < .55) {
		float rib = fract(world_position.y / .101);
		float fade = 1.0 - smoothstep(.018, .063, fwidth(world_position.y));
		float lip = smoothstep(.08,.27,rib) * (1.0-smoothstep(.35,.54,rib));
		float groove = 1.0 - smoothstep(.015,.17,min(rib,1.0-rib));
		base *= .74 + fade * (lip*.17 - groove*.23);
	}
	if (photo_strength > .0 || civic_wall != 0) {
		base *= mix(vec3(1.0), district_patina(plan), 1.0 - axes.y * .46);
		vec2 paint_coords = axes.y > .65 ? plan : wall_coord;
		float span = max(length(dFdx(paint_coords)),length(dFdy(paint_coords)));
		float stroke = paint_strokes(paint_coords, axes.y > .65 ? 2.8 : 3.8, span);
		float underpaint = coarse_noise(paint_coords*1.33+vec2(11.0,39.0));
		float weather = coarse_noise(paint_coords*vec2(.73,.20));
		vec3 glaze = mix(vec3(.84,.89,.86),vec3(1.06,1.008,.923), underpaint);
		float grime = smoothstep(.46, .79, weather * .60 + underpaint * .40);
		float damp = city_low_fog * mix(.04, .12, grime);
		float streaks = 0.0;
		if (axes.y < .55 && (finish_profile == 1 || finish_profile == 2 || civic_wall != 0)) {
			float streak_mask = coarse_noise(wall_coord * vec2(3.4, .29));
			float erosion = coarse_noise(wall_coord * vec2(.68, .85) + vec2(31.0, 12.0));
			streaks = smoothstep(.57, .86, streak_mask) * smoothstep(.32, .75, erosion)
				* (1.0 - smoothstep(.14, .49, span));
		}
		base *= (1.0 + stroke * .13 - grime * .22 - damp - streaks * .18) * glaze;
		surface_rough = mix(surface_rough, .58, city_low_fog * grime * .26);
	}
	ALBEDO = base;
	vec3 spill_light = vec3(0.0);
	if (city_night > .12) {
		vec4 spill = texture(lamp_spill, (plan + vec2(15400.0,6400.0)) / vec2(19660.8,11059.2));
		if (spill.r > .009) {
			float light_ground = spill.g / spill.r * 256.0 - 24.0;
			float height_delta = abs(world_position.y-light_ground);
			float lamp_falloff = 1.0-smoothstep(2.4,10.5,height_delta);
			float strength = spill.r * lamp_falloff * smoothstep(.12,.86,city_night);
			vec3 amber = mix(vec3(.96, .53, .26), vec3(.88, .58, .36), city_low_fog);
			float grazing = 1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
			float sheen = pavement_moisture * grazing * grazing;
			spill_light = (base * mix(.32, .68, axes.y) + vec3(.08 * sheen)) * amber * strength;
		}
	}
	EMISSION = base * material_glow + window_light + spill_light;
	ROUGHNESS = surface_rough;
}
