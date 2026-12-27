shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled, fog_disabled;

// Cold shaft of light from the breach in the clouds down to the ridge, the false miracle of Act IV. Pure grey, lights nothing by itself.
// Same principle as rose_beam: drawn after the manga post pass. The gargoyle stands in front and stays a solid black silhouette.
// Only the far wall of the cone is drawn, so whoever stands inside the shaft still covers it.
// The cone is only a stencil. Everything is drawn by how far the view ray passes from its axis, so the cone itself has no visible edge.

uniform float brightness : hint_range(0.0, 1.0) = 0.62;
// Size of the CylinderMesh: x — radius at the ridge, y — radius at the clouds, z — height, metres.
uniform vec3 cone = vec3(3.0, 5.0, 60.0);
// Even glow between the rays, against 1.0 in the middle of the brightest ray.
uniform float haze : hint_range(0.0, 1.0) = 0.16;
uniform float drift_speed = 0.13;
uniform float hatch_step = 5.0;
uniform float hatch_strength : hint_range(0.0, 1.0) = 0.65;
// Rain and spray lit from behind inside the shaft.
uniform float spray_tone : hint_range(0.0, 1.0) = 0.5;
uniform float spray_speed = 11.0;
instance uniform float strength : hint_range(0.0, 1.0) = 0.0;

const int RAYS = 7;

varying vec3 local;
varying flat vec3 eye;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	local = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 ray = local - eye;
	float flat_length = max(length(ray.xz), 0.0001);
	// Where the view ray passes closest to the axis: across (metres) and along it (0 at the ridge, 1 at the clouds)
	float across = dot(eye.xz, vec2(-ray.z, ray.x)) / flat_length;
	float along = clamp((eye.y - dot(eye.xz, ray.xz) / (flat_length * flat_length) * ray.y) / cone.z + 0.5, 0.0, 1.0);
	float side = across / mix(cone.x, cone.y, along);
	float window = max(1.0 - side * side, 0.0);
	window *= window;

	float light = haze * smoothstep(0.0, 0.5, strength);
	for (int i = 0; i < RAYS; i++) {
		float n = float(i);
		float seed = hash21(vec2(n, 3.1));
		float centre = -0.72 + 0.24 * n + 0.14 * (seed - 0.5) + 0.05 * sin(TIME * drift_speed * (0.7 + seed) + n * 1.9);
		float width = mix(0.035, 0.12, hash21(vec2(n, 7.7)));
		float gain = mix(0.45, 1.0, hash21(vec2(n, 1.3))) * (0.85 + 0.15 * sin(TIME * 0.31 + n * 2.4));
		// The rays go out one after another, not all at once
		float out_at = 0.7 * hash21(vec2(n, 5.9));
		float off = (side - centre) / width;
		light += gain * exp(-off * off) * smoothstep(out_at, out_at + 0.3, strength);
	}
	light = min(light, 1.0) * window;

	// Pen hatching where the light is neither full nor gone
	float scale = max(1.0, VIEWPORT_SIZE.y / 720.0);
	float stroke = smoothstep(0.35, 0.6, abs(fract((FRAGCOORD.x + FRAGCOORD.y * 0.6) / (hatch_step * scale)) * 2.0 - 1.0));
	float half_shade = smoothstep(0.04, 0.2, light) * (1.0 - smoothstep(0.45, 0.75, light));
	light *= 1.0 - hatch_strength * half_shade * (1.0 - stroke);

	// Needles of rain: thin, short, only here
	vec2 cell = vec2(side * 34.0, along * cone.z * 0.55 + TIME * spray_speed * 0.55);
	cell.y += hash21(vec2(floor(cell.x), 2.0)) * 17.0;
	float needle = step(0.86, hash21(floor(cell))) * (1.0 - smoothstep(0.12, 0.3, abs(fract(cell.x) - 0.5))) * smoothstep(0.0, 0.3, fract(cell.y)) * (1.0 - smoothstep(0.3, 0.75, fract(cell.y)));
	light += needle * spray_tone * window * strength * (1.0 - smoothstep(0.25, 0.6, along));

	float ends = 1.0 - smoothstep(0.86, 1.0, along);
	// Near the eye the shaft must not flood the screen
	float near = smoothstep(1.5, 7.0, -VERTEX.z);
	ALBEDO = vec3(1.0);
	ALPHA = clamp(brightness * light * ends * near, 0.0, 1.0);
}
