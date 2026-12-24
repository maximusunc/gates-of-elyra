shader_type canvas_item;
// What an ant sees of the ground and sky (Thimblewick; PerspectiveView with "eye": "ant"). The same pinhole camera as
// assets/perspective_ground.gdshader, but the floor is painted here, straight from two textures laid on the world, so it stays sharp at
// your feet: soil that is boulders, and a path of polished grains. What lies on it (props, shadows) comes from the flat layer over it.
// Overhead is an ant's sky: the bands of polarised light it steers home by, ultraviolet at the top.

uniform sampler2D near_tex : filter_linear, repeat_disable;
uniform sampler2D far_tex : filter_linear, repeat_disable;
uniform vec2 view_size;
uniform float zoom = 1.0;
uniform vec4 cam;
uniform float focal = 0.0;
uniform float far = 1250.0;
uniform vec2 near_center;
uniform vec2 near_size;
uniform vec2 far_center;
uniform vec2 far_size;
uniform float yaw = 0.0;
uniform vec2 focus = vec2(0.0);          // the focus, in the world

uniform sampler2D soil : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D garden : filter_linear, repeat_enable;     // the far garden, all the way round
uniform sampler2D map : filter_linear, repeat_disable;       // r: how far inside a path (0.5 + px / 128), g: shade under things
uniform vec4 map_rect;
uniform vec3 shade = vec3(0.30, 0.42, 0.66);
uniform vec3 sun = vec3(1.55, 1.48, 1.05);
uniform vec3 mist = vec3(0.50, 0.84, 0.76);
uniform vec3 sky_low = vec3(0.86, 0.98, 0.84);
uniform vec3 sky_mid = vec3(0.46, 0.74, 0.96);
uniform vec3 sky_top = vec3(0.36, 0.26, 0.82);
uniform float sun_bearing = 0.55;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - i);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

bool inside01(vec2 uv) {
	return uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0;
}

void fragment() {
	float h = cam.x;
	float back = cam.y;
	float cp = cos(cam.z);
	float sp = sin(cam.z);
	float f = focal > 0.0 ? focal : back * cp + h * sp;
	vec2 v = (UV * view_size - view_size * 0.5) / zoom;
	float horizon = cam.w - f * sp / cp;
	float q = (v.y - cam.w) / f;
	float den = q * cp + sp;
	float a = den > 1e-6 ? h * (cp - q * sp) / den : 1e7;
	float ahead = a - back;
	float z = a * cp + h * sp;
	vec2 d = vec2(v.x * z / f, back - a);
	float cy = cos(yaw);
	float sy = sin(yaw);
	vec2 w = focus + vec2(d.x * cy - d.y * sy, d.x * sy + d.y * cy);
	vec3 ground_a = texture(soil, w / 330.0).rgb;
	vec3 ground_b = texture(sand, w / 330.0).rgb;

	// the sky, by bearing and height
	float up = horizon - v.y;
	float bearing = yaw + atan(v.x, f);
	float t = clamp(up / 250.0, 0.0, 1.0);
	vec3 sky = mix(mix(sky_low, sky_mid, smoothstep(0.0, 0.55, t)), sky_top, smoothstep(0.42, 1.0, t));
	float from_sun = length(vec2(bearing - sun_bearing, (t - 0.62) * 1.3));
	from_sun = min(from_sun, length(vec2(bearing - sun_bearing + 6.28318, (t - 0.62) * 1.3)));
	sky += vec3(0.30, 0.06, 0.34) * (0.5 + 0.5 * cos(from_sun * 9.0)) * smoothstep(0.1, 0.6, t) * 0.42;
	sky += vec3(1.0, 0.98, 0.78) * (exp(-from_sun * from_sun * 60.0) * 0.8 + exp(-from_sun * 4.5) * 0.34);
	vec4 g = texture(garden, vec2(bearing / 6.28318530718, 1.0 - clamp(up / 210.0, 0.002, 0.998)));
	sky = mix(sky, mix(g.rgb, sky, 0.12), g.a * step(up, 209.0));
	sky = mix(sky, mist, exp(-max(up, 0.0) / 26.0) * 0.55);

	if (ahead > far || den <= 1e-6) {
		COLOR = vec4(sky, 1.0);
	} else {
		vec2 m = texture(map, (w - map_rect.xy) / map_rect.zw).rg;
		float inside = (m.r - 0.5) * 128.0 + (vn(w / 13.0) - 0.5) * 26.0 + (vn(w / 4.0) - 0.5) * 9.0;
		vec3 c = mix(ground_a, ground_b, smoothstep(-2.0, 3.0, inside));
		// sun that got down here, in pools
		float pool = vn(w / 74.0 + TIME * 0.02) * 0.62 + vn(w / 29.0 - TIME * 0.03) * 0.38;
		float lit = smoothstep(0.43, 0.60, pool - m.g * 0.32 + 0.10 * smoothstep(-10.0, 20.0, inside));
		c *= mix(shade * 1.7, sun, lit);
		c += mix(vec3(0.010, 0.030, 0.060), vec3(0.10, 0.13, 0.05), lit);
		vec2 uvn = (d - near_center) / near_size + 0.5;
		vec4 on = vec4(0.0);
		if (inside01(uvn)) {
			on = texture(near_tex, uvn);
		} else {
			vec2 uvf = (d - far_center) / far_size + 0.5;
			on = inside01(uvf) ? texture(far_tex, uvf) : vec4(0.0);
		}
		c = mix(c, on.rgb / max(on.a, 0.001), on.a);
		c = mix(c, mist, smoothstep(60.0, far, ahead) * 0.96);
		COLOR = vec4(c, 1.0);
	}
}
