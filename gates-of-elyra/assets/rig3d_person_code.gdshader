shader_type spatial;
render_mode unshaded, cull_back;
// A person drawn live, step 1 (PlayerStudio; docs/player-3d-look-plan.md, step 3): the 3D model at four times a sheet's
// size, writing FACTS per texel instead of a colour. Every style is finished from the same facts.
//
//   red    which part it is: 0.3 + 0.7/32 a step
//   green  how far away it is: 0.3 + 0.7 over 3 units, in 128 steps
//   blue   32 finer steps of that, times 4, plus two marks: 1, it's on the side away from the light; 2, it's where the hair
//          shines, or it's an arm or leg beyond the body's middle (from the side, the far one)
//
// Values stay in the upper range because very dark ones are crushed on the way out under the Compatibility renderer.
uniform float part;
uniform float shade_from = 2.0;            // how far round to the right the surface has turned where its shade begins
uniform vec2 light_far = vec2(1.0, 0.0);   // which way that is, across and down
uniform float shines = 0.0;                // hair
uniform float limb = 0.0;
uniform float hidden = 0.0;                // the model's own eyes, mouth and blush: the smooth styles draw theirs
varying float toward;

void vertex() {
	toward = (MODEL_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	if (hidden > 0.5) {
		discard;
	}
	vec3 n = normalize(NORMAL);
	float marks = n.x * light_far.x - n.y * light_far.y > shade_from ? 1.0 : 0.0;
	if (shines > 0.5 && dot(n, vec3(-0.30, 0.86, 0.41)) > 0.90 && dot(n, vec3(-0.05, 0.62, 0.78)) < 0.90) {
		marks += 2.0;
	}
	if (limb > 0.5 && toward < -0.05) {
		marks += 2.0;
	}
	float d = clamp((-VERTEX.z - 18.5) / 3.0, 0.0, 0.9999) * 128.0;
	ALBEDO = vec3(0.3 + part * 0.7 / 32.0, 0.3 + floor(d) * 0.7 / 128.0, 0.3 + (floor(fract(d) * 32.0) * 4.0 + marks) * 0.7 / 128.0);
}
