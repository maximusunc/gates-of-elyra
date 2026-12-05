extends SceneTree
## Headless smoke test for GLYPHFALL's "living in the page" (docs/worlds/glyphfall.md). Loads the real World scene from
## the fixture and plays each piece through the world's own director (mechanics/worlds/glyphfall.gd), checking what it
## writes on the page (GlyphPage's overlay, cell by cell):
##   * the world's own things: loose words (items 1140-1145) lying by the paths, written on the page as words;
##   * today's line in the Long Sentence;
##   * the writer at work: the cursor where the clock says; a thing crossed out with its query in the margin; Use says
##     Stet and the hook is asked; a stet turns the line to dots; unstetted, the second thought stands in its place;
##   * written in: standing still, a sentence about you is typed below you, your companion lies down, and walking on
##     turns it to the past tense;
##   * words into things: in the Unwritten, Use writes a word you carry; the server's word types it in, it becomes the
##     thing it names, and it can be examined.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_glyphfall_living.gd

const GF_ID := "19191919-1919-1919-1919-191919191919"
const FIXTURE := "res://tests/world_fixtures/glyphfall.json"
const CYCLE := 4909000

var _world: Node
var _net: Node
var _frames := 0
var _fails := 0
var _spec: Dictionary
var _sent: Array = []
var _now := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(GF_ID, _spec)
		router.current_world = GF_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", GF_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	if not _world._companion.is_met():
		_world._companion.mark_met(0.0)
	_net._my_id = "me"
	_net._my_name = "Mossy Wren"
	var gf = _gf()
	_check(gf != null, "Glyphfall's own director is there")
	if gf == null:
		return _finish()
	gf.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
	gf.clock_ms = func() -> int: return _now
	_items_checks(gf)
	_today_checks(gf)
	_writer_checks(gf)
	_linger_checks(gf)
	_write_checks(gf)
	return _finish()


func _gf():
	for d in _world._kit_dirs:
		if d.has_method("on_written"):
			return d
	return null


func _tick(gf, n: int, dt := 0.11) -> void:
	for _i in n:
		gf.update(dt)
		_world._glyph_page.flush_overlay()


func _items_checks(gf) -> void:
	var keys: Array = (_spec["items"] as Array).map(func(i: Dictionary) -> String: return String(i["key"]))
	_check(keys == ["gf_word_tree", "gf_word_pine", "gf_word_blossom", "gf_word_flowers", "gf_word_bench", "gf_word_lamp"], "the loose words are the world's own things: %s" % [keys])
	var ids_ok := true
	for i in _spec["items"]:
		ids_ok = ids_ok and int(i["id"]) >= 1140 and int(i["id"]) <= 1159
	_check(ids_ok, "in Glyphfall's own item range")
	var picks: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup"))
	_check(picks.size() == (_spec["pickups"] as Array).size() and picks.size() >= 20, "loose words lie by the paths (%d)" % picks.size())
	_tick(gf, 6)
	var page: GlyphPage = _world.glyph_page()
	var e: Dictionary = picks[0]
	var word := String(e["tags"][1]).trim_prefix("gf_word_")
	var c := page.map().cell_of(e["pos"])
	var x0 := c.x - word.length() / 2
	var said := ""
	for i in word.length():
		said += String(page.overlay_at(Vector2i(x0 + i, c.y)).get("ch", "?"))
	_check(said == word, "...written on the page as words ('%s')" % said)
	var hidden := true
	for n in _world._scenery.get_children():
		if String(n.name).begins_with("Pickup_gf_word_") and (n as CanvasItem).modulate.a > 0.0:
			hidden = false
	_check(hidden, "...and not as pixel sprites")
	e["_taken"] = true
	_tick(gf, 6)
	_check(page.overlay_at(Vector2i(x0, c.y)).is_empty(), "a picked-up word leaves the page")
	e["_taken"] = false


func _today_checks(gf) -> void:
	_now = 20786 * 86400000 + 3600000
	gf._day_acc = 999.0
	_tick(gf, 1)
	var page: GlyphPage = _world.glyph_page()
	var today: Dictionary = _spec["glyphfall"]["today"]
	var line := GfWriter.todays_line(20786, today["lines"])
	_check(page.sentence(int(today["row"])) == line + String(today["after"]), "today's line is in the Long Sentence: '%s'" % line.strip_edges())


func _writer_checks(gf) -> void:
	var rev: Dictionary = _spec["glyphfall"]["revise"]
	var p := int(rev["period_s"]) * 1000
	var page: GlyphPage = _world.glyph_page()
	var gm: GlyphMap = page.map()
	# the cursor on its way to the next thing
	_now = (CYCLE + 1) * p + 20000
	_tick(gf, 2)
	var caret: Vector2 = gf.caret_pos()
	_check(String(page.overlay_at(gm.cell_of(caret)).get("ch", "")) == "▌", "the writer's cursor is on the page where the clock says")
	# crossed out
	var th: Dictionary = gf._thing_of(CYCLE)
	_now = CYCLE * p + int(rev["travel_s"]) * 1000 + 6000
	_world._player.position = th["pos"] + Vector2(-20, 24)
	_tick(gf, 3)
	var look: Dictionary = (_spec["atmosphere"]["glyphs"]["stamps"] as Dictionary)[String(th["kind"])]
	var row: int = gf._strike_row(GlyphMap.stamp_cells(th["cell"], look))
	_check(bool(page.overlay_at(Vector2i(gm.cell_of(th["pos"]).x, row)).get("strike", false)), "a %s is crossed out" % th["kind"])
	var note := "^ " + String(rev["notes"][String(th["alt"])])
	var top := row
	for cc in GlyphMap.stamp_cells(th["cell"], look):
		top = mini(top, (cc["cell"] as Vector2i).y)
	var found_note := false
	for x in range(gm.cell_of(th["pos"]).x - 6, gm.cell_of(th["pos"]).x + 6):
		if String(page.overlay_at(Vector2i(x, top - 1)).get("ch", "")) == "^":
			found_note = true
	_check(found_note, "...with its query in the margin ('%s')" % note)
	var entry: Dictionary = gf._rev_entries.get(CYCLE, {})
	_check(String(entry.get("prompt", "")) == "Stet" and String(entry.get("label", "")).ends_with(", crossed out"), "it can be tapped: '%s'" % entry.get("label", ""))
	_check(String(gf.place_action().get("verb", "")) == "Stet", "beside it, Use says Stet")
	_sent.clear()
	gf.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "stet" and int(_sent[0][1]["cycle"]) == CYCLE, "...and asks the hook")
	_net.world_event.emit("stetted", { "cycle": CYCLE, "by": "me", "name": "Mossy Wren" })
	_tick(gf, 2)
	var at := page.overlay_at(Vector2i(gm.cell_of(th["pos"]).x, row))
	_check(bool(at.get("strike", false)) and bool(at.get("dotted", false)), "a stet turns the line to dots, for everyone")
	_check(gf.place_action().is_empty(), "nothing more to say about it")
	_net.world_event.emit("stet_paid", { "coins": 3, "balance": 10 })
	# no stet: the second thought
	var th2: Dictionary = gf._thing_of(CYCLE + 1)
	_now = (CYCLE + 1) * p + 2 * p + 20000
	_world._player.position = th2["pos"] + Vector2(-30, 30)
	_tick(gf, 2)
	var alt_look: Dictionary = (_spec["atmosphere"]["glyphs"]["stamps"] as Dictionary)[String(th2["alt"])]
	var alt_cells := GlyphMap.stamp_cells(th2["cell"], alt_look)
	var ok := not alt_cells.is_empty()
	for cc in alt_cells:
		var o := page.overlay_at(cc["cell"])
		ok = ok and String(o.get("ch", "")) == String(cc["ch"]) and bool(o.get("blank", false))
	_check(ok, "nobody said stet: a %s stands where the %s was, for now" % [th2["alt"], th2["kind"]])
	_check(not page.has_layer("rev:%d" % CYCLE), "...and what was kept is plain again once settled")
	_now = (CYCLE + 1) * p + 7 * p + 1000
	_tick(gf, 2)
	_check(not page.has_layer("rev:%d" % (CYCLE + 1)), "later the first thought comes back")


func _linger_checks(gf) -> void:
	var page: GlyphPage = _world.glyph_page()
	var gm: GlyphMap = page.map()
	gf._linger["still_s"] = 0.3
	gf._linger["type_rate"] = 300.0
	var at := Vector2(-160, 780)
	_world._player.position = at
	_world._companion.position = at + Vector2(-20, 10)
	for _i in 12:
		gf._linger_acc = 1.0
		_tick(gf, 1, 0.26)
	var mine := ""
	for k in gf.lines():
		if bool(gf.lines()[k]["mine"]):
			mine = String(k)
	_check(mine != "", "standing still, the page writes you in")
	var text := String(gf.lines()[mine]["present"]) if mine != "" else ""
	_check(text.begins_with("Mossy Wren stands in the margin"), "...'%s'" % text)
	var c := gm.cell_of(at)
	var row := ""
	for x in range(c.x - 16, c.x + 16):
		row += String(page.overlay_at(Vector2i(x, c.y + 2)).get("ch", " "))
	_check(row.strip_edges().begins_with("Mossy Wren"), "...just below your feet: '%s'" % row.strip_edges())
	_check(gf.is_resting() and _world._companion.is_resting(), "your companion lies down beside you")
	_world._player.position = at + Vector2(80, 0)
	gf._linger_acc = 1.0
	_tick(gf, 1, 0.26)
	_check(mine == "" or float(gf.lines()[mine]["past_t"]) >= 0.0, "walk on and it is the past tense: '%s'" % (String(gf.lines()[mine]["past"]) if mine != "" else ""))
	_check(not _world._companion.is_resting(), "...and your companion gets up")


func _write_checks(gf) -> void:
	var page: GlyphPage = _world.glyph_page()
	var gm: GlyphMap = page.map()
	var wcfg: Dictionary = _spec["glyphfall"]["write"]
	var spot := Vector2(1240, -760)
	_world._player.position = spot
	_net._dispatch("inventory", { "items": [] })
	gf._slow_acc = 1.0
	_tick(gf, 1)
	_check(gf.place_action().is_empty(), "in the Unwritten with no words, nothing to write")
	_net._dispatch("inventory", { "items": [{ "key": "gf_word_tree", "quantity": 2, "name": "Loose word: tree" }] })
	gf._slow_acc = 1.0
	_tick(gf, 1)
	_check(String(gf.place_action().get("verb", "")) == "Write 'tree'", "with a word in your bag, Use says: %s" % gf.place_action().get("verb", ""))
	_world._player.position = Vector2(0, 900)
	gf._slow_acc = 1.0
	_tick(gf, 1)
	_check(gf.place_action().is_empty(), "...but only out in the Unwritten")
	_world._player.position = spot
	gf._slow_acc = 1.0
	_tick(gf, 1)
	_sent.clear()
	gf.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "write" and String(_sent[0][1]["word"]) == "gf_word_tree", "Use asks the hook to write it")
	var c := gm.cell_of(spot)
	var life := int(wcfg["life_s"]) * 1000
	_net.world_event.emit("written", { "cx": c.x, "cy": c.y, "word": "gf_word_tree", "by": "me", "name": "Mossy Wren", "left_ms": life, "life_ms": life })
	_tick(gf, 1)
	_now += 600
	_tick(gf, 1)
	var typed := String(page.overlay_at(Vector2i(c.x - 2, c.y)).get("ch", ""))
	_check(typed == "t", "the word is typed in where you stood")
	_now += 10000
	_tick(gf, 1)
	_check(String(page.overlay_at(c).get("ch", "")) == "║" and String(page.overlay_at(c + Vector2i(0, -2)).get("ch", "")) == "♣", "...then it is the thing it names: a tree")
	var w: Dictionary = gf.writs().values()[0] if not gf.writs().is_empty() else {}
	var e: Dictionary = w.get("entry", {})
	_check(not bool(e.get("_taken", true)) and String(e.get("label", "")) == "a tree" and String(e.get("lore", "")).contains("It was Mossy Wren."), "it can be examined: '%s'" % e.get("lore", ""))
	gf._slow_acc = 1.0
	_tick(gf, 1)
	_check(gf.place_action().is_empty(), "something is written just here now")
	_now += life
	_tick(gf, 1)
	_check(gf.writs().is_empty() and page.overlay_at(c).is_empty(), "in the end the Unwritten forgets it")


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1


func _finish() -> bool:
	if _fails == 0:
		print("ALL GLYPHFALL LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("GLYPHFALL LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true
