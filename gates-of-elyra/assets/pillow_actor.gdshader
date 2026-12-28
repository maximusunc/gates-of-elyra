shader_type canvas_item;
// A person or an animal in the pillow wood, from a sheet with two halves: how they look by moonlight above, which way each bit of them faces
// below (PlayerStudio's "pillow"). An animal's (tools/softwood/pals_pack.py) is of undyed cloth, and brings its coat's four colours along as
// its "normal" texture (PillowPals): it's dyed here, as it's drawn, so every coat shares one sheet. Anything else their node draws goes on as it is.
#include "res://assets/pillow_warm.gdshaderinc"

const float SHEET = 500.0;        // only a sheet is this tall
varying vec2 spot;
varying float high;
varying vec4 tint;
uniform sampler2D tone : filter_linear, repeat_disable;   // the film the wood was photographed on (tools/softwood/tone.py)

vec3 film(vec3 light) {
	vec3 p = clamp((log2(max(light, vec3(0.0001))) + 9.0) / 12.0, 0.0, 1.0) * 23.0;
	float b = min(floor(p.b), 22.0);
	vec2 at = vec2(p.r + 0.5, (p.g + 0.5) / 24.0);
	return mix(texture(tone, vec2((at.x + b * 24.0) / 576.0, at.y)).rgb, texture(tone, vec2((at.x + b * 24.0 + 24.0) / 576.0, at.y)).rgb, p.b - b);
}

void vertex() {
	vec4 o = MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	high = o.y - (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
	spot = o.xy;
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (TEXTURE_PIXEL_SIZE.y * SHEET < 1.0) {
		vec4 under = texture(TEXTURE, UV + vec2(0.0, 0.5));
		if (textureSize(NORMAL_TEXTURE, 0) == ivec2(4, 1)) {
			vec3 w = vec3(c.gb, under.b);
			float all = w.x + w.y + w.z;
			vec3 dye = max(1.0 - all, 0.0) * pow(texelFetch(NORMAL_TEXTURE, ivec2(0), 0).rgb, vec3(2.2));
			dye += w.x * pow(texelFetch(NORMAL_TEXTURE, ivec2(1, 0), 0).rgb, vec3(2.2));
			dye += w.y * pow(texelFetch(NORMAL_TEXTURE, ivec2(2, 0), 0).rgb, vec3(2.2));
			dye += w.z * pow(texelFetch(NORMAL_TEXTURE, ivec2(3, 0), 0).rgb, vec3(2.2));
			vec3 light = pow(c.r, 2.2) * 2.0 * mix(vec3(0.77, 0.88, 1.42), vec3(0.94, 0.86, 1.22), smoothstep(0.35, 0.65, c.r));   // (moonlight, bluer in the shade)
			c.rgb = film(light * mix(dye / max(all, 1.0), vec3(1.0), 0.05));      // (its down catches a little light of any colour)
		} else {
			under.rg /= max(c.a, 0.05);
		}
		vec2 e = clamp((under.rg - 0.3) / 0.7, 0.0, 1.0) * 2.0 - 1.0;
		e.x *= dFdx(UV.x) < 0.0 ? -1.0 : 1.0;              // (a left-facing one is the right-facing one, mirrored)
		vec3 n = vec3(e, sqrt(max(0.05, 1.0 - dot(e, e))));
		c.rgb = lit(c.rgb * 1.16 * mix(0.80, 1.0, smoothstep(-1.0, 12.0, high)), warmth(spot, high * 1.2, n, 0.45));
	}
	COLOR = c * tint;
}
