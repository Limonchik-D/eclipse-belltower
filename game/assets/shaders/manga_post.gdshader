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

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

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

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// Film-like response the prototype got from ACES: crushes weak light into solid ink.
float ink_response(vec3 linear_color) {
	return smoothstep(0.0, 0.85, luma(linear_color));
}

float screen_luma(vec2 uv) {
	return ink_response(textureLod(screen_tex, uv, 0.0).rgb);
}

// Luminance Sobel: shadow borders and mortar seams
float luminance_edge(vec2 uv, vec2 px, vec2 pixel) {
	// Subtle hand-drawn nib wobble for the thin luminance contours
	vec2 cell = floor(pixel * 0.65);
	vec2 wobble = (vec2(hash12(cell), hash12(cell + 17.3)) - 0.5) * 0.25;
	vec2 s_uv = uv + wobble * px * 0.45;
	vec2 st = px * 0.85;

	float tl = screen_luma(s_uv + vec2(-st.x, -st.y));
	float tc = screen_luma(s_uv + vec2(0.0, -st.y));
	float tr = screen_luma(s_uv + vec2(st.x, -st.y));
	float ml = screen_luma(s_uv + vec2(-st.x, 0.0));
	float mr = screen_luma(s_uv + vec2(st.x, 0.0));
	float bl = screen_luma(s_uv + vec2(-st.x, st.y));
	float bc = screen_luma(s_uv + vec2(0.0, st.y));
	float br = screen_luma(s_uv + vec2(st.x, st.y));
	float gx = -tl - 2.0 * ml - bl + tr + 2.0 * mr + br;
	float gy = -tl - 2.0 * tc - tr + bl + 2.0 * bc + br;
	return smoothstep(edge_threshold, edge_threshold + 0.26, sqrt(gx * gx + gy * gy));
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
	if (mc > 0.34) {
		mono = mix(mono, 0.0, luminance_edge(uv, px, FRAGCOORD.xy) * 0.88);
	}
	mono = mix(mono, 0.0, geo_edge * 0.92);
	// Without the accent blood reads as plain black ink
	mono *= 1.0 - 0.9 * blood_mask;

	// Pale contours in the dark, fading out with distance
	if (geo_edge > 0.0) {
		float light_around = luma(to_srgb(textureLod(screen_tex, uv, 3.0).rgb));
		float darkness = 1.0 - smoothstep(0.03, 0.16, light_around);
		float nearest = max(d_c, max(max(d_l, d_r), max(d_u, d_d)));
		float dist = view_distance(uv, nearest, INV_PROJECTION_MATRIX);
		float reach = smoothstep(dark_contour_near * 0.8, dark_contour_near, dist) * (1.0 - smoothstep(dark_contour_far * 0.35, dark_contour_far, dist));
		float scratch = 0.65 + 0.35 * step(0.25, hash12(floor(FRAGCOORD.xy * 0.5)));
		mono = max(mono, geo_edge * darkness * reach * scratch * dark_contour_tone);
	}

	// --- Paper ---
	float grain = hash12(FRAGCOORD.xy) - 0.5;
	float fiber = sin(FRAGCOORD.y * 0.55 + hash12(vec2(floor(FRAGCOORD.x * 0.25), 3.1)) * 6.28) * 0.5;
	float paper_tex = (grain * 0.6 + fiber * 0.4) * paper_grain_strength * ink_density * smoothstep(0.04, 0.35, mono);
	float grit = hash12(FRAGCOORD.xy + 91.7);
	float flecks = ink_fleck_strength * ink_density;
	if (mono > 0.80 && grit < flecks * 0.06) {
		mono = 0.72;
	} else if (mono < 0.05 && grit > 1.0 - flecks * 0.012) {
		mono = 0.42;
	}

	// Dark ink vignette
	vec2 centered = (uv * 2.0 - 1.0) * vec2(0.55, 0.65);
	float vignette = clamp(1.0 - dot(centered, centered) * 0.42, 0.28, 1.0);

	float ink = clamp(mono + paper_tex, 0.0, 1.0) * vignette;
	ink = calibrate(clamp(ink + lightning_flash * 0.12 * ink, 0.0, 1.0));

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
