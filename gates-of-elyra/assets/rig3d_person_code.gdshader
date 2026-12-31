shader_type spatial;
render_mode unshaded, cull_back;
// A person drawn live, step 1 (PlayerStudio; docs/player-3d-look-plan.md, step 3): the 3D model at four times a sheet's
// size, writing FACTS per texel instead of a colour. Every style is finished from the same facts.
//
//   red    twice which part it is, plus one if it's on the side away from the light: 0.3 + 0.7/64 a step. The model's own
//          marks, which are never in shade, take one each at the top instead (PlayerStudio._dress: `part` is that number)
//   green  how far away it is: 0.3 + 0.7 over 3 units, in 128 steps
//   blue   twice which of 32 finer steps of that, plus one if it's where the hair shines, or if it's an arm or leg beyond the
//          body's middle (from the side, the far one): 0.3 + 0.7/64 a step
//
// 64 steps a channel, or 128 where one step out hardly matters: a colour comes back out a little off, and finer ones get mixed up.
// Values stay in the upper range because very dark ones are crushed on the way out under the Compatibility renderer.
uniform float part;
uniform float shade_from = 2.0;            // how far round to the right the surface has turned where its shade begins
uniform vec2 light_far = vec2(1.0, 0.0);   // which way that is, across and down
uniform float shines = 0.0;                // hair
uniform float limb = 0.0;
uniform float hidden = 0.0;                // the model's own eyes, mouth and blush: the smooth styles draw theirs
uniform float puff = 0.0;                  // stuffed ("pillow" sheets): how far out from itself it's plumped, in units
uniform float made_of = -1.0;             // ("aglow" sheets) what it is: 0 skin, 0.5 hair, 1 cloth
uniform float room = 1.0;                  // how wide a picture is: five stand side by side, and a long tail mustn't reach into the next
// A second camera, seeing layer 2 as well, asks something else of the same people at the same moment: which way each texel FACES
// (right, up, toward us: 0.3 + 0.7 each), for a world that lights them itself (PlayerStudio's "lit" sheets). An "aglow" sheet has what it's made
// of in place of how far it faces us, which the other two say anyway.
varying float toward;
varying float aside;

void vertex() {
	VERTEX += NORMAL * puff;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	toward = at.z;
	aside = at.x - MODEL_MATRIX[3].x;
}

void fragment() {
	if (hidden > 0.5 || abs(aside) > room * 0.5) {
		discard;
	}
	vec3 n = normalize(NORMAL);
	if ((CAMERA_VISIBLE_LAYERS & 2u) != 0u) {
		ALBEDO = vec3(0.3) + 0.7 * vec3(n.xy * 0.5 + 0.5, made_of < 0.0 ? n.z * 0.5 + 0.5 : made_of);
	} else {
	float shaded = n.x * light_far.x - n.y * light_far.y > shade_from ? 1.0 : 0.0;
	float special = 0.0;
	if (shines > 0.5 && dot(n, vec3(-0.30, 0.86, 0.41)) > 0.90 && dot(n, vec3(-0.05, 0.62, 0.78)) < 0.90) {
		special = 1.0;
	}
	if (limb > 0.5 && toward < -0.05) {
		special = 1.0;
	}
	float d = clamp((-VERTEX.z - 18.5) / 3.0, 0.0, 0.9999) * 128.0;
	ALBEDO = vec3(0.3) + 0.7 * vec3((part + shaded) / 64.0, floor(d) / 128.0, (floor(fract(d) * 32.0) * 2.0 + special) / 64.0);
	}
}
