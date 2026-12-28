// Manga ink shared by manga_surface (stone, iron, wood) and manga_relief (sculpts with a normal map).
// fragment() fills v_paper through paper_response(), light() only compares.

// Everything that does not depend on the light is worked out once per pixel in fragment(), not again for each lightning lamp.
// A lamp turns the pixel into paper when reach * max(N.L * v_paper.x, v_paper.y) gets to 1: x is the hatched tone, y the rim highlight.
varying vec2 v_paper;

// The player's "hatching density": 1 is the drawing as intended, below it strokes thin out, above it they crowd.
global uniform float ink_density;

#include "res://assets/shaders/ink_noise.gdshaderinc"

// normal is the smooth mesh normal in view space: the rim must follow the silhouette, not the relief.
vec2 paper_response(float tone, float rim, float density, vec2 pixel, vec3 normal, vec3 view) {
	// The nib works in screen space: strokes keep their width at any distance
	vec2 sp = pixel * density;
	// A trembling hand. Sines instead of noise: this runs on every pixel of the frame.
	float tremble = 0.4 * sin(sp.x * 0.17 + 1.9 * sin(sp.y * 0.13));
	// x and y are the two diagonals, z the tight horizontal strokes of deep shadow. Minus one is the middle of a stroke, one the paper between them.
	vec3 stroke = sin(vec3((sp.x + sp.y) * 0.78 + tremble, (sp.x - sp.y) * 0.78 - tremble, sp.y * 1.12 + tremble * 0.65));
	// How much light this pixel needs to stay paper. The darker the tone, the more strokes lie on it, and each layer covers the previous one.
	float needed = 0.038;
	if (stroke.x < -0.62) {
		needed = 0.50;
	} else if (stroke.x < -0.24 || stroke.y < -0.20) {
		needed = 0.28;
	} else if (any(lessThan(stroke, vec3(0.22, 0.26, 0.32)))) {
		needed = 0.13;
	}
	// The cross-hatch step stays put, the others spread away from it or draw closer
	needed = 0.13 * pow(needed / 0.13, ink_density);
	// Tone includes albedo, so mortar seams stay dark ink
	vec2 paper = vec2(tone / needed, 0.0);
	// White line along the silhouette, slightly broken, as if the hand lifted the pen.
	// Flat faces get it unbroken: on a floor seen at a grazing angle the gaps turn into black specks that crawl as the player moves.
	float fresnel = pow(1.0 - max(dot(normal, view), 0.0), 3.0);
	bool is_curved = dot(fwidth(normal), vec3(1.0)) > 0.0005;
	paper.y = fresnel * rim / 0.20;
	if (is_curved) {
		paper.y *= step(0.18, ink_cloud(sp * 0.12));
	}
	return paper;
}
