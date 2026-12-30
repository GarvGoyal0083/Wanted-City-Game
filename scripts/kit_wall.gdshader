shader_type spatial;
// Walls, stone, metal and paint of the 3D building pieces. One material draws them all.
// UV.x = what the face is made of, UV.y = how open the corner is (1 = open, 0 = dark corner).
// INSTANCE_CUSTOM = (bricks offset along the wall, bricks offset up, random number, wall style).
uniform sampler2DArray tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int wall_layer[6];
uniform float wall_scale[6];
uniform vec3 wall_tint[6] : source_color;
uniform vec3 layer_mean[6];          // average colour of every texture, so stains and stone can be set exactly
uniform vec3 frame_col[6] : source_color;
uniform vec3 tower_col[3] : source_color;
uniform float night = 0.0;
uniform float wet = 0.0;
uniform bool use_normal = true;
#ifdef DETAIL            // High and Ultra, see city_kit.gd
uniform sampler2DArray tex_arm : filter_linear_mipmap_anisotropic, repeat_enable;   // R = ambient occlusion, G = roughness
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_detail : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
#endif

varying flat vec4 cust;
varying flat float id;
varying vec3 lp;
varying vec3 ln;
varying flat vec3 inst_col;
varying float world_y;

void vertex() {
	cust = INSTANCE_CUSTOM;
	inst_col = COLOR.rgb;
	id = floor(UV.x + 0.5);
	lp = VERTEX;
	ln = NORMAL;
	// The texture runs along the wall, so its direction is easy to work out from the normal.
	TANGENT = abs(NORMAL.y) > 0.7 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	BINORMAL = normalize(cross(NORMAL, TANGENT));
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
#ifdef DETAIL
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
}

void fragment() {
	int w = clamp(int(cust.w + 0.5), 0, 5);
	float ao = UV.y;
	vec3 an = abs(ln);
	vec2 p = an.y > 0.7 ? lp.xz : (an.z > 0.7 ? vec2(lp.x, -lp.y) : vec2(-lp.z * sign(ln.x), -lp.y));
	vec2 at = p + vec2(cust.x, -cust.y);
	vec3 col = vec3(0.6);
	float rough = 0.6;
	float metal = 0.0;
	if (id < 2.5 && id != 1.0) {          // 0 wall, 2 stone
		float layer = id < 0.5 ? float(wall_layer[w]) : 5.0;
		float sc = id < 0.5 ? wall_scale[w] : 1.6;
		vec2 uv = at / sc;
		vec3 t = texture(tex_albedo, vec3(uv, layer)).rgb;
		col = id < 0.5 ? t * wall_tint[w] * 1.12 : mix(vec3(1.0), t / layer_mean[5], 0.75) * vec3(0.56, 0.52, 0.445);
		// Big soft stains stop the texture from looking repeated, and rain leaves the wall darker near the floor line.
		float big = texture(tex_albedo, vec3(at * 0.071 + vec2(0.0), 4.0)).g / layer_mean[4].g;
		col *= mix(0.84, 1.10, smoothstep(0.75, 1.25, big));
		float streak = texture(tex_albedo, vec3(at.x * 0.9, at.y * 0.05, 4.0)).g / layer_mean[4].g;
		col *= mix(1.0, 0.80, smoothstep(1.0, 0.75, streak) * (1.0 - ao * 0.5));
		col *= mix(0.72, 1.0, clamp((lp.y + cust.y) * 1.4, 0.0, 1.0));
		rough = mix(0.92, 0.78, t.g);
		if (use_normal) {
			NORMAL_MAP = texture(tex_normal, vec3(uv, layer)).rgb;
			NORMAL_MAP_DEPTH = id < 0.5 ? 1.2 : 0.7;
		}
#ifdef DETAIL
		// The stains above are the same on every house. These follow the place in the world, so no two walls match.
		vec2 arm = texture(tex_arm, vec3(uv, layer)).rg;
		vec3 far_n = texture(tex_noise, vec2(wp.x + wp.z * 0.83, wp.y * 0.8) * 0.031).rgb;
		vec3 mid_n = texture(tex_noise, vec2(wp.x - wp.z * 0.91, wp.y) * 0.13 + 0.41).rgb;
		col *= mix(0.86, 1.09, smoothstep(0.2, 0.8, far_n.r * 0.6 + mid_n.r * 0.4));
		col *= mix(vec3(1.02, 1.0, 0.97), vec3(0.98, 1.0, 1.02), far_n.g);
		// Splashes of dirt just above the pavement.
		col *= mix(1.0, 0.74, (1.0 - smoothstep(0.1, 0.5 + 0.9 * mid_n.b, lp.y + cust.y)) * 0.8);
		rough = clamp(mix(rough, arm.g, 0.6) + (mid_n.b - 0.5) * 0.18 + (far_n.r - 0.5) * 0.10, 0.3, 1.0);
		ao *= mix(1.0, arm.r, 0.8);
		float fade = 1.0 - smoothstep(7.0, 18.0, length(VERTEX));
		if (fade > 0.0) {
			vec3 grain = textureLod(tex_detail, at * 1.7, log2(max(length(VERTEX) * 0.45, 1.0))).rgb;
			NORMAL_MAP.xy += (grain.rg - 0.5) * 0.14 * fade;
			col *= 1.0 + (grain.b - 0.5) * 0.16 * fade;
		}
#endif
	} else if (id < 1.5) { col = frame_col[w]; rough = 0.45; }
	else if (id < 3.5) { col = vec3(0.035, 0.037, 0.042); rough = 0.42; metal = 0.5; }
	else if (id < 4.5) { col = inst_col; rough = 0.45; }
	else if (id < 5.5) { col = w >= 0 && cust.w > 5.5 ? vec3(0.55, 0.58, 0.60) : vec3(0.70, 0.71, 0.70); rough = 0.4; metal = cust.w > 5.5 ? 0.75 : 0.1; }
	else if (id < 6.5) { col = vec3(0.30, 0.17, 0.08); rough = 0.7; }
	else if (id < 7.5) { col = vec3(1.0, 0.9, 0.72); EMISSION = vec3(1.0, 0.74, 0.42) * (0.15 + night * 5.0); }
	else if (id < 8.5) {
		float s = step(0.5, fract(lp.x / 0.8 + 0.001));
		col = mix(vec3(0.86, 0.84, 0.78), inst_col, s);
		rough = 0.85;
		if (!FRONT_FACING) col *= 0.6;
	} else if (id < 9.5) { col = vec3(0.10, 0.24, 0.06) * (0.6 + 0.8 * fract(lp.x * 7.3 + lp.y * 3.1)); rough = 0.8; }
	else { col = tower_col[clamp(int(cust.w + 0.5) - 6, 0, 2)] * 0.55; rough = 0.25; metal = 0.5; }
	ALBEDO = col * mix(0.45, 1.0, ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(rough, rough * 0.45, wet * 0.7);
	METALLIC = metal;
	SPECULAR = 0.5;
}
