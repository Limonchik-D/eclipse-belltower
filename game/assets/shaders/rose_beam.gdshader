shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Shaft of light from the Rose Window to a floor slab. Pure white, lights nothing by itself.
// Drawn after the manga post pass, so its strokes are its own: fine rays along the shaft.

uniform float brightness : hint_range(0.0, 1.0) = 0.34;
// Higher — the shaft is dense in the middle and melts towards the silhouette.
uniform float edge_softness : hint_range(0.2, 4.0) = 1.3;
uniform float ray_count : hint_range(4.0, 80.0) = 22.0;
instance uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float facing = pow(abs(dot(NORMAL, VIEW)), edge_softness);
	// CylinderMesh: UV.x goes around the shaft, UV.y along it, from the window to the floor
	float ray = 0.55 + 0.45 * sin(UV.x * TAU * ray_count + 1.7 * sin(UV.x * TAU * 7.0));
	float ends = smoothstep(0.0, 0.05, UV.y) * mix(0.75, 1.0, smoothstep(0.3, 1.0, UV.y));
	// Near the eye the shaft must not flood the screen
	float near = smoothstep(0.6, 3.0, -VERTEX.z);
	ALBEDO = vec3(1.0);
	ALPHA = brightness * strength * facing * ray * ends * near;
}
