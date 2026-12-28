shader_type spatial;
// Iron and leather in the hands of the hero: dark hatched metal with a white edge.
render_mode unshaded, cull_back, depth_draw_opaque;

uniform float base_darkness : hint_range(0.0, 0.3) = 0.04;
uniform float bevel_tone : hint_range(0.0, 0.45) = 0.24;
uniform float rim_strength : hint_range(0.0, 2.0) = 1.15;
uniform float rim_power : hint_range(1.0, 5.0) = 2.3;
uniform float rim_threshold : hint_range(0.1, 0.85) = 0.40;
uniform float hatch_density : hint_range(0.5, 3.0) = 1.35;
uniform float lantern_open_factor : hint_range(0.0, 1.4) = 1.0;
// Blood that ran from the wounded hand: hanging ring, lower chain links and two thin posts. Zero until the wound: player.gd sets it, manga_post turns it crimson.
uniform float blood : hint_range(0.0, 1.0) = 0.0;
uniform vec3 blood_pigment : source_color = vec3(0.60, 0.03, 0.03);
uniform float blood_scale = 95.0;
// Lantern space, metres: below ring_bottom the ring ends, above chain_top the links are clean.
uniform float ring_bottom = -0.040;
uniform float chain_top = 0.125;
// Two posts that carry a trickle (x, z), and how far down each one runs.
uniform vec2 post_a = vec2(0.0, 0.078);
uniform vec2 post_b = vec2(-0.0675, 0.039);
uniform float post_top = -0.150;
uniform vec2 post_run = vec2(0.105, 0.062);
// The shutter shares this material but not these coordinates: it stays clean.
instance uniform float is_stainable = 1.0;

varying vec3 local_at;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.1370));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise31(vec3 p) {
	ivec3 i = ivec3(floor(p));
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 low = vec4(hash31(vec3(i)), hash31(vec3(i + ivec3(1, 0, 0))), hash31(vec3(i + ivec3(0, 1, 0))), hash31(vec3(i + ivec3(1, 1, 0))));
	vec4 high = vec4(hash31(vec3(i + ivec3(0, 0, 1))), hash31(vec3(i + ivec3(1, 0, 1))), hash31(vec3(i + ivec3(0, 1, 1))), hash31(vec3(i + ivec3(1, 1, 1))));
	vec4 z = mix(low, high, f.z);
	return mix(mix(z.x, z.y, f.x), mix(z.z, z.w, f.x), f.y);
}

// One narrow wavering trickle with a heavier drop at its end. 0 inside, 1 outside.
float trickle(vec3 p, vec2 post, float run) {
	float down = (post_top - p.y) / run;
	vec2 aside = p.xz - post;
	if (down < 0.0 || down > 1.0 || length(aside) > 0.0125) {
		return 1.0;
	}
	float across = dot(aside, normalize(vec2(post.y, -post.x)));
	float waver = 0.0022 * sin(down * 9.0 + post.x * 40.0);
	float half_width = mix(0.0030, 0.0016, down) + 0.0016 * smoothstep(0.86, 0.95, down);
	return step(half_width, abs(across - waver));
}

// How much blood it takes to stain this point: 0 always, 1 never.
float stain(vec3 p) {
	if (p.y > ring_bottom) {
		if (length(p.xz) > 0.045 || p.y > chain_top) {
			return 1.0;
		}
		// Stretched downwards: it has run
		vec3 q = (p + 7.0) * vec3(1.0, 0.32, 1.0) * blood_scale;
		float smear = 0.7 * noise31(q) + 0.3 * noise31(q * 2.6);
		// Thins out up the chain
		return clamp(1.28 - smear + 0.35 * smoothstep(0.05, chain_top, p.y), 0.0, 1.0);
	}
	return min(trickle(p, post_a, post_run.x), trickle(p, post_b, post_run.y));
}

void vertex() {
	local_at = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float openness = clamp(lantern_open_factor, 0.0, 1.0);

	// The lantern hangs in front of the camera, so the light on its iron is drawn, not calculated: always from the upper left.
	// Scene lamps never touch it and cannot burn it out to white.
	float lit = dot(n, normalize(vec3(-0.35, 0.55, 0.75)));
	vec2 stroke = sin(vec2(FRAGCOORD.x + FRAGCOORD.y, FRAGCOORD.x - FRAGCOORD.y) * hatch_density * 0.85);
	float tone = base_darkness;
	if (lit > 0.48) {
		// Lit planes: wide strokes one way
		tone = mix(tone, bevel_tone, step(-0.35, stroke.x) * 0.75 * max(openness, 0.25));
	} else if (lit > 0.22) {
		// Planes turning away: only dots are left where two directions of strokes cross
		tone = mix(tone, bevel_tone * 0.75, step(0.15, min(stroke.x, stroke.y)) * max(openness, 0.2));
	}

	// The flame outlines the silhouette: stark white with the shutter open, a dim iron edge when it is closed
	float rim = rim_strength * pow(1.0 - max(dot(n, normalize(VIEW)), 0.0), rim_power);
	tone = mix(tone, mix(0.28, 1.0, openness), smoothstep(rim_threshold, rim_threshold + 0.14, rim));

	vec3 color = vec3(min(tone, 1.0));
	if (blood > 0.0 && is_stainable > 0.5 && stain(local_at) < blood) {
		color = blood_pigment * (stroke.x > 0.72 ? 0.55 : 1.0);
	}
	ALBEDO = color;
}
