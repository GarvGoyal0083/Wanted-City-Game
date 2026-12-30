shader_type spatial;
// Road markings on High and Ultra. The wear follows the place in the world, so no two stripes look the same.
uniform vec3 paint : source_color = vec3(0.9);
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_detail : filter_linear_mipmap, repeat_enable;
uniform float wear = 1.0;
uniform float wet = 0.0;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 patch_n = texture(tex_noise, wp.xz * 0.031).rgb;
	vec3 chips = texture(tex_noise, wp.zx * 1.15).rgb;
	float grain = texture(tex_detail, wp.xz * 1.9).b;
	float gone = chips.b * 0.62 + grain * 0.38;
	// Some stretches are nearly new, others are almost gone.
	ALPHA = smoothstep(0.0, 0.10, gone - mix(0.18, 0.42, smoothstep(0.35, 0.85, patch_n.r)) * wear);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = paint * mix(0.70, 1.0, smoothstep(0.15, 0.75, patch_n.b * 0.5 + chips.r * 0.5)) * (0.9 + 0.2 * grain) * (1.0 - 0.2 * wet);
	ROUGHNESS = mix(0.55 + 0.25 * grain, 0.18, wet);
}
