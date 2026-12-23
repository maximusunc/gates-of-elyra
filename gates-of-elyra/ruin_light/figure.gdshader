shader_type canvas_item;
render_mode unshaded;
#include "light.gdshaderinc"
// You, or your companion: lit by the same lights as the stones, and hidden by whatever stands in front.
uniform sampler2D form : filter_linear;      // the sheet's other half: which way each part faces
uniform sampler2D shape : filter_linear;     // the room's
uniform sampler2D floor_a : filter_linear;   // the light on the floor, seen from above
uniform sampler2D floor_b : filter_linear;
uniform vec2 at;                             // where it stands
uniform float flip = 1.0;
uniform float mirror = 0.0;                  // 1: its reflection, only where there is water
uniform sampler2D colour : filter_linear;    // the room's: alpha is water
uniform float own = 0.0;                     // 1: the one carrying the flame
uniform float grain = 1.0;                   // game px to a texel
varying vec2 px;                             // game px from its feet

void vertex() { px = VERTEX * grain; }

vec2 floor_uv(vec2 p) { return vec2(p.x / 26.0 + 0.5, (8.0 - p.y) / 22.0); }

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 e = texture(form, UV).rg;
	e.x = flip < 0.0 ? 1.0 - e.x : e.x;
	vec3 N = out_of_cam(e);
	float z = max(-px.y / 28.0 / LS, 0.0);
	vec3 P = vec3(at.x + px.x / 28.0, at.y, z);
	// Is something of the room nearer the camera here?
	float v = at.y * LC - px.y / 28.0;
	float rz = texture(shape, vec2(P.x / span.x + 0.5, 0.5 - v / span.y)).b * height;
	float ry = (v - rz * LS) / LC;
	if (mirror > 0.5) {
		vec2 w = vec2(P.x / span.x + 0.5, 0.5 - (at.y * LC + px.y / 28.0) / span.y);
		c.a *= texture(colour, w).a * 0.55;
	} else {
		c.a *= smoothstep(-0.42, -0.30, ry - at.y);
	}

	vec4 a = texture(floor_a, floor_uv(P.xy));
	vec4 b = texture(floor_b, floor_uv(P.xy));
	float day = texture(floor_a, floor_uv(P.xy - sun.xy * (z / sun.z))).r;
	a *= a; b *= b; day *= day;
	vec3 got = tint[0] * level[0] * day * (0.16 + 1.25 * max(dot(N, sun), 0.0));
	got += tint[1] * level[1] * max(a.g, 0.45) * (0.75 + 0.35 * N.z);
	float w[8] = { 0.0, 0.0, a.b, a.a, b.r, b.g, b.b, b.a };
	for (int i = 2; i < 8; i++) {
		got += tint[i] * level[i] * w[i] * (0.30 + 1.3 * max(dot(N, normalize(lamp_at[i] - P)), 0.0));
	}
	vec3 L = flame.xyz + vec3(0.0, -0.35, 0.0) - P;     // (a little toward you, so it lights the side you see)
	float d2 = dot(L, L);
	got += flame_colour() * flame.w * mix(1.0, 0.42, own) * (max(dot(N, normalize(L)), 0.0) + 0.16) / (d2 + mix(0.45, 0.8, own));
	COLOR = vec4(develop(pow(c.rgb, vec3(2.2)) * got), c.a);
}
