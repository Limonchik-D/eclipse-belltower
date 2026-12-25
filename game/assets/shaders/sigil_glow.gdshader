shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;

// Second pass over a floor slab of the nave while the Rose beam burns on it: white stone, black sign.
// Drawn after the manga post pass: from the tribune the slab is 60 pixels wide, and contours would eat it.
// The light goes out by hatching, not by grey.

uniform float glow_tone : hint_range(0.0, 1.0) = 1.0;
uniform float hatch_step : hint_range(2.0, 20.0) = 7.0;
instance uniform float glow : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float stroke = fract((FRAGCOORD.x + FRAGCOORD.y) / hatch_step);
	ALBEDO = vec3(glow_tone);
	ALPHA = step(stroke, glow - 0.001);
}
