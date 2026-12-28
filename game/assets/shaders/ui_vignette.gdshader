shader_type canvas_item;
// Ink poured over the picture under the menu: a dense spot behind the text, a lighter wash around it, dark borders of the sheet.

uniform float center_alpha : hint_range(0.0, 1.0) = 0.56;
uniform float mid_alpha : hint_range(0.0, 1.0) = 0.26;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.74;
uniform float center_inner : hint_range(0.0, 0.5) = 0.22;
uniform float center_radius : hint_range(0.05, 0.95) = 0.58;
uniform float edge_start : hint_range(0.2, 1.0) = 0.42;

void fragment() {
	vec2 from_centre = UV - 0.5;
	// Both spots are ellipses: the text block is wider than it is tall
	float to_text = length(from_centre * vec2(0.92, 1.38));
	float to_border = length(from_centre * vec2(1.35, 1.45));
	float spot = center_alpha * (1.0 - smoothstep(center_inner, max(center_radius, center_inner + 0.05), to_text));
	float wash = mix(mid_alpha, edge_alpha, smoothstep(edge_start, 0.96, to_border));
	COLOR = vec4(vec3(0.0), max(spot, wash));
}
