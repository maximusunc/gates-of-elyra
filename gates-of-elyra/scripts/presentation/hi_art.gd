class_name HiArt
extends RefCounted
## Art baked at more than one texel a game px says so in its name: "@2x" (Bobbledown's smooth props) or "@3x"
## (Underroot's scratchboard, one texel a pixel on a 1080p screen). It is drawn that much smaller, with linear
## filtering, so everything keeps its size in the world. Pixel art has no suffix and is drawn 1:1.

const SUFFIXES := ["@3x.png", "@2x.png", ".png"]


## The suffix `stem` (a path without its extension) exists with, sharpest first; "" if there is no such art.
static func suffix(stem: String) -> String:
	for s in SUFFIXES:
		if ResourceLoader.exists(stem + s):
			return s
	return ""


## Show `s`'s texture at its size in the world (a Sprite2D's `offset` stays in texels).
static func fit(s: Sprite2D) -> void:
	var k := scale_of(s.texture.resource_path) if s.texture != null else 1.0
	if k < 1.0:
		s.scale = Vector2(k, k)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


## World px a texel covers, from a file name or suffix.
static func scale_of(path: String) -> float:
	if path.contains("@3x"):
		return 1.0 / 3.0
	return 0.5 if path.contains("@2x") else 1.0
