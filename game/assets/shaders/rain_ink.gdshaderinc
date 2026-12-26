// Ink of the rain, shared by rain_sheet (distant curtains) and rain_drop (near drops and splashes).
// Drawn after manga_post, so the streak picks its own ink: white over dark, black over lit paper. Strictly grey.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform float light_ink : hint_range(0.0, 1.0) = 0.86;
uniform float dark_ink : hint_range(0.0, 1.0) = 0.10;
// Scene brightness (linear, before the ink pass) above which the background turns to paper.
uniform float paper_level : hint_range(0.0, 1.0) = 0.30;

// Dry box under the belfry roof, world space. Set by rain_volume.gd from the RainShelter node.
instance uniform vec3 shelter_min;
instance uniform vec3 shelter_max;

bool is_sheltered(vec3 world) {
	return all(greaterThan(world, shelter_min)) && all(lessThan(world, shelter_max));
}

vec3 rain_ink(vec2 screen_uv) {
	return vec3(textureLod(screen_tex, screen_uv, 0.0).r > paper_level ? dark_ink : light_ink);
}
