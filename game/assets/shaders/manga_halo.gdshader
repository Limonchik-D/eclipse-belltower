shader_type spatial;
// White contour around a dark sculpture: an inverted hull that shows only while a lamp or the lightning hits it.
// Transparent on purpose: it is drawn after manga_post, otherwise the contour pass would ink over such a thin line.
// Lifts the silhouette off a busy background, the way a manga artist leaves a blank rim around a figure.
render_mode cull_front, depth_draw_never, diffuse_lambert, specular_disabled, ambient_light_disabled, fog_disabled, shadows_disabled;

// Width of the rim as a part of the distance to the camera: the same few pixels near and far.
uniform float width : hint_range(0.0, 0.02) = 0.0035;
uniform float max_width = 0.09;
// 0 hides the rim: the figure must stay a plain black silhouette (the false miracle on the roof).
// Slot 0 belongs to the silhouette of manga_relief: both passes sit on one mesh, and without a slot of its own this value would overwrite it.
instance uniform float shown : hint_range(0.0, 1.0), instance_index(1) = 1.0;
uniform float light_needed : hint_range(0.0, 2.0) = 0.25;
// The bell pin: its glint needs no lamp and fades instead of snapping.
uniform float self_lit : hint_range(0.0, 1.0) = 0.0;
uniform float softness : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * min(away * width, max_width) * shown;
}

void fragment() {
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
	EMISSION = vec3(self_lit);
	ALPHA = mix(step(0.5, shown), shown, softness);
}

void light() {
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(step(light_needed, ATTENUATION * LIGHT_COLOR.r)));
}
