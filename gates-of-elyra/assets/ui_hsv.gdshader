// The creator's colour picker (ColourPickerSheet): mode 0 is the saturation/brightness square for one hue
// (saturation left to right, brightness bottom to top); mode 1 is the hue strip, left to right.
shader_type canvas_item;

uniform int mode = 0;
uniform float hue = 0.0;

vec3 hsv(float h, float s, float v) {
	vec3 k = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	return v * mix(vec3(1.0), k, s);
}

void fragment() {
	vec3 c = mode == 0 ? hsv(hue, UV.x, 1.0 - UV.y) : hsv(UV.x, 1.0, 1.0);
	COLOR = vec4(c, COLOR.a);
}
