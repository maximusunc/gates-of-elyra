shader_type spatial;
render_mode unshaded, cull_back, world_vertex_coords;
#include "res://assets/ant3d/light.gdshaderinc"
// Tea in the cup: dark, clear at the rim, the sky lying in it, going round when it has been stirred. Or a cap of cordial.
uniform vec3 mid;
uniform float wide = 3.0;
uniform float turned = 0.0;        // how far round it has gone (radians)
uniform float stirred = 0.0;       // 0 still .. 1 just stirred
uniform vec4 deep : source_color = vec4(0.26, 0.10, 0.02, 1.0);
uniform vec4 thin : source_color = vec4(0.78, 0.40, 0.10, 1.0);
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	vec2 q = (wp.xz - mid.xz) / wide;
	float r = length(q);
	float a = atan(q.y, q.x) - turned * (1.15 - r * 0.5);
	float rings = sin(a * 3.0 + r * 13.0) * 0.5 + 0.5;
	vec2 rip = vec2(sin(wp.x * 5.0 + TIME * 1.1) + sin(wp.z * 3.7 - TIME * 0.8), sin(wp.z * 4.6 + TIME * 0.9) + sin(wp.x * 3.1 - TIME)) * 0.012;
	rip += vec2(cos(a), sin(a)) * (rings - 0.5) * 0.10 * stirred;
	vec3 n = normalize(vec3(rip.x, 1.0, rip.y));
	vec3 way = normalize(CAMERA_POSITION_WORLD - wp);
	float s = sunlit(wp + vec3(0.0, 0.02, 0.0), 0.003);
	vec3 c = mix(deep.rgb, thin.rgb, smoothstep(0.55, 1.0, r) * 0.8 + 0.12 * rings * stirred) * (0.55 + 0.8 * s);
	float glance = 0.05 + 0.75 * pow(1.0 - max(dot(n, way), 0.0), 4.0);
	vec3 up = reflect(-way, n);
	c = mix(c, mix(vec3(0.55, 0.78, 0.88), vec3(0.20, 0.42, 0.78), clamp(up.y, 0.0, 1.0)), glance);
	c += SUN * 0.8 * s * pow(max(dot(up, to_sun), 0.0), 90.0);
	c += vec3(0.8, 0.62, 0.36) * 0.5 * smoothstep(0.955, 0.985, r);
	ALBEDO = far_off(c, CAMERA_POSITION_WORLD, wp);
}
