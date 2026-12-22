shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float edge_threshold : hint_range(0.05, 0.6) = 0.30;
uniform float paper_grain_strength : hint_range(0.0, 0.25) = 0.042;
uniform float ink_fleck_strength : hint_range(0.0, 0.2) = 0.014;
uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;

	// Subtle hand-drawn nib wobble for clean thin Sobel contour sampling
	float wobble_x = (hash12(floor(FRAGCOORD.xy * 0.65)) - 0.5) * 0.25;
	float wobble_y = (hash12(floor(FRAGCOORD.xy * 0.65) + 17.3) - 0.5) * 0.25;
	vec2 step_uv = px * 0.85;
	vec2 s_uv = uv + vec2(wobble_x, wobble_y) * px * 0.45;

	// 3x3 Sobel luminance edge detection
	float tl = luma(texture(screen_tex, s_uv + vec2(-step_uv.x, -step_uv.y)).rgb);
	float tc = luma(texture(screen_tex, s_uv + vec2(0.0,        -step_uv.y)).rgb);
	float tr = luma(texture(screen_tex, s_uv + vec2( step_uv.x, -step_uv.y)).rgb);
	float ml = luma(texture(screen_tex, s_uv + vec2(-step_uv.x,  0.0)).rgb);
	float mc = luma(texture(screen_tex, uv).rgb);
	float mr = luma(texture(screen_tex, s_uv + vec2( step_uv.x,  0.0)).rgb);
	float bl = luma(texture(screen_tex, s_uv + vec2(-step_uv.x,  step_uv.y)).rgb);
	float bc = luma(texture(screen_tex, s_uv + vec2(0.0,         step_uv.y)).rgb);
	float br = luma(texture(screen_tex, s_uv + vec2( step_uv.x,  step_uv.y)).rgb);

	float gx = -tl - 2.0 * ml - bl + tr + 2.0 * mr + br;
	float gy = -tl - 2.0 * tc - tr + bl + 2.0 * bc + br;
	float edge = sqrt(gx * gx + gy * gy);

	// High-contrast monochrome manga paper/ink quantization preserving dark charcoal detail
	float mono = smoothstep(0.14, 0.56, mc);

	// Clean thin black ink Sobel outlines on lit edges
	float outline = smoothstep(edge_threshold, edge_threshold + 0.26, edge);
	if (mc > 0.34) {
		mono = mix(mono, 0.0, outline * 0.88);
	}

	// Fine aged manga paper fiber texture (gentle on bright highlights, zero lift in pure black shadows)
	float grain = hash12(FRAGCOORD.xy) - 0.5;
	float fiber = sin(FRAGCOORD.y * 0.55 + hash12(vec2(floor(FRAGCOORD.x * 0.25), 3.1)) * 6.28) * 0.5;
	float paper_tex = (grain * 0.6 + fiber * 0.4) * paper_grain_strength * smoothstep(0.04, 0.35, mono);

	// Ultra-fine, sparse paper dust instead of coarse black blotches on bright stone
	float grit_rand = hash12(FRAGCOORD.xy + 91.7);
	if (mono > 0.80 && grit_rand < ink_fleck_strength * 0.06) {
		mono = 0.72;
	} else if (mono < 0.05 && grit_rand > 1.0 - ink_fleck_strength * 0.012) {
		mono = 0.42;
	}

	// Apply paper tint (pure stark white #FFFFFF to deep pure black ink #000000)
	float out_val = clamp(mono + paper_tex, 0.0, 1.0);

	// Subtle dark ink vignette
	vec2 centered = uv * 2.0 - 1.0;
	float vig = 1.0 - dot(centered * vec2(0.55, 0.65), centered * vec2(0.55, 0.65)) * 0.42;
	out_val *= clamp(vig, 0.28, 1.0);

	// Brief stark flash pulse on intense lightning
	out_val = clamp(out_val + lightning_flash * 0.12 * out_val, 0.0, 1.0);

	COLOR = vec4(vec3(out_val), 1.0);
}
