shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

uniform float base_darkness : hint_range(0.0, 0.3) = 0.04;
uniform float bevel_tone : hint_range(0.0, 0.45) = 0.24;
uniform float rim_strength : hint_range(0.0, 2.0) = 1.15;
uniform float rim_power : hint_range(1.0, 5.0) = 2.3;
uniform float rim_threshold : hint_range(0.1, 0.85) = 0.40;
uniform float hatch_density : hint_range(0.5, 3.0) = 1.35;
uniform float lantern_open_factor : hint_range(0.0, 1.4) = 1.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);

	// Soft key direction from the lantern's internal flame & upper-left silhouette
	vec3 key_dir = normalize(vec3(-0.35, 0.55, 0.75));
	float ndotl = max(dot(n, key_dir), 0.0);

	// Fine screen-space diagonal hatching for dark wrought-iron / leather charcoal shading
	vec2 sp = FRAGCOORD.xy * hatch_density;
	float h1 = sin((sp.x + sp.y) * 0.85);
	float h2 = sin((sp.x - sp.y) * 0.85);

	// Dark charcoal/black base that NEVER blows out to white regardless of scene lights
	float tone = base_darkness;
	if (ndotl > 0.48) {
		float hatch = step(-0.35, h1);
		tone = mix(base_darkness, bevel_tone, hatch * 0.75 * clamp(lantern_open_factor, 0.25, 1.0));
	} else if (ndotl > 0.22) {
		float cross_hatch = step(0.15, h1) * step(0.15, h2);
		tone = mix(base_darkness, bevel_tone * 0.75, cross_hatch * clamp(lantern_open_factor, 0.2, 1.0));
	}

	// Crisp white manga rim highlight on edges catching the flame light
	float fresnel = pow(1.0 - max(dot(n, v), 0.0), rim_power);
	float rim_mask = smoothstep(rim_threshold, rim_threshold + 0.14, fresnel * rim_strength);
	// When shutter is open: stark crisp white rim; when closed: very faint dim iron edge
	float rim_brightness = mix(0.28, 1.0, clamp(lantern_open_factor, 0.0, 1.0));
	float final_tone = mix(tone, rim_brightness, rim_mask);

	ALBEDO = vec3(clamp(final_tone, 0.0, 1.0));
}
