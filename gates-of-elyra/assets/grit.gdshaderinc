// PASTEL ON SANDPAPER (Hollowsong): what every surface of that world has in common. The paper is dark and rough; a stick of
// pastel dragged over it leaves colour on the grains it touches and misses the hollows, so the paper shows through everything.
//   grit  one seamless tile: R how high each grain stands (evenly spread 0..1), G the drag of the stick (streaks along x)

uniform sampler2D grit : repeat_enable, filter_linear;
uniform vec3 paper = vec3(0.225, 0.120, 0.135);

float tooth(vec2 p) {
	return texture(grit, p * 3.1 / 512.0).r;
}

// `ink` as the stick leaves it at `p`; `along` is p with the way it was dragged turned to x; `press` how hard (0..1); `dust` how
// far the hollows have filled with the colour's own dust (0: bare paper)
vec3 rubbed(vec3 ink, vec2 p, vec2 along, float press, float dust, float t) {
	float s = texture(grit, along * vec2(1.1, 2.2) / 512.0 + 0.37).g;
	float s2 = texture(grit, along * vec2(0.8, 1.5) / 512.0 + 0.81).g;
	float t2 = tooth(p.yx + 71.0);
	vec3 hollow = mix(paper, ink * vec3(0.74, 0.66, 0.68), dust);
	vec3 c = mix(hollow, ink * 0.93, smoothstep(-0.16, 0.16, press + 0.50 * (s - 0.5) - t));
	c = mix(c, ink * 1.06 + vec3(0.04, 0.03, 0.015), smoothstep(-0.14, 0.14, (press - 0.34) * 1.45 * s2 - t2));          // a second pass, on the high grains
	c = mix(c, paper, 0.75 * smoothstep(0.02, 0.10, t - 0.93 - 0.10 * s));                // a few pits go right down to the paper
	float relief = t - tooth(p - vec2(0.45, 0.25));                                      // each grain lit from the west
	return c * (1.0 + 0.20 * relief);
}
