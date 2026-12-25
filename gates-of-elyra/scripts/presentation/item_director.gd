class_name ItemDirector
extends Node
## WHAT ONE KIND OF ITEM DOES (docs/shops-kit.md, "An item that does something"). A tool's or a toy's own code extends this and lives
## at `res://scripts/presentation/mechanics/items/<use>.gd`; ItemsDirector finds it there by itself, in every world. Its server half
## is a `Server.ItemHook` with the same `use`.
##
## ItemsDirector calls, and only these:
##   item_setup(kit, items)  once, as the world is built (connect Net signals here: they drop with the node);
##   configure(data)         once, with the world's spec;
##   update(delta)           every frame, but only while your item is in hand, or while `always()` says so. Keep it cheap;
##   set_held(item)          your item came into the hand ({ key, name, kind, color, use, attrs, quantity, item_def_id }), or left ({});
##   ready_to(item)          { "ready": would Use do something here, "verb": the word beside the button }. Asked a few times a
##                           second while the item is in hand, so it can look around a little;
##   use(item)               Use was pressed;
##   busy()                  in the middle of something the button belongs to (a place's own action then waits);
##   on_peer(...)            a friend's `using` with an item of yours changed ({} when they stopped).

var kit: WorldKit
var items: ItemsDirector


## The `use` names this one answers for (almost always just its own file name).
func uses() -> Array[String]:
	return [String((get_script() as Script).resource_path.get_file().get_basename())]


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	kit = k
	items = all


func configure(_data: Dictionary) -> void:
	pass


func update(_delta: float) -> void:
	pass


## True to have `update` every frame even with empty hands (things of yours that live in the world).
func always() -> bool:
	return false


func set_held(_item: Dictionary) -> void:
	pass


func ready_to(_item: Dictionary) -> Dictionary:
	return { "ready": true, "verb": "Use" }


func use(_item: Dictionary) -> void:
	pass


func busy() -> bool:
	return false


## A tap on open ground while your item is in hand. True if the item took it (it's then not a companion order).
func on_tap(_world: Vector2) -> bool:
	return false


## True if a place's own action (Sit, Shop, ...) should have the button even when this item could be used here: for things that can
## be used anywhere at all.
func steps_aside(_item: Dictionary) -> bool:
	return false


func on_peer(_peer_id: String, _avatar: Node2D, _using: Dictionary) -> void:
	pass
