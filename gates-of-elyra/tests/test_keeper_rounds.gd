class_name TestKeeperRounds
## When a keeper steps out (KeeperRounds): the server's twin (server/test/shops_test.exs) reads and writes the same vectors, and
## the walk itself hangs together: the sign is up before they leave and stays up until they're back.


static func run_all() -> int:
	print("TestKeeperRounds")
	var f := 0
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/world_fixtures/keeper_rounds_vectors.json"))
	var rounds: Dictionary = d["rounds"]
	var same := true
	var gone_at := 0
	for c: Array in d["cases"]:
		var t := KeeperRounds.trip(rounds, c[0], int(c[1]))
		var got: Variant = null if t.is_empty() else [t["trip"], t["elapsed_ms"], t["total_ms"], t["walk_ms"], t["stay_ms"]]
		if (got == null) != (c[2] == null):
			same = false
		elif got != null:
			for i in 5:
				same = same and int(got[i]) == int(c[2][i])
			if String(c[0]) == "tea" and gone_at == 0:
				gone_at = int(c[1]) - int(t["elapsed_ms"])
	f += _ok(same and gone_at > 0, "every trip matches the server's")

	var order: Array = []
	var smooth := true
	var signed := true
	var was := Vector2.ZERO
	var t0 := KeeperRounds.trip(rounds, "tea", gone_at)
	for ms in range(gone_at, gone_at + int(t0["total_ms"]) + 200, 100):
		var s := KeeperRounds.scene(rounds, "tea", ms)
		if order.is_empty() or order[-1] != s["doing"]:
			order.append(s["doing"])
		if s["pos"] != null:
			smooth = smooth and (s["pos"] as Vector2).distance_to(was) <= 5.0
			was = s["pos"]
		if String(s["doing"]) in ["out", "there", "back"]:
			signed = signed and float(s["sign"]) == 1.0
	f += _ok(order == ["sign", "out", "there", "back", "unsign", "in"], "sign up, out, there, back, sign down, in")
	f += _ok(smooth and was.distance_to(Vector2.ZERO) < 1.0, "they walk every step of it, and end where they began")
	f += _ok(signed, "the sign stands on the counter the whole time they're gone")
	return f


static func _ok(cond: bool, label: String) -> int:
	print("  PASS  " if cond else "  FAIL  ", label)
	return 0 if cond else 1
