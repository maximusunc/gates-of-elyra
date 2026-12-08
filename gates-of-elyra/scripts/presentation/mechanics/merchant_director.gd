class_name MerchantDirector
extends Node
## Two small things the world keeps that used to belong to the Bazaar's colour shop (retired with the paper-doll
## wardrobe: a player's colours are free now, docs/player-appearance-design.md, "Player revamp"):
## - the WALLET as we last heard it from the server (pushed on join, and after any reward), which the carpenter's,
##   tinker's and fishmonger's panels read;
## - the colour merchant's bonded companion, standing beside her stall as a stationary puppet.

const COMPANION_SCENE := preload("res://scenes/companion.tscn")

var _scenery: Node2D
var _style: ArtStyle
var _npc_companion: CompanionView = null
var _balance := 0


func setup(scenery: Node2D, style: ArtStyle) -> void:
	_scenery = scenery
	_style = style
	Net.economy_loaded.connect(_on_economy_loaded)


## Adopt a new wallet balance pushed by a server reward elsewhere (hunt / maze / a sale).
func set_balance(balance: int) -> void:
	_balance = balance


## The wallet as we last heard it from the server.
func balance() -> int:
	return _balance


## Spawn the merchant's bonded companion as a STATIONARY puppet beside them: a CompanionView flagged
## remote (no brain, no save, never moves), parented into the y-sorted Scenery so it depth-sorts with
## everything else, and given its resting-look from the world data. We pin its target transform to its
## standing spot so the remote-puppet ease holds it there (a remote eases toward its target, which
## would otherwise be the origin). No-op in worlds without an "npc_companion" block.
func spawn_npc(data: Dictionary) -> void:
	var npc: Dictionary = data.get("npc_companion", {})
	if npc.is_empty():
		return
	var rc := COMPANION_SCENE.instantiate() as CompanionView
	rc.set_remote()
	rc.name = "NpcCompanion"
	rc.set_style(_style)
	_scenery.add_child(rc)
	var pos := WorldData.to_vec2(npc.get("position", [0, 0]))
	rc.position = pos
	rc.set_remote_state(pos, Vector2.DOWN)
	var look: Variant = npc.get("look", {})
	if look is Dictionary:
		rc.apply_remote_look(look)
	_npc_companion = rc


## The economy snapshot arrived on world join: our wallet.
func _on_economy_loaded(_currency: String, balance: int) -> void:
	_balance = balance
