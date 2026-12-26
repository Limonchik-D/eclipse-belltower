shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The Novice's lantern far below: a tiny crisp white point with a faint breath of light around it. Pure white, drawn after manga_post and the rain.
// Depth is tested: tombs and the fence hide it.

// Radius of the solid point in metres, and its smallest size as a part of the distance: it must stay a few pixels wide at any resolution.
uniform float core_radius = 0.17;
uniform float core_angle = 0.0062;
uniform float halo_tone : hint_range(0.0, 1.0) = 0.22;
instance uniform float strength : hint_range(0.0, 1.0) = 0.0;

// Point radius as a part of the quad half.
const float CORE = 0.2;

void vertex() {
	// Billboard. The quad is 1x1 and holds the halo, five point radii wide.
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float core = max(core_radius, length(center) * core_angle);
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.xy * core * 10.0, 0.0), 1.0);
}

void fragment() {
	float away = length(UV - 0.5) * 2.0;
	float edge = 0.5 * fwidth(away);
	float core = 1.0 - smoothstep(CORE - edge, CORE + edge, away);
	float halo = halo_tone * pow(clamp(1.0 - away, 0.0, 1.0), 2.0);
	ALBEDO = vec3(1.0);
	ALPHA = max(core, halo) * strength;
}
