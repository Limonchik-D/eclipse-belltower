shader_type canvas_item;

uniform float center_alpha : hint_range(0.0, 1.0) = 0.56;
uniform float mid_alpha : hint_range(0.0, 1.0) = 0.26;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.74;
uniform float center_inner : hint_range(0.0, 0.5) = 0.22;
uniform float center_radius : hint_range(0.05, 0.95) = 0.58;
uniform float edge_start : hint_range(0.2, 1.0) = 0.42;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	// Soft elliptical radial scrim behind central title, hints, and button
	vec2 center_uv = vec2(uv.x * 0.92, uv.y * 1.38);
	float c_dist = length(center_uv);
	float center_mask = 1.0 - smoothstep(center_inner, max(center_radius, center_inner + 0.05), c_dist);

	// Soft dark edge vignette around viewport borders
	float e_dist = length(uv * vec2(1.35, 1.45));
	float edge_mask = smoothstep(edge_start, 0.96, e_dist);

	float alpha = mix(mid_alpha, edge_alpha, edge_mask);
	alpha = max(alpha, center_mask * center_alpha);
	COLOR = vec4(0.0, 0.0, 0.0, clamp(alpha, 0.0, 1.0));
}
