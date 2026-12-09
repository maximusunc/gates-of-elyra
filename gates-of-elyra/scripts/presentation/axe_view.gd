class_name AxeView
extends Node2D
## The AXE in a player's hand (home building; docs/usable-items-design.md "Home building"): a child of the
## PlayerView, so it moves with them. Carried in the hand at your side while it's the selected hotbar item
## (FishingDirector), and for friends carrying one (PresenceDirector). `swing()` brings it down in an arc, with
## a few chips of wood flying where it bites; HarvestDirector swings it at a tree (several times while a chop
## takes time).
##
## It sits at the avatar's own depth (y-sorted with it), so a tree you walk behind hides the axe too.

const SWING_TIME := 0.32
const HAFT := 10.0          # px from the hand to the head

## "axe", or "hammer" (the carpenter's, at work on your house).
var tool := "axe"

var _t := 0.0
var _swing := -1.0          # 0..1 through a swing; < 0 when resting
var _chips: Array = []      # [{ p, v, life }] in local space


## One chop: the axe comes down and bites.
func swing() -> void:
	_swing = 0.0


func is_swinging() -> bool:
	return _swing >= 0.0


func _process(delta: float) -> void:
	_t += delta
	if _swing >= 0.0:
		var before := _swing
		_swing += delta / SWING_TIME
		if before < 0.55 and _swing >= 0.55:
			_spray()
		if _swing >= 1.0:
			_swing = -1.0
	for c in _chips:
		c["life"] -= delta
		c["v"] += Vector2(0, 260.0) * delta
		c["p"] += c["v"] * delta
	_chips = _chips.filter(func(c: Dictionary) -> bool: return float(c["life"]) > 0.0)
	var parent := get_parent()
	if parent is PlayerView:
		show_behind_parent = (parent as PlayerView).facing().y < -0.5 and _swing < 0.0
	queue_redraw()


func _side() -> float:
	var parent := get_parent()
	if parent is PlayerView:
		var f := (parent as PlayerView).facing()
		if absf(f.x) > 0.35:
			return signf(f.x)
		if f.y < -0.5:
			return -1.0
	return 1.0


func _spray() -> void:
	var side := _side()
	var at := Vector2(11.0 * side, -9.0)
	for k in 5:
		var a := -PI * 0.5 + side * (0.4 + 0.25 * float(k))
		_chips.append({ "p": at, "v": Vector2(cos(a), sin(a)) * (55.0 + 15.0 * float(k)), "life": 0.45 })


func _draw() -> void:
	var side := _side()
	var parent := get_parent()
	var f := (parent as PlayerView).facing() if parent is PlayerView else Vector2.DOWN
	var side_on := absf(f.x) > 0.35
	var hand_y: float = (parent as PlayerView).anchor_y("hand") if parent is PlayerView else -8.0
	# Resting: held low in the hand at your side, the haft standing up and a little out, the head by the
	# shoulder with its blade turned away from you (from the side, just ahead of the hip, leaning forward).
	# Swinging: raised behind, then down in front, then back to rest.
	var hand := Vector2((2.5 if side_on else 5.0) * side, hand_y)
	var rest := (0.45 if side_on else 0.3) * side
	var angle := rest
	if _swing >= 0.0:
		var k := _swing
		hand.x = 4.0 * side
		if k < 0.35:
			angle = lerpf(rest, -1.9 * side, k / 0.35)                      # wind up
		elif k < 0.55:
			angle = lerpf(-1.9 * side, 1.25 * side, (k - 0.35) / 0.2)      # down it comes
		else:
			angle = lerpf(1.25 * side, rest, (k - 0.55) / 0.45)            # and back
	var dir := Vector2(sin(angle), -cos(angle))
	var top := hand + dir * HAFT
	var wood := Color(0.52, 0.38, 0.24)
	draw_line(hand - dir * 2.0, top, wood, 1.6, true)
	draw_line(hand - dir * 2.0, hand + dir * 1.0, wood.darkened(0.3), 2.0, true)   # the grip in your hand
	var across := Vector2(-dir.y, dir.x) * side
	if tool == "hammer":
		draw_line(top - across * 2.0, top + across * 3.0, Color(0.40, 0.40, 0.44), 2.5, true)
	else:
		# a small wedge head: its back on the haft, its edge flaring out away from you
		var head := PackedVector2Array([top - dir * 2.5, top + dir * 0.5, top + across * 4.0 + dir * 1.5, top + across * 4.5 - dir * 3.5])
		draw_colored_polygon(head, Color(0.62, 0.64, 0.68))
		draw_line(top + across * 4.0 + dir * 1.5, top + across * 4.5 - dir * 3.5, Color(0.90, 0.92, 0.95), 1.0, true)
	for c in _chips:
		var a := clampf(float(c["life"]) / 0.45, 0.0, 1.0)
		draw_rect(Rect2(c["p"] - Vector2(1, 1), Vector2(2, 2)), Color(0.86, 0.70, 0.46, a))
