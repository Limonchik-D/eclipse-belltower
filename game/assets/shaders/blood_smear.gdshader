shader_type spatial;
// Fresh blood on stone and iron: a mesh fitted to the surface, no UV. The same light rule and pen strokes as blood_decal, so both read as one ink.
render_mode diffuse_lambert, specular_disabled, ambient_light_disabled, fog_disabled, shadows_disabled;

uniform vec3 pigment : source_color = vec3(0.60, 0.03, 0.03);
uniform float hatch_step = 0.035;
uniform float light_needed : hint_range(0.0, 1.0) = 0.12;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float x = (at.x + at.y + at.z) / hatch_step;
	float blur = clamp(fwidth(x) * 2.0, 0.001, 1.0);
	float hatch = smoothstep(0.72 - blur, 0.72 + blur, abs(fract(x) - 0.5) * 2.0) * (1.0 - smoothstep(0.5, 1.0, blur));
	ALBEDO = pigment * (1.0 - 0.55 * hatch);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(step(light_needed, ATTENUATION * LIGHT_COLOR.r * max(dot(NORMAL, LIGHT), 0.0))));
}
