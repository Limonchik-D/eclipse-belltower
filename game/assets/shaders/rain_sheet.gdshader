shader_type spatial;
// A curtain of slanting rain on an open cylinder around the camera. Two curtains with different radii give the depth of the storm.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "rain_ink.gdshaderinc"

// Streak columns around the whole circle.
uniform float columns = 420.0;
// Metres between the starts of two streaks in one column.
uniform float spacing = 3.2;
uniform float fall_speed = 24.0;
// Part of the column the streak takes, shortest and longest.
uniform vec2 streak_length = vec2(0.10, 0.45);
// Half of the thread width, in columns.
uniform float thread : hint_range(0.0, 0.5) = 0.07;
uniform float density : hint_range(0.0, 1.0) = 0.5;
// The wind of the whole storm: metres sideways (world x, z) per metre of fall. Same vector for the sheets and the drops, set by rain_volume.gd.
instance uniform vec2 wind = vec2(0.22, 0.10);
instance uniform float gust : hint_range(0.0, 1.0) = 0.5;
uniform float opacity : hint_range(0.0, 1.0) = 0.8;

varying vec3 v_world;
varying vec3 v_local;
varying vec2 v_ring;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_local = VERTEX;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Metres sideways turned into columns: the circle is 2 pi r long
	v_ring = vec2(UV.x * columns, columns / (TAU * length(VERTEX.xz)));
}

void fragment() {
	if (is_sheltered(v_world)) {
		discard;
	}
	// Only the part of the wind along the curtain is seen, so all round the camera the streaks run along one direction in the world.
	// Counted from the eyes: a gust turns the streaks in place instead of dragging the curtain sideways.
	float slant = dot(wind, normalize(vec2(v_local.z, -v_local.x)));
	float x = v_ring.x + v_local.y * slant * v_ring.y;
	float column = mod(floor(x), columns);
	float r = hash21(vec2(column, 7.0));
	float y = (v_world.y + TIME * fall_speed * (0.8 + 0.4 * r)) / spacing + r * 31.0;
	float cell = floor(y);
	float pick = hash21(vec2(column + 0.5, mod(cell, 512.0)));
	float size = mix(streak_length.x, streak_length.y, fract(pick * 17.0));
	float along = fract(y) / size;
	float across = abs(fract(x) - 0.3 - 0.4 * fract(pick * 41.0));
	// The thread tapers to a needle at the top
	bool is_streak = pick < density * mix(0.45, 1.0, gust) && along < 1.0 && across < thread * (1.0 - 0.75 * along);
	if (!is_streak) {
		discard;
	}
	ALBEDO = rain_ink(SCREEN_UV);
	ALPHA = opacity;
}
