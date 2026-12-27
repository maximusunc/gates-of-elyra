shader_type canvas_item;
render_mode unshaded;
// The Vale's floor, over one quad: painted grass, short on the greens and deep under the trees, trodden earth where people walk, and the
// brook and the lake over their stony beds. Four squares of paint that repeat (each one's alpha is how high its blades or pebbles stand, so
// one meets another among its own grass), a map of what lies where, and a map of the sun and the lamps. All from tools/vale_wood/ground.py.

uniform sampler2D grass : filter_linear, repeat_enable;
uniform sampler2D deep : filter_linear, repeat_enable;
uniform sampler2D earth : filter_linear, repeat_enable;
uniform sampler2D bed : filter_linear, repeat_enable;
uniform sampler2D map : filter_linear, repeat_disable;          // r: into a path (48 px across the range), g: into water (96 px), b: how deep the wood
uniform sampler2D light_map : filter_linear, repeat_disable;    // r: sun, g: lamps (root of it over 1.6), b: open sky
uniform vec4 map_rect;
uniform float evening = 0.0;
uniform vec3 gold = vec3(1.0);
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 q = (at - map_rect.xy) / map_rect.zw;
	vec3 m = texture(map, q).rgb;
	vec3 l = texture(light_map, q).rgb;
	vec2 t = at / 256.0;
	vec4 g = texture(grass, t), d = texture(deep, t * vec2(1.0, 1.0) + vec2(0.37, 0.61)), e = texture(earth, t + vec2(0.13, 0.29));
	float slow = texture(grass, at / 1430.0).a - 0.5 + (texture(deep, at / 890.0 + 0.3).a - 0.5) * 0.7;       // (the squares never look laid)
	vec4 c = mix(g, d, smoothstep(-0.12, 0.12, m.b - 0.5 + (d.a - g.a) * 0.35 + slow * 0.2));
	c.rgb *= 1.0 + slow * vec3(0.44, 0.30, 0.10);
	e.rgb *= vec3(0.955, 0.895, 0.80) * (1.0 + slow * 0.16);
	float path = (m.r - 0.5) * 48.0;
	float worn = smoothstep(-1.6, 1.2, path + (e.a - c.a) * 7.0);
	c.rgb *= 1.0 - 0.20 * smoothstep(-6.0, -0.5, path) * (1.0 - worn);       // grass leaning over the edge of it
	c = mix(c, e, worn);
	float w = (m.g - 0.5) * 96.0 + (c.a - 0.5) * 2.4;
	if (w > -9.0) {
		float s = TIME * 0.35;
		vec4 b = texture(bed, t + vec2(0.0, 0.0));
		float r1 = texture(bed, at * vec2(1.0, 2.3) / 520.0 + vec2(s * 0.030, -s * 0.045)).a;
		float r2 = texture(grass, at * vec2(1.0, 3.2) / 610.0 + vec2(-s * 0.024, -s * 0.030)).a;
		float far = smoothstep(2.0, 30.0, w);
		vec3 wet = mix(b.rgb * vec3(0.62, 0.90, 0.84), mix(vec3(0.33, 0.66, 0.66), vec3(0.20, 0.50, 0.56), smoothstep(12.0, 70.0, w)), 0.52 + 0.44 * far);
		wet *= 1.0 + (r1 + r2 - 1.0) * 0.22;
		wet = mix(wet, vec3(0.86, 0.97, 0.94), smoothstep(0.34, 0.50, r1 * r2) * 0.45 * smoothstep(1.0, 6.0, w));       // light running on it
		wet = mix(wet, vec3(0.80, 0.93, 0.88), smoothstep(2.4, 1.0, w) * 0.45);
		vec3 bank = c.rgb * mix(vec3(1.0), vec3(0.74, 0.66, 0.56), smoothstep(-3.5, -0.4, w));      // the damp edge of the land
		c.rgb = mix(bank, wet, smoothstep(-0.7, 0.7, w));
	}
	float wetness = smoothstep(-0.7, 0.7, w);
	vec3 day = mix(vec3(0.58, 0.66, 0.80), vec3(1.0), mix(l.r, max(l.r, 0.55), wetness));
	float lamp = l.g * l.g * 1.6;
	vec3 eve = vec3(0.32, 0.42, 0.90) * mix(0.82, 1.06, l.b) + lamp * vec3(0.98, 0.68, 0.32);
	eve *= mix(vec3(1.0), vec3(0.86, 0.84, 0.76), worn * (1.0 - wetness));
	eve = mix(eve, eve * vec3(1.0, 0.98, 0.70) + vec3(0.03, 0.03, 0.03), wetness);
	COLOR = vec4(c.rgb * mix(day, eve, evening) * gold, 1.0);
}
