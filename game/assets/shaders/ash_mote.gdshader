shader_type spatial;
// A speck of ash or dust drawn by GPUParticles3D. It has no glow of its own: only a lamp makes it visible, so with the lantern shut the dark stays clean.
// Unlit it is a crumb of black ink: nothing against the dark, a grain of soot against a lit wall.
// Drawn over the ink pass (transparent queue): an opaque speck would leave its depth there and get a pale contour in the dark.
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;

// Coming up to the eye a speck melts away: whole at the second distance, gone at the first, m.
uniform vec2 near_fade = vec2(0.6, 1.4);
// A speck never grows wider than this share of its distance: about 8 pixels at 900p.
uniform float max_spread : hint_range(0.002, 0.05) = 0.012;
// Light needed to turn a speck into paper.
uniform float light_needed : hint_range(0.0, 1.0) = 0.10;

void vertex() {
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float reach = length(centre);
	// The process material writes the turn of the particle into INSTANCE_CUSTOM.x and its scale into the matrix
	vec2 size = VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	float longest = max(max(abs(size.x), abs(size.y)) * 2.0, 1e-5);
	size *= min(1.0, max_spread * reach / longest) * smoothstep(near_fade.x, near_fade.y, reach);
	float turn = INSTANCE_CUSTOM.x;
	size = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * size;
	MODELVIEW_MATRIX = mat4(1.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
	VERTEX = centre + vec3(size, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	// A round crumb instead of a square, paper or ink and nothing between: blended greys pick up a trace of blue on the way to the screen
	float from_centre = length(UV * 2.0 - 1.0);
	if (from_centre > 0.95) {
		discard;
	}
	// The rim is ink: without it a white speck would be lost on white stone
	ALBEDO = COLOR.rgb * step(from_centre, 0.6);
	// Any alpha puts the speck into the transparent queue
	ALPHA = 1.0;
}

void light() {
	float lit = step(light_needed, ATTENUATION * LIGHT_COLOR.r);
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(lit));
}
