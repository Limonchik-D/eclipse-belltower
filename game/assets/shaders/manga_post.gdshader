shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// Full-screen manga ink pass (Forward+). Lives on MangaPostProcess.tscn under the player camera.
// The quad is stretched in clip space, so it covers whichever camera is current, the editor view included.
// Expects linear tonemapping in the WorldEnvironment: this pass already outputs final paper/ink values.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, repeat_disable, filter_nearest;

group_uniforms ink;
uniform float ink_black_point : hint_range(0.0, 1.0) = 0.14;
uniform float ink_white_point : hint_range(0.0, 1.0) = 0.56;
uniform float edge_threshold : hint_range(0.05, 0.6) = 0.30;

group_uniforms contours;
uniform float contour_width : hint_range(0.5, 3.0) = 1.0;
uniform float depth_edge_threshold : hint_range(0.001, 0.3) = 0.05;
uniform float normal_edge_threshold : hint_range(0.02, 1.0) = 0.22;
// Pale scratched contours where there is no light: only nearby obstacles, never the whole hall.
uniform float dark_contour_tone : hint_range(0.0, 1.0) = 0.30;
uniform float dark_contour_near = 0.9;
uniform float dark_contour_far = 6.5;

group_uniforms paper;
uniform float paper_grain_strength : hint_range(0.0, 0.25) = 0.042;
uniform float ink_fleck_strength : hint_range(0.0, 0.2) = 0.014;

// The player's "hatching density", the same number manga_ink.gdshaderinc reads.
global uniform float ink_density;
#include "res://assets/shaders/ink_calibration.gdshaderinc"

group_uniforms accents;
uniform float red_accent_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 blood_color : source_color = vec3(0.46, 0.022, 0.022);
uniform float dawn_tint_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 dawn_color : source_color = vec3(1.0, 0.95, 0.86);

// The dawn streak of Act V. Only the sky may carry it: stone, earth and trees stay ink.
uniform float dawn_amber_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 amber_color : source_color = vec3(0.94, 0.80, 0.56);

group_uniforms runtime;
uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;
// Act IV, the funeral bell. Above zero the dark closes in from the edges of the frame, below zero it lets go.
uniform float dread : hint_range(-1.0, 1.0) = 0.0;

#include "res://assets/shaders/ink_noise.gdshaderinc"

vec3 to_srgb(vec3 c) {
	c = clamp(c, vec3(0.0), vec3(1.0));
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

// Same curve as to_linear for a grey value: one pow instead of three. Almost every pixel of the game is grey.
float grey_to_linear(float c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, 2.4), step(0.04045, c));
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float brightness(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// Weak light sinks into solid ink, strong light burns out to blank paper.
float ink_response(vec3 linear_color) {
	return smoothstep(0.0, 0.85, brightness(linear_color));
}

float ink_at(vec2 uv) {
	return ink_response(textureLod(screen_tex, uv, 0.0).rgb);
}

// Thin contours where light meets shadow and along the mortar: a Sobel operator over the ink tones, folded into its two diagonals and two axes.
float tone_contour(vec2 uv, vec2 px, vec2 pixel) {
	// The pen trembles by a fraction of a pixel
	vec2 cell = floor(pixel * 0.65);
	vec2 at = uv + (vec2(ink_random(cell), ink_random(cell + 17.0)) - 0.5) * 0.1125 * px;
	vec2 r = px * 0.85;

	float falling = ink_at(at + r) - ink_at(at - r);
	float rising = ink_at(at + vec2(r.x, -r.y)) - ink_at(at + vec2(-r.x, r.y));
	float across = ink_at(at + vec2(r.x, 0.0)) - ink_at(at - vec2(r.x, 0.0));
	float down = ink_at(at + vec2(0.0, r.y)) - ink_at(at - vec2(0.0, r.y));
	vec2 slope = vec2(falling + rising, falling - rising) + 2.0 * vec2(across, down);
	return smoothstep(edge_threshold, edge_threshold + 0.26, length(slope));
}

vec3 view_normal(vec2 uv) {
	return normalize(textureLod(normal_tex, uv, 0.0).xyz * 2.0 - 1.0);
}

float view_distance(vec2 uv, float raw_depth, mat4 inv_projection) {
	vec4 v = inv_projection * vec4(uv * 2.0 - 1.0, raw_depth, 1.0);
	return -v.z / v.w;
}

void vertex() {
	// UV-based so the quad itself can stay tiny and not get in the way of clicks in the editor.
	POSITION = vec4(UV * 2.0 - 1.0, 1.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / VIEWPORT_SIZE;

	vec3 scene_linear = textureLod(screen_tex, uv, 0.0).rgb;
	float mc = ink_response(scene_linear);
	if (dread != 0.0) {
		vec2 off_centre = uv * 2.0 - 1.0;
		mc *= 1.0 - dread * mix(0.35, 1.0, smoothstep(0.05, 0.9, dot(off_centre, off_centre)));
	}

	// --- Geometry contours: silhouettes from depth, creases from normals ---
	vec2 g = px * contour_width * max(1.0, VIEWPORT_SIZE.y / 720.0);
	vec2 u_l = uv - vec2(g.x, 0.0);
	vec2 u_r = uv + vec2(g.x, 0.0);
	vec2 u_u = uv - vec2(0.0, g.y);
	vec2 u_d = uv + vec2(0.0, g.y);
	float d_c = textureLod(depth_tex, uv, 0.0).r;
	float d_l = textureLod(depth_tex, u_l, 0.0).r;
	float d_r = textureLod(depth_tex, u_r, 0.0).r;
	float d_u = textureLod(depth_tex, u_u, 0.0).r;
	float d_d = textureLod(depth_tex, u_d, 0.0).r;
	// Raw depth is linear across any flat surface, so this is zero on floors even at grazing angles.
	float d_ref = max(d_c, 1e-6);
	float depth_bend = max(abs(d_l + d_r - 2.0 * d_c), abs(d_u + d_d - 2.0 * d_c)) / d_ref;
	float depth_edge = smoothstep(depth_edge_threshold, depth_edge_threshold * 2.0, depth_bend);
	float n_diff = max(1.0 - dot(view_normal(u_l), view_normal(u_r)), 1.0 - dot(view_normal(u_u), view_normal(u_d)));
	float normal_edge = smoothstep(normal_edge_threshold, normal_edge_threshold * 1.8, n_diff);
	float geo_edge = max(depth_edge, normal_edge);

	// --- Blood: the only colour the scene may contain ---
	float blood_mask = 0.0;
	float blood_light = 0.0;
	float amber = 0.0;
	if (dawn_amber_intensity > 0.0 && d_c <= 0.0) {
		amber = clamp((scene_linear.r - scene_linear.b) / max(scene_linear.r, 0.001) / 0.64, 0.0, 1.0) * dawn_amber_intensity;
	} else if (scene_linear.r > max(scene_linear.g, scene_linear.b) + 0.002) {
		vec3 scene = to_srgb(scene_linear);
		blood_mask = smoothstep(0.15, 0.35, scene.r - max(scene.g, scene.b));
		blood_light = scene.r;
	}

	// --- Ink / paper quantization ---
	float mono = smoothstep(ink_black_point, ink_white_point, mc);
	// On dark tones the contour would drown anyway, and eight samples are the dearest part of the pass
	if (mc > 0.34) {
		mono *= 1.0 - 0.88 * tone_contour(uv, px, FRAGCOORD.xy);
	}
	mono *= 1.0 - 0.92 * geo_edge;
	// Without the accent blood reads as plain black ink
	mono *= 1.0 - 0.9 * blood_mask;

	// Pale contours in the dark, fading out with distance
	if (geo_edge > 0.0) {
		float light_around = brightness(to_srgb(textureLod(screen_tex, uv, 3.0).rgb));
		float darkness = 1.0 - smoothstep(0.03, 0.16, light_around);
		float nearest = max(d_c, max(max(d_l, d_r), max(d_u, d_d)));
		float dist = view_distance(uv, nearest, INV_PROJECTION_MATRIX);
		float reach = smoothstep(dark_contour_near * 0.8, dark_contour_near, dist) * (1.0 - smoothstep(dark_contour_far * 0.35, dark_contour_far, dist));
		float scratch = 0.65 + 0.35 * step(0.25, ink_random(floor(FRAGCOORD.xy * 0.5)));
		mono = max(mono, geo_edge * darkness * reach * scratch * dark_contour_tone);
	}

	// --- Paper ---
	// Loose grain and long fibres laid across the sheet, four pixels wide. They show on paper, solid ink hides them.
	float grain = ink_random(FRAGCOORD.xy) - 0.5;
	float fiber = 0.5 * sin(FRAGCOORD.y * 0.55 + TAU * ink_random(vec2(floor(FRAGCOORD.x * 0.25), 3.0)));
	float paper_tex = mix(fiber, grain, 0.6) * paper_grain_strength * ink_density * smoothstep(0.04, 0.35, mono);
	// Rare specks: ink dust on clean paper, bare paper in solid ink
	float speck = ink_random(FRAGCOORD.xy + vec2(91.0, 47.0));
	float dust = ink_fleck_strength * ink_density;
	if (mono > 0.80 && speck < dust * 0.06) {
		mono = 0.72;
	} else if (mono < 0.05 && speck > 1.0 - dust * 0.012) {
		mono = 0.42;
	}

	// The sheet darkens towards its corners
	vec2 to_corner = (uv - 0.5) * vec2(1.1, 1.3);
	float vignette = max(1.0 - 0.42 * dot(to_corner, to_corner), 0.28);

	float ink = clamp(mono + paper_tex, 0.0, 1.0) * vignette;
	ink = calibrate(min(ink * (1.0 + 0.12 * lightning_flash), 1.0));

	// --- Colour accents. At 0.0 both leave the frame strictly grey ---
	vec3 color = vec3(grey_to_linear(ink));
	if (dawn_tint_intensity > 0.0 || blood_mask * red_accent_intensity > 0.0) {
		vec3 dawn = mix(vec3(1.0), to_srgb(dawn_color), dawn_tint_intensity * smoothstep(0.3, 1.0, ink));
		vec3 blood = to_srgb(blood_color) * mix(0.5, 1.0, smoothstep(0.38, 0.60, blood_light)) * (1.0 + paper_tex) * vignette;
		color = to_linear(mix(vec3(ink) * dawn, blood, blood_mask * red_accent_intensity * (1.0 - geo_edge * 0.8)));
	}

	if (amber > 0.0) {
		color = to_linear(vec3(ink) * mix(vec3(1.0), to_srgb(amber_color), amber));
	}

	ALBEDO = color;
}
