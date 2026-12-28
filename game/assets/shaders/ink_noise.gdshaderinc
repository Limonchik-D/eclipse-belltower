// Randomness for the whole ink kit: paper grain, broken strokes, stone wobble. One source instead of a copy in every shader.

// 0..1, the same for the same cell. Two irrational steps scatter neighbouring cells, two foldings erase the lattice they leave.
float ink_random(vec2 cell) {
	vec2 scatter = fract(cell * vec2(0.7548777, 0.5698403));
	float folded = fract((scatter.x + 26.7) * (scatter.y + 61.3));
	return fract((folded + scatter.x + 3.7) * (folded + scatter.y + 5.3) * 11.9);
}

// The same randomness poured smoothly between the corners of a cell.
float ink_cloud(vec2 at) {
	vec2 cell = floor(at);
	vec2 ease = smoothstep(vec2(0.0), vec2(1.0), at - cell);
	vec2 near = vec2(ink_random(cell), ink_random(cell + vec2(0.0, 1.0)));
	vec2 far = vec2(ink_random(cell + vec2(1.0, 0.0)), ink_random(cell + vec2(1.0, 1.0)));
	vec2 across = mix(near, far, ease.x);
	return mix(across.x, across.y, ease.y);
}
