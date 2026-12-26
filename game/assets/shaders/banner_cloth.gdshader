shader_type spatial;
// Torn banner behind the gargoyle: dark ink cloth on the storm wind. The pole edge stands still, the ragged edge lashes.
render_mode diffuse_lambert, specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled, shadows_disabled;

uniform float base_tone : hint_range(0.0, 1.0) = 0.2;
uniform float hatch_density : hint_range(0.4, 3.0) = 1.35;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.5;
// Amplitude at the ragged edge, metres. UV.x is 0 at the pole and 1 at the edge.
uniform float sway = 0.16;
uniform float speed = 7.5;
uniform float waves = 6.0;
// Slow gusts lift the whole cloth and let it drop.
uniform float gust = 0.12;
// 1 — the storm, 0 — dead calm: the cloth hangs in the air almost still.
instance uniform float wind : hint_range(0.0, 1.0) = 1.0;

#include "manga_ink.gdshaderinc"

void vertex() {
	float loose = UV.x * UV.x * wind;
	float wave = UV.x * waves - TIME * speed;
	VERTEX.z += loose * sway * (sin(wave + UV.y * 1.7) + 0.4 * sin(wave * 2.3 + UV.y * 4.0));
	VERTEX.y += loose * gust * (sin(TIME * 0.9) + 0.5 * sin(TIME * 2.3 + UV.y * 2.0));
}

void fragment() {
	vec3 normal = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normal;
	ALBEDO = vec3(base_tone);
	ROUGHNESS = 1.0;
	v_paper = paper_response(base_tone, rim_strength, hatch_density, FRAGCOORD.xy, normal, VIEW);
}

void light() {
	float reach = ATTENUATION * LIGHT_COLOR.r;
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(step(1.0, reach * max(dot(NORMAL, LIGHT) * v_paper.x, v_paper.y))));
}
