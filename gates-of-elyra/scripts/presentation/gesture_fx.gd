class_name GestureFx
extends Node2D
## One GESTURE shown over an avatar (Dozewood's Hollow Fire: sitting together): a wave (a hand rocking side to
## side), a yawn (two z's drifting up), a hum (notes drifting up and swaying). It is a child of the avatar, drawn
## above everything (absolute z), lives a couple of seconds and frees itself. Pure presentation: whoever spawns
## it (HangoutDirector) decides when; the glyphs are EmoteGlyphs', in the same flat language as the companion's.

const LIFE := { "wave": 1.8, "yawn": 2.4, "hum": 2.6 }
const HEAD := Vector2(0, -36)     # over a person's head, when it can't be asked
const OVER_HEAD := Vector2(0, -13)  # how far over the top of the head (CharacterAnchors) the glyph sits

var kind := "wave"
var head := HEAD
var _age := 0.0
var _life := 2.0


## Show `kind` over `parent` (at `head_at` in its local space; by default just over its head, lower while it sits).
## Returns the node.
static func show_on(parent: Node, gesture: String, head_at := Vector2.INF) -> GestureFx:
	var fx := GestureFx.new()
	fx.kind = gesture
	fx.head = head_at if head_at != Vector2.INF else CharacterAnchors.of(parent, "top") + OVER_HEAD
	fx.name = "Gesture"
	parent.add_child(fx)
	return fx


func _ready() -> void:
	z_as_relative = false
	z_index = 42
	_life = float(LIFE.get(kind, 2.0))


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := _age / _life
	var a := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.7, 1.0, t))
	match kind:
		"wave":
			# the hand rocks side to side, as a wave does
			var rock := sin(_age * 11.0) * 0.45
			draw_set_transform(head + Vector2(9, -2), rock, Vector2.ONE)
			EmoteGlyphs.draw(self, "wave", Vector2(0, -4), a, 1.8)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"yawn":
			for k in 2:
				var tk := clampf(t * 1.25 - float(k) * 0.25, 0.0, 1.0)
				if tk <= 0.0:
					continue
				var ak := a * sin(tk * PI)
				EmoteGlyphs.draw(self, "yawn", head + Vector2(6.0 + tk * 10.0 + float(k) * 3.0, -tk * 18.0 - float(k) * 3.0), ak, 1.0 + 0.7 * tk)
		"hum":
			for k in 2:
				var tk := clampf(t * 1.3 - float(k) * 0.3, 0.0, 1.0)
				if tk <= 0.0:
					continue
				var ak := a * sin(tk * PI)
				var sway := sin(_age * 3.0 + float(k) * 2.0) * 4.0
				EmoteGlyphs.draw(self, "hum", head + Vector2(-6.0 + float(k) * 12.0 + sway, -tk * 20.0), ak, 1.5)
