shader_type canvas_item;
// LINGERLONG's birthday balloons (docs/worlds/lingerlong.md): each sways and bobs on its string, the balloon end most,
// the tied end not at all. All on the GPU: no per-frame work on the CPU. Each balloon's phase comes from where it is.

uniform float sway = 5.0;     // px (texture px) the balloon swings side to side
uniform float bob = 2.0;      // px it rises and falls

void vertex() {
	vec2 at = MODEL_MATRIX[3].xy;
	float ph = at.x * 0.071 + at.y * 0.043;
	float free = 1.0 - UV.y;          // 1 at the balloon's top, 0 where the string is tied
	VERTEX.x += sin(TIME * 0.9 + ph) * sway * free * free;
	VERTEX.y += sin(TIME * 0.7 + ph * 1.7) * bob * free;
}
