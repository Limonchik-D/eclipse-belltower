shader_type spatial;
// Second pass over things in the hands: the mesh swollen along its normals and turned inside out leaves an ink line around the silhouette.
render_mode unshaded, cull_front, depth_draw_opaque;

// Metres.
uniform float outline_width : hint_range(0.0005, 0.02) = 0.0036;

void vertex() {
	VERTEX += outline_width * NORMAL;
}

void fragment() {
	ALBEDO = vec3(0.0);
}
