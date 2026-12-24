// The Ruin, painted by light: what the room and the figures share. Everything is worked out in the room's own units (x right, y away
// from you, z up), so a flame, a pillar and a person all agree about where they are.
const float LC = 0.6819984;   // cos and sin of how far the camera leans back (47 degrees)
const float LS = 0.7313537;
const vec3 UP = vec3(0.0, LC, LS);
const vec3 DAYLIGHT = vec3(1.05, 1.45, 1.10);
const vec3 BACK = vec3(0.0, -LS, LC);

uniform vec2 span;                 // the picture's size in units
uniform float height;              // the height its blue channel stands for
uniform vec3 sun;                  // toward the daylight
uniform float level[8];            // how bright each baked light is now: day, sky, and up to six more (a room's own json names them)
uniform vec3 tint[8];              // and its colour (times how strongly it was baked)
uniform vec3 lamp_at[8];
uniform vec4 flame;                // the flame your companion carries: where, and how bright
uniform vec4 floor_map;            // what the picture of the light on the floor covers: its left, its far edge, how wide, how deep
uniform vec4 beam;                 // daylight that moves (the Grove's): where on the floor, how wide, how bright
uniform float exposure = 2.5;

vec3 out_of_cam(vec2 e) {          // which way a face looks, from the two numbers kept of it
	vec2 n = e * 2.0 - 1.0;
	return normalize(vec3(n.x, 0.0, 0.0) + UP * n.y + BACK * sqrt(max(1.0 - dot(n, n), 0.0)));
}

// How much of a light at L reaches P past an upright post.
float past(vec4 post, vec3 P, vec3 L, float soft) {
	vec2 d = L.xy - P.xy;
	float t = clamp(dot(post.xy - P.xy, d) / max(dot(d, d), 1e-4), 0.0, 1.0);
	float off = length(P.xy + d * t - post.xy);
	float blur = 0.03 + soft * t * 1.6;                       // sharp where it stands, soft far off
	float hit = smoothstep(post.z + blur, post.z - blur, off) * smoothstep(post.w + 0.05, post.w - 0.12, mix(P.z, L.z, t));
	return 1.0 - hit * smoothstep(post.z - 0.02, post.z + 0.10, length(P.xy - post.xy));   // (never its own shadow: the light's angle does that)
}

// The moving daylight at P: a round of sun on the floor and all the air above it along the light, its edge broken by leaves.
float beam_at(vec3 P) {
	if (beam.w <= 0.0) { return 0.0; }
	vec2 d = P.xy - sun.xy * (P.z / sun.z) - beam.xy;
	float a = atan(d.y, d.x);
	float r = length(d) / beam.z + 0.10 * sin(a * 5.0 + TIME * 0.4) + 0.07 * sin(a * 11.0 - TIME * 0.23);
	float leaf = sin(d.x * 5.1 + sin(d.y * 3.7 + TIME * 0.35) * 1.3) * sin(d.y * 4.6 + sin(d.x * 4.1 - TIME * 0.27) * 1.2);
	return beam.w * smoothstep(1.08, 0.78, r) * (1.0 - 0.75 * smoothstep(0.35, 0.75, leaf));
}

vec3 flame_colour() { return vec3(1.0, 0.45, 0.16); }

vec3 develop(vec3 c) {             // film: deep darks, highlights that roll off warm
	c *= exposure;
	c = c * (2.51 * c + 0.03) / (c * (2.43 * c + 0.59) + 0.14);
	return pow(clamp(c, 0.0, 1.0), vec3(1.0 / 2.2));
}
