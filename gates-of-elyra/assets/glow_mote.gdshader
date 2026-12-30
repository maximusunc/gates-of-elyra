shader_type canvas_item;
render_mode unshaded, blend_add, skip_vertex_transform;
// Motes of light adrift in the air of the glowing Nocthollow (GlowWood): each wanders about its own place in the world, and comes round again as the view moves.

uniform vec4 view = vec4(0.0, 0.0, 480.0, 270.0);
uniform float still = 1.0;         // (they go faint round somebody walking)
varying float bright;

void vertex() {
	vec4 k = INSTANCE_CUSTOM;
	vec2 span = view.zw + 24.0;
	vec2 p = k.xy * span + vec2(TIME * 3.0 * k.z + 9.0 * sin(TIME * 0.31 + k.w * 6.28), -TIME * 2.2 * k.z + 6.0 * sin(TIME * 0.43 + k.w * 40.0));
	p = mod(p - view.xy * (0.85 + 0.3 * k.z), span) - 12.0 + view.xy;
	float r = 1.0 + 1.5 * k.z;
	VERTEX = (CANVAS_MATRIX * vec4(p + (UV - 0.5) * r * 2.6, 0.0, 1.0)).xy;
	bright = (0.22 + 0.78 * still) * k.z * (0.55 + 0.45 * sin(TIME * 0.9 + k.w * 20.0));
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = dot(d, d);
	COLOR = vec4(COLOR.rgb * bright * (smoothstep(0.30, 0.10, r) * 0.65 + 0.25 * exp(-r * 4.0) * (1.0 - r)) * step(r, 1.0), 1.0);
}
