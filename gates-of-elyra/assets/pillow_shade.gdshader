shader_type canvas_item;
render_mode unshaded, blend_mul;
// PillowGround's map: how dark the moon's shadow of one thing makes the duvet (red). It comes from high on the left, so the shadow lies to the
// right, a soft roll as wide as the thing and as long as it's tall. INSTANCE_CUSTOM: how wide, how tall.
varying vec2 at;
varying flat vec2 thing;
void vertex() {
	thing = INSTANCE_CUSTOM.xy;
	vec2 along = vec2(0.62, 0.10) * thing.y;
	at = along * 0.5 + VERTEX * (abs(along) * 0.5 + vec2(thing.x + 14.0));
	VERTEX = at;
}
void fragment() {
	vec2 along = vec2(0.62, 0.10) * thing.y;
	float u = clamp(dot(at, along) / max(dot(along, along), 1.0), 0.0, 1.0);
	float d = length((at - along * u) / vec2(1.0, 0.72));
	COLOR = vec4(1.0 - smoothstep(thing.x + 12.0, thing.x * 0.35, d) * (0.85 - 0.25 * u), 1.0, 1.0, 1.0);
}
