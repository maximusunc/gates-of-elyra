class_name TestPlayRules
extends RefCounted
## The pure rules of the things to play with (PlayRules), and the instruments' notes held to one key.


static func run_all() -> int:
	var fails := 0
	var ok := func(cond: bool, label: String) -> void:
		if not cond:
			print("  FAIL  play_rules: ", label)
	# (a lambda can't add to `fails`, so the checks are collected)
	var checks: Array = []
	var items: Array = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://") + "../server/priv/items/play.json"))["items"]
	checks.append([items.size() == 10, "ten things to play with"])
	for it in items:
		for n in (it.get("attrs", {}) as Dictionary).get("notes", []):
			checks.append([PlayRules.in_key(int(n)), "%s's note %d is in Ab pentatonic" % [it["key"], int(n)]])
			checks.append([ResourceLoader.exists("res://assets/audio/play_%s_%d.ogg" % [it["attrs"]["voice"], int(n)]),
				"%s's note %d has a sound" % [it["key"], int(n)]])
		if String(it.get("use", "")) == "play":
			var n_notes: int = (it["attrs"]["notes"] as Array).size()
			checks.append([n_notes >= 5 and n_notes <= 8, "%s has five to eight notes" % it["key"]])
		checks.append([ResourceLoader.exists("res://assets/sprites/items/%s.png" % it["key"]), "%s has an icon" % it["key"]])
	checks.append([not PlayRules.in_key(61), "a sharp is not in key"])
	checks.append([PlayRules.note_wait_ms(1000, 1100) == 160 and PlayRules.note_wait_ms(1000, 5000) == 0, "a late note plays at once"])
	checks.append([PlayRules.note_wait_ms(9000, 1000) == 2 * PlayRules.LEAD_MS, "a wild clock never stalls a note"])
	checks.append([PlayRules.is_free("follow", "") and not PlayRules.is_free("come", "") and not PlayRules.is_free("follow", "pet"),
		"an order is left alone"])
	var at := Vector2(100, 100)
	checks.append([PlayRules.landing(at, Vector2(1, 0), null, 170, 240).is_equal_approx(Vector2(270, 100)), "thrown ahead"])
	checks.append([PlayRules.landing(at, Vector2(1, 0), Vector2(100, 160), 170, 240) == Vector2(100, 160), "thrown where tapped"])
	checks.append([PlayRules.landing(at, Vector2(1, 0), Vector2(1100, 100), 170, 240).is_equal_approx(Vector2(340, 100)), "no further than you can"])
	checks.append([PlayRules.ball_height(0.5) > 30.0 and PlayRules.ball_height(2.0) == 0.0, "up and down again"])
	var a := PlayRules.lantern(0.0, 60.0, 3)
	var b := PlayRules.lantern(30.0, 60.0, 3)
	var c := PlayRules.lantern(60.0, 60.0, 3)
	checks.append([a["height"] < b["height"] and b["height"] < c["height"], "a lantern only climbs"])
	checks.append([a["alpha"] == 1.0 and c["alpha"] == 0.0 and c["size"] < a["size"], "and fades and shrinks away"])
	var p := PlayRules.bubble(7, 0, 0.0, Vector2.RIGHT)
	checks.append([p == PlayRules.bubble(7, 0, 0.0, Vector2.RIGHT) and p != PlayRules.bubble(8, 0, 0.0, Vector2.RIGHT), "bubbles are the same for all"])
	var seats := PlayRules.blanket_seats(Vector2.ZERO, Vector2(64, 44))
	checks.append([seats.size() == 4 and (seats[0]["at"] as Vector2).distance_to(seats[1]["at"]) > 8.0, "four places, apart"])
	for s in seats:
		checks.append([(s["off"] as Vector2).length() > (s["at"] as Vector2).length(), "you get up off the cloth"])
	checks.append([PlayRules.blankets_overlap(Vector2.ZERO, Vector2(50, 0), Vector2(64, 44)) and not PlayRules.blankets_overlap(Vector2.ZERO, Vector2(70, 0), Vector2(64, 44)), "overlap"])
	var here := [{ "id": "a", "pos": Vector2(50, 0) }, { "id": "b", "pos": Vector2(10, 0) }]
	checks.append([PlayRules.compass_friend(here, Vector2.ZERO, "") == "b", "the nearest friend"])
	checks.append([PlayRules.compass_friend(here, Vector2.ZERO, "a") == "a", "or the one you chose"])
	checks.append([PlayRules.compass_next(here, Vector2.ZERO, "b") == "a" and PlayRules.compass_next(here, Vector2.ZERO, "a") == "b", "tap to change"])
	checks.append([PlayRules.compass_friend([], Vector2.ZERO, "a") == "", "nobody"])
	checks.append([is_equal_approx(PlayRules.needle(Vector2.ZERO, Vector2(1, 0)), PI / 2.0), "east is a quarter turn"])
	for check in checks:
		ok.call(check[0], check[1])
		if not check[0]:
			fails += 1
	return fails
