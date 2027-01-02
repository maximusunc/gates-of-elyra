// The light the Riverbank's clay is photographed in, and how the photograph is developed: the same as the baked pictures' (tools/riverbank_look/bake.py, pack.py),
// for whatever is drawn as we look at it. Linear colours in, the screen's out.

// A camera's film: bright colours ease off toward white instead of cutting out (AgX, as Blender has it, and a little brighter and firmer after: pack.py's curve).
vec3 developed(vec3 v) {
	v = mat3(vec3(0.842479, 0.0423283, 0.0423757), vec3(0.0784336, 0.878469, 0.0784336), vec3(0.0792237, 0.0791661, 0.879143)) * v;
	v = clamp((log2(max(v, 1e-6)) + 12.47393) / 16.5, 0.0, 1.0);
	vec3 a = v * v;
	vec3 b = a * a;
	v = 15.5 * b * a - 40.14 * b * v + 31.96 * b - 6.868 * a * v + 0.4298 * a + 0.1191 * v - 0.00232;
	v = mat3(vec3(1.196879, -0.0528968, -0.0529716), vec3(-0.0980209, 1.151904, -0.0980435), vec3(-0.0990297, -0.0989612, 1.151074)) * v;
	v = clamp(v, 0.0, 1.0);
	v = pow(v, vec3(1.16));                                       // ("medium high contrast")
	return clamp(mix(v * 1.13, 1.0 - (1.0 - v) * (1.0 - v) * 1.02, 0.28), 0.0, 1.0);
}

float pick(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float smear(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(pick(i), pick(i + vec2(1.0, 0.0)), f.x), mix(pick(i + vec2(0.0, 1.0)), pick(i + vec2(1.0, 1.0)), f.x), f.y);
}

// The ridges of a fingertip pressed in here and there: how they tilt the clay. size: how far apart the fingers came down, px.
vec2 prints_at(vec2 p, float size, float ridge) {
	vec2 i = floor(p / size);
	float near = 9.0;
	vec2 to = vec2(0.0);
	float who = 0.0;
	for (int k = 0; k < 9; k++) {
		vec2 c = i + vec2(float(k % 3) - 1.0, float(k / 3) - 1.0);
		vec2 o = p / size - c - vec2(pick(c), pick(c + 7.3));
		float d = dot(o, o);
		if (d < near) {
			near = d;
			to = o;
			who = pick(c + 3.1);
		}
	}
	float d = sqrt(near);
	return to / max(d, 0.05) * cos(d * size * 6.283 / ridge + 1.6 * smear(p * 0.5)) * smoothstep(0.50, 0.30, d) * step(who, 0.62);
}
