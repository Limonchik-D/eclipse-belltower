// The player's "Brightness". Bends the midtones of ink and paper; pure black stays black and pure white stays white.
global uniform float ink_brightness;

float calibrate(float ink) {
	return ink_brightness == 1.0 ? ink : pow(ink, 1.0 / ink_brightness);
}
