shader_type spatial;
// One near drop or one splash: a needle quad drawn by GPUParticles3D.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "rain_ink.gdshaderinc"

uniform float opacity : hint_range(0.0, 1.0) = 0.85;
// Closer than this a drop would cross the whole frame.
uniform float near_fade = 1.2;

void fragment() {
	// UV.x across the needle, UV.y along it: sharp at both ends
	if (abs(UV.x - 0.5) * 2.0 > 1.0 - abs(UV.y - 0.4) * 1.6 || -VERTEX.z < near_fade || is_sheltered((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) {
		discard;
	}
	ALBEDO = rain_ink(SCREEN_UV);
	ALPHA = opacity;
}
