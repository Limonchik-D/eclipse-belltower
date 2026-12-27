shader_type sky;
render_mode use_half_res_pass;
// Storm over the cathedral, strictly black and white: torn ink clouds and the ring of the eclipse behind them.

group_uniforms clouds;
uniform float cloud_scale = 2.6;
uniform float cloud_speed = 0.012;
uniform float cloud_tone : hint_range(0.0, 1.0) = 0.10;

// The dawn of Act V: at 1 the clouds have parted and a pale morning shows between them. 0 keeps the storm of Act IV.
uniform float clearing : hint_range(0.0, 1.0) = 0.0;
// Pale rain haze along the horizon: hills and trees stand on it as black silhouettes.
uniform float horizon_haze : hint_range(0.0, 1.0) = 0.0;
uniform float haze_falloff = 7.0;

// The one amber streak behind the cathedral. Its share goes out as warm chroma, and manga_post.gdshader turns it into colour.
group_uniforms dawn;
uniform float dawn_amber : hint_range(0.0, 1.0) = 0.0;
uniform vec2 dawn_heading = vec2(0.0, -1.0);
// Height of the streak and its half-width, sine of the elevation.
uniform float dawn_height = 0.105;
uniform float dawn_width = 0.085;
uniform float morning_tone : hint_range(0.0, 1.0) = 0.40;

// Act V, before the dawn: a pale break in the clouds over the turn of the road. Grey only, it calls the player west.
group_uniforms beacon;
uniform float beacon : hint_range(0.0, 1.0) = 0.0;
uniform vec2 beacon_heading = vec2(0.0, 1.0);
// Sine of the elevation of its middle, then half-width (radians) and half-height.
uniform float beacon_height = 0.20;
uniform vec2 beacon_size = vec2(0.50, 0.19);
uniform float beacon_tone : hint_range(0.0, 1.0) = 0.62;

// Everything about the bolt is driven by storm_sky.gd from the flash of LightningController.
group_uniforms lightning;
uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;
// How bright the channel itself is, and how far down it has grown: the leader creeps, the main stroke stands whole.
uniform float bolt : hint_range(0.0, 1.0) = 0.0;
uniform float bolt_reach : hint_range(0.0, 1.0) = 1.0;
uniform float bolt_seed = 0.0;
// Unit vector on the horizon.
uniform vec2 bolt_heading = vec2(0.0, -1.0);
uniform float bolt_width = 0.0042;
// Light on the torn edges next to the channel, light inside the clouds, and what is left far away from it.
uniform float rim_tone : hint_range(0.0, 3.0) = 0.95;
uniform float body_tone : hint_range(0.0, 2.0) = 0.27;
uniform float far_tone : hint_range(0.0, 1.0) = 0.14;
uniform float glow_falloff = 2.3;

// Where the disc hangs is set by storm_sky.gd: elevation and azimuth.
group_uniforms eclipse;
uniform vec3 eclipse_direction = vec3(0.43, 0.68, -0.59);
uniform float eclipse_radius = 0.06;
uniform float corona_tone : hint_range(0.0, 2.0) = 0.9;
// Above zero the dark thickens, below zero the seal gives way: the moon slips off the sun and the clouds pale.
uniform float dread : hint_range(-1.0, 1.0) = 0.0;
uniform float slip : hint_range(0.0, 1.0) = 0.34;
uniform float pale_tone : hint_range(0.0, 1.0) = 0.42;

// The false miracle: a torn breach in the clouds. rent_direction points from the camera to the top of the light shaft.
group_uniforms rent;
uniform float rent : hint_range(0.0, 1.0) = 0.0;
uniform vec3 rent_direction = vec3(-0.25, 0.6, -0.75);
// Half-width and half-height of the breach, radians.
uniform vec2 rent_size = vec2(0.22, 0.13);
uniform float rent_tone : hint_range(0.0, 2.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// The corners go through integers: a float "+ 1.0" was folded into the hash and neighbouring cells disagreed about their shared corner.
float noise2d(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(vec2(i)), hash21(vec2(i + ivec2(1, 0))), f.x), mix(hash21(vec2(i + ivec2(0, 1))), hash21(vec2(i + ivec2(1, 1))), f.x), f.y);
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

// Integer hash: a knot shared by two pieces of the bolt must give both of them exactly the same number.
// hash21 differed there by a few hundredths on the GPU, the line jumped and its slope drew a thin black arc across the whole sky.
float knot_hash(int knot, float seed) {
	uint n = uint(knot + 1024) * 1597334677u ^ floatBitsToUint(seed) * 3812015801u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	return float((n ^ (n >> 16u)) & 65535u) / 65535.0;
}

// Broken line, -0.5..0.5: straight between the knots, never a smooth wave.
float zigzag(float x, float seed) {
	float knot = floor(x);
	return mix(knot_hash(int(knot), seed), knot_hash(int(knot) + 1, seed), x - knot) - 0.5;
}

float trunk(float height) {
	return 0.34 * zigzag(height * 5.0, bolt_seed) + 0.11 * zigzag(height * 14.0, bolt_seed + 3.7) + 0.04 * zigzag(height * 37.0, bolt_seed + 8.1);
}

// True distance to the channel. Dividing the side offset by the slope smeared the ink into horizontal teeth on every steep bend.
float channel_distance(float side, float height) {
	const float STEP = 0.0135;
	float nearest = 1.0;
	vec2 from = vec2(trunk(height - 4.0 * STEP) - side, -4.0 * STEP);
	for (int i = -3; i <= 4; i++) {
		float rise = float(i) * STEP;
		vec2 to = vec2(trunk(height + rise) - side, rise);
		vec2 run = to - from;
		nearest = min(nearest, length(from + run * clamp(-dot(from, run) / dot(run, run), 0.0, 1.0)));
		from = to;
	}
	return nearest;
}

// x — light of the channel, y — how close the clouds are to it, z — ink around the channel: it stays white on black even over a lit cloud.
vec3 bolt_light(vec3 eye) {
	float ahead = dot(eye.xz, bolt_heading);
	float height = asin(clamp(eye.y, -1.0, 1.0));
	float side = atan(eye.x * bolt_heading.y - eye.z * bolt_heading.x, ahead) * cos(height);
	float path = trunk(height);
	float away = abs(side - path);
	vec3 light = vec3(0.0, exp(-away * glow_falloff), 0.0);
	if (bolt <= 0.0 || away > 0.9) {
		return light;
	}
	// It comes out of the clouds high above and grows down to the valley
	float grown = step(mix(1.05, -0.05, bolt_reach), height) * (1.0 - smoothstep(0.95, 1.15, height));
	float line = away < 0.35 ? channel_distance(side, height) : away;
	float width = bolt_width * (0.65 + 0.7 * bolt);
	light.x = (1.0 - smoothstep(width * 0.6, width, line)) * grown;
	light.z = (1.0 - smoothstep(width * 3.0, width * 9.0, line)) * grown;
	if (bolt_reach >= 1.0) {
		for (int i = 0; i < 3; i++) {
			float n = float(i);
			float root = 0.80 - 0.19 * n + 0.10 * hash21(vec2(bolt_seed, n));
			float reach = 0.17 + 0.17 * hash21(vec2(n, bolt_seed + 5.0));
			float down = root - height;
			if (down > 0.0 && down < reach) {
				float turn = (mod(n + floor(bolt_seed), 2.0) < 1.0 ? 1.0 : -1.0) * (0.75 + 0.6 * hash21(vec2(bolt_seed + 9.0, n)));
				float bend = trunk(root) + turn * down + 0.11 * zigzag(height * 19.0, bolt_seed + n * 2.3 + 20.0) * min(down * 14.0, 1.0);
				float twig = abs(side - bend) / sqrt(1.0 + turn * turn);
				float thin = width * 0.8 * (1.0 - 0.65 * down / reach);
				light.x = max(light.x, 1.0 - smoothstep(thin * 0.6, thin, twig));
				light.z = max(light.z, 1.0 - smoothstep(thin * 3.0, thin * 8.0, twig));
			}
		}
	}
	light.xz *= bolt;
	return light;
}

// x — clear gap, y — clouds around it that catch its light.
vec2 rent_light(vec3 eye, float torn) {
	vec3 right = normalize(cross(rent_direction, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(right, rent_direction);
	vec2 at = vec2(dot(eye, right), dot(eye, up)) / rent_size;
	if (dot(eye, rent_direction) <= 0.0) {
		return vec2(0.0);
	}
	// The gap runs askew and its edges are bitten by the clouds themselves
	at.y += 0.35 * at.x;
	float turn = atan(at.y, at.x);
	float ragged = 0.16 * sin(turn * 3.0 + 0.7) + 0.10 * sin(turn * 7.0 + TIME * 0.05) + 0.55 * (torn - 0.45);
	float away = length(at) + ragged;
	// It closes from the edges inwards
	float open = 1.05 * rent;
	return vec2(1.0 - smoothstep(open - 0.12, open + 0.02, away), exp(-max(away - open, 0.0) * 1.5)) * smoothstep(0.0, 0.25, rent);
}

// x — brightness of the streak, y — share of amber in it. Long flat clouds cut it into bands.
vec2 dawn_streak(vec3 eye) {
	float facing = dot(normalize(eye.xz + vec2(0.0001)), dawn_heading);
	float along = atan(eye.x * dawn_heading.y - eye.z * dawn_heading.x, dot(eye.xz, dawn_heading));
	float bars = clouds(vec2(along * 3.0 + 7.0, eye.y * 46.0));
	float height = (eye.y - dawn_height + 0.05 * (bars - 0.45)) / dawn_width;
	float band = exp(-height * height) * smoothstep(-0.35, 0.75, facing);
	float cut = smoothstep(0.30, 0.56, bars);
	return vec2(band * mix(0.30, 1.0, cut), smoothstep(0.10, 0.55, band) * mix(0.45, 1.0, cut)) * dawn_amber;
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
		float edge = 4.0 * torn * (1.0 - torn);
		float loose = max(-dread, 0.0);
		float tone = torn * mix(cloud_tone, pale_tone, loose) * (1.0 - max(dread, 0.0));

		if (clearing > 0.0) {
			// The thin places give way first: morning shows between the clouds, and the thick ones stay ink.
			// Behind the cathedral they part for good: the spire must stand on a pale sky wherever the wind has carried them.
			vec3 opening = normalize(vec3(dawn_heading.x, 0.42, dawn_heading.y));
			float parted = torn * (1.0 - 0.72 * clearing * smoothstep(0.86, 0.98, dot(EYEDIR, opening)));
			float gap = 1.0 - smoothstep(0.10, 0.80, parted);
			float morning = morning_tone * (1.0 - 0.45 * smoothstep(0.1, 0.9, EYEDIR.y));
			tone = mix(tone, max(morning * gap, 0.05 * torn) + 0.10 * edge, smoothstep(0.0, 0.35 + 0.65 * torn, clearing));
		}

		tone += horizon_haze * exp(-abs(EYEDIR.y) * haze_falloff) * (0.7 + 0.3 * torn);

		if (beacon > 0.0 && dot(EYEDIR.xz, beacon_heading) > 0.0) {
			float along = atan(EYEDIR.x * beacon_heading.y - EYEDIR.z * beacon_heading.x, dot(EYEDIR.xz, beacon_heading));
			vec2 at = vec2(along, EYEDIR.y - beacon_height) / beacon_size;
			// Its edges are bitten by the clouds, and thick ones still cross it
			float gap = 1.0 - smoothstep(0.55, 1.15, length(at) + 0.75 * (torn - 0.45));
			tone = max(tone, beacon * beacon_tone * gap);
		}

		vec3 to_sun = normalize(eclipse_direction);
		float away = acos(clamp(dot(EYEDIR, to_sun), -1.0, 1.0));
		float ring = max(away - eclipse_radius, 0.0);
		float corona = exp(-ring * 34.0) + 0.35 * exp(-ring * mix(7.0, 4.0, loose));
		// Thin threads of the corona: the ring is drawn with a pen, not with a blur
		vec3 across = normalize(cross(to_sun, vec3(0.0, 1.0, 0.0)));
		float spin = atan(dot(EYEDIR, cross(across, to_sun)), dot(EYEDIR, across));
		corona *= 0.82 + 0.18 * sin(spin * 23.0 + 3.0 * sin(spin * 5.0));
		// The eclipse steps back while the clouds are open: the light must not seem to come from it
		float behind = tone;
		tone += (1.0 - clearing) * corona * corona_tone * (1.0 + loose) * (1.0 - 0.75 * max(dread, 0.0)) * (1.0 - 0.55 * torn) * (1.0 - 0.75 * rent);

		if (rent > 0.0) {
			vec2 gap = rent_light(EYEDIR, torn);
			tone = max(tone + gap.y * (0.55 * edge + 0.12 * torn), rent_tone * gap.x);
		}
		// The moon is solid ink, and at dawn the whole eclipse dissolves into the sky behind it. When the seal gives way, it slips and leaves a crescent
		float moon = acos(clamp(dot(EYEDIR, normalize(to_sun + across * eclipse_radius * slip * loose)), -1.0, 1.0));
		tone = mix(behind * clearing, tone, smoothstep(-0.003, 0.003, moon - eclipse_radius));

		if (lightning_flash > 0.0) {
			vec3 strike = bolt_light(EYEDIR);
			float near = max(strike.y, far_tone);
			tone += lightning_flash * near * (rim_tone * edge * edge * edge + body_tone * torn) * smoothstep(-0.08, 0.06, EYEDIR.y);
			tone = tone * (1.0 - 0.9 * strike.z) + 2.0 * strike.x;
		}
		COLOR = vec3(tone);
		if (dawn_amber > 0.0) {
			vec2 streak = dawn_streak(EYEDIR);
			COLOR = vec3(mix(tone, 0.62, 0.9 * streak.x)) * mix(vec3(1.0), vec3(1.0, 0.72, 0.36), streak.y);
		}
	}
}
