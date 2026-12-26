class_name BloomLayer
extends Node2D
## THE WATERED FLOWERS, all in one node: each a small picture from one sheet (assets/sprites/plants/blooms.png, a row a
## world's style), a wet dab first, then a bud, then open, and fading at the end. Redrawn only when one of them changes.

const SHEET := "res://assets/sprites/plants/blooms.png"
const ROWS := ["meadow", "ice", "wet", "glow", "glyph", "brick", "light"]
const BUD_AT := 1000         # ms after the water lands
const OPEN_AT := 1700
const FADE := 20000          # ms of fading at the end

var row := 0
var flowers: Dictionary = {}     # id -> { pos, seed, born, until } (ticks ms)
var _sheet: Texture2D
var _stamp := 0


func _ready() -> void:
	_sheet = load(SHEET)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func add(id: int, at: Vector2, rnd: int, age_ms: int, ttl_ms: int) -> void:
	var born := Time.get_ticks_msec() - age_ms
	flowers[id] = { "pos": at, "seed": rnd, "born": born, "until": born + ttl_ms }


## What each looks like now, as one number: the picture is redrawn only when it changes. Also lets the faded go.
func tick() -> bool:
	var now := Time.get_ticks_msec()
	var stamp := flowers.size()
	var changed := false
	for id: int in flowers.keys():
		var f: Dictionary = flowers[id]
		if now >= int(f["until"]):
			flowers.erase(id)
			changed = true
			continue
		stamp += _stage(f, now) * (1 + id % 97)
	if stamp != _stamp or changed:
		_stamp = stamp
		queue_redraw()
		return true
	return false


# 0 wet, 1 bud, 2 open, 3.. fading
func _stage(f: Dictionary, now: int) -> int:
	var age := now - int(f["born"])
	if age < BUD_AT:
		return 0
	if age < OPEN_AT:
		return 1
	var left := int(f["until"]) - now
	return 2 if left > FADE else 3 + 3 - clampi(left * 4 / FADE, 0, 3)


func _draw() -> void:
	if _sheet == null:
		return
	var now := Time.get_ticks_msec()
	for f: Dictionary in flowers.values():
		var s := _stage(f, now)
		var p: Vector2 = (f["pos"] as Vector2).round()
		if s == 0:
			draw_rect(Rect2(p + Vector2(-4, -1), Vector2(8, 3)), Color(0.16, 0.24, 0.40, 0.30))
			continue
		var col := 0 if s == 1 else 1 + int(f["seed"]) % 4
		var alpha := 1.0 if s <= 2 else 1.0 - 0.22 * (s - 2)
		draw_texture_rect_region(_sheet, Rect2(p + Vector2(-6, -10), Vector2(12, 12)), Rect2(col * 12, row * 12, 12, 12), Color(1, 1, 1, alpha))
