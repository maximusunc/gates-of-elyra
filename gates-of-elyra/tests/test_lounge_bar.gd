class_name TestLoungeBar
## Tests for LoungeBar (Lingerlong's bar): the drinks list, today's special (the same vectors as the server's
## Server.Worlds.Lingerlong, server/test/lingerlong_bar_test.exs), what a drink costs and what you pay, and how near
## the counter you are.

const BAR := { "salt": 731, "at": [-540, -30], "counter": [-780, -300, -30], "drinks": [
	{ "key": "a", "price": 2 }, { "key": "b", "price": 2 }, { "key": "c", "price": 2 },
	{ "key": "d", "price": 2 }, { "key": "e", "price": 1 }, { "key": "f", "price": 2 },
] }
# days 20440..20451 (the server's test holds the same)
const SPECIALS := ["e", "c", "f", "c", "a", "e", "d", "b", "f", "d", "e", "b"]


static func run_all() -> int:
	var fails := 0
	print("TestLoungeBar")
	fails += _test_drinks()
	fails += _test_special()
	fails += _test_prices()
	fails += _test_counter()
	fails += _test_the_real_bar()
	return fails


static func _ok(cond: bool, label: String) -> int:
	print("  %s  %s" % ["PASS" if cond else "FAIL", label])
	return 0 if cond else 1


static func _test_drinks() -> int:
	var f := 0
	var list := LoungeBar.drinks({ "drinks": [{ "key": "x", "price": 3, "name": "X" }, { "price": 1 }, { "key": "y", "price": -4 },
		{ "key": "z", "price": 1.5 }, "nonsense"] })
	f += _ok(list.size() == 3, "drinks without a key are dropped")
	f += _ok(int(list[0]["price"]) == 3 and String(list[0]["name"]) == "X", "a drink keeps its price and name")
	f += _ok(int(list[1]["price"]) == 2, "a negative price falls back to 2")
	f += _ok(int(list[2]["price"]) == 2, "a fractional price falls back to 2")
	f += _ok(LoungeBar.drinks({}).is_empty(), "no drinks block, no drinks")
	return f


static func _test_special() -> int:
	var f := 0
	var got: Array = []
	for d in range(20440, 20452):
		got.append(LoungeBar.special(d, BAR))
	f += _ok(got == SPECIALS, "the specials match the server's vectors")
	f += _ok(LoungeBar.special(20440, {}) == "", "an empty bar has no special")
	var seen := {}
	for d in range(20440, 20446):
		seen[LoungeBar.special(d, BAR)] = true
	f += _ok(seen.size() >= 4, "the special moves round the list over the days")
	return f


static func _test_prices() -> int:
	var f := 0
	f += _ok(LoungeBar.price_today({ "key": "a", "price": 2 }, "a") == 1, "the special is a coin less")
	f += _ok(LoungeBar.price_today({ "key": "a", "price": 2 }, "b") == 2, "the rest cost their price")
	f += _ok(LoungeBar.price_today({ "key": "e", "price": 0 }, "e") == 0, "never under nothing")
	f += _ok(LoungeBar.paid(2, 10) == 2, "you pay the price when you can")
	f += _ok(LoungeBar.paid(2, 1) == 1, "short, you pay what you have")
	f += _ok(LoungeBar.paid(2, 0) == 0, "broke, it's on the house")
	return f


static func _test_counter() -> int:
	var f := 0
	f += _ok(is_equal_approx(LoungeBar.distance_to_counter(BAR, Vector2(-760, -14)), 16.0), "a stool at the end is by the counter")
	f += _ok(is_equal_approx(LoungeBar.distance_to_counter(BAR, Vector2(-200, -30)), 100.0), "past the end, measured to the end")
	f += _ok(is_equal_approx(LoungeBar.distance_to_counter({ "at": [0, 0] }, Vector2(3, 4)), 5.0), "no counter: to where it is")
	return f


static func _test_the_real_bar() -> int:
	var f := 0
	var spec: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/world_fixtures/lingerlong.json"))
	var bar: Dictionary = ((spec as Dictionary).get("lingerlong", {}) as Dictionary).get("bar", {}) if spec is Dictionary else {}
	var list := LoungeBar.drinks(bar)
	f += _ok(list.size() >= 5, "the lounge's bar has its drinks")
	var looks_ok := true
	for d in list:
		if ItemIcon.drink_look(String(d["key"])).is_empty():
			looks_ok = false
	f += _ok(looks_ok, "every drink on the list has a look (data/drinks.json)")
	f += _ok(LoungeBar.special(20440, bar) != "", "and a special today")
	return f
