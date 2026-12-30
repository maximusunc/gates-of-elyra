shader_type canvas_item;
render_mode unshaded, blend_add;
// PillowGround's map of the small lights (the paper lamps, the cottages' fires): how much light one gives each spot (blue), and times that, the
// way to it (red, green). They add up. INSTANCE_CUSTOM: how bright it is now, how far it reaches.
varying vec2 at;
varying flat vec2 lamp;
void vertex() {
	lamp = INSTANCE_CUSTOM.xy;
	at = VERTEX * lamp.y;
	VERTEX = at;
}
void fragment() {
	vec2 d = -at / vec2(1.0, 0.682);
	float far = length(d);
	float k = lamp.x * 1.1 / (1.0 + far * far / 1500.0) * smoothstep(lamp.y, lamp.y * 0.5, far) * 0.5;
	COLOR = vec4((d / sqrt(far * far + 1600.0) * 0.5 + 0.5) * k, k, 1.0);
}
