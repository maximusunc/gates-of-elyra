shader_type spatial;
render_mode unshaded, cull_back;
// The pixel look, step 1 (docs/rig3d-conventions.md, "The pixel look"): a character's 3D model drawn at four times
// the game's size, writing a CODE per texel instead of a colour. Used by the baker (tests/bake_rig3d_codes.gd) and
// by the live companion (LiveRig), so the two can't drift apart.
//
//   red    which TONE it is: 0.3 + 0.035 (tone_step) a step (a region's base, or its shade on the side away from the light)
//   green  how far it is from the camera: 0.3 + 0.7 over 3 units
//   blue   how much it counts in the vote down to 1x: 0.3 + 0.1 a step
//
// Codes stay in the upper range because very dark output values are crushed on the way out under the Compatibility
// renderer. The indices are floats because int uniforms didn't arrive.
uniform float base_index;
uniform float shade_index;
uniform float shade_below;
uniform float priority;
uniform float tone_step = 0.035;
uniform vec3 light_dir;
varying vec3 world_normal;

void vertex() {
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	float d = dot(normalize(world_normal), light_dir);
	float idx = d < shade_below ? shade_index : base_index;
	float depth = clamp((-VERTEX.z - 18.5) / 3.0, 0.0, 1.0);
	ALBEDO = vec3(0.3 + idx * tone_step, 0.3 + depth * 0.7, 0.3 + priority * 0.1);
}
