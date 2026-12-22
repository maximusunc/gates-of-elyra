class_name LanternView
extends Node2D
## The LANTERN in a player's hand (usable items, the second item; docs/usable-items-design.md): a child of
## the PlayerView, so it moves with them. It hangs from the hand, sways a little as you walk, and throws a
## soft warm glow round you, with the firefly inside breathing brighter and dimmer. Shown while the lantern
## is the selected hotbar item (FishingDirector), and for friends carrying one (PresenceDirector).
##
## In the dark worlds (Underroot, Steamhollow's fog) the real light is a pocket of clear air in the mist
## (world_controller hands MistVeil a big warm pocket round each lantern); this draws the lantern and its
## glow everywhere.
##
## It sits at the avatar's own depth (z 0, y-sorted with it), so a tree you walk behind hides the lantern too.

const GLOW_RADIUS := 46.0
const LANTERN_SCALE := 0.45   # the hotbar icon's drawing, at about a third of a body's height

var _t := 0.0
var _swing := 0.0


func _process(delta: float) -> void:
	_t += delta
	var parent := get_parent()
	if parent is PlayerView:
		var p := parent as PlayerView
		var target := clampf(p.velocity.x / 120.0, -1.0, 1.0) * 0.35
		_swing = lerpf(_swing, target, 1.0 - exp(-5.0 * delta))
		show_behind_parent = p.facing().y < -0.5
	queue_redraw()


func _draw() -> void:
	var f := Vector2.DOWN
	var parent := get_parent()
	if parent is PlayerView:
		f = (parent as PlayerView).facing()
	var side := 1.0
	var side_on := absf(f.x) > 0.35
	if side_on:
		side = signf(f.x)
	# Held at your side by its bail, close in: from the front by the outside of the hand, from the side just
	# ahead of the hip (so it never hangs out in the air in front of you), from behind on the far hand.
	var hand_y: float = (parent as PlayerView).anchor_y("hand") if parent is PlayerView else -8.0
	var hand := Vector2((2.5 if side_on else 5.5) * side, hand_y)
	if f.y < -0.5:
		hand.x = -5.5
	var breathe := 0.75 + 0.25 * sin(_t * 2.2)
	# the warm pool of light on the ground round you (two soft rings, faint, so it reads as light not paint)
	if not (get_parent() != null and get_parent().has_meta("redrawn_in")):   # (scratchboard and ink wash have no haze: the dark or the paper takes the light)
		draw_circle(Vector2(0, -2), GLOW_RADIUS, Color(1.0, 0.82, 0.46, 0.06 * breathe))
		draw_circle(Vector2(0, -2), GLOW_RADIUS * 0.6, Color(1.0, 0.86, 0.52, 0.08 * breathe))
	# the lantern hangs from the hand by its bail, its handle in your grip, swinging a little as you walk
	var tilt := _swing + sin(_t * 1.6) * 0.05
	var hang := hand + Vector2(sin(tilt) * 2.5, LANTERN_SCALE * 10.2)
	draw_line(hand, hang + Vector2(0, -LANTERN_SCALE * 7.0), Color(0.40, 0.30, 0.20), 1.0, true)
	ItemIcon.draw_lantern(self, hang, LANTERN_SCALE, 1.0, breathe)
