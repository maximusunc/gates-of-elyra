class_name TreatView
extends Node2D
## A TREAT SET DOWN for a companion, in the scenery: a biscuit that goes in bites, or a bowl that's lapped dry. `eaten`
## (0..1) is how far gone it is; `leave()` fades it away.

var key := ""
var lap := false
var eaten := 0.0:
	set(value):
		value = clampf(value, 0.0, 1.0)
		if not is_equal_approx(value, eaten):
			eaten = value
			queue_redraw()
var _tex: Texture2D
var _fade := -1.0
var _age := 0.0


static func make(food: String, is_lap: bool) -> TreatView:
	var v := TreatView.new()
	v.name = "Treat"
	v.key = food
	v.lap = is_lap
	var path := "res://assets/sprites/items/held/%s.png" % food
	v._tex = load(path) if ResourceLoader.exists(path) else ItemIcon.item_texture(food)
	return v


func leave(after := 0.0) -> void:
	_fade = after + 0.8


func _process(delta: float) -> void:
	_age += delta
	if _age < 0.4:
		modulate.a = _age / 0.4
	if _fade >= 0.0:
		_fade -= delta
		modulate.a = clampf(_fade / 0.8, 0.0, 1.0)
		if _fade <= 0.0:
			queue_free()


func _draw() -> void:
	if _tex == null:
		return
	var sz := Vector2(_tex.get_width(), _tex.get_height()) / 2.0
	draw_set_transform(Vector2(0, -0.5), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, sz.x * 0.6, Color(0.08, 0.06, 0.12, 0.28))
	draw_set_transform(Vector2.ZERO)
	if lap:
		# the bowl stays; the cream goes down, with rings where the tongue is
		draw_texture_rect(_tex, Rect2(Vector2(-sz.x * 0.5, -sz.y), sz), false)
		if eaten > 0.0:
			var c := Vector2(0, -sz.y * 0.66)
			draw_set_transform(c, 0.0, Vector2(1.0, 0.36))
			draw_circle(Vector2.ZERO, sz.x * 0.34 * eaten, Color(0.45, 0.55, 0.72))
			if eaten < 1.0:
				draw_arc(Vector2.ZERO, 1.0 + 3.0 * fposmod(eaten * 6.0, 1.0), 0.0, TAU, 12, Color(1, 1, 1, 0.9), 0.8)
			draw_set_transform(Vector2.ZERO)
		return
	var left := 1.0 - eaten
	if left > 0.02:
		var s := sz * (0.35 + 0.65 * left)
		draw_texture_rect(_tex, Rect2(Vector2(-s.x * 0.5, -s.y), s), false)
	if eaten > 0.0:
		for i in int(eaten * 6.0):
			draw_rect(Rect2(Vector2((i * 37 % 13) - 6.0, -(i * 17 % 3)), Vector2(1.2, 1.2)), Color(0.85, 0.66, 0.40))
