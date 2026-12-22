shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The DARK of a scratchboard world (Underroot): the light that falls on every part of the view, as a colour. Runs
// in MistVeil's small off-screen render ("medium": "scratch"), which is then MULTIPLIED over the picture. So the
// black board stays pure black, and only what has been scratched out of it takes the light's colour: warm by you,
// green by the moss, violet by the glowcaps. Where nothing shines, a breath of `ambient` is left.
//
// The same inputs as assets/mist.gdshader (world px throughout; the static lights baked once into a mask, here with
// their own colours; a short loop for the few that move). Presentation only.

const int MAX_LIGHTS = 8;

uniform vec2 rect_origin = vec2(0.0);
uniform vec2 rect_size = vec2(640.0, 360.0);
uniform vec2 center = vec2(0.0);               // the player, world px
uniform float clear_r = 60.0;                  // fully lit this far round you...
uniform float fade_r = 210.0;                  // ...and dark from here
uniform vec4 you_color : source_color = vec4(1.0, 0.95, 0.86, 1.0);
uniform vec4 pocket_color : source_color = vec4(1.0, 0.92, 0.78, 1.0);   // a companion's or a friend's light
uniform vec4 warm_color : source_color = vec4(1.0, 0.82, 0.50, 1.0);     // ...and a moving light with warmth 1
uniform vec4 ambient : source_color = vec4(0.05, 0.05, 0.08, 1.0);
uniform float strength = 1.0;                  // 0..1: the dark closing in on arrival
uniform sampler2D light_mask : filter_linear;  // the static lights' own colours, already faded with distance
uniform vec2 mask_origin = vec2(0.0);
uniform vec2 mask_size = vec2(1.0);
uniform float lamp = 0.0;                      // 0..1: you're carrying a lit lantern
uniform vec4 lamp_color : source_color = vec4(1.0, 0.82, 0.50, 1.0);
uniform int light_count = 0;
uniform vec4 lights[MAX_LIGHTS];               // xy world px, z radius, w warmth 0..1
uniform vec4 light_cols[MAX_LIGHTS];           // rgb: a light's own colour, used as far as a says

void fragment() {
	vec2 world = rect_origin + UV * rect_size;
	float d = distance(world, center);
	float v = 1.0 - smoothstep(clear_r, fade_r, d);
	vec3 light = mix(you_color.rgb, lamp_color.rgb, lamp * 0.8 * smoothstep(0.0, fade_r * 0.6, d)) * v;
	light = max(light, texture(light_mask, (world - mask_origin) / mask_size).rgb);
	for (int i = 0; i < MAX_LIGHTS; i++) {
		if (i >= light_count) {
			break;
		}
		vec4 l = lights[i];
		float k = 1.0 - smoothstep(0.0, l.z, distance(world, l.xy));
		vec3 c = mix(mix(pocket_color.rgb, warm_color.rgb, l.w), light_cols[i].rgb, light_cols[i].a);
		light = max(light, c * min(1.0, k * k * 1.25));
	}
	light = max(light, ambient.rgb);
	COLOR = vec4(mix(vec3(1.0), light, strength), 1.0);
}
