shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;

uniform float outline_width : hint_range(0.0005, 0.02) = 0.0036;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	// Bold pure-black manga ink silhouette outline so the viewmodel never blends into white walls
	ALBEDO = vec3(0.0);
}
