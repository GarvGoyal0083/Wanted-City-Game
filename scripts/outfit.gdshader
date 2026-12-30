shader_type spatial;
// Dresses the Kenney character (CC0): characters/labels.png says which body part each
// texel belongs to, and per-person colours (instance uniforms, so everyone shares one
// material per face texture) paint clothes, skin and hair. Made for Port Verano.

uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform sampler2D label_tex : filter_nearest;
uniform vec3 hair_base = vec3(0.3, 0.08, 0.05); // hair colour painted in base_tex (sRGB)

instance uniform vec4 skin_col : source_color = vec4(0.8, 0.6, 0.5, 1.0);
instance uniform vec4 hair_col : source_color = vec4(0.1, 0.07, 0.05, 1.0);
instance uniform vec4 top_col : source_color = vec4(0.5, 0.5, 0.5, 1.0);
instance uniform vec4 bottom_col : source_color = vec4(0.2, 0.25, 0.35, 1.0);
instance uniform vec4 shoe_col : source_color = vec4(0.1, 0.1, 0.1, 1.0);
instance uniform vec4 front_col : source_color = vec4(0.9, 0.9, 0.9, 1.0);
// x: sleeves (0 long, 1 short, 2 none)  y: legs (0 trousers, 1 shorts, 2 dress)
// z: pattern (0 plain, 1 stripes, 2 check)  w: 1 = tie on the shirt front
instance uniform vec4 modes = vec4(0.0);

const vec3 SKIN_BASE = vec3(0.913, 0.262, 0.147); // (245,140,106) in linear

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 cloth(vec3 c, vec2 uv, float pattern) {
	float n = hash(floor(uv * 512.0));
	vec3 o = c * (0.94 + 0.08 * n);
	if (pattern > 0.5 && pattern < 1.5) {
		o *= mix(1.0, 0.72, step(0.5, fract(uv.y * 48.0)));
	} else if (pattern > 1.5) {
		float a = step(0.5, fract(uv.x * 36.0));
		float b = step(0.5, fract(uv.y * 36.0));
		o *= 1.0 - 0.22 * (a + b);
	}
	return o;
}

void fragment() {
	float L = floor(texture(label_tex, UV).r * 255.0 / 16.0 + 0.5);
	vec3 skin = skin_col.rgb;
	vec3 c;
	float rough = 0.88;
	if (L < 0.5) {
		vec3 b = texture(base_tex, UV).rgb;
		vec3 s = pow(b, vec3(1.0 / 2.2));
		vec3 hb = hair_base;
		if (s.r > 0.88 && s.g > 0.48 && s.g < 0.66 && s.b > 0.36 && s.b < 0.52) {
			c = skin * clamp(b / SKIN_BASE, vec3(0.6), vec3(1.4));
			rough = 0.6;
		} else if (distance(s, hb) < 0.12) {
			c = hair_col.rgb * clamp(dot(s, vec3(0.33)) / max(dot(hb, vec3(0.33)), 0.01), 0.6, 1.4);
			rough = 0.7;
		} else {
			c = b;
			rough = 0.5;
		}
	} else if (L < 1.5) {
		c = skin; rough = 0.6;
	} else if (L < 2.5) {
		c = cloth(top_col.rgb, UV, modes.z);
	} else if (L < 3.5) {
		c = modes.x < 1.5 ? cloth(top_col.rgb, UV, modes.z) : skin;
	} else if (L < 4.5) {
		c = modes.x < 0.5 ? cloth(top_col.rgb, UV, modes.z) : skin;
	} else if (L < 5.5) {
		c = modes.y > 1.5 ? cloth(top_col.rgb, UV, 0.0) : cloth(bottom_col.rgb, UV, 0.0);
	} else if (L < 6.5) {
		c = modes.y < 0.5 ? cloth(bottom_col.rgb, UV, 0.0) : skin;
	} else if (L < 7.5) {
		c = shoe_col.rgb; rough = 0.45;
	} else if (L < 8.5) {
		c = front_col.rgb;
		if (modes.w > 0.5 && abs(UV.x - 0.3135) < 0.0085) {
			c = vec3(0.12, 0.03, 0.04) + top_col.rgb * 0.3;
		}
	} else {
		c = modes.y > 1.5 ? cloth(top_col.rgb, UV, 0.0) : cloth(bottom_col.rgb, UV, 0.0);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
}
