shader_type canvas_item;
render_mode unshaded;
// The floor of the pillow wood (Dozewood): one enormous duvet (tools/softwood/ground.py: a square of it that goes on for ever, how it looks
// by moonlight and which way each bit faces), with the lamps and the fire on it, and a dent wherever somebody stands (PillowGround).
#include "res://assets/pillow_warm.gdshaderinc"

uniform sampler2D duvet : filter_linear_mipmap, repeat_enable;
uniform sampler2D duvet_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D map : filter_linear, repeat_disable;        // r: in a thing's shadow, g: greener or bluer, b: under the trees
uniform float tile = 288.0;
uniform vec4 feet[24];                                        // x, y, how wide, how deep (0: nobody)
uniform int count = 0;
uniform vec4 about = vec4(0.0);                               // the box all of them are in: nobody's foot reaches further
uniform sampler2D prints : filter_linear, repeat_disable;     // the footprints in view (PillowPrints): rg the way the cloth leans, b how deep
uniform vec4 prints_rect = vec4(0.0, 0.0, 0.0, 0.0);
varying vec2 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec2 q = at;
	vec2 push = vec2(0.0);
	float shade = 1.0, hid = 1.0;
	vec2 away = (at - fire) / vec2(1.0, FLAT);
	int n_feet = at.x > about.x && at.y > about.y && at.x < about.z && at.y < about.w ? count : 0;
	for (int i = 0; i < n_feet; i++) {
		vec4 f = feet[i];
		vec2 d = (at - f.xy) / vec2(1.0, FLAT);
		float r = dot(d, d);
		if (r > 4900.0) continue;
		float w = f.z * f.z, k = exp(-r / w) * f.w;
		push += d / f.z * k * 1.5;
		shade *= 1.0 - 0.52 * exp(-r / (w * 0.42)) * f.w;
		if (f.w > 0.95) {                                     // the fire throws a shadow behind whoever stands by it
			vec2 dir = normalize((f.xy - fire) / vec2(1.0, FLAT) + vec2(0.001));
			float on = dot(d, dir), off = abs(d.x * dir.y - d.y * dir.x);
			hid *= 1.0 - 0.75 * smoothstep(-2.0, 5.0, on) * smoothstep(64.0, 10.0, on) * smoothstep(7.0 + on * 0.16, 2.0, off);
		}
	}
	vec2 pr = (at - prints_rect.xy) / max(prints_rect.zw, vec2(1.0));
	if (prints_rect.z > 0.0 && pr.x > 0.0 && pr.y > 0.0 && pr.x < 1.0 && pr.y < 1.0) {
		vec4 t = texture(prints, pr);                         // (drawn over nothing, so it comes times its own cover)
		push += (t.rg - 0.5 * t.a) * 2.0 * (1.0 - min(1.0, length(push)));
		shade *= 1.0 - 0.46 * t.b;
	}
	vec2 uv = (q - push * 1.4) / tile + 0.5;
	vec3 c = texture(duvet, uv).rgb;
	vec3 n = texture(duvet_n, uv).rgb * 2.0 - 1.0;
	n.xy += vec2(push.x, -push.y) * -0.55;
	n = normalize(n);
	c *= 1.0 + dot(push, vec2(0.18, 0.26));                     // (the dent's far side catches the moon)
	vec3 m = texture(map, (at - map_rect.xy) / map_rect.zw).rgb;
	c *= mix(vec3(0.90, 0.99, 1.08), vec3(1.16, 1.14, 0.84), m.g);
	c *= mix(vec3(1.0), vec3(0.47, 0.50, 0.66), m.r) * shade;
	vec3 w = warmth(at, 0.0, n, 0.25) * hid * mix(1.0, 0.7, 1.0 - shade);
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.25, 1.02, 0.82), min(0.6, w.r * 0.8));      // (so green cloth goes honey by the fire, not lime)
	COLOR = vec4(lit(c, w * 0.72), 1.0);
}
