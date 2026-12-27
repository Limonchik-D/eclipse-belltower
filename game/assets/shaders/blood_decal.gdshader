shader_type spatial;
// Blood on wet boards: a flat quad cut into a splash. Opaque, so manga_post sees it: ink until the wound, crimson after it.
// Drawn as a manga plate: an uneven ink contour, cross-hatching towards the edge, grain and a clotted heart.
render_mode diffuse_lambert, specular_disabled, ambient_light_disabled, fog_disabled, shadows_disabled;

// Pigment only: the final tone of the blood is blood_color in manga_post.
uniform vec3 pigment : source_color = vec3(0.60, 0.03, 0.03);
// Tone of the clotted heart against the wet rim. manga_post reads it as the depth of the crimson.
uniform float clot_tone : hint_range(0.0, 1.0) = 0.66;
uniform float hatch_step = 0.075;
uniform float grain_strength : hint_range(0.0, 0.5) = 0.30;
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

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Pen strokes, soft where they get finer than a pixel. 1 is ink.
float strokes(float x, float width) {
	float f = abs(fract(x) - 0.5) * 2.0;
	float blur = clamp(fwidth(x) * 2.0, 0.001, 1.0);
	return smoothstep(1.0 - width - blur, 1.0 - width + blur, f) * (1.0 - smoothstep(0.5, 1.0, blur));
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
	// How deep inside the pool: 0 at the edge, 1 in the heart
	float depth = clamp(1.0 - reach / edge, 0.0, 1.0);
	float contour = (0.006 + 0.022 * wave(turn, 29.0, 71.0)) * step(0.12, wave(turn, 13.0, 83.0));
	float ink = step(edge - contour, reach);
	// Drops thrown the same way: many small ones, a few large
	for (int i = 0; i < 16; i++) {
		float k = float(i);
		float a = TAU * (hash11(5.0) - 0.5 + (hash11(k + 41.0) - 0.5) * mix(1.0, 0.35, hash11(k + 47.0)));
		vec2 out_dir = vec2(cos(a), sin(a));
		float far = mix(0.28, 0.94, hash11(k + 53.0));
		vec2 d = p - out_dir * far;
		// Stretched along the throw, the farther the longer
		d = vec2(dot(d, out_dir) * mix(0.8, 0.3, far), dot(d, vec2(-out_dir.y, out_dir.x)));
		float size = mix(0.008, 0.05, pow(hash11(k + 67.0), 3.0));
		if (length(d) < size) {
			is_blood = true;
			// Ink only on the shaded side of a drop
			ink = step(size * 0.72, length(d + vec2(0.0, size * 0.25)));
			depth = 0.5;
		}
	}
	if (!is_blood) {
		discard;
	}
	float wobble = 0.35 * wave(p.x * 0.5 + 0.5, 9.0, 23.0);
	float hatch = strokes((p.x + p.y) / hatch_step + wobble, 0.30) * smoothstep(0.75, 0.45, depth);
	hatch = max(hatch, strokes((p.x - p.y) / hatch_step - wobble, 0.26) * smoothstep(0.42, 0.2, depth));
	float tone = mix(1.0, clot_tone, smoothstep(0.25, 0.75, depth));
	tone *= 1.0 - grain_strength * hash21(floor(UV * 200.0) + seed);
	ALBEDO = pigment * tone * (1.0 - 0.94 * max(hatch * 0.8, ink));
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(step(light_needed, ATTENUATION * LIGHT_COLOR.r * max(dot(NORMAL, LIGHT), 0.0))));
}
