shader_type spatial;
// No ambient light and no fog anywhere in the game, but the engine still pays for both on every pixel: about 18 % of the frame on a GT 1030.
render_mode diffuse_lambert, specular_disabled, ambient_light_disabled, fog_disabled;

uniform float base_tone : hint_range(0.0, 1.0) = 0.82;
uniform float stone_blocks : hint_range(0.0, 1.0) = 0.0;
uniform float block_scale : hint_range(0.5, 6.0) = 1.6;
uniform float iron_grain : hint_range(0.0, 1.0) = 0.0;
uniform float hatch_density : hint_range(0.4, 3.0) = 1.15;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.95;
uniform float emissive_white : hint_range(0.0, 2.0) = 0.0;
// White for everything except blood: MangaPostProcess is what decides whether red reaches the screen.
uniform vec3 ink_tint : source_color = vec3(1.0);

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Triplanar stone block seams & distressed ink cracks
float stone_ink_pattern(vec3 wp, vec3 wn) {
	vec3 an = abs(wn);
	vec2 uv;
	if (an.y > an.x && an.y > an.z) {
		uv = wp.xz;
	} else if (an.x > an.z) {
		uv = wp.zy;
	} else {
		uv = wp.xy;
	}
	vec2 p = uv * block_scale;
	// Brick-like staggered stone courses
	float row = floor(p.y);
	p.x += mod(row, 2.0) * 0.5;
	// Hand-drawn subtle wobble on mortar lines
	float wobble = (noise2d(p * 3.2) - 0.5) * 0.04;
	vec2 f = fract(p + wobble);
	float mortar_x = smoothstep(0.0, 0.032, f.x) * smoothstep(0.0, 0.032, 1.0 - f.x);
	float mortar_y = smoothstep(0.0, 0.038, f.y) * smoothstep(0.0, 0.038, 1.0 - f.y);
	float mortar = mortar_x * mortar_y;
	// Subtle per-block tone variation without coarse noisy dark blotches on bright faces
	float blk_tone = 0.92 + 0.08 * hash21(floor(p));
	float pit = smoothstep(0.14, 0.30, noise2d(uv * 14.0));
	return mix(0.12, blk_tone * (0.97 + 0.03 * pit), mortar);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float tone = base_tone;
	if (stone_blocks > 0.01) {
		float sp = stone_ink_pattern(v_world_pos, v_world_normal);
		tone *= mix(1.0, sp, stone_blocks);
	}
	if (iron_grain > 0.01) {
		float scratch = noise2d(v_world_pos.xy * 18.0 + v_world_pos.z * 11.0);
		tone *= mix(1.0, 0.78 + 0.25 * scratch, iron_grain);
	}
	ALBEDO = tone * ink_tint;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	if (emissive_white > 0.01) {
		EMISSION = vec3(emissive_white);
	}
}

void light() {
	float ndotl = max(dot(NORMAL, LIGHT), 0.0);
	float light_mag = length(LIGHT_COLOR) * 0.57735;
	float raw_lit = ndotl * ATTENUATION * light_mag;

	// Screen-space coordinates for crisp, consistent manga nib hatching
	vec2 sp = FRAGCOORD.xy * hatch_density;
	float jitter = (noise2d(sp * 0.06) - 0.5) * 0.95;

	// Layer 1: Diagonal 45-degree fine nib strokes
	float h1 = sin((sp.x + sp.y) * 0.78 + jitter);
	// Layer 2: Cross-hatch -45-degree nib strokes
	float h2 = sin((sp.x - sp.y) * 0.78 - jitter);
	// Layer 3: Tight horizontal shadow strokes
	float h3 = sin(sp.y * 1.12 + jitter * 0.65);

	// Modulate lighting by albedo tone (mortar seams stay dark ink)
	float lum = raw_lit * ALBEDO.r;

	float ink = 0.0;
	if (lum > 0.50) {
		// Clean stark white highlight paper without coarse black speckle blotches
		ink = 1.0;
	} else if (lum > 0.28) {
		// Mid-high: clean thin parallel diagonal ink hatching
		ink = step(-0.62, h1);
	} else if (lum > 0.13) {
		// Mid-dark: crisp manga cross-hatching (both diagonals)
		float line_a = step(-0.24, h1);
		float line_b = step(-0.20, h2);
		ink = line_a * line_b;
	} else if (lum > 0.038) {
		// Deep shadow: dense triple cross-hatch fading into pure black
		float line_a = step(0.22, h1);
		float line_b = step(0.26, h2);
		float line_c = step(0.32, h3);
		ink = line_a * line_b * line_c;
	} else {
		// Total deep pure black ink
		ink = 0.0;
	}

	// Dramatic seinen manga white rim highlight on silhouettes catching lantern or lightning light
	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	float rim_signal = fresnel * ATTENUATION * light_mag * rim_strength;
	if (rim_signal > 0.20) {
		// Slightly broken hand-inked rim line
		float rim_break = step(0.18, noise2d(sp * 0.12));
		ink = max(ink, rim_break);
	}

	// Output stark monochrome luminance
	// Ink does not add up: several lights must not wash out seams and hatching
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(ink));
}
