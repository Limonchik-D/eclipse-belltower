shader_type canvas_item;

// Кадр-вспышка паники. Первые мгновения — негатив: удар по глазам, потом сама гравюра.
// Кровь в негатив не уходит: обращённый алый стал бы бирюзовым, а такого цвета в игре нет.

uniform float negative : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 print = texture(TEXTURE, UV).rgb;
	float blood = smoothstep(0.02, 0.10, print.r - max(print.g, print.b));
	// Негатив строим из одного серого: у края пятна подмешивается только алый
	COLOR = vec4(mix(print, mix(vec3(1.0 - print.g), print, blood), negative), 1.0);
}
