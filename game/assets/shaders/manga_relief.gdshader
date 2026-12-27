shader_type spatial;
// Sculpted remains with a baked normal map. Same ink as manga_surface, the relief comes from the map.
render_mode diffuse_lambert, specular_disabled, ambient_light_disabled, fog_disabled;

uniform float base_tone : hint_range(0.0, 1.0) = 0.45;
uniform float hatch_density : hint_range(0.4, 3.0) = 1.35;
uniform float rim_strength : hint_range(0.0, 2.0) = 1.2;
// Close to the lantern any slope would burn out to blank paper. Light above this limit adds nothing, so the angle draws the folds.
uniform float light_limit : hint_range(0.5, 10.0) = 1.3;
// 1 leaves only the outline of the figure: against a light it must not show its face.
instance uniform float silhouette : hint_range(0.0, 1.0) = 0.0;
uniform float silhouette_tone : hint_range(0.0, 1.0) = 0.12;
// Baked from the high-poly sculpt. Feeds both the hatching and the normal contours in manga_post.
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform float normal_depth : hint_range(0.0, 2.0) = 1.0;

#include "manga_ink.gdshaderinc"

void fragment() {
	float tone = mix(base_tone, min(base_tone, silhouette_tone), silhouette);
	ALBEDO = vec3(tone);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	v_paper = paper_response(tone, rim_strength, hatch_density, FRAGCOORD.xy, NORMAL, VIEW);
	// A full silhouette takes no light at all: a lantern close by would draw the face too early.
	v_paper *= 1.0 - smoothstep(0.85, 1.0, silhouette);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
}

void light() {
	float reach = min(ATTENUATION * LIGHT_COLOR.r, light_limit);
	float paper = step(1.0, reach * max(dot(NORMAL, LIGHT) * v_paper.x, v_paper.y));
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(paper));
}
