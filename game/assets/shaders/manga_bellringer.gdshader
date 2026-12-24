shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, ambient_light_disabled, fog_disabled;

uniform float rim_strength : hint_range(0.0, 10.0) = 4.5;
uniform float rim_power : hint_range(1.0, 5.0) = 2.0;
uniform float rim_threshold : hint_range(0.01, 0.5) = 0.075;
uniform float fold_hatch_threshold : hint_range(0.05, 1.0) = 0.28;
uniform float hatch_density : hint_range(0.4, 3.0) = 1.2;
// Baked from the high-poly sculpt. Feeds both the hatching below and the normal contours in manga_post.
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform float normal_depth : hint_range(0.0, 2.0) = 1.0;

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

void fragment() {
	// Keep ALBEDO at 1.0 so DIFFUSE_LIGHT outputs true stark 0.0 (pure black ink) or 1.0 (stark white rim highlight)
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
}

void light() {
	float ndotl = max(dot(NORMAL, LIGHT), 0.0);
	float light_mag = length(LIGHT_COLOR) * 0.57735;
	float atten_lit = ATTENUATION * light_mag;
	float raw_lit = ndotl * atten_lit;

	vec2 sp = FRAGCOORD.xy * hatch_density;
	float jitter = (noise2d(sp * 0.07) - 0.5) * 0.85;
	float h1 = sin((sp.x + sp.y) * 0.82 + jitter);
	float h2 = sin((sp.x - sp.y) * 0.82 - jitter);

	// Tattered black robes stay deep ink black with dramatic dark-manga cross-hatch highlights only on strongly lit folds
	float ink = 0.0;
	if (raw_lit > fold_hatch_threshold * 1.9) {
		ink = step(0.42, h1) * step(0.10, h2);
	} else if (raw_lit > fold_hatch_threshold) {
		ink = step(0.68, h1) * step(0.55, h2);
	}

	// Stark white ink rim highlights/outlines on hood, shoulders, arms, and tattered cloak
	// Uses abs(dot(NORMAL, VIEW)) so grazing edges catch crisp white ink in both lantern light and lightning flashes
	float fresnel = pow(1.0 - abs(dot(NORMAL, VIEW)), rim_power);
	float rim_signal = fresnel * atten_lit * rim_strength;
	if (rim_signal > rim_threshold) {
		float rim_break = step(0.08, noise2d(sp * 0.14));
		ink = max(ink, rim_break);
	}

	// Ink does not add up: several lights must not wash out seams and hatching
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(ink));
}
