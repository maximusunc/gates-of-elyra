shader_type canvas_item;
render_mode unshaded;
// People and animals in modelling clay, photographed in the Riverbank's own light. Their sheets say what colour each dot of them is and which way it faces (the
// "aglow" player sheets, GlowPals'); here it's rounded off, marbled a little, pressed with fingerprints and lit. Each picture they're made again by hand: a hair
// taller or shorter, a hair turned. In the river they stand up to their knees in it, a coil of white clay round them.
#include "res://assets/clay_light.gdshaderinc"
#include "res://assets/told_sheet.gdshaderinc"

uniform bool person = false;
uniform int picture = 0;
uniform vec2 brook[16];
uniform int brook_n = 0;
varying vec2 on;                // px from their feet
varying vec2 clay;              // ...and how far the clay's grain has shifted: new fingers, each step they take
varying float wet;              // how deep they stand, px
varying vec4 tint;

float depth_at(vec2 at) {
	float edge = 30.0 + 7.0 * sin(at.x * 0.017 + 4.3131853) + 3.5 * sin(at.x * 0.011 - 6.9010965);      // (ClayGround.bank)
	float d = 9.0 * smoothstep(edge + 2.0, edge + 15.0, at.y);
	if (at.y < edge && !(at.y > -69.0 && at.y < -31.0)) {
		for (int i = 0; i < brook_n - 1; i++) {
			if (at.y >= brook[i].y && at.y <= brook[i + 1].y) {
				float x = mix(brook[i].x, brook[i + 1].x, (at.y - brook[i].y) / max(brook[i + 1].y - brook[i].y, 0.01));
				d = max(d, 4.0 * smoothstep(11.0, 7.0, abs(at.x - x)));
			}
		}
	}
	return d;
}

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float k = float(picture);
	float tall = 1.0 + 0.036 * (pick(vec2(k, 3.0)) - 0.5);
	float turn = 0.052 * (pick(vec2(k, 8.0)) - 0.5);
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - at;
	on = p;
	p *= vec2(1.0 / sqrt(tall), tall);
	p += vec2(-p.y, p.x) * turn;
	wet = depth_at(at) * (person ? 1.0 : 0.62);
	p.y += wet * 0.62;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at + p, 0.0, 1.0)).xy;
	clay = floor(at / 5.0) * vec2(3.7, 5.3);
	tint = COLOR;
}

void fragment() {
	vec3 e = vec3(0.0);
	bool sheet = person ? textureSize(TEXTURE, 0).y > 500 : textureSize(NORMAL_TEXTURE, 0) == ivec2(8, 1);
	vec4 c = !sheet ? texture(TEXTURE, UV) : person ? person_at(TEXTURE, UV, e) : animal_at(TEXTURE, NORMAL_TEXTURE, UV, e);
	if (sheet) {
		if (c.a > 0.01) {
			vec2 n = e.xy * 2.0 - 1.0;
			n.x *= dFdx(UV.x) < 0.0 ? -1.0 : 1.0;                 // (a left-facing one is the right-facing one, mirrored)
			vec2 p = on + clay;
			float hair = person ? 1.0 - smoothstep(0.10, 0.30, abs(e.z - 0.5)) : 0.0;
			n += prints_at(p, 7.0, 1.25) * vec2(1.0, -1.0) * 0.17;
			n += (vec2(smear(p * 0.55), smear(p * 0.55 + 31.0)) - 0.5) * 0.30;
			float a = atan(on.x + n.x * 1.6, on.y + 44.0);
			n.x += hair * 0.16 * sin(a * 44.0 + 1.6 * sin(on.y * 0.35 + a * 9.0));      // (hair is combed with a wooden point)
			n *= min(1.0, 0.98 / max(length(n), 0.001));
			vec3 f = vec3(n, sqrt(1.0 - dot(n, n)));
			vec3 mine = pow(c.rgb, vec3(2.2));
			// Clay comes in strong colours, so clothes are made stronger. Skin isn't: pushed like that, tan and brown came out orange.
			float hue = (mine.g - mine.b) / max(mine.r - mine.b, 0.001);
			float skin = person ? smoothstep(0.16, 0.22, hue) * smoothstep(0.56, 0.46, hue) * smoothstep(0.80, 0.68, 1.0 - c.b / max(c.r, 0.01)) * step(c.g, c.r) : 0.0;
			mine = max(mix(vec3(dot(mine, vec3(0.25, 0.65, 0.10))), mine, person ? mix(1.38, 1.06, skin) : 1.12), vec3(0.002)) * (person ? 0.80 : 0.92);
			mine *= mix(vec3(1.0), vec3(0.84, 0.70, 0.63), skin);
			float marble = smoothstep(0.52, 0.64, smear(p * vec2(0.16, 0.34) + 0.6 * smear(p * 0.4)));
			mine = mix(mine, min(mine * 1.5 + 0.010, vec3(1.0)), marble * 0.28);
			float open = 0.44 + 0.56 * smoothstep(-0.9, 0.7, f.y + f.z * 0.55);                                   // how much of the sky it sees
			float foot = mix(0.70, 1.0, smoothstep(0.0, 7.0, -on.y));
			vec3 light = vec3(0.90, 1.02, 1.20) * open * foot * 1.06;
			light += vec3(0.50, 0.58, 0.78) * max(0.0, dot(f, vec3(0.743, 0.155, 0.650))) * 0.80;
			light += vec3(0.24, 0.19, 0.13) * max(0.0, dot(f, vec3(-0.611, -0.270, 0.744)));
			vec3 lit = mine * light + mine * mine * 0.10;                                                          // (a little goes in and comes out again)
			float shine = pow(max(0.0, dot(f, normalize(vec3(0.40, 0.42, 0.92)))), 26.0);
			lit += vec3(0.10, 0.11, 0.13) * shine + 0.012 * smoothstep(0.55, 1.0, 1.0 - f.z);
			c.rgb = developed(lit);
		}
		if (wet > 0.3) {
			float up = -on.y - wet * 0.95;                                             // over the water
			float half_ = person ? 7.5 : 9.5;
			float ring = length(vec2(on.x / half_, up / (half_ * 0.42))) - 1.0;
			float front = up < 0.0 ? 1.0 : 0.0;
			float under = front * smoothstep(-0.02, 0.06, ring) + smoothstep(0.0, -1.0, up) * step(1.0, abs(on.x / half_));
			c.a *= 1.0 - clamp(under, 0.0, 1.0);
			float coil = smoothstep(0.20, 0.12, abs(ring)) * smoothstep(0.3, 1.0, wet) * max(front, 1.0 - c.a);
			c = mix(c, vec4(vec3(0.95, 0.98, 0.98) * (0.84 + 0.16 * smoothstep(0.15, -0.15, ring * sign(-up))), 1.0), coil);
		}
	}
	COLOR = c * tint;
}
