// Ink of the rain, shared by rain_sheet (distant curtains) and rain_drop (near drops and splashes).
// Drawn after manga_post, so the streak picks its own ink: white over dark, black over lit paper. Strictly grey.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform float light_ink : hint_range(0.0, 1.0) = 0.86;
uniform float dark_ink : hint_range(0.0, 1.0) = 0.10;
// Scene brightness (linear, before the ink pass) above which the background turns to paper.
uniform float paper_level : hint_range(0.0, 1.0) = 0.30;

// Two dry boxes, world space: the bell tower and the stair turret. Set by rain_volume.gd from the shelter nodes.
instance uniform vec3 tower_min;
instance uniform vec3 tower_max;
instance uniform vec3 turret_min;
instance uniform vec3 turret_max;

bool is_inside(vec3 world, vec3 low, vec3 high) {
	return all(greaterThan(world, low)) && all(lessThan(world, high));
}

bool is_sheltered(vec3 world) {
	return is_inside(world, tower_min, tower_max) || is_inside(world, turret_min, turret_max);
}

vec3 rain_ink(vec2 screen_uv) {
	return vec3(textureLod(screen_tex, screen_uv, 0.0).r > paper_level ? dark_ink : light_ink);
}
