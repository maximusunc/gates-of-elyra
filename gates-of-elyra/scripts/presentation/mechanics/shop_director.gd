class_name ShopDirector
extends WorldKitDirector
## THE SHOPS YOU WALK UP TO (docs/shops-kit.md): one entry per shop in the world's spec (`shops`), its bubble and the Use button's
## "Shop", and its window (ShopPanel). While its keeper is out (KeeperRounds, the shared clock) there's only their sign to read. The
## keepers themselves are drawn by the world's own director.
##
## Cost: which shop you're beside, and whether its keeper is in, twice a second.

const STEP := 0.5
const REACH := 74.0

var rounds: Dictionary = {}
var _shops: Array = []          # [{ id, at, name, keeper, gone, entry }]
var _near := -1
var _acc := 0.0
var _panel: ShopPanel = null
var _warned := ""               # the shop whose keeper we've said is about to go


func configure(data: Dictionary) -> void:
	rounds = data.get("rounds", {})
	for s: Dictionary in data.get("shops", []):
		var at := WorldData.to_vec2(s["at"])
		var e := { "pos": at, "label": String(s.get("name", "")), "id": "shop_" + String(s["id"]), "tags": ["market", "made", "person"], "kind": "prop",
			"render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false, "reach": float(s.get("bubble", REACH)), "prompt": "Shop" }
		kit.interactables.append(e)
		_shops.append({ "id": String(s["id"]), "at": at, "name": String(s.get("name", "")), "keeper": String(s.get("keeper", "")), "gone": String(s.get("gone", "")), "entry": e })
	_look()


func is_out(id: String) -> bool:
	return KeeperRounds.out(rounds, id, kit.now_ms())


func update(delta: float) -> void:
	_acc += delta
	if _acc >= STEP:
		_acc = 0.0
		_look()


func _look() -> void:
	_near = -1
	var best := INF
	var ms := kit.now_ms()
	for i in _shops.size():
		var s: Dictionary = _shops[i]
		var d := kit.player.position.distance_to(s["at"])
		if d > REACH * 2.5:
			continue
		var out := KeeperRounds.out(rounds, s["id"], ms)
		(s["entry"] as Dictionary)["prompt"] = "Read" if out else "Shop"
		if d <= float((s["entry"] as Dictionary)["reach"]) and d < best:
			best = d
			_near = i
	if is_instance_valid(_panel):
		if KeeperRounds.out(rounds, _panel.shop_id, ms):
			_panel.close()
			kit.hint("\"%s\"" % _gone_line(_panel.shop_id))
		elif _warned != _panel.shop_id and KeeperRounds.out(rounds, _panel.shop_id, ms + 15000):
			_warned = _panel.shop_id
			_panel.say("\"I'm just about to step out. Anything else?\"")
	else:
		_warned = ""


func _gone_line(id: String) -> String:
	for s: Dictionary in _shops:
		if s["id"] == id:
			return s["gone"] if s["gone"] != "" else "Back soon."
	return "Back soon."


func on_entry(entry: Dictionary) -> bool:
	for i in _shops.size():
		if _shops[i]["entry"] == entry:
			_open(i)
			return true
	return false


func place_action() -> Dictionary:
	if _near < 0:
		return {}
	return { "verb": String((_shops[_near]["entry"] as Dictionary)["prompt"]), "icon": "coin", "rank": 6 }


func place_look() -> void:
	if _near >= 0 and kit.player.position.distance_to(_shops[_near]["at"]) > float((_shops[_near]["entry"] as Dictionary)["reach"]):
		_near = -1


func place_use() -> void:
	if _near >= 0:
		_open(_near)


func _open(i: int) -> void:
	var s: Dictionary = _shops[i]
	var ms := kit.now_ms()
	var scene := KeeperRounds.scene(rounds, s["id"], ms)
	if String(scene["doing"]) != "in":
		var mins := ceili(float(scene["left_ms"]) / 60000.0)
		kit.hint("A sign on the counter: \"%s\" (%s)" % [_gone_line(s["id"]),
			"any moment now" if int(scene["left_ms"]) < 25000 else "about %d minute%s" % [mins, "" if mins == 1 else "s"]])
		return
	kit.companion.notify_interaction(s["at"], (s["entry"] as Dictionary)["id"], (s["entry"] as Dictionary)["tags"])
	_panel = ShopPanel.new()
	_panel.shop_id = s["id"]
	_panel.shop_name = s["name"]
	_panel.host = kit.host
	kit.host.open_sheet(_panel)
