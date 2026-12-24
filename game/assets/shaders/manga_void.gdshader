shader_type spatial;
// Absolute matte void inside the Bellringer's hood: no light, no highlights, and no creases for the contour pass to pick up.
render_mode unshaded, cull_disabled, fog_disabled;

void fragment() {
	ALBEDO = vec3(0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
