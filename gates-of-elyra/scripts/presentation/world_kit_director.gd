class_name WorldKitDirector
extends Node
## THE WORLD KIT's director base (docs/world-kit.md, "Your own world director"). A world's own director extends this,
## lives at `res://scripts/presentation/mechanics/worlds/<world_id>.gd` (`world_id` is the spec's short name, as in
## "ebbmere"), and the world controller finds it there by itself: no line in world_controller.gd. It is also the shape
## of the kit's own general directors (DailyFindDirector).
##
## The controller calls, in this order and only these:
##   kit_setup(kit)     once, when the world scene is built (connect Net signals here: they drop with the node);
##   configure(data)    once, with the world's spec, after every shared piece (seats, fire, lamps, ...) is set up;
##   update(delta)      every frame (keep it cheap: see CLAUDE.md, "Performance");
##   on_entry(entry)    a tap or Examine on an interactable: return true if it was yours (nothing else then runs);
##   place_action()     what Use would do here ({ verb, icon, rank }, or {}): asked often, so answer from a cache;
##   place_use()        Use was pressed while your place_action was the best one.

var kit: WorldKit


func kit_setup(k: WorldKit) -> void:
	kit = k


func configure(_data: Dictionary) -> void:
	pass


func update(_delta: float) -> void:
	pass


func on_entry(_entry: Dictionary) -> bool:
	return false


func place_action() -> Dictionary:
	return {}


## Work out again, now, whether we're still by whatever place_action offers (FishingDirector.places).
func place_look() -> void:
	pass


func place_use() -> void:
	pass
