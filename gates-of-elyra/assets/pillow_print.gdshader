shader_type canvas_item;
render_mode unshaded;
// One footprint in the duvet (PillowPrints), drawn into a small map of the dents in view, not on the screen: rg, which way the cloth leans
// (0.5: not at all), b, how deep it lies. It keeps for a while, then puffs slowly back up.
uniform float now = 0.0;
uniform float lasts = 90.0;
varying float depth;

void vertex() {
	float age = clamp((now - INSTANCE_CUSTOM.x) / lasts, 0.0, 1.0);
	depth = INSTANCE_CUSTOM.y * (1.0 - smoothstep(0.35, 1.0, age));
	if (depth < 0.01) VERTEX = vec2(0.0);
}

void fragment() {
	vec2 d = (UV - 0.5) * 2.0;                 // the foot's own round is .45 of the way out
	float r = dot(d, d), k = exp(-r * 4.9) * smoothstep(1.0, 0.7, r);
	COLOR = vec4(clamp(d * 1.9 * k * depth, -0.5, 0.5) + 0.5, exp(-r * 9.0) * depth, smoothstep(1.0, 0.45, r) * min(1.0, depth * 1.6));
}
