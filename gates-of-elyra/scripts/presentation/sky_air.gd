class_name SkyAir
extends Node2D
## What hangs in the air of a sky-island world, drawn ABOVE the scenery, the actors and everything else on the
## ground (a child of SkyLayer with a high z_index): the windmill's turning sails, kites on their long lines, and
## the PICTURE in the high clouds, which only shows when your companion has flown high enough to see it
## (SkyDirector feeds `set_picture`). This decides what is up there and when; OilAir paints each of them, skipping
## what the camera cannot see, and the picture draws nothing at all while it is invisible.

var _sky: Dictionary = {}
var _layer: SkyLayer = null
var _windmills: Array = []
var _kites: Array = []
var _puffs: Array = []
var _hi_tex: Array = []
var _picture := 0.0
var _picture_alpha := 0.95
var _time := 0.0
# Living in Loftreach (docs/worlds/loftreach.md), set by its world director:
var _wind := Vector2.RIGHT      # which way the kites stream (a world direction)
var _kite_up: Dictionary = {}   # stake prop id -> 0 (folded on the grass) .. 1 (all the way out), for kites with a `stake`
var _day_puffs: Array = []      # today's picture in the high clouds: [[dx, dy, variant, scale]] round `_day_at`
var _day_at := Vector2.ZERO
var _puff_tex: Texture2D = null


func build(sky: Dictionary, layer: SkyLayer) -> void:
	_sky = sky
	_layer = layer
	_windmills = sky.get("windmills", [])
	_kites = sky.get("kites", [])
	var pic: Dictionary = sky.get("picture", {})
	_puffs = pic.get("puffs", [])
	_picture_alpha = float(pic.get("alpha", 0.95))
	queue_redraw()


## 0 .. 1: how much of the picture in the high clouds shows (SkyView.picture_at).
func set_picture(v: float) -> void:
	_picture = clampf(v, 0.0, 1.0)


func picture() -> float:
	return _picture


## The wind the kites fly in (Loftreach's director: the usual way, or the way it has turned today).
func set_wind(dir: Vector2) -> void:
	if dir.length() > 0.0:
		_wind = dir.normalized()


## How far the kite tied to stake `stake` is let out (0 folded on the grass .. 1 all the way up).
func set_kite_up(stake: String, up: float) -> void:
	_kite_up[stake] = clampf(up, 0.0, 1.0)


## Today's picture in the high clouds, drawn with the same rule as the arrow (only while the picture shows), in
## round puffs of `tex` laid round `center`.
func set_day_picture(puffs: Array, center: Vector2, tex: Texture2D) -> void:
	_day_puffs = puffs
	_day_at = center
	_puff_tex = tex


func _draw() -> void:
	var vis := ViewCull.visible_world_rect(self, 140.0)
	var cull := vis.has_area()
	for w in _windmills:
		_draw_sails(w, vis, cull)
	for k in _kites:
		_draw_kite(k, vis, cull)
	if _picture > 0.01 and not _hi_tex.is_empty():
		_draw_picture(vis, cull)
	if _picture > 0.01 and _puff_tex != null and not _day_puffs.is_empty():
		_draw_day_picture(vis, cull)


func _draw_sails(_w: Dictionary, _vis: Rect2, _cull: bool) -> void:
	pass


func _draw_kite(_k: Dictionary, _vis: Rect2, _cull: bool) -> void:
	pass


func _draw_day_picture(_vis: Rect2, _cull: bool) -> void:
	pass


func _draw_picture(_vis: Rect2, _cull: bool) -> void:
	pass
