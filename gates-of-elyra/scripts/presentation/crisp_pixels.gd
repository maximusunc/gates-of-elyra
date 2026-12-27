class_name CrispPixels
extends RefCounted
## Dresses a node for the sheet it draws. Pixel art with more than one pixel to a game pixel (a person in Pixel) needs
## assets/crisp_pixels.gdshader to keep its pixels even on screen; smooth art ("smooth": the five animals, in the players' Soft look) is simply filtered, and every other sheet is
## drawn with plain nearest sampling, as pixel art always was here.
##
## A material is what tells Godot to run a shader on everything a node draws, and a node has only one. A world that
## redraws its visitors (OtherworldLook) puts its own there, and that one wins: the sheet is then sampled plainly.
## Everyone shares ONE material, so nothing is made per animal. Pure presentation.

const SHADER := preload("res://assets/crisp_pixels.gdshader")
static var _mat: ShaderMaterial = null
static var _still: ShaderMaterial = null


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
	return _mat


## The same for a panel that draws one small picture and nothing else (RigThumb).
static func still_material() -> ShaderMaterial:
	if _still == null:
		_still = ShaderMaterial.new()
		_still.shader = SHADER
		_still.set_shader_parameter("narrowest", 1.0)
	return _still


## Call when `node` changes which sheet it draws (PalView.sheet_info's "sheet").
static func dress(node: CanvasItem, sheet: Dictionary) -> void:
	if node.has_meta("redrawn_in"):   # a world with its own medium redraws the sheet as smooth art (ScratchLook)
		undress(node)
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		return
	var ours := node.material == null or node.material == _mat
	if bool(sheet.get("crisp", false)) and ours and not node.has_meta("brick_cell"):
		node.material = material()
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		undress(node)
		var smooth := bool(sheet.get("smooth", false)) and not node.has_meta("brick_cell")
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if smooth else CanvasItem.TEXTURE_FILTER_NEAREST


## Take the shader off, if it's ours, before a world puts its own look on the node.
static func undress(node: CanvasItem) -> void:
	if _mat != null and node.material == _mat:
		node.material = null
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
