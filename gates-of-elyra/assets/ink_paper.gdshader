shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Paints an ink wash world's mist over the view: BARE PAPER, coming back over the drawing the way water lifts ink, its
// edge caught in the paper's grain; and each lamp a drop of colour let fall on it while it was wet, with the darker rim
// it dries to. TEXTURE is assets/ink_mist.gdshader's small render (r: paper, g: lamp colour). Four reads a pixel.

uniform sampler2D sheet : repeat_enable, filter_linear;
uniform float tile = 384.0;
uniform vec4 rect = vec4(0.0, 0.0, 640.0, 360.0);       // origin and size, world px
uniform vec3 paper = vec3(0.957, 0.938, 0.890);
uniform vec3 stain : source_color = vec3(1.0, 0.62, 0.30);

void fragment() {
	vec2 world = rect.xy + UV * rect.zw;
	vec3 s = texture(sheet, world / tile).rgb;
	// the wet edge wanders with the paper: read the mist a little to one side, by the washes' own slow shapes
	vec2 off = (vec2(texture(sheet, world.yx / (tile * 0.8)).r, texture(sheet, world / (tile * 0.8) + 0.43).r) - 0.3) * 26.0;
	vec3 m = texture(TEXTURE, UV + off / rect.zw).rgb;
	float g = s.b - 0.5;
	float a = clamp(m.r + (g * 0.55 + (s.r - 0.35) * 0.16) * m.r * (1.0 - m.r) * 2.2, 0.0, 1.0);
	float w = m.g + ((s.r - 0.35) * 0.12 + g * 0.14) * smoothstep(0.0, 0.12, m.g);
	float drop = smoothstep(0.02, 0.85, w) * 0.66;
	float rim = smoothstep(0.045, 0.075, w) * (1.0 - smoothstep(0.08, 0.20, w)) * 0.13;
	float k = clamp(drop + rim, 0.0, 1.0) * (0.9 + g * 0.5);
	vec3 col = paper * (1.0 + g * 0.055);
	vec3 warm = col * mix(vec3(1.0), stain, k);
	float al = 1.0 - (1.0 - a) * (1.0 - k * 0.42);
	COLOR = vec4(warm * al, al);
}
