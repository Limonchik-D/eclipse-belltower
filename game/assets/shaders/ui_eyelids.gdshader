shader_type canvas_item;

// Веки героя: чёрное поле расходится миндалевидной щелью, край заштрихован тушью.

// 0 — глаза закрыты, 1 — открыты полностью.
uniform float openness : hint_range(0.0, 1.0) = 0.0;
uniform float softness : hint_range(0.05, 1.0) = 0.42;
uniform float hatch_step_px : hint_range(3.0, 24.0) = 9.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float opening = mix(-softness, 1.0 + softness + 0.6, openness) - 0.6 * p.x * p.x;
	float shade = smoothstep(-softness, 0.0, abs(p.y) - opening);
	float line = abs(fract((FRAGCOORD.x + FRAGCOORD.y) / hatch_step_px) * 2.0 - 1.0) * 0.96 + 0.02;
	COLOR = vec4(0.0, 0.0, 0.0, smoothstep(line - 0.12, line + 0.12, shade * 1.24 - 0.12));
}
