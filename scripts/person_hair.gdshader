shader_type spatial;
render_mode cull_disabled;
// Hair made of flat strands with a see-through picture.
uniform sampler2D strands : filter_linear_mipmap, repeat_enable;
instance uniform vec4 c_hair : instance_index(1) = vec4(0.03, 0.02, 0.015, 1.0);
instance uniform float no_hair : instance_index(7) = 0.0;   // 1 = under a cap: the long strands are not drawn

void vertex() {
	if (no_hair > 0.5) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec4 t = texture(strands, UV);
	float ao = clamp(UV2.y, 0.0, 1.0);
	ALBEDO = c_hair.rgb * t.r * 2.1 * mix(0.45, 1.0, ao);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.25;
	ROUGHNESS = 0.58;
	SPECULAR = 0.35;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	BACKLIGHT = c_hair.rgb * 0.5;
	RIM = 0.3;
	RIM_TINT = 0.7;
}
