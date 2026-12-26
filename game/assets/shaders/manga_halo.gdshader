shader_type spatial;
// White contour around a dark sculpture: an inverted hull that shows only while a lamp or the lightning hits it.
// Transparent on purpose: it is drawn after manga_post, otherwise the contour pass would ink over such a thin line.
// Lifts the silhouette off a busy background, the way a manga artist leaves a blank rim around a figure.
render_mode cull_front, depth_draw_never, diffuse_lambert, specular_disabled, ambient_light_disabled, fog_disabled, shadows_disabled;

// Width of the rim as a part of the distance to the camera: the same few pixels near and far.
uniform float width : hint_range(0.0, 0.02) = 0.0035;
uniform float max_width = 0.09;
uniform float light_needed : hint_range(0.0, 2.0) = 0.25;

void vertex() {
	float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * min(away * width, max_width);
}

void fragment() {
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
	ALPHA = 1.0;
}

void light() {
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(step(light_needed, ATTENUATION * LIGHT_COLOR.r)));
}
