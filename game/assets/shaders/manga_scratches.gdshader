shader_type spatial;
render_mode diffuse_lambert, specular_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;

// Scratched lettering that shows only where light falls, never by itself: pale grooves in dark wood, black ones in white stone.
// The mask is white on black, everything below the threshold is cut out.

uniform sampler2D mask_tex : hint_default_black, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float mask_threshold : hint_range(0.05, 0.9) = 0.35;
// Weaker light than this leaves the groove black, as on the wood around it.
uniform float light_threshold : hint_range(0.0, 0.5) = 0.045;
// 1 — fresh pale wood, 0 — a groove filled with ink.
uniform float groove_tone : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	ALBEDO = vec3(groove_tone);
	ROUGHNESS = 1.0;
	ALPHA = texture(mask_tex, UV).r;
	ALPHA_SCISSOR_THRESHOLD = mask_threshold;
}

void light() {
	float lit = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * length(LIGHT_COLOR) * 0.57735;
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(step(light_threshold, lit)));
}
