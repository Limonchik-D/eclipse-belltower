shader_type canvas_item;
// The eclipse mark beside the "Brightness" slider: a faint tone on solid black, bent by the same curve as the game picture.

#include "res://assets/shaders/ink_calibration.gdshaderinc"

uniform float mark_tone : hint_range(0.0, 0.5) = 0.10;

void fragment() {
	COLOR = vec4(vec3(calibrate(mark_tone * texture(TEXTURE, UV).a)), 1.0);
}
