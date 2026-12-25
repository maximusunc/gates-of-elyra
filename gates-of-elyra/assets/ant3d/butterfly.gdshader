shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
#include "res://assets/ant3d/light.gdshaderinc"
// Butterflies (AntFlies), all in one drawing. INSTANCE_CUSTOM: x how far up its fore wings are (radians, 0 is flat out), y the hind ones,
// z how much the tips trail behind, w which sort it is (0 bordered, 1 a white, 2 one with eyes on its wings).
// UV2.x: 0 its body, 1 a fore wing, 2 a hind one; UV2.y: which side. On a wing UV.x goes round it, front to back, and UV.y out from the
// body to the edge, so a vein is one UV.x.
uniform vec4 perches[8];          // the flower each is on: its foot (x, z), how high the head is, and how much it has hold of it
varying vec3 wp;
varying vec3 nn;                  // off the top of the wing
varying vec3 kind;
varying vec2 spread;              // where on the wing, laid out flat: out from the body, and forward

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 off = VERTEX - mid;
	nn = NORMAL;
	spread = vec2(0.0);
	if (UV2.x > 0.5) {
		vec3 out_ = normalize(MODEL_MATRIX[0].xyz) * UV2.y;
		float x = dot(off, out_);
		spread = vec2(x, dot(off, normalize(MODEL_MATRIX[2].xyz))) / length(MODEL_MATRIX[0].xyz);
		float a = (UV2.x > 1.5 ? INSTANCE_CUSTOM.y : INSTANCE_CUSTOM.x) - INSTANCE_CUSTOM.z * x * x;
		off += out_ * x * (cos(a) - 1.0) + up * x * sin(a);
		nn = up * cos(a) - out_ * sin(a);
	}
	VERTEX = mid + off;
	vec4 p = perches[INSTANCE_ID];    // (and it goes where its flower goes in the wind: the same sway as plant.gdshader)
	float give = min(pow(max(p.z, 0.0) * 0.25, 1.6), 2.2) * p.w;
	VERTEX.x += give * (0.16 * sin(TIME * 0.9 + p.x * 0.35 + p.z * 0.35) + 0.04 * sin(TIME * 2.7 + p.y * 2.0 + p.z));
	VERTEX.z += give * 0.09 * sin(TIME * 1.1 + p.x * 0.7 + p.y * 0.4);
	wp = VERTEX;
	kind = vec3(UV2, INSTANCE_CUSTOM.w);
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec3 n = normalize(nn);
	float thin = 0.0;
	if (kind.x < 0.5) {
		n *= FRONT_FACING ? 1.0 : -1.0;
	} else {
		bool under = dot(n, CAMERA_POSITION_WORLD - wp) < 0.0;
		n *= under ? -1.0 : 1.0;
		float spot = distance(spread, kind.x < 1.5 ? vec2(0.51, 0.37) : vec2(0.38, -0.25));
		float r = UV.y;
		float cell = UV.x * 7.0;
		float f = abs(fract(cell) - 0.5);                      // 0.5 on a vein, 0 half way between two
		vec3 dark = vec3(0.022, 0.013, 0.018);
		float vein = smoothstep(0.030, 0.012, (0.5 - f) * (0.12 + r * 0.22));
		float tip = kind.x < 1.5 ? smoothstep(0.55, 0.15, abs(UV.x - 0.30)) : 0.0;
		float scallop = 0.045 * cos((fract(cell) - 0.5) * TAU);
		c *= mix(0.62, 1.12, smoothstep(0.0, 0.7, r));
		if (kind.z < 0.5) {
			float rim = smoothstep(0.0, 0.03, r - 0.86 + tip * 0.12 - scallop);
			c = mix(c, dark, max(rim, vein * 0.9));
			float dots = length(vec2((fract(cell) - 0.5) * 0.30, r - 0.935));
			c = mix(c, vec3(0.95, 0.90, 0.80), smoothstep(0.034, 0.024, dots));
		} else if (kind.z < 1.5) {
			c = mix(c, vec3(0.10, 0.09, 0.12), tip * smoothstep(0.80, 0.86, r - scallop) * 0.9);
			c = mix(c, vec3(0.12, 0.10, 0.13), smoothstep(0.052, 0.042, spot) * 0.85 * step(kind.x, 1.5));
			c *= 1.0 - vein * 0.30;
		} else {
			float rim = smoothstep(0.0, 0.03, r - 0.90 - scallop * 0.5);
			c = mix(c, dark, max(rim, vein * 0.45));
			c = mix(c, vec3(0.86, 0.62, 0.12), smoothstep(0.108, 0.098, spot));
			c = mix(c, dark, smoothstep(0.086, 0.076, spot));
			c = mix(c, vec3(0.12, 0.30, 0.80), smoothstep(0.052, 0.042, spot));
			c = mix(c, vec3(1.0), smoothstep(0.020, 0.012, distance(spread, (kind.x < 1.5 ? vec2(0.51, 0.37) : vec2(0.38, -0.25)) + vec2(-0.012, 0.018))));
		}
		c = under ? mix(c, vec3(0.42, 0.34, 0.24), 0.38) : c;   // paler beneath
		thin = 0.75;
	}
	float s = sunlit(wp + to_sun * 0.08, 0.005);
	ALBEDO = far_off(in_light(c, c * thin, n, s, 1.0) + c * SKY * 0.35 * thin, CAMERA_POSITION_WORLD, wp);
}
