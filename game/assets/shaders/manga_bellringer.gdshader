shader_type spatial;
// The Bellringer: a body of solid ink. Light finds only the ridges of the folds and the outline of the cloak.
render_mode diffuse_lambert, specular_disabled, cull_disabled, ambient_light_disabled, fog_disabled;

uniform float rim_strength : hint_range(0.0, 10.0) = 4.5;
uniform float rim_power : hint_range(1.0, 5.0) = 2.0;
uniform float rim_threshold : hint_range(0.01, 0.5) = 0.075;
uniform float fold_hatch_threshold : hint_range(0.05, 1.0) = 0.28;
uniform float hatch_density : hint_range(0.4, 3.0) = 1.2;
// Baked from the high-poly sculpt. Feeds both the hatching below and the normal contours in manga_post.
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform float normal_depth : hint_range(0.0, 2.0) = 1.0;

#include "res://assets/shaders/ink_noise.gdshaderinc"

// Worked out once per pixel in fragment(), light() only compares, as in manga_ink.gdshaderinc.
// The pixel turns white when reach * max(N.L * x, rim * y) gets to 1. Zero means no light is ever enough.
varying vec2 v_white;

void fragment() {
	// Light alone decides between ink and paper
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;

	vec2 sp = FRAGCOORD.xy * hatch_density;
	float tremble = (ink_cloud(sp * 0.07) - 0.5) * 0.85;
	vec2 stroke = sin(vec2(sp.x + sp.y, sp.x - sp.y) * 0.82 + vec2(tremble, -tremble));
	// A lit fold shows as sparse white scratches, a strongly lit one as a denser net around them
	v_white = vec2(0.0);
	if (all(greaterThanEqual(stroke, vec2(0.68, 0.55)))) {
		v_white.x = 1.0 / fold_hatch_threshold;
	} else if (all(greaterThanEqual(stroke, vec2(0.42, 0.10)))) {
		v_white.x = 1.0 / (fold_hatch_threshold * 1.9);
	}
	// The outline breaks here and there, as if the pen ran dry
	v_white.y = step(0.08, ink_cloud(sp * 0.14)) * rim_strength / rim_threshold;
}

void light() {
	// Every lamp in the game is white, so one channel is enough
	float reach = ATTENUATION * LIGHT_COLOR.r;
	// abs(): the cloak is drawn from both sides, and its torn inner edges catch the line too
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), rim_power);
	float white = step(1.0, reach * max(dot(NORMAL, LIGHT) * v_white.x, rim * v_white.y));
	// Ink does not add up: several lights must not wash out the hatching
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(white));
}
