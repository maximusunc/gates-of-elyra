shader_type canvas_item;
render_mode unshaded;
// The brook: six ropes of clay side by side, coming down a picture at a time and out into the river (ClayGround lays the strip along its path).
uniform sampler2D ropes : filter_linear_mipmap, repeat_enable;       // 22 px across, 256 px long
uniform float time = 0.0;
varying vec2 at;

void vertex() {
	at = UV;                 // across (-1..1, 11 px), and down
}

void fragment() {
	float x = at.x * 9.7 + 1.3 * sin(at.y * 0.09 - time * 5.0) * smoothstep(1.0, 0.6, abs(at.x));
	vec3 c = texture(ropes, vec2(x / 22.0 + 0.5, (at.y - time * 30.0) / 256.0)).rgb;
	c *= mix(1.0 - 0.28 * smoothstep(34.0, 20.0, at.y), 1.0, smoothstep(1.0, 0.72, abs(at.x)));
	c *= 1.0 - 0.55 * smoothstep(-76.0, -66.0, at.y) * smoothstep(-27.0, -36.0, at.y);      // under the bridge
	float rope = abs(fract(x / 3.1 + 0.15) - 0.5) * 2.0;
	float last = 51.0 + 4.0 * sin(floor(x / 3.1 + 0.15) * 2.4) - 2.5 * rope * rope;            // each rope has its own end, in the river
	float a = smoothstep(last + 0.4, last - 0.4, at.y);
	c *= 1.0 - 0.30 * smoothstep(last - 3.0, last, at.y);
	COLOR = vec4(c, a * smoothstep(1.0, 0.94, abs(at.x)));
}
