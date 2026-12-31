class_name HeldItemView
extends Node2D
## AN ITEM IN SOMEBODY'S HAND (docs/shops-kit.md): a child of a PlayerView, yours (ItemsDirector) or a friend's (PresenceDirector). It
## draws `assets/sprites/items/held/<key>.png` (else the item's icon) from the hand, turned the way they face, behind them when they
## face away. An item that needs more than a picture has its own view at `scripts/presentation/held/<key>.gd`, extending this.
##
## `play(kind)` moves it: "swing" (over and down), "poke" (out and back), "lift" (up and held), "shake". Redrawn only while it moves,
## or when they turn or step.
##
## The picture: drawn at `PX` picture pixels to a game pixel, pointing UP, its grip at the middle of its bottom edge (`grip_up` moves
## the grip further up it).

const HELD := "res://assets/sprites/items/held/%s.png"
const OWN := "res://scripts/presentation/held/%s.gd"
const PX := 2.0
const NOT_MINE := ["", "rod", "lantern", "axe", "drowse_tea"]      # what has a view of its own already
const TIMES := { "swing": 0.36, "poke": 0.3, "lift": 0.7, "shake": 0.6 }

static var _known: Dictionary = {}      # key -> whether there's anything to draw

var key := ""
var grip_up := 0.0            # game px from the picture's bottom edge to the grip
var lean := 0.45              # how far it leans away from them, in radians, at rest
var tex: Texture2D
var _move := ""
var _t := -1.0                # 0 to 1 through a move; under 0 at rest
var _was: Array = []
var _out := 0.0               # s it stays out though they're sat down (it's put by, sitting, unless it's in use)

const LINGER := 4.0


## Whether an item shows in the hand at all: it has a picture for it, or a view of its own.
static func shows(k: String) -> bool:
	if k in NOT_MINE or RodStyle.is_rod(k):     # (a rod is RodView's)
		return false
	if not _known.has(k):
		_known[k] = ResourceLoader.exists(HELD % k) or ResourceLoader.exists(OWN % k)
	return _known[k]


static func make(k: String) -> HeldItemView:
	var v: HeldItemView = (load(OWN % k) as GDScript).new() if ResourceLoader.exists(OWN % k) else HeldItemView.new()
	v.key = k
	v.name = "Held"
	v.tex = load(HELD % k) if ResourceLoader.exists(HELD % k) else ItemIcon.item_texture(k)
	return v


func play(kind: String) -> void:
	_move = kind
	_t = 0.0
	keep_out()


## It's being used: sat down, it's in the hand for a while longer (a drum between beats).
func keep_out(seconds := LINGER) -> void:
	_out = maxf(_out, seconds)


## Sat down with nothing doing, it's put by.
func put_by() -> bool:
	var w := wearer()
	return w != null and w.hands_free() and _out <= 0.0


func is_moving() -> bool:
	return _t >= 0.0


func wearer() -> PlayerView:
	return get_parent() as PlayerView


## Which side it's on: 1 to their right on screen, -1 to their left.
func side() -> float:
	var w := wearer()
	return 1.0 if w == null or w.faces().x >= -0.01 else -1.0


## Where the item's tip is, in the wearer's space (a net's hoop, a spade's blade).
func tip() -> Vector2:
	var l := (tex.get_height() / PX - grip_up) if tex != null else 12.0
	var a := angle()
	return hand() + Vector2(sin(a), -cos(a)) * l


func hand() -> Vector2:
	var w := wearer()
	return w.hand() if w != null else Vector2(5, -8)


func angle() -> float:
	var s := side()
	var rest := lean * s
	if _t < 0.0:
		return rest
	match _move:
		"swing":
			if _t < 0.35:
				return lerpf(rest, -1.7 * s, _t / 0.35)
			if _t < 0.6:
				return lerpf(-1.7 * s, 1.6 * s, (_t - 0.35) / 0.25)
			return lerpf(1.6 * s, rest, (_t - 0.6) / 0.4)
		"poke":
			return lerpf(rest, 1.5 * s, sin(_t * PI))
		"lift":
			return lerpf(rest, 0.0, sin(_t * PI))
		"shake":
			return rest + sin(_t * TAU * 4.0) * 0.35 * (1.0 - _t)
	return rest


func _process(delta: float) -> void:
	_out = maxf(0.0, _out - delta)
	if _t >= 0.0:
		_t += delta / float(TIMES.get(_move, 0.4))
		if _t >= 1.0:
			_t = -1.0
		queue_redraw()
	var w := wearer()
	if w == null:
		return
	show_behind_parent = w.faces_away()
	self_modulate.a = 0.0 if put_by() else 1.0
	var now := [side(), hand()]
	if now != _was:
		_was = now
		queue_redraw()


func _draw() -> void:
	if tex == null:
		return
	var sz := Vector2(tex.get_width(), tex.get_height()) / PX
	draw_set_transform(hand(), angle(), Vector2(side(), 1.0))
	draw_texture_rect(tex, Rect2(Vector2(-sz.x * 0.5, grip_up - sz.y), sz), false)
	draw_set_transform(Vector2.ZERO)
