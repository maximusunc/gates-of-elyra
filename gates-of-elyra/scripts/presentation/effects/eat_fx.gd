class_name EatFx
extends Node2D
## SOMEBODY HAVING A BITE OR A SIP (mechanics/items/eat.gd): the food comes up from the hand to the mouth, twice, with
## crumbs or steam and a small sound; a shared one is held out first. A child of the avatar, so it moves and sorts with
## them; what they hold is put by while it plays. Frees itself.

const HELD := "res://assets/sprites/items/held/%s.png"
const PX := 2.0

var key := ""
var drink := false
var share := false
var wait := 0.0                # seconds before it shows (the sharer holds theirs out first)
var _t := 0.0
var _bites := 0
var _tex: Texture2D
var _hidden: CanvasItem = null


static func show_on(avatar: Node2D, food: String, verb: String, shared := false, delay := 0.0) -> EatFx:
	var old := avatar.get_node_or_null("Eating")
	if old != null:
		old.free()      # (which gives back what was in their hand)
	var fx := EatFx.new()
	fx.name = "Eating"
	fx.key = food
	fx.drink = verb == "Drink"
	fx.share = shared
	fx.wait = delay
	fx._tex = load(HELD % food) if ResourceLoader.exists(HELD % food) else ItemIcon.item_texture(food)
	avatar.add_child(fx)
	return fx


func _process(delta: float) -> void:
	if wait > 0.0:
		wait -= delta
		return
	if _hidden == null:
		for c in get_parent().get_children():
			if c is HeldItemView and c.visible and not c.is_queued_for_deletion():
				_hidden = c
				c.visible = false
	_t += delta
	var t := _t - (0.9 if share else 0.0)
	if (_bites == 0 and t >= 0.45) or (_bites == 1 and t >= 1.25):
		_bites += 1
		_sound()
	if t >= 2.3:
		queue_free()
		return
	queue_redraw()


func _exit_tree() -> void:
	if _hidden != null and is_instance_valid(_hidden):
		_hidden.visible = true


func _sound() -> void:
	var path := "res://assets/audio/food_%s.ogg" % ("sip" if drink else "bite")
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer2D.new()
	p.stream = load(path)
	p.volume_db = -8.0 + Music.sound_offset_db()
	p.pitch_scale = 1.0 if _bites == 1 else 1.08
	p.max_distance = 420.0
	add_child(p)
	p.play()


func _draw() -> void:
	if wait > 0.0 or _tex == null:
		return
	var p := get_parent() as PlayerView
	if p == null:
		return
	var side := 1.0 if p.faces().x >= -0.01 else -1.0
	var hand := p.hand()
	var mouth := Vector2(side * 5.0, p.anchor_y("top") * 0.55)
	var t := _t - (0.9 if share else 0.0)
	var at := hand
	var scale_px := 1.0
	if share and t < 0.0:
		# held out in front, for everybody
		var out := minf(1.0, _t / 0.3)
		at = hand.lerp(Vector2(side * 11.0, -11.0), out)
		if _t > 0.25:
			for i in 3:
				var a := -PI * 0.5 + side * (0.2 + i * 0.55)
				var r := 8.0 + 3.0 * fposmod(_t * 1.6, 1.0)
				draw_line(at + Vector2.from_angle(a) * r, at + Vector2.from_angle(a) * (r + 3.0), Color(1.0, 0.92, 0.6, 0.9), 1.0)
	else:
		# up to the mouth, down a little, up again, and away
		var up := 0.0
		if t < 0.45:
			up = smoothstep(0.0, 1.0, t / 0.45)
		elif t < 0.9:
			up = 1.0 - 0.4 * sin((t - 0.45) / 0.45 * PI)
		elif t < 1.8:
			up = 1.0 - 0.4 * sin(clampf((t - 0.9) / 0.35, 0.0, 1.0) * PI)
		else:
			up = 1.0 - (t - 1.8) / 0.5
		at = hand.lerp(mouth, clampf(up, 0.0, 1.0))
		if not drink:
			scale_px = 1.0 - 0.18 * _bites
	var sz := Vector2(_tex.get_width(), _tex.get_height()) / PX * scale_px
	var tip := -side * 0.55 if drink and t > 0.45 and t < 1.8 else 0.0
	draw_set_transform(at, tip, Vector2.ONE)
	draw_texture_rect(_tex, Rect2(-sz * 0.5, sz), false)
	draw_set_transform(Vector2.ZERO)
	if drink:
		for i in 3:
			var f := fposmod(_t * 0.8 + i / 3.0, 1.0)
			draw_circle(at + Vector2(sin(_t * 3.0 + i * 2.0) * 2.0, -5.0 - f * 9.0), 1.0 + f * 1.4, Color(1, 1, 1, 0.55 * sin(f * PI)))
	else:
		for b in _bites:
			var age := t - (0.45 if b == 0 else 1.25)
			if age > 0.0 and age < 0.5:
				for i in 5:
					var v := Vector2((i - 2) * 11.0, -14.0 + (i % 2) * 9.0)
					draw_rect(Rect2(mouth + v * age + Vector2(0, 55.0 * age * age), Vector2(1.5, 1.5)), Color(0.93, 0.73, 0.42, 1.0 - age * 2.0))
