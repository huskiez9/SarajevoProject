shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D artwork : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 atlas_grid = vec2(4.0);
uniform int animal = 0; // cat, pigeon, distant bird

float luminance(vec3 rgb) {
	return dot(rgb, vec3(.2126,.7152,.0722));
}

float soft_patch(vec2 point, vec2 center, vec2 radius) {
	return 1.0 - smoothstep(.77, 1.13, length((point-center)/radius));
}

void vertex() {
	vec3 camera_right = INV_VIEW_MATRIX[0].xyz;
	vec3 camera_up = INV_VIEW_MATRIX[1].xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 forward = INV_VIEW_MATRIX[2].xyz;
	if (animal != 2) {
		vec3 to_camera = INV_VIEW_MATRIX[3].xyz - origin;
		forward = normalize(vec3(to_camera.x+.00001,0.0,to_camera.z));
		camera_right = vec3(forward.z,0.0,-forward.x);
		camera_up = vec3(0.0,1.0,0.0);
	} else {
		vec2 roll = normalize(MODEL_MATRIX[0].xy);
		vec3 rolled_right = camera_right*roll.x + camera_up*roll.y;
		camera_up = camera_up*roll.x - camera_right*roll.y;
		camera_right = rolled_right;
	}
	mat4 billboard = mat4(vec4(camera_right*length(MODEL_MATRIX[0].xyz),0.0),
		vec4(camera_up*length(MODEL_MATRIX[1].xyz),0.0),
		vec4(forward,0.0),MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX) * mat3(camera_right,camera_up,forward);
}

void fragment() {
	vec2 cell = floor(UV*atlas_grid);
	vec2 point = fract(UV*atlas_grid);
	vec2 pixels = animal == 0 ? vec2(76,58) : (animal == 1 ? vec2(62,48) : vec2(62,46));
	vec2 local_pixel = point*pixels;
	float footprint = max(length(dFdx(local_pixel)),length(dFdy(local_pixel)));
	vec2 pixel_uv = (cell + (floor(local_pixel)+.5)/pixels)/atlas_grid;
	vec4 original = texture(artwork,UV);
	vec4 pixel = textureGrad(artwork,pixel_uv,dFdx(UV),dFdy(UV));
	vec4 texel = mix(pixel,original,smoothstep(.68,1.48,footprint));
	vec3 paint = texel.rgb;
	float source_tone = luminance(paint);
	if (animal == 0) {
		vec2 soft_uv = (cell + clamp(point,vec2(.045),vec2(.955))) / atlas_grid;
		float soft_tone = luminance(textureLod(artwork,soft_uv,3.0).rgb);
		float fine_fur = source_tone-soft_tone;
		if (cell.y < .5) {
			// Brown mackerel tabby with a sun-warmed back and cooler underside.
			paint *= mix(vec3(1.07,1.00,.88),vec3(.96,1.05,1.13),smoothstep(.51,.82,point.y));
			paint *= .94 + smoothstep(.07,.36,source_tone)*.11;
		} else if (cell.y < 1.5) {
			// Tuxedo: dark solid shoulders with a white throat, bib and feet.
			float bib = soft_patch(point,vec2(.758,.641),vec2(.086,.199));
			float chin = soft_patch(point,vec2(.878,.518),vec2(.090,.065));
			float socks = smoothstep(.884,.949,point.y) * smoothstep(.09,.14,point.x);
			float white = max(max(bib,chin),socks);
			float charcoal = max(.014,soft_tone*.49 + fine_fur*.36);
			paint = mix(charcoal*vec3(.90,.97,1.13),
				(.36 + soft_tone*.94 + fine_fur*.65)*vec3(1.07,1.04,.94),white);
		} else if (cell.y < 2.5) {
			// Russet tabby with concentrated bands and a light muzzle and belly.
			float underside = soft_patch(point,vec2(.558,.747),vec2(.33,.088));
			float muzzle = soft_patch(point,vec2(.889,.497),vec2(.095,.076));
			paint = mix(paint*vec3(1.10,1.03,.85),paint*vec3(1.12,1.36,1.60),max(underside,muzzle)*.66);
		} else {
			// Silver saddle and a pale lower coat. The original brush texture shows through.
			float saddle = soft_patch(point,vec2(.443,.487),vec2(.32,.21));
			float head = soft_patch(point,vec2(.814,.393),vec2(.16,.10));
			float silver = max(.08,soft_tone*.58+fine_fur*.74);
			vec3 pale = (.28 + source_tone*.54)*vec3(.99,1.04,1.09);
			paint = mix(pale,silver*vec3(.87,.96,1.13),max(saddle,head)*.90);
		}
	} else if (animal == 1) {
		// Bring out the two dark wing bars without drawing new lines across flight poses.
		float local_tone = luminance(textureLod(artwork,UV,1.7).rgb);
		paint = max(vec3(0), paint + vec3(clamp(source_tone-local_tone,-.11,.11))*.62);
		paint *= mix(vec3(.88,.97,1.08),vec3(1.05,1.04,1.00),smoothstep(.055,.33,source_tone));
		vec2 neck_center = vec2(.72,.56);
		if (cell.x < .5) {
			neck_center = vec2(.71,.45);
		} else if (cell.x < 1.5) {
			neck_center = vec2(.75,.65);
		}
		float collar = soft_patch(point,neck_center,vec2(.095,.15));
		float violet = smoothstep(neck_center.y-.02,neck_center.y+.12,point.y);
		paint += mix(vec3(.004,.072,.051),vec3(.064,.020,.065),violet)*collar;
	} else {
		paint = mix(vec3(.028,.040,.059),vec3(.12,.15,.19),smoothstep(.010,.134,source_tone));
	}
	if (animal != 2) {
		float tone = luminance(paint);
		vec3 shadow = mix(vec3(.91, .93, .96), vec3(1.04, 1.008, .95), smoothstep(.045, .58, tone));
		float contrast = smoothstep(.035, .65, tone);
		paint = mix(vec3(tone), paint, .86) * shadow * mix(.92, 1.07, contrast);
	}
	ALPHA = texel.a;
	ALPHA_SCISSOR_THRESHOLD = .5;
	ROUGHNESS = .93;
	SPECULAR = .12;
	ALBEDO = animal == 2 ? vec3(0.0) : paint;
	EMISSION = animal == 2 ? paint : vec3(0.0);
}
