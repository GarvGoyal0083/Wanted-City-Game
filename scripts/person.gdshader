shader_type spatial;
render_mode cull_disabled;
// Skin, eyes, cloth and shoes of the Blender people. One shader draws the whole person.
// UV = face picture or metres on the cloth. UV2.x = what the face is made of, UV2.y = how open the spot is.
uniform sampler2D face_a : filter_linear_mipmap, repeat_disable;   // shade, lips, brows, redness
uniform sampler2D face_b : filter_linear_mipmap, repeat_disable;   // beard, scalp, lashes
uniform sampler2DArray fabrics : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 pal[24];       // colour (linear) and roughness of every material
uniform vec2 prop[24];      // metal, fabric number
uniform vec3 iris = vec3(0.1, 0.05, 0.02);
uniform float beard = 0.0;
uniform float scalp = 0.9;
uniform float lipstick = 0.0;
uniform float female = 0.0;

// Own colours for every person on the street. a = 0 keeps the designed colour.
instance uniform vec4 c_skin : instance_index(0) = vec4(0.5, 0.3, 0.2, 1.0);
instance uniform vec4 c_hair : instance_index(1) = vec4(0.03, 0.02, 0.015, 1.0);
instance uniform vec4 c_top : instance_index(2) = vec4(0.0);
instance uniform vec4 c_shirt : instance_index(3) = vec4(0.0);
instance uniform vec4 c_bottom : instance_index(4) = vec4(0.0);
instance uniform vec4 c_shoes : instance_index(5) = vec4(0.0);
instance uniform vec4 c_extra : instance_index(6) = vec4(0.0);

varying flat int id;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// Smooth random bumps, for pores and fine lines of the skin.
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Bends the normal by a height pattern, without a normal map.
vec3 bump(vec3 n, vec3 pos, float h, float k) {
	vec3 dx = dFdx(pos);
	vec3 dy = dFdy(pos);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * k;
	return normalize(abs(det) * n - g);
}

void vertex() { id = int(UV2.x + 0.5); }

void fragment() {
	float ao = clamp(UV2.y, 0.0, 1.0);
	vec3 col;
	float rough;
	float metal = 0.0;
	float spec = 0.45;
	if (id == 0) {
		vec4 a = texture(face_a, UV);
		vec3 b = texture(face_b, UV).rgb;
		vec3 tone = c_skin.rgb;
		float shade = a.r * 2.0;
		col = tone * shade;
		col *= mix(vec3(1.0), vec3(1.22, 0.74, 0.72), a.a * 0.45);
		vec3 lip = tone * (female > 0.5 ? vec3(0.98, 0.56, 0.55) : vec3(0.88, 0.64, 0.60));
		lip = mix(lip, vec3(0.30, 0.045, 0.05), lipstick);
		col = mix(col, lip * shade, a.g * 0.6);
		float grain = hash(floor(UV * 900.0));
		vec3 dark = c_hair.rgb * 0.8;
		col = mix(col, dark, clamp(b.r * beard * (0.45 + 0.75 * grain), 0.0, 0.92));
		col = mix(col, dark, b.g * scalp * (0.6 + 0.4 * grain));
		col = mix(col, dark, a.b);
		col = mix(col, vec3(0.02, 0.015, 0.012), b.b * (female > 0.5 ? 0.6 : 0.35));
		rough = mix(0.52, 0.30, a.g);
		spec = 0.38;
		BACKLIGHT = tone * vec3(0.30, 0.09, 0.06);
		// Close up: tiny pores and soft light under the skin. Far away it costs nothing to see.
		float near = 1.0 - smoothstep(1.5, 5.0, -VERTEX.z);
		if (near > 0.0 && UV.x > 0.01 && UV.x < 0.99) {
			float pores = vnoise(UV * 520.0) * 0.6 + vnoise(UV * 1300.0) * 0.4;
			NORMAL = bump(NORMAL, VERTEX, pores, 0.00045 * near * (1.0 - a.g));
			rough += (pores - 0.5) * 0.10 * near;
		}
	} else if (id == 1) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float an = atan(p.y, p.x);
		float fibre = 0.65 + 0.7 * hash(vec2(floor(an * 28.0), 3.0));
		col = vec3(0.62, 0.59, 0.56) * (1.0 - 0.30 * smoothstep(0.55, 1.0, r));
		col = mix(col, iris * fibre * (1.25 - 0.9 * pow(r / 0.47, 3.0)), 1.0 - smoothstep(0.44, 0.47, r));
		col = mix(col, vec3(0.006), 1.0 - smoothstep(0.18, 0.20, r));
		rough = 0.06;
		spec = 0.6;
		ao = mix(ao, 1.0, 0.5);
		CLEARCOAT = 1.0;                 // the wet front of the eye
		CLEARCOAT_ROUGHNESS = 0.02;
	} else if (id == 2) {
		col = c_hair.rgb * 0.75;
		rough = 0.7;
	} else if (id == 22) {
		// Inside of the mouth: teeth on top, a tongue below, dark behind.
		vec2 m = vec2(UV.x, 1.0 - UV.y);
		float teeth = smoothstep(0.12, 0.2, m.y) * (1.0 - smoothstep(0.40, 0.46, m.y)) * smoothstep(0.02, 0.2, m.x) * smoothstep(0.98, 0.8, m.x);
		float gap = smoothstep(0.0, 0.10, abs(fract(m.x * 9.0) - 0.5) * 2.0 - 0.0);
		float tongue = smoothstep(0.72, 0.9, m.y) * smoothstep(0.1, 0.35, m.x) * smoothstep(0.9, 0.65, m.x);
		col = mix(vec3(0.020, 0.004, 0.004), vec3(0.55, 0.50, 0.42) * (0.75 + 0.25 * gap), teeth);
		col = mix(col, vec3(0.28, 0.07, 0.07), tongue * 0.8);
		rough = 0.5;
		spec = 0.12;
		ao = 0.35;
	} else {
		vec4 p = pal[id];
		col = p.rgb;
		rough = p.a;
		metal = prop[id].x;
		if (id == 3 && c_top.a > 0.5) col = c_top.rgb;
		if (id == 4 && c_shirt.a > 0.5) col = c_shirt.rgb;
		if (id == 5 && c_bottom.a > 0.5) col = c_bottom.rgb;
		if (id == 6 && c_shoes.a > 0.5) col = c_shoes.rgb;
		if ((id == 9 || id == 15 || id == 16) && c_extra.a > 0.5) col = c_extra.rgb;
		float f = prop[id].y;
		if (f < 7.5) {
			float h = texture(fabrics, vec3(UV.x * 2.0, -UV.y * 2.0, f)).r * 1.3;
			col *= h * 1.08;
			// Folds and weave bend the light a little.
			vec3 dx = dFdx(VERTEX);
			vec3 dy = dFdy(VERTEX);
			vec3 r1 = cross(dy, NORMAL);
			vec3 r2 = cross(NORMAL, dx);
			float det = dot(dx, r1);
			vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * (id == 3 && f == 2.0 ? 0.012 : 0.006) * clamp(1.6 + VERTEX.z * 0.14, 0.0, 1.0);
			if (f < 4.5) NORMAL = normalize(abs(det) * NORMAL - g);   // printed patterns stay flat
			// Cloth catches light at the edges, like real fabric (not plastic).
			RIM = 0.22;
			RIM_TINT = 0.6;
		}
	}
	ALBEDO = col * mix(0.40, 1.0, ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
}
