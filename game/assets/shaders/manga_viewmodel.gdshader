shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

uniform float base_darkness : hint_range(0.0, 0.3) = 0.04;
uniform float bevel_tone : hint_range(0.0, 0.45) = 0.24;
uniform float rim_strength : hint_range(0.0, 2.0) = 1.15;
uniform float rim_power : hint_range(1.0, 5.0) = 2.3;
uniform float rim_threshold : hint_range(0.1, 0.85) = 0.40;
uniform float hatch_density : hint_range(0.5, 3.0) = 1.35;
uniform float lantern_open_factor : hint_range(0.0, 1.4) = 1.0;
// Smears left by a wounded hand. Zero in every act but the last: player.gd sets it, manga_post turns it crimson.
uniform float blood : hint_range(0.0, 1.0) = 0.0;
uniform vec3 blood_pigment : source_color = vec3(0.60, 0.03, 0.03);
uniform float blood_scale = 26.0;

varying vec3 local_at;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.1370));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise31(vec3 p) {
	ivec3 i = ivec3(floor(p));
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 low = vec4(hash31(vec3(i)), hash31(vec3(i + ivec3(1, 0, 0))), hash31(vec3(i + ivec3(0, 1, 0))), hash31(vec3(i + ivec3(1, 1, 0))));
	vec4 high = vec4(hash31(vec3(i + ivec3(0, 0, 1))), hash31(vec3(i + ivec3(1, 0, 1))), hash31(vec3(i + ivec3(0, 1, 1))), hash31(vec3(i + ivec3(1, 1, 1))));
	vec4 z = mix(low, high, f.z);
	return mix(mix(z.x, z.y, f.x), mix(z.z, z.w, f.x), f.y);
}

void vertex() {
	local_at = VERTEX;
}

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

	vec3 color = vec3(clamp(final_tone, 0.0, 1.0));
	if (blood > 0.0) {
		// Stretched downwards: the blood has run
		vec3 p = (local_at + 7.0) * vec3(1.0, 0.45, 1.0) * blood_scale;
		float smear = 0.68 * noise31(p) + 0.32 * noise31(p * 2.7);
		if (smear > 1.0 - 0.5 * blood) {
			color = blood_pigment * (h1 > 0.72 ? 0.55 : 1.0);
		}
	}
	ALBEDO = color;
}
