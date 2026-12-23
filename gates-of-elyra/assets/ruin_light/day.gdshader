shader_type canvas_item;
render_mode unshaded, blend_add;
// The shaft of day through the broken roof, and the dust turning in it.
uniform float level = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
void fragment() {
	float along = 1.0 - UV.y;
	float x = (UV.x - mix(0.30, 0.86, along)) / mix(0.32, 0.15, along);        // it leans in from the upper right
	float beam = smoothstep(1.0, 0.35, abs(x)) * smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.62, UV.y);
	float ray = 0.55 + 0.25 * sin(x * 7.0 + sin(TIME * 0.21) * 0.8) + 0.20 * sin(x * 17.0 - TIME * 0.17);
	vec2 g = vec2(UV.x * 26.0 + TIME * 0.05, UV.y * 20.0 + TIME * 0.09);
	vec2 cell = floor(g);
	float n = hash(cell);
	vec2 m = fract(g) - 0.5 - 0.35 * vec2(sin(TIME * 0.4 + n * 40.0), cos(TIME * 0.33 + n * 23.0));
	float dust = smoothstep(0.07, 0.0, length(m)) * step(0.62, n) * (0.5 + 0.5 * sin(TIME * (0.6 + n) + n * 60.0));
	COLOR = vec4(vec3(0.50, 0.74, 0.60) * beam * (ray * 0.085 + dust * 0.55) * level, 1.0);
}
