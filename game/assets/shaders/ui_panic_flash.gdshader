shader_type canvas_item;

// Кадр-вспышка паники. Первые мгновения — негатив: удар по глазам, потом сама гравюра.

uniform float negative : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 print = texture(TEXTURE, UV).rgb;
	COLOR = vec4(mix(print, vec3(1.0) - print, negative), 1.0);
}
