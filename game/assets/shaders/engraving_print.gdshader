shader_type spatial;
render_mode diffuse_lambert, specular_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;

// Printed sheet on a wall: the engraving is already ink on paper, so no hatching is added on top.
// Light only decides how much of the paper is visible, in the dark the sheet is black like the wall.

uniform sampler2D print_tex : hint_default_black, repeat_disable, filter_linear_mipmap_anisotropic;
// Paper is slightly darker than pure white, otherwise the sheet glows next to the stone.
uniform float paper_tone : hint_range(0.3, 1.0) = 0.86;
// The post pass inks every sharp step, which would bury the fine strokes in black. Opening the midtones and softening the strokes keeps the picture readable.
uniform float midtone_lift : hint_range(0.2, 1.0) = 0.6;
uniform float stroke_soften : hint_range(0.0, 3.0) = 0.6;
// Light at which the sheet starts to show, and at which it is fully readable.
uniform float light_from : hint_range(0.0, 0.5) = 0.02;
uniform float light_full : hint_range(0.05, 2.0) = 0.35;

void fragment() {
	ALBEDO = vec3(pow(texture(print_tex, UV, stroke_soften).r, midtone_lift) * paper_tone);
	ROUGHNESS = 1.0;
}

void light() {
	float lit = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * length(LIGHT_COLOR) * 0.57735;
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(smoothstep(light_from, light_full, lit)));
}
