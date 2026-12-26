shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Cold shaft of light from the rent in the clouds down to the ridge, the false miracle of Act IV. Pure grey, lights nothing by itself.
// Same principle as rose_beam: drawn after the manga post pass. The gargoyle stands in front and stays a solid black silhouette.

uniform float brightness : hint_range(0.0, 1.0) = 0.34;
// Higher — the shaft is dense in the middle and melts towards the silhouette.
uniform float edge_softness : hint_range(0.2, 4.0) = 0.8;
uniform float ray_count : hint_range(4.0, 80.0) = 16.0;
instance uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float facing = pow(abs(dot(NORMAL, VIEW)), edge_softness);
	// CylinderMesh: UV.x goes around the shaft, UV.y along it, from the clouds (0) to the ridge (0.5: the rest is for the caps)
	float ray = 0.78 + 0.22 * sin(UV.x * TAU * ray_count + 1.7 * sin(UV.x * TAU * 5.0) + TIME * 0.35);
	float ends = smoothstep(0.0, 0.35, UV.y);
	// Near the eye the shaft must not flood the screen
	float near = smoothstep(1.5, 7.0, -VERTEX.z);
	ALBEDO = vec3(1.0);
	ALPHA = brightness * strength * facing * ray * ends * near;
}
