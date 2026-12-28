// How high the duvet is at a spot, px up the screen: Quilt.up (scripts/world/quilt.gd), the same sum.
float quilt_up(vec2 p) {
	float a = p.x / 72.0 + p.y / 48.0, b = p.x / 72.0 - p.y / 48.0;
	return 9.83 * sqrt(abs(sin(PI * a)) * abs(sin(PI * b))) - 7.02;
}
