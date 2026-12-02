class_name WorldKit
extends RefCounted
## THE WORLD KIT's context (docs/world-kit.md, "Your own world director"): what a world's own director is handed, so it
## can drive its world without the world controller growing a line per world. Built once per world scene by
## world_controller and passed to every WorldKitDirector's `kit_setup`.
##
## Everything here is a reference into the live scene: read it, don't keep it past a world hop (the scene, and every
## director with it, is freed on each hop).

var host: Node                 ## the world controller (show_hint, open_sheet, set_wallet_balance, ...)
var player: PlayerView
var companion: CompanionView
var presence: PresenceDirector ## friends' avatars (peer_avatar, remote_seated, ...)
var scenery: Node2D            ## the y-sorted layer: put things people walk in front of and behind here
var world_art: WorldArt        ## the flat layer: props, their lights (set_prop_warm, pulse_interactable, ...)
var style: ArtStyle
var seats: SeatDirector        ## sitting (is the player sitting, where, ...)
var hangout: HangoutDirector   ## the gathering fire, chimes and gestures (fire(), fire_view(), chimes_view())
## The examine list (the controller's own array: append your entries to it; see "Interactables" in the doc).
var interactables: Array = []


## A line in the hint pill.
func hint(text: String) -> void:
	if host != null and text != "":
		host.show_hint(text)


## A reward's new wallet balance (keeps the shop and coin readouts current).
func wallet(balance: int) -> void:
	if host != null and host.has_method("set_wallet_balance"):
		host.set_wallet_balance(balance)


## After hiding or showing an entry (its `_taken` flag), so the examine bubble looks again.
func invalidate_nearest() -> void:
	if host != null and host.has_method("_invalidate_nearest"):
		host._invalidate_nearest()


## The server's clock (unix ms) and today's UTC day: what every rhythm is a function of.
func now_ms() -> int:
	return Net.server_unix_ms()


func today() -> int:
	return DayClock.day_of(Net.server_unix_ms())
