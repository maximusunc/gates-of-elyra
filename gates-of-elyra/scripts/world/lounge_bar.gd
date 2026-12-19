class_name LoungeBar
## LINGERLONG's bar, its rules (docs/worlds/lingerlong.md, "Drinks"): pure, no nodes. The twin of the server's
## Server.Worlds.Lingerlong (`bar/1`, `special/2`, `price_today/2`), held to the same vectors
## (tests/test_lounge_bar.gd, server/test/lingerlong_bar_test.exs).
##
##   * the bar block (the spec's `lingerlong.bar`): where it is (`at`, `reach`, the `counter` [x0, x1, y]), its drinks
##     ([{ key, price, name, blurb }]) and the special's `salt`;
##   * TODAY'S SPECIAL: one drink a UTC day, DayClock.shuffle over the list;
##   * what a drink costs today: its price, a coin less if it's the special; and what you'll actually pay (what you
##     can: the rest is on the house).


## The bar's drinks, cleaned: [{ key, price, name, blurb }] (a price is 0..20, else 2).
static func drinks(bar: Dictionary) -> Array:
	var out: Array = []
	for d in bar.get("drinks", []):
		if d is Dictionary and String(d.get("key", "")) != "":
			var p: Variant = d.get("price", 2)
			var price := int(p) if (p is int or p is float) and float(p) >= 0.0 and float(p) <= 20.0 and float(p) == floorf(float(p)) else 2
			out.append({ "key": String(d["key"]), "price": price, "name": String(d.get("name", d["key"])),
				"blurb": String(d.get("blurb", "")) })
	return out


## Today's special: one drink's key for a UTC `day` ("" for an empty bar).
static func special(day: int, bar: Dictionary) -> String:
	var list := drinks(bar)
	if list.is_empty():
		return ""
	var pick := DayClock.shuffle(day, list.size(), 1, int(bar.get("salt", 0)))
	return String(list[int(pick[0])]["key"]) if not pick.is_empty() else ""


## What a drink costs today: its price, a coin less if it's the special (never under 0).
static func price_today(drink: Dictionary, special_key: String) -> int:
	var p := int(drink.get("price", 2))
	return maxi(p - 1, 0) if String(drink.get("key", "")) == special_key else p


## What you'd pay with `balance` coins: the price, or all you have (the rest is on the house).
static func paid(price: int, balance: int) -> int:
	return clampi(price, 0, maxi(balance, 0))


## How far `p` is from the counter (`counter` [x0, x1, y]: its front edge), or from `at` if there's no counter.
static func distance_to_counter(bar: Dictionary, p: Vector2) -> float:
	var c: Variant = bar.get("counter", null)
	if c is Array and (c as Array).size() >= 3:
		var x := clampf(p.x, float(c[0]), float(c[1]))
		return p.distance_to(Vector2(x, float(c[2])))
	var at: Variant = bar.get("at", [0, 0])
	return p.distance_to(Vector2(float(at[0]), float(at[1])))
