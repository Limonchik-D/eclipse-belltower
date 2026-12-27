shader_type spatial;
// One near drop or one splash: a needle quad drawn by GPUParticles3D.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "rain_ink.gdshaderinc"

uniform float opacity : hint_range(0.0, 1.0) = 0.85;
// Closer than the first distance a drop would cross the whole frame, by the second it has its full ink.
uniform vec2 near_fade = vec2(1.6, 5.0);
// Nearer than this the needle keeps the width it has on the screen from here: a hair of ink, never a wire.
uniform float full_width_distance = 4.0;

void vertex() {
	float reach = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	VERTEX.x *= min(1.0, reach / full_width_distance);
}

void fragment() {
	// UV.x across the needle, UV.y along it: sharp at both ends
	if (abs(UV.x - 0.5) * 2.0 > 1.0 - abs(UV.y - 0.4) * 1.6 || -VERTEX.z < near_fade.x || is_sheltered((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) {
		discard;
	}
	ALBEDO = rain_ink(SCREEN_UV);
	ALPHA = opacity * mix(0.35, 1.0, smoothstep(near_fade.x, near_fade.y, -VERTEX.z));
}
