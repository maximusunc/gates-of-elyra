shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The MIST of an ink wash world (Steamhollow), measured: runs in MistVeil's small off-screen render ("medium": "ink")
// and says, for every part of the view, how much bare paper has come back over the drawing (r) and how strongly a lamp's
// colour has bled into it (g). assets/ink_paper.gdshader paints it over the view at full detail. The same inputs and the
// same clearings as assets/mist.gdshader, so you see exactly as far. World px throughout. Presentation only.

const int MAX_LIGHTS = 8;

uniform vec2 rect_origin = vec2(0.0);
uniform vec2 rect_size = vec2(640.0, 360.0);
uniform vec2 center = vec2(0.0);
uniform float clear_r = 60.0;
uniform float fade_r = 210.0;
uniform float density = 0.92;
uniform float swirl = 0.35;
uniform float noise_scale = 0.011;
uniform vec2 drift = vec2(0.0);
uniform float time = 0.0;
uniform float strength = 1.0;
uniform float light_clear = 0.9;
uniform sampler2D light_mask : filter_linear;
uniform vec2 mask_origin = vec2(0.0);
uniform vec2 mask_size = vec2(1.0);
uniform float lamp = 0.0;
uniform int light_count = 0;
uniform vec4 lights[MAX_LIGHTS];

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 world = rect_origin + UV * rect_size;
	vec2 wp = (world + drift) * vec2(0.62, 1.35);      // the mist lies in long level drifts
	float n = vnoise(wp * noise_scale) * 0.62 + vnoise(wp * noise_scale * 2.4 + vec2(time * 0.035, -time * 0.025)) * 0.38;
	float d = distance(world, center) + (n - 0.5) * 90.0 * swirl;
	float a = smoothstep(clear_r, fade_r, d);
	a *= density * mix(1.0, 0.62 + 0.76 * n, swirl);
	vec2 m = texture(light_mask, (world - mask_origin) / mask_size).rg;
	a *= 1.0 - m.r * light_clear;
	float warm = m.g;
	for (int i = 0; i < MAX_LIGHTS; i++) {
		if (i >= light_count) {
			break;
		}
		vec4 l = lights[i];
		float k = 1.0 - smoothstep(0.0, l.z, distance(world, l.xy));
		k = k * k;
		a *= 1.0 - k * light_clear;
		warm = max(warm, k * l.w);
	}
	warm = max(warm, lamp * 0.8 * (1.0 - smoothstep(0.0, fade_r * 0.8, d)));
	COLOR = vec4(clamp(a, 0.0, 1.0) * strength, clamp(warm, 0.0, 1.0), n, 1.0);
}
