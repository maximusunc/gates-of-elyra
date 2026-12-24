shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
#include "res://assets/ant3d/light.gdshaderinc"
// Everything that grows. A vertex's colour is what it's made of, its alpha how much light comes through it; UV is where on the leaf, and
// UV2.x which leaf's pattern: 1 grass, 2 clover, 3 a petal, 4 a flower's middle, 5 a dandelion's down.
uniform vec4 bodies[8];            // where everyone near is, and how wide: blades lean out of the way
uniform int about = 0;             // how many of them
uniform float wind = 1.0;
varying vec3 wp;
varying vec3 nn;
varying float high;
varying vec4 leaf;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	high = VERTEX.y;
	float give = min(pow(max(high, 0.0) * 0.25, 1.6), 2.2);
	float t = TIME * wind;
	VERTEX.x += give * (0.16 * sin(t * 0.9 + foot.x * 0.35 + high * 0.35) + 0.04 * sin(t * 2.7 + foot.z * 2.0 + high));
	VERTEX.z += give * 0.09 * sin(t * 1.1 + foot.x * 0.7 + foot.z * 0.4);
	for (int i = 0; i < about; i++) {
		vec2 d = VERTEX.xz - bodies[i].xz;
		float l = length(d);
		VERTEX.xz += d / max(l, 0.05) * max(bodies[i].w - l, 0.0) * 0.8 * smoothstep(0.02, 0.5, high) * smoothstep(3.0, 0.8, high);
	}
	// whatever stands right at the eye ducks out of its way
	if ((CAMERA_VISIBLE_LAYERS & 1u) != 0u) {
		float near = smoothstep(0.75, 1.7, distance(foot.xz, CAMERA_POSITION_WORLD.xz)) * out_of_the_way(foot.xz, 0.95);
		VERTEX.y *= near;
		VERTEX.xz = mix(foot.xz, VERTEX.xz, near);
	}
	wp = VERTEX;
	nn = NORMAL;
	leaf = vec4(UV, UV2);
}

void fragment() {
	if (for_the_sun(CAMERA_VISIBLE_LAYERS)) {
		ALBEDO = as_depth((sun_from * vec4(wp, 1.0)).z);
	} else {
		vec3 n = normalize(nn) * (FRONT_FACING ? 1.0 : -1.0);
		vec3 c = COLOR.rgb;
		float thin = COLOR.a;
		float shine = 0.0;
		if (leaf.z < 0.5) {
		} else if (leaf.z < 1.5) {
			float x = abs(leaf.x * 2.0 - 1.0);
			float rib = smoothstep(0.16, 0.05, x);
			float lines = 0.5 + 0.5 * sin(x * 24.0 + 1.0);
			c *= 0.84 + 0.22 * lines * smoothstep(0.02, 0.25, leaf.y);
			c *= 1.0 + rib * 0.35;
			c = mix(c, vec3(0.30, 0.34, 0.08), 0.35 * smoothstep(0.86, 1.0, leaf.y));
			thin *= 1.0 - rib * 0.45;
			shine = 0.30;
		} else if (leaf.z < 2.5) {
			float u = leaf.x * 2.0 - 1.0;
			float side = abs(leaf.y * 9.0 - abs(u) * 3.4 - 0.5 - floor(leaf.y * 9.0 - abs(u) * 3.4));
			float vein = max(smoothstep(0.10, 0.02, abs(u)), smoothstep(0.12, 0.02, side) * 0.55);
			float mark = smoothstep(0.075, 0.025, abs(leaf.y - 0.50 + 0.20 * abs(u) - 0.08)) * smoothstep(1.0, 0.72, abs(u));
			c = mix(c, vec3(0.45, 0.72, 0.40), mark * 0.62);
			c *= 1.0 - vein * 0.22;
			thin *= 1.0 - vein * 0.5;
			shine = 0.22;
		} else if (leaf.z < 3.5) {
			c *= 0.86 + 0.14 * sin(leaf.x * 26.0) * (1.0 - leaf.y * 0.4);
			c = mix(c * vec3(0.72, 0.58, 0.86), c, smoothstep(0.0, 0.55, leaf.y));
		} else if (leaf.z < 4.5) {
			vec2 q = fract(leaf.xy * vec2(26.0, 9.0)) - 0.5;
			c *= 0.62 + 0.75 * smoothstep(0.5, 0.1, length(q));
		}
		float s = sunlit(wp + to_sun * 0.10, 0.006);
		float open_ = mix(0.62, 1.0, smoothstep(0.0, 2.0, high));
		vec3 way = normalize(CAMERA_POSITION_WORLD - wp);
		s = mix(0.30, 1.0, s);          // (a leaf's shade is never whole: light comes through the one that casts it)
		vec3 lit = in_light(c, c * vec3(1.25, 1.30, 0.55) * thin, n, s, open_);
		lit += c * SKY * 0.55 * thin * open_;
		lit += SUN * shine * s * pow(max(dot(reflect(-to_sun, n), way), 0.0), 18.0);
		lit += SKY * shine * 0.35 * pow(1.0 - abs(dot(n, way)), 3.0) * open_;
		ALBEDO = far_off(lit, CAMERA_POSITION_WORLD, wp);
	}
}
