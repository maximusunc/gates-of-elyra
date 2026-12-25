extends ItemDirector
## FOOD AND BREWS (docs/shops-kit.md; server: Server.Items.Eat). Use says the food's own word (Drink, Eat, Share); the
## server takes one and says `fed`, and everybody sees the bite or the sip. A shared one is held out, and each it reaches
## has a bite too, with a line saying who it was from. What it then does is EffectsLayer's.

var effects: EffectsLayer
var _verb := "Eat"
var _wait := 0.0


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	effects = EffectsLayer.new()
	effects.name = "Effects"
	add_child(effects)
	effects.setup(k)
	Net.item_event.connect(_on_event)


func always() -> bool:
	return true      # what you've eaten goes on whatever's in your hand


func update(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	effects.update(delta)


func set_held(item: Dictionary) -> void:
	if not item.is_empty():
		_verb = String((item.get("attrs", {}) as Dictionary).get("verb", "Eat"))


func ready_to(item: Dictionary) -> Dictionary:
	_verb = String((item.get("attrs", {}) as Dictionary).get("verb", "Eat"))
	return { "ready": ItemsDirector.count(String(item.get("key", ""))) > 0, "verb": _verb }


func steps_aside(_item: Dictionary) -> bool:
	return true      # you can eat anywhere: a place's own action first


func use(item: Dictionary) -> void:
	if _wait > 0.0:
		return
	_wait = 2.2
	Net.send_item("eat", "eat", { "key": String(item.get("key", "")) })


func _on_event(use_name: String, event: String, payload: Dictionary) -> void:
	if use_name != "eat":
		return
	match event:
		"fed":
			_fed(payload)
		"who":
			for e in payload.get("list", []):
				effects.start(String(e.get("id", "")), String(e.get("effect", "")), int(e.get("left_ms", 0)))
		"refused":
			_wait = 0.0
			match String(payload.get("reason", "")):
				"none":
					kit.hint("You've none of that left.")
				"not_here":
					kit.hint("Not in here.")


func _fed(p: Dictionary) -> void:
	var me := Net.local_id()
	var by := String(p.get("by", ""))
	var key := String(p.get("key", ""))
	var kind := String(p.get("effect", ""))
	var left := int(p.get("left_ms", 0))
	var verb := String(p.get("verb", "Eat"))
	var to: Array = p.get("to", [])
	var shared := verb == "Share"
	var giver := _avatar(by)
	var was := ""
	for id in [by] + to:
		var old := effects.start(String(id), kind, left)
		if String(id) == me:
			was = old
	if giver != null:
		EatFx.show_on(giver, key, verb, shared)
	for id in to:
		var them := _avatar(String(id))
		if them != null:
			EatFx.show_on(them, key, verb, false, 0.9)
			var comp: CompanionView = kit.companion if String(id) == me else kit.presence.peer_companion(String(id))
			if comp != null and giver != null:
				comp.glance_toward(giver.position)
	var line := String(effects.cfg(kind).get("line", ""))
	if was != "":
		line += " It takes the place of %s." % String(effects.cfg(was).get("name", "")).to_lower()
	var item := String(p.get("item", ""))
	if by == me:
		if shared and not to.is_empty():
			kit.hint("You share your %s with %s. %s" % [item, "someone" if to.size() == 1 else "%d others" % to.size(), line])
		elif shared:
			kit.hint("Nobody's near, so it's all yours. %s" % line)
		else:
			kit.hint(line)
		kit.companion.glance_toward(kit.player.position)
	elif me in to:
		kit.hint("%s shared %s with you. %s" % [_name(String(p.get("name", ""))), item, line])


func _avatar(id: String) -> PlayerView:
	if id == Net.local_id():
		return kit.player
	return (kit.presence.peer_avatar(id) as PlayerView) if kit.presence != null else null


static func _name(n: String) -> String:
	return "Someone" if n == "" else n[0].to_upper() + n.substr(1)
