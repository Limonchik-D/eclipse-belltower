shader_type canvas_item;
// The main menu picture with live rain. The Veo frames stand still when the cursor does, the rain never does.
// It falls only where menu_sky_matte.png shows night sky behind the Bellringer. White ink over the grey frame, nothing else.

#include "res://assets/shaders/ink_calibration.gdshaderinc"

// The head turns between two neighbouring frames: TEXTURE and next_picture, mixed by blend.
uniform sampler2D next_picture : repeat_disable, filter_linear;
uniform float blend : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D sky_mattes : repeat_disable, filter_linear;
// Mattes lie on one sheet, one cell per frame. The frame is set by interactive_menu.gd.
uniform vec2 matte_grid = vec2(6.0, 6.0);
uniform int frame = 15;
// Screen heights per second.
uniform float fall_speed = 1.5;
// Sideways run of a streak per height of fall, and what a gust adds: strength and its slow and quick beat, rad/s.
uniform float slant = 0.13;
uniform float gust = 0.07;
uniform vec2 gust_pace = vec2(0.43, 1.13);
uniform float density : hint_range(0.0, 1.0) = 0.40;
uniform float ink : hint_range(0.0, 1.0) = 0.8;
// Far lightning: one chance per this many seconds, how often it strikes and how bright the sky gets.
uniform float flash_period = 17.0;
uniform float flash_chance : hint_range(0.0, 1.0) = 0.6;
uniform float flash_ink : hint_range(0.0, 1.0) = 0.15;

float matte(vec2 uv, int index) {
	vec2 cell = vec2(float(index % int(matte_grid.x)), float(index / int(matte_grid.x)));
	return texture(sky_mattes, (cell + uv) / matte_grid).r;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// One layer of streaks. columns — across one picture height, reach — heights between two streaks of a column.
float streaks(vec2 spot, float columns, float reach, float speed, float lean, float seed) {
	float x = (spot.x + spot.y * -lean) * columns;
	float column = floor(x);
	float r = hash21(vec2(column, seed));
	float y = (spot.y - TIME * speed * (0.85 + 0.3 * r)) / reach + r * 37.0;
	float pick = hash21(vec2(column + 0.5, mod(floor(y), 512.0) + seed));
	float size = mix(0.10, 0.34, fract(pick * 17.0));
	float along = (1.0 - fract(y)) / size;
	float across = abs(fract(x) - 0.3 - 0.4 * fract(pick * 41.0));
	// A needle: heavy at the falling end, thin at the top
	float width = 0.15 * (1.0 - 0.7 * along);
	return step(pick, density) * step(along, 1.0) * smoothstep(max(width, 0.01), width * 0.3, across);
}

float flash() {
	float beat = floor(TIME / flash_period);
	float since = TIME - (beat + 0.15 + 0.6 * hash21(vec2(beat, 3.0))) * flash_period;
	float again = since - 0.22;
	return step(hash21(vec2(beat, 9.0)), flash_chance) * (step(0.0, since) * exp(-max(since, 0.0) * 5.0) + 0.6 * step(0.0, again) * exp(-max(again, 0.0) * 3.2));
}

void fragment() {
	float tone = mix(texture(TEXTURE, UV).r, texture(next_picture, UV).r, blend);
	float sky = smoothstep(0.35, 0.65, mix(matte(UV, frame), matte(UV, frame + 1), blend)) * (1.0 - smoothstep(0.18, 0.30, tone));
	if (sky > 0.0) {
		float pull = sin(TIME * gust_pace.x) * 0.65 + sin(TIME * gust_pace.y + 1.7) * 0.35;
		// Counted from the top of the arch: a gust turns the streaks instead of dragging them sideways
		vec2 spot = vec2((UV.x - 0.5) * 16.0 / 9.0, UV.y);
		float lean = slant + gust * pull;
		float close = streaks(spot, 56.0, 0.60, fall_speed, lean, 7.0);
		float far = streaks(spot, 104.0, 0.38, fall_speed * 0.72, lean, 31.0);
		float drops = max(close, far * 0.5) * (0.85 + 0.15 * pull) * ink;
		tone = mix(tone, 1.0, max(drops, flash() * flash_ink * (0.6 + 4.0 * tone)) * sky);
	}
	COLOR = vec4(vec3(calibrate(tone)), 1.0);
}
