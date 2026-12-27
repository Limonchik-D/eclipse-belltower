// Manga ink shared by manga_surface (stone, iron, wood) and manga_relief (sculpts with a normal map).
// fragment() fills v_paper through paper_response(), light() only compares.

// Everything that does not depend on the light is worked out once per pixel in fragment(), not again for each lightning lamp.
// A lamp turns the pixel into paper when reach * max(N.L * v_paper.x, v_paper.y) gets to 1: x is the hatched tone, y the rim highlight.
varying vec2 v_paper;

// The player's "hatching density": 1 is the drawing as intended, below it strokes thin out, above it they crowd.
global uniform float ink_density;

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

// normal is the smooth mesh normal in view space: the rim must follow the silhouette, not the relief.
vec2 paper_response(float tone, float rim, float density, vec2 pixel, vec3 normal, vec3 view) {
	// Screen-space coordinates for crisp, consistent manga nib hatching
	vec2 sp = pixel * density;
	// A trembling hand. Sines instead of noise: this runs on every pixel of the frame.
	float jitter = 0.4 * sin(sp.x * 0.17 + 1.9 * sin(sp.y * 0.13));
	// Two diagonals and tight horizontal shadow strokes
	float h1 = sin((sp.x + sp.y) * 0.78 + jitter);
	float h2 = sin((sp.x - sp.y) * 0.78 - jitter);
	float h3 = sin(sp.y * 1.12 + jitter * 0.65);
	// From clean white paper down to pure black ink: how much light this pixel needs to stay paper.
	// Tones nest: thin diagonal strokes, then cross hatching, then dense triple hatching.
	float needed = 0.50;
	if (h1 >= 0.22 && h2 >= 0.26 && h3 >= 0.32) {
		needed = 0.038;
	} else if (h1 >= -0.24 && h2 >= -0.20) {
		needed = 0.13;
	} else if (h1 >= -0.62) {
		needed = 0.28;
	}
	// The cross-hatch step stays put, the others spread away from it or draw closer
	needed = 0.13 * pow(needed / 0.13, ink_density);
	// Tone includes albedo, so mortar seams stay dark ink
	vec2 paper = vec2(tone / needed, 0.0);
	// Seinen manga white rim highlight on silhouettes, a slightly broken hand-inked line.
	// Flat faces get it unbroken: on a floor seen at a grazing angle the gaps turn into black specks that crawl as the player moves.
	float fresnel = pow(1.0 - max(dot(normal, view), 0.0), 3.0);
	bool is_curved = dot(fwidth(normal), vec3(1.0)) > 0.0005;
	paper.y = fresnel * rim / 0.20;
	if (is_curved) {
		paper.y *= step(0.18, noise2d(sp * 0.12));
	}
	return paper;
}
