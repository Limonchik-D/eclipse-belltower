shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform float flicker_strength : hint_range(0.0, 0.02) = 0.0045;

void vertex() {
	// Subtle living flame sway on the upper tip of the flame mesh
	float tip = clamp((VERTEX.y + 0.26) * 8.0, 0.0, 1.0);
	float sway_x = sin(TIME * 11.3 + VERTEX.y * 28.0) * flicker_strength * tip;
	float sway_z = cos(TIME * 9.7 + VERTEX.y * 24.0) * flicker_strength * 0.7 * tip;
	VERTEX.x += sway_x;
	VERTEX.z += sway_z;
	VERTEX.y += sin(TIME * 17.5) * 0.003 * tip;
}

void fragment() {
	// Pure stark glowing white flame core inside the dark wrought-iron cage
	ALBEDO = vec3(1.0);
}
