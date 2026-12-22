class_name InkHouseView
extends BuildingView
## One of Steamhollow's bathhouses in INK WASH: the same y-sorted, walk-behind, fade-when-hidden building as
## BathhouseView, but its whole front is one painted picture (tools/inkart/steamhollow.py, a picture per bathhouse, baked
## from this same spec) instead of tiles and rectangles. Chosen when the art's "building" entity has a "picture": a path
## whose %s is the building's id. Only the steam from its stack moves. Pure presentation.

const BELOW := 12.0        # the picture's foot is this far above its bottom edge

var _pic: Texture2D = null
var _k := 1.0


static func wanted(s: Dictionary, style: ArtStyle) -> bool:
	return String(s.get("view", "")) == "bathhouse" and style.entity("building").has("picture")


func setup(s: Dictionary, style: ArtStyle) -> void:
	super.setup(s, style)
	var path := String(style.entity("building")["picture"]) % String(s.get("id", ""))
	_pic = load(path) if ResourceLoader.exists(path) else null
	_k = HiArt.scale_of(path)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	_animated = bool(s.get("chimney", false))


func _draw() -> void:
	if _pic == null:
		super._draw()
		return
	var sz := _pic.get_size() * _k
	draw_texture_rect(_pic, Rect2(Vector2(-sz.x * 0.5, BELOW - sz.y), sz), false)
	if bool(spec.get("chimney", false)):   # its breath is bare paper, rubbed out of the page
		var p := Vector2(hw * 0.55, -wall_h - (_slope_h() + 8.0) * 0.55 - 16.0)
		for k in 5:
			var ph := fposmod(_time * 0.16 + float(k) / 5.0, 1.0)
			var q := p + Vector2(sin(ph * 4.0 + float(k)) * 5.0 + ph * 16.0, -ph * 52.0)
			SoftGlow.draw(self, q, 5.0 + ph * 15.0, Color(0.957, 0.938, 0.890, 0.9 * sin(ph * PI)), 0.85)
