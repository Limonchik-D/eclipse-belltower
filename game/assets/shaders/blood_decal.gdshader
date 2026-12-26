shader_type spatial;
// Blood on wet boards: a flat quad cut into a splash. Opaque, so manga_post sees it: ink until the wound, crimson after it.
render_mode diffuse_lambert, specular_disabled, ambient_light_disabled, fog_disabled, shadows_disabled;

// Pigment only: the final tone of the blood is blood_color in manga_post.
uniform vec3 pigment : source_color = vec3(0.60, 0.03, 0.03);
uniform float light_needed : hint_range(0.0, 1.0) = 0.12;
// Different for every splash, so that no two are alike.
instance uniform float seed = 0.0;

float hash11(float p) {
	return fract(sin(p * 91.345 + seed * 17.31) * 4375.85);
}

float wave(float a, float count, float shift) {
	float x = a * count;
	float cell = floor(x);
	float f = fract(x);
	return mix(hash11(mod(cell, count) + shift), hash11(mod(cell + 1.0, count) + shift), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float turn = atan(p.y, p.x) / TAU + 0.5;
	float reach = length(p);
	// A ragged pool: a small heart, thin tongues flung mostly to one side, fine teeth along the edge
	float fling = 0.35 + 0.65 * smoothstep(0.55, 0.0, abs(fract(turn - hash11(5.0) + 0.5) - 0.5));
	float tongue = pow(wave(turn, 23.0, 3.0), 4.0) * fling;
	float edge = 0.13 + 0.10 * wave(turn, 6.0, 11.0) + 0.05 * wave(turn, 41.0, 17.0) + 0.70 * tongue;
	bool is_blood = reach < edge;
	// Drops thrown the same way: many small ones, a few large
	for (int i = 0; i < 16; i++) {
		float k = float(i);
		float a = TAU * (hash11(5.0) - 0.5 + (hash11(k + 41.0) - 0.5) * mix(1.0, 0.35, hash11(k + 47.0)));
		vec2 out_dir = vec2(cos(a), sin(a));
		float far = mix(0.28, 0.94, hash11(k + 53.0));
		vec2 d = p - out_dir * far;
		// Stretched along the throw, the farther the longer
		d = vec2(dot(d, out_dir) * mix(0.8, 0.3, far), dot(d, vec2(-out_dir.y, out_dir.x)));
		is_blood = is_blood || length(d) < mix(0.008, 0.05, pow(hash11(k + 67.0), 3.0));
	}
	if (!is_blood) {
		discard;
	}
	ALBEDO = pigment;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(step(light_needed, ATTENUATION * LIGHT_COLOR.r * max(dot(NORMAL, LIGHT), 0.0))));
}
