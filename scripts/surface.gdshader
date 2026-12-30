shader_type spatial;
// Roads, pavements, curbs, lawns and hills on High and Ultra (surfaces.gd puts it on the meshes).
// Variants: GROUND = lawns and hills, coloured by the mesh. SLABS = paving stones, each with its own shade.
// NOTILE = the picture is shifted in irregular patches, so the eye finds no repeating pattern.
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;   // R = ambient occlusion, G = roughness
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;                                 // R big, G smooth, B small spots
uniform sampler2D tex_detail : filter_linear_mipmap, repeat_enable;                                // RG = fine normal, B = fine height
uniform vec2 uv_scale = vec2(1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 wet_tint : source_color = vec3(0.7);
uniform vec3 ground_gain = vec3(1.0);
uniform vec3 mean_col = vec3(0.5);
uniform float force_green = 0.0;
uniform float normal_depth = 1.0;
uniform float ao_gain = 1.0;
uniform float macro_amount = 0.16;
uniform float detail_scale = 7.3;
uniform float detail_depth = 0.5;
uniform float puddles = 0.0;
uniform float wet = 0.0;

varying vec3 wp;
#ifdef GROUND
varying vec3 ground_col;
#endif

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef GROUND
	ground_col = COLOR.rgb;
#endif
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
#ifdef GROUND
	vec2 uv = wp.xz * uv_scale;
#else
	vec2 uv = UV * uv_scale;
#endif
	vec2 gx = dFdx(uv);
	vec2 gy = dFdy(uv);
	vec3 big = texture(tex_noise, wp.xz * 0.0121).rgb;
	vec3 mid = texture(tex_noise, wp.zx * 0.0713 + 0.37).rgb;

	vec3 col;
	vec2 nxy;
	vec2 arm;
#ifdef NOTILE
	// Two shifted copies. Most pixels lie inside one patch and read only one of them.
	float k = texture(tex_noise, uv * 0.12).g * 9.0;
	float f = fract(k);
	float a_id = floor(k);
	float b_id = a_id + 1.0;
	float w = smoothstep(0.38, 0.62, f);
	col = vec3(0.0);
	nxy = vec2(0.0);
	arm = vec2(0.0);
	if (w < 0.999) {
		vec2 o = uv + fract(sin(a_id * vec2(12.9898, 78.233)) * 437.585);
		col += textureGrad(tex_albedo, o, gx, gy).rgb * (1.0 - w);
		nxy += (textureGrad(tex_normal, o, gx, gy).rg * 2.0 - 1.0) * (1.0 - w);
		arm += textureGrad(tex_arm, o, gx, gy).rg * (1.0 - w);
	}
	if (w > 0.001) {
		vec2 o = uv + fract(sin(b_id * vec2(12.9898, 78.233)) * 437.585);
		col += textureGrad(tex_albedo, o, gx, gy).rgb * w;
		nxy += (textureGrad(tex_normal, o, gx, gy).rg * 2.0 - 1.0) * w;
		arm += textureGrad(tex_arm, o, gx, gy).rg * w;
	}
#else
	col = texture(tex_albedo, uv).rgb;
	nxy = texture(tex_normal, uv).rg * 2.0 - 1.0;
	arm = texture(tex_arm, uv).rg;
#endif
	nxy *= normal_depth;
	float rough = arm.g;

#ifdef GROUND
	// Leaves on green ground, plain grains on sand and earth.
	float green = max(force_green, smoothstep(0.02, 0.11, ground_col.g - ground_col.r));
	vec3 leaf = clamp(col / mean_col, vec3(0.0), vec3(2.4));
	col = ground_col * ground_gain * mix(vec3(1.0), leaf, green * 0.85);
	nxy *= mix(0.15, 1.0, green);
	arm.r = mix(1.0, arm.r, green);
	rough = mix(0.95, rough + 0.2, green);
#else
	col *= mix(tint, wet_tint, wet);
#endif

#ifdef SLABS
	// The picture shows 3 x 6 paving stones in a running bond.
	vec2 st = vec2(uv.x * 3.0, uv.y * 6.0);
	float row = floor(st.y);
	float h = hash(vec2(floor(st.x + 0.5 * (1.0 - mod(row, 2.0))), row));
	float near = 1.0 - smoothstep(0.25, 0.9, max(fwidth(st.x), fwidth(st.y)));
	col *= 1.0 + (h - 0.5) * 0.20 * near;
	rough += (fract(h * 7.31) - 0.5) * 0.14 * near;
#endif

	// Large, soft changes in brightness and warmth.
	float m = smoothstep(0.22, 0.78, big.r * 0.6 + mid.r * 0.4);
	col *= mix(1.0 - macro_amount, 1.0 + macro_amount * 0.75, m);
	col *= mix(vec3(1.025, 1.0, 0.965), vec3(0.98, 1.0, 1.02), big.g);
	rough += (mid.b - 0.5) * 0.16 + (big.r - 0.5) * 0.10;

	// Fine grain, only near the camera.
	float fade = (1.0 - smoothstep(9.0, 24.0, length(VERTEX)));
	if (fade > 0.0) {
		vec3 d = textureGrad(tex_detail, uv * detail_scale, gx * detail_scale, gy * detail_scale).rgb;
		nxy += (d.rg * 2.0 - 1.0) * detail_depth * fade;
		col *= 1.0 + (d.b - 0.5) * 0.32 * fade;
		rough += (0.5 - d.b) * 0.12 * fade;
	}

	// Rain: everything darker and smoother, and water stands in the low places.
	rough = clamp(rough, 0.05, 1.0);
	float pool = puddles * smoothstep(0.3, 0.9, wet) * smoothstep(0.53, 0.62, mid.r * 0.55 + big.b * 0.45);
	rough = mix(rough, rough * 0.32, wet * (0.35 + 0.65 * puddles));
	rough = mix(rough, 0.04, pool);
	nxy *= 1.0 - 0.92 * pool;
	col *= 1.0 - 0.3 * pool;

	// These meshes have no tangents, so the direction of the picture is worked out from its slope on screen.
	vec3 dp1 = dFdx(VERTEX);
	vec3 dp2 = dFdy(VERTEX);
	vec3 r1 = cross(dp2, NORMAL);
	vec3 r2 = cross(NORMAL, dp1);
	vec3 T = r1 * gx.x + r2 * gy.x;
	vec3 B = r1 * gx.y + r2 * gy.y;
	float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20)) * sign(dot(dp1, r1));
	NORMAL = normalize(NORMAL + T * inv * nxy.x - B * inv * nxy.y);

	ALBEDO = col;
	ROUGHNESS = rough;
	AO = mix(clamp(arm.r * ao_gain, 0.0, 1.0), 1.0, pool);
	AO_LIGHT_AFFECT = 0.3;
}
