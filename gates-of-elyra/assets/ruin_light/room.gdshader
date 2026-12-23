shader_type canvas_item;
render_mode unshaded;
#include "light.gdshaderinc"
const int POSTS = 18;
uniform vec4 pillars[POSTS];       // things that throw the carried flame's shadow: x, y, radius, height
uniform vec4 you;                  // x, y, radius, height
uniform vec4 fox;
uniform vec4 feet[8];              // everyone standing about: x, y, how dark it is under them, how wide they are
uniform vec2 centre;               // the picture's middle, in world px
uniform vec4 fade;                 // how far (in units) the picture thins out over each edge: left, top, right, bottom
uniform float open = 1.0;          // how much of the room is there: it comes in as you step into it
uniform sampler2D colour : filter_linear;    // what each stone is
uniform sampler2D shape : filter_linear;     // which way it faces, how high it stands; alpha: standing water
uniform sampler2D heights : filter_linear, hint_default_black;   // the same heights, exact and smooth, for the mirror
uniform sampler2D light_a : filter_linear;
uniform sampler2D light_b : filter_linear, hint_default_black;

varying vec2 place;                // units from the picture's middle
void vertex() { place = ((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - centre) / 28.0; }

vec3 lit_simply(vec2 q) {          // what a place looks like by the fixed lights alone
	vec4 a = texture(light_a, q);
	vec4 b = texture(light_b, q);
	a *= a; b *= b;
	vec3 e = tint[0] * level[0] * a.r + tint[1] * level[1] * a.g + tint[2] * level[2] * a.b + tint[3] * level[3] * a.a
		+ tint[4] * level[4] * b.r + tint[5] * level[5] * b.g + tint[6] * level[6] * b.b + tint[7] * level[7] * b.a;
	return pow(texture(colour, q).rgb, vec3(2.2)) * e;
}

float glint(vec3 L, vec3 P, float rip, float narrow) {      // a flame's reflection: a long broken streak on the water
	float dx = P.x - L.x + rip * 0.13;
	float dy = P.y * LC - (L.y * LC - L.z * LS);
	return exp(-dx * dx * narrow * narrow - dy * dy * 1.1) * smoothstep(-0.75, 0.55, rip);
}

void fragment() {
	vec2 at = place / span + 0.5;                // where in the picture; past its edge there is nothing of it
	vec4 rim = clamp(vec4(place + span * 0.5, span * 0.5 - place) / max(fade, vec4(0.01)), 0.0, 1.0);
	rim = rim * rim * (3.0 - 2.0 * rim);
	float seen_at_all = rim.x * rim.y * rim.z * rim.w * open;
	if (seen_at_all <= 0.0) {
		COLOR = vec4(0.0);
	} else {
	vec3 c = texture(colour, at).rgb;
	vec4 s = texture(shape, at);
	vec3 N = out_of_cam(s.rg);
	float z = s.b * height;
	vec3 P = vec3((at.x - 0.5) * span.x, ((0.5 - at.y) * span.y - z * LS) / LC, z);
	float low = smoothstep(0.35, 0.0, z);
	vec2 sway = vec2(sin(TIME * 0.7 + P.x * 0.9), cos(TIME * 0.53 + P.y)) * 0.0011 * low;     // leaves stir in the hole overhead
	vec4 a = texture(light_a, at);
	vec4 b = texture(light_b, at);
	float day = texture(light_a, at + sway).r;
	a *= a; b *= b; day *= day;

	// The two of you: a soft dark underfoot, and a shadow away from each light.
	float under = 1.0;
	if (low > 0.0) {
		for (int i = 0; i < 8; i++) {
			vec2 e = (P.xy - feet[i].xy) * vec2(1.0, 1.1) / max(feet[i].w, 0.05);
			under *= 1.0 - low * feet[i].z * exp(-dot(e, e));
		}
	}
	vec3 far = P + sun * 9.0;
	float yours = past(you, P, far, 0.03) * past(fox, P, far, 0.03);
	day *= yours;
	vec3 got = tint[0] * level[0] * day + tint[1] * level[1] * a.g * under;
	got += (tint[2] * level[2] * a.b + tint[3] * level[3] * a.a + tint[4] * level[4] * b.r + tint[5] * level[5] * b.g) * under;
	got += (tint[6] * level[6] * b.b + tint[7] * level[7] * b.a) * under;

	got += DAYLIGHT * beam_at(P) * yours * max(dot(N, sun), 0.0);

	// The flame your companion carries: the one light worked out as you play.
	vec3 L = flame.xyz - P;
	float d2 = dot(L, L);
	vec3 l = L / sqrt(max(d2, 1e-4));
	float glow = flame.w / (d2 + 0.30) * smoothstep(64.0, 36.0, d2);      // (nothing past eight units: too dim to see, and not worth working out)
	if (d2 < 64.0) {
		float lit = max(dot(N, l), 0.0);
		if (lit > 0.0) {
			lit *= past(you, P, flame.xyz, 0.07);
			for (int i = 0; i < POSTS; i++) {
				lit *= past(pillars[i], P, flame.xyz, 0.05);
			}
		}
		got += flame_colour() * (glow * lit + 0.10 * flame.w / (d2 + 3.0) * smoothstep(64.0, 30.0, d2) * (0.6 + 0.4 * dot(N, l)));
	}
	vec3 base = pow(c, vec3(2.2));
	vec3 col = base * got;

	// Standing water: a dark mirror. Follow the look on from the water, up and away, until it meets something, and show that.
	if (s.a > 0.02) {
		float rip = 0.5 * sin(P.y * 9.0 + 1.5 * sin(P.x * 1.7 + TIME * 0.3) - TIME * 1.1) + 0.3 * sin(P.y * 19.0 - P.x * 2.1 + TIME * 0.8)
			+ 0.2 * sin(P.y * 37.0 + P.x * 3.7 - TIME * 1.7);
		vec3 seen = vec3(0.004, 0.008, 0.007) * level[1];
		float v0 = (0.5 - at.y) * span.y;
		for (int i = 1; i < 15; i++) {
			float k = float(i) * 0.30;                                  // how far along
			vec2 q = vec2(at.x + 0.0009 * min(k, 1.5) * sin(P.y * 8.0 + 1.5 * sin(P.x * 1.7 + TIME * 0.3) - TIME * 1.1), 0.5 - (v0 + 2.0 * k * LS * LC) / span.y);
			if (q.y < 0.0) { break; }
			float high = texture(heights, q).r;
			if (high > k * LC && high > 0.16) {
				float near = k - 0.30;                                  // it was somewhere in that last step: close in on it
				for (int j = 0; j < 8; j++) {
					float half_ = (near + k) * 0.5;
					q.y = 0.5 - (v0 + 2.0 * half_ * LS * LC) / span.y;
					if (texture(heights, q).r > half_ * LC) { k = half_; } else { near = half_; }
				}
				q.y = 0.5 - (v0 + 2.0 * k * LS * LC) / span.y;
				seen = lit_simply(q);
				break;
			}
		}
		for (int i = 2; i < 7; i++) {
			seen += tint[i] * level[i] * glint(lamp_at[i], P, rip, 1.6) * 0.45;
		}
		seen += flame_colour() * flame.w * 1.3 * glint(flame.xyz, P, rip, 6.0);
		col = mix(col, col * 0.55 + seen * 0.62, s.a);
	}
	COLOR = vec4(develop(col), seen_at_all);
	}
}
