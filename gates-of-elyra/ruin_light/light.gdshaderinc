// The Ruin, painted by light: what the room and the figures share. Everything is worked out in the room's own units (x right, y away
// from you, z up), so a flame, a pillar and a person all agree about where they are.
const float LC = 0.6819984;   // cos and sin of how far the camera leans back (47 degrees)
const float LS = 0.7313537;
const vec3 UP = vec3(0.0, LC, LS);
const vec3 BACK = vec3(0.0, -LS, LC);

uniform vec2 span;                 // the picture's size in units
uniform float height;              // the height its blue channel stands for
uniform vec3 sun;                  // toward the daylight
uniform float level[8];            // how bright each baked light is now: day, sky, four alcoves, brazier, lamp
uniform vec3 tint[8];              // and its colour (times how strongly it was baked)
uniform vec3 lamp_at[8];
uniform vec4 flame;                // the flame your companion carries: where, and how bright
uniform vec4 pillars[14];          // things that throw its shadow: x, y, radius, height
uniform vec4 you;                  // x, y, radius, height
uniform vec4 fox;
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

vec3 flame_colour() { return vec3(1.0, 0.45, 0.16); }

vec3 develop(vec3 c) {             // film: deep darks, highlights that roll off warm
	c *= exposure;
	c = c * (2.51 * c + 0.03) / (c * (2.43 * c + 0.59) + 0.14);
	return pow(clamp(c, 0.0, 1.0), vec3(1.0 / 2.2));
}
