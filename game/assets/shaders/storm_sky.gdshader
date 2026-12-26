shader_type sky;
render_mode use_half_res_pass;
// Storm over the cathedral, strictly black and white: torn ink clouds and the ring of the eclipse behind them.

uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_scale = 2.6;
uniform float cloud_speed = 0.012;
uniform float cloud_tone : hint_range(0.0, 1.0) = 0.10;
uniform float flash_tone : hint_range(0.0, 1.5) = 0.85;
// Where the eclipse hangs. The spire stands to the east, -Z.
uniform vec3 eclipse_direction = vec3(0.16, 0.62, -0.77);
uniform float eclipse_radius = 0.055;
uniform float corona_tone : hint_range(0.0, 2.0) = 0.9;
// The false miracle: a narrow torn rent in the clouds. rent_direction points from the camera to the top of the light shaft.
uniform float rent : hint_range(0.0, 1.0) = 0.0;
uniform vec3 rent_direction = vec3(0.26, 0.6, -0.75);
uniform float rent_width = 0.13;
uniform float rent_tone : hint_range(0.0, 2.0) = 0.95;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float clouds(vec2 p) {
	float sum = 0.0;
	float weight = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += weight * noise2d(p);
		p = p * 2.07 + vec2(3.1, 1.7);
		weight *= 0.5;
	}
	return sum;
}

// 1 in the clear gap, fading over ragged cloud edges.
float rent_light(vec3 eye, float torn) {
	vec2 ahead = normalize(rent_direction.xz);
	if (dot(eye.xz, ahead) <= 0.0) {
		return 0.0;
	}
	float side = eye.x * ahead.y - eye.z * ahead.x + 0.035 * sin(eye.y * 11.0) + 0.015 * sin(eye.y * 31.0 + 2.0);
	float width = rent_width * rent * smoothstep(0.10, 0.55, eye.y) * (1.0 - 0.8 * smoothstep(0.7, 0.98, eye.y));
	// Thick cloud eats into the gap
	return rent * (1.0 - smoothstep(width * 0.55, width + 0.015, abs(side) + 0.05 * torn)) + 0.22 * rent * exp(-abs(side) * 9.0) * torn;
}

void sky() {
	if (AT_HALF_RES_PASS) {
		float height = max(EYEDIR.y, 0.0) + 0.22;
		vec2 plane = EYEDIR.xz / height * cloud_scale;
		float body = clouds(plane + vec2(TIME * cloud_speed, 0.0) + 1.6 * clouds(plane * 0.5));
		float torn = smoothstep(0.30, 0.72, body);
		// Below the horizon there is only the dark valley
		float open_sky = smoothstep(-0.10, 0.12, EYEDIR.y);
		COLOR = vec3(torn * open_sky);
		ALPHA = 1.0;
	} else {
		float torn = HALF_RES_COLOR.r;
		float tone = torn * mix(cloud_tone, flash_tone, lightning_flash);
		float away = acos(clamp(dot(EYEDIR, normalize(eclipse_direction)), -1.0, 1.0));
		float ring = away - eclipse_radius;
		float corona = exp(-max(ring, 0.0) * 34.0) + 0.35 * exp(-max(ring, 0.0) * 7.0);
		// The eclipse steps back while the clouds are open: the light must not seem to come from it
		tone += corona * corona_tone * (1.0 - 0.75 * torn) * (1.0 - 0.75 * rent);
		if (rent > 0.0) {
			tone = max(tone, rent_tone * rent_light(EYEDIR, torn));
		}
		// The moon is solid ink
		tone *= smoothstep(-0.003, 0.003, ring);
		COLOR = vec3(tone);
	}
}
