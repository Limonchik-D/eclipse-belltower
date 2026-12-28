shader_type spatial;
// The flame inside the lantern: a blank sheet of paper, the brightest spot of the frame.
render_mode unshaded, cull_disabled, depth_draw_opaque;

// How far the tip leans aside, metres.
uniform float flicker_strength : hint_range(0.0, 0.02) = 0.0045;

// Lantern space: the wick does not move, 12.5 cm above it the sway is full.
const float WICK_Y = -0.26;
const float SWAY_HEIGHT = 0.125;

void vertex() {
	float freedom = clamp((VERTEX.y - WICK_Y) / SWAY_HEIGHT, 0.0, 1.0);
	// Unequal rhythms never meet, so the loop is not seen. The bend travels up the flame.
	vec3 sway = vec3(sin(TIME * 11.3 + VERTEX.y * 28.0), 0.0, 0.7 * cos(TIME * 9.7 + VERTEX.y * 24.0)) * flicker_strength;
	sway.y = 0.003 * sin(TIME * 17.5);
	VERTEX += sway * freedom;
}

void fragment() {
	ALBEDO = vec3(1.0);
}
