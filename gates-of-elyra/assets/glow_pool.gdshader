shader_type canvas_item;
render_mode unshaded, blend_add;
// A soft pool of light on the moss under something that comes, goes or flares in the glowing Nocthollow: a creature, a touched bloom, a fallen star
// (GlowWood; one drawing for all of them). What grows there lights the moss through the map instead (GlowGround).

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = dot(d, d);
	COLOR = vec4(COLOR.rgb * (exp(-r * 3.6) - 0.027) * step(r, 1.0), 1.0);
}
