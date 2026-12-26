shader_type canvas_item;

// Боль по краям кадра: алая штриховка пером, гуще к углам. Непрозрачные штрихи вместо заливки: алый не разбавляется до розового.

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 blood : source_color = vec3(0.45, 0.03, 0.03);
uniform float edge_start : hint_range(0.0, 1.0) = 0.80;

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(0.86, 0.94);
	float edge = smoothstep(edge_start, 1.25, length(p)) * strength;
	vec2 pixel = FRAGCOORD.xy;
	float stroke = 0.5 + 0.5 * sin((pixel.x + pixel.y) * 0.38 + 0.8 * sin(pixel.y * 0.07));
	float cross_stroke = 0.5 + 0.5 * sin((pixel.x - pixel.y) * 0.38 + 0.8 * sin(pixel.x * 0.06));
	float ink = max(step(1.0 - edge * 1.5, stroke), step(1.6 - edge * 1.5, cross_stroke));
	COLOR = vec4(blood, ink);
}
