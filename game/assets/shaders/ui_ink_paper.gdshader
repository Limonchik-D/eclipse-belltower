shader_type canvas_item;
// Deep black sheet of the credits: faint paper fibres and grain, strictly grey.

uniform float grain : hint_range(0.0, 0.2) = 0.030;
uniform float fiber : hint_range(0.0, 0.2) = 0.022;
// The sheet is a little paler in the middle and sinks into solid ink at the edges.
uniform float glow : hint_range(0.0, 0.2) = 0.030;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 at = floor(FRAGCOORD.xy);
	vec2 off = UV - 0.5;
	float middle = 1.0 - smoothstep(0.05, 0.62, length(off * vec2(1.0, 1.15)));
	float dots = hash12(at) * grain;
	float threads = step(0.86, hash12(vec2(floor(at.x / 23.0 + hash12(vec2(at.y, 5.0)) * 9.0), at.y))) * fiber;
	COLOR = vec4(vec3((glow + dots + threads) * mix(0.25, 1.0, middle)), 1.0);
}
