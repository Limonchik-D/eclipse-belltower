shader_type spatial;
// No ambient light and no fog anywhere in the game, but the engine still pays for both on every pixel: about 18 % of the frame on a GT 1030.
render_mode diffuse_lambert, specular_disabled, ambient_light_disabled, fog_disabled;

uniform float base_tone : hint_range(0.0, 1.0) = 0.82;
uniform float stone_blocks : hint_range(0.0, 1.0) = 0.0;
uniform float block_scale : hint_range(0.5, 6.0) = 1.6;
uniform float iron_grain : hint_range(0.0, 1.0) = 0.0;
// Wet soil: hollows of the ground go into ink, humps stay on paper.
uniform float soil : hint_range(0.0, 1.0) = 0.0;
uniform float soil_scale : hint_range(0.2, 6.0) = 1.0;
// The same grain on a trunk that lies along its own Z: it follows the wood instead of ringing it like a barrel.
uniform bool soil_lying = false;
uniform float hatch_density : hint_range(0.4, 3.0) = 1.15;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.95;
uniform float emissive_white : hint_range(0.0, 2.0) = 0.0;
// White for everything except blood: MangaPostProcess is what decides whether red reaches the screen.
uniform vec3 ink_tint : source_color = vec3(1.0);

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec2 v_soil_at;
#include "manga_ink.gdshaderinc"

// Triplanar stone block seams & distressed ink cracks
float stone_ink_pattern(vec3 wp, vec3 wn) {
	vec3 an = abs(wn);
	vec2 uv;
	if (an.y > an.x && an.y > an.z) {
		uv = wp.xz;
	} else if (an.x > an.z) {
		uv = wp.zy;
	} else {
		uv = wp.xy;
	}
	vec2 p = uv * block_scale;
	// Up close the joint keeps a crisp ink edge instead of a wide grey blur. From afar it is as soft as before.
	vec2 soft = clamp(fwidth(p) * 1.5, 0.006, 0.032);
	// Brick-like staggered stone courses
	float row = floor(p.y);
	p.x += mod(row, 2.0) * 0.5;
	vec2 f = fract(p);
	// Hand-drawn subtle wobble, at most 0.02 of a block: only pixels next to a seam have to pay for it
	vec2 to_seam = min(f, 1.0 - f);
	if (min(to_seam.x, to_seam.y) < 0.06) {
		// The wobble comes from the world position, not from p: p jumps between courses and projections and would tear the joint
		f = fract(p + (noise2d((wp.xy + wp.z * vec2(1.0, 0.7)) * block_scale * 3.2) - 0.5) * 0.04);
	}
	vec2 edge = min(f, 1.0 - f);
	float mortar_x = smoothstep(0.016 - soft.x * 0.5, 0.016 + soft.x * 0.5, edge.x);
	float mortar_y = smoothstep(0.019 - soft.y * 0.5, 0.019 + soft.y * 0.5, edge.y);
	float mortar = mortar_x * mortar_y;
	// Subtle per-block tone variation without coarse noisy dark blotches on bright faces
	float blk_tone = 0.92 + 0.08 * hash21(floor(p));
	return mix(0.12, blk_tone, mortar);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_soil_at = soil_lying ? 2.6 * VERTEX.xy + VERTEX.z * vec2(0.34, -0.22) : v_world_pos.xz;
}

void fragment() {
	float tone = base_tone;
	if (stone_blocks > 0.01) {
		float sp = stone_ink_pattern(v_world_pos, v_world_normal);
		tone *= mix(1.0, sp, stone_blocks);
	}
	if (iron_grain > 0.01) {
		float scratch = noise2d(v_world_pos.xy * 18.0 + v_world_pos.z * 11.0);
		tone *= mix(1.0, 0.78 + 0.25 * scratch, iron_grain);
	}
	if (soil > 0.01) {
		vec2 at = v_soil_at * soil_scale;
		float clod = 0.46 * noise2d(at * 0.55) + 0.38 * noise2d(mat2(vec2(1.7, 1.2), vec2(-1.2, 1.7)) * at + 7.3) + 0.16 * noise2d(mat2(vec2(4.1, -6.3), vec2(6.3, 4.1)) * at);
		tone *= mix(1.0, 0.02 + 0.98 * smoothstep(0.42, 0.72, clod), soil);
	}
	ALBEDO = tone * ink_tint;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	if (emissive_white > 0.01) {
		EMISSION = vec3(emissive_white);
	}

	v_paper = paper_response(tone * ink_tint.r, rim_strength, hatch_density, FRAGCOORD.xy, NORMAL, VIEW);
}

void light() {
	// Every lamp in the game is white, so one channel is enough
	float reach = ATTENUATION * LIGHT_COLOR.r;
	float paper = step(1.0, reach * max(dot(NORMAL, LIGHT) * v_paper.x, v_paper.y));
	// Ink does not add up: several lights must not wash out seams and hatching
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(paper));
}
