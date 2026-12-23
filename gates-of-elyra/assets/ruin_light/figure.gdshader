shader_type canvas_item;
render_mode unshaded;
#include "light.gdshaderinc"
// Someone in the room (LitFigure): lit by the same lights as the stones, and hidden by whatever stands in front. The sheet has no
// colours, only which way each bit faces (rg), how light or dark it is (b), and in a second picture WHICH PART it is; the parts'
// colours are given here, so everyone's own coat or clothes come out of one sheet. The same sheet hung upside down is a reflection.
uniform sampler2D part : filter_nearest;     // 0 nothing, then the sheet's parts from 1
uniform vec3 palette[10];                    // their colours (as light, not as sRGB)
uniform sampler2D shape : filter_linear;     // the room's: how high its stones stand (b), and where there's water (a)
uniform sampler2D floor_a : filter_linear;   // the light on the floor, seen from above
uniform sampler2D floor_b : filter_linear, hint_default_black;
uniform vec2 at;                             // where it stands, in the room's units
uniform float flip = 1.0;                    // -1: drawn facing the other way
uniform float own = 0.0;                     // 1: the one carrying the flame
uniform vec3 wash = vec3(1.0);               // laid over all of it (a companion's warmth)
uniform float ghost = 0.0;                   // how much of it still shows through what hides it
uniform float tall = 99.0;                   // it is a block this high (units), and what's drawn above that is its top, going away
uniform float sunk = 0.0;                    // how far (px) it has gone down into the floor
varying vec2 px;                             // game px from its feet
varying flat float mirror;
varying flat float there;                  // how much of it is there (a fade)

void vertex() {
	vec2 feet = MODEL_MATRIX[3].xy;
	px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - feet;
	there = COLOR.a;
	mirror = step(MODEL_MATRIX[1][1], 0.0);
	px.y *= 1.0 - 2.0 * mirror;
}

vec2 floor_uv(vec2 p) { return vec2(p.x - floor_map.x, floor_map.y - p.y) / floor_map.zw; }

vec3 dye(ivec2 p, ivec2 size) { return palette[int(texelFetch(part, clamp(p, ivec2(0), size - 1), 0).r * 255.0 / 16.0 + 0.5)]; }

void fragment() {
	vec4 s = texture(TEXTURE, UV);
	ivec2 size = textureSize(part, 0);
	vec2 q = UV * vec2(size) - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = fract(q);
	vec3 base = mix(mix(dye(i, size), dye(i + ivec2(1, 0), size), f.x), mix(dye(i + ivec2(0, 1), size), dye(i + ivec2(1, 1), size), f.x), f.y);
	base *= s.b * wash;
	float alpha = s.a * there;
	vec2 e = s.rg;
	e.x = flip < 0.0 ? 1.0 - e.x : e.x;
	vec3 N = out_of_cam(e);
	float up = max(-px.y / 28.0, 0.0);
	float z = min(up / LS, tall);
	vec3 P = vec3(at.x + px.x / 28.0, at.y + max(up - tall * LS, 0.0) / LC, max(z - sunk / 28.0 / LS, 0.0));
	alpha *= step(px.y + sunk, 1.0 + 40.0 * step(sunk, 0.0));
	// Is something of the room nearer the camera here?
	float v = at.y * LC - (px.y + sunk) / 28.0;
	if (mirror > 0.5) {
		alpha *= texture(shape, vec2(P.x / span.x + 0.5, 0.5 - (at.y * LC + px.y / 28.0) / span.y)).a * 0.55;
	} else {
		float rz = texture(shape, vec2(P.x / span.x + 0.5, 0.5 - v / span.y)).b * height;
		alpha *= max(ghost, smoothstep(-0.42, -0.30, (v - rz * LS) / LC - P.y + max(px.y + sunk, 0.0) / 28.0 / LC));
	}

	vec4 a = texture(floor_a, floor_uv(P.xy));
	vec4 b = texture(floor_b, floor_uv(P.xy));
	float day = texture(floor_a, floor_uv(P.xy - sun.xy * (z / sun.z))).r;
	a *= a; b *= b; day *= day;
	vec3 got = tint[0] * level[0] * day * (0.16 + 1.25 * max(dot(N, sun), 0.0));
	got += DAYLIGHT * beam_at(P) * (0.13 + max(dot(N, sun), 0.0));
	got += tint[1] * level[1] * max(a.g, 0.60) * (0.75 + 0.35 * N.z);
	float w[8] = { 0.0, 0.0, a.b, a.a, b.r, b.g, b.b, b.a };
	for (int k = 2; k < 8; k++) {
		got += tint[k] * level[k] * w[k] * (0.30 + 1.3 * max(dot(N, normalize(lamp_at[k] - P)), 0.0));
	}
	vec3 L = flame.xyz + vec3(0.0, -0.35, 0.0) - P;     // (a little toward you, so it lights the side you see)
	float d2 = dot(L, L);
	got += flame_colour() * flame.w * mix(1.0, 0.42, own) * (max(dot(N, normalize(L)), 0.0) + 0.16) / (d2 + mix(0.45, 0.8, own));
	COLOR = vec4(develop(base * got), alpha);
}
