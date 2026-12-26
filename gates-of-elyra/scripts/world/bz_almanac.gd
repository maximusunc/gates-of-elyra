class_name BzAlmanac
extends RefCounted
## THE BAZAAR's rules for living in the market (docs/worlds/bazaar.md), as pure functions: no nodes, no state.
##   * MARKET DAY and FRESH IN: Saturday (UTC) is market day; which stalls have something fresh in today is a shuffle
##     of the shared day (DayClock), more of them on market day. The same for everyone, nothing sent.
##   * MARKET TALK: which of the other worlds' rumours are true today, from those worlds' own rules (copied into the
##     spec from their seeds by tools/bazaar_living.py): one-day-in-N days, a rotating bill, the tide right now.
##   * CRYING THE WARES: how big a crowd so many voices draw, and where it stands round a stall.
##   * THE TRAVELLERS' PITCHES: which world a thing came from (its key's prefix), and how a pitch reads aloud.
## The server's twin of the crowd size and the world-of-a-key rule is Server.Worlds.Bazaar (held to the same vectors).


## The day of the week for UTC `day` (0 = Thursday, as 1 January 1970 was; 2 = Saturday).
static func weekday(day: int) -> int:
	return posmod(day, 7)


## Whether UTC `day` is market day (the `fresh` block's `market_day.weekday`, Saturday by default).
static func is_market_day(day: int, fresh: Dictionary) -> bool:
	var md: Dictionary = fresh.get("market_day", {}) if fresh.get("market_day", {}) is Dictionary else {}
	if md.is_empty():
		return false
	return weekday(day) == int(md.get("weekday", 2))


## Which of `n` stalls have something fresh in on UTC `day` (indices, ascending): `per_day` of them, or
## `market_per_day` on market day, freshly shuffled each day.
static func fresh_today(day: int, n: int, fresh: Dictionary) -> Array:
	if n <= 0:
		return []
	var per := int(fresh.get("market_per_day", 6)) if is_market_day(day, fresh) else int(fresh.get("per_day", 3))
	per = clampi(per, 0, n)
	if per == 0:
		return []
	return DayClock.shuffle(day, n, per, int(fresh.get("salt", 0)))


## The rumours that are true on UTC `day` at `now_ms`: one line per true entry (a line chosen by the day, so it
## changes from day to day but not from minute to minute). Entry kinds:
##   occasional: `every`, `salt`, `kinds`; `lines` (one kind) or `lines_by_kind` (one list per kind);
##   rotate:     `names`, `lines` with a %s for today's name (DayClock.rotate, one a day);
##   tide:       `tide` (TideClock's parameters), `lines_by_state` keyed by TideClock.state ("low", "ebbing", ...).
static func rumours_today(day: int, now_ms: int, entries: Array) -> Array:
	var out: Array = []
	for i in entries.size():
		var e: Variant = entries[i]
		if not (e is Dictionary):
			continue
		var line := rumour(day, now_ms, e, i)
		if line != "":
			out.append(line)
	return out


## One entry's line today, or "" when it isn't true today.
static func rumour(day: int, now_ms: int, e: Dictionary, salt := 0) -> String:
	match String(e.get("kind", "")):
		"occasional":
			var k := DayClock.occasional(day, maxi(1, int(e.get("every", 6))), maxi(1, int(e.get("kinds", 1))), int(e.get("salt", 0)))
			if k < 0:
				return ""
			var lines: Array = e.get("lines", [])
			if e.has("lines_by_kind"):
				var by: Array = e.get("lines_by_kind", [])
				lines = by[k] if k < by.size() and by[k] is Array else []
			return _line_of(lines, day, salt)
		"rotate":
			var names: Array = e.get("names", [])
			if names.is_empty():
				return ""
			var r := DayClock.rotate(day, names.size(), 1)
			var line := _line_of(e.get("lines", []), day, salt)
			return line % String(names[int(r[0])]) if line.contains("%s") else line
		"tide":
			var p: Dictionary = e.get("tide", {})
			if p.is_empty():
				return ""
			var by_state: Dictionary = e.get("lines_by_state", {})
			return _line_of(by_state.get(TideClock.state(p, now_ms), []), day, salt)
	return ""


static func _line_of(lines: Variant, day: int, salt: int) -> String:
	if not (lines is Array) or (lines as Array).is_empty():
		return ""
	var a: Array = lines
	return String(a[posmod(DayClock.mix(day, 7919 + salt), a.size())])


## The next line to say from a pool of `n`: the first unsaid one at or after `roll` (wrapping), marking it said in
## `said`; when every line has been said, `said` is cleared and it starts over. -1 for an empty pool.
static func next_line(n: int, said: Dictionary, roll: int) -> int:
	if n <= 0:
		return -1
	if said.size() >= n:
		said.clear()
	for k in n:
		var i := posmod(roll + k, n)
		if not said.has(i):
			said[i] = true
			return i
	return -1


## How many shoppers stand round a stall that `criers` people have called out for (0 with nobody): `base`, plus
## `per_crier` for each voice, up to `max_crowd`.
static func crowd_size(criers: int, cry: Dictionary) -> int:
	if criers <= 0:
		return 0
	return mini(int(cry.get("base", 2)) + int(cry.get("per_crier", 2)) * criers, int(cry.get("max_crowd", 7)))


## Where `n` shoppers stand at a stall: on the lane side of its keeper (`holder_at`, the stall at `stall_at`), in two
## loose rows (`gap` px apart) facing the counter, a little offset by `seed` so two crowds don't look stamped.
static func crowd_spots(stall_at: Vector2, holder_at: Vector2, n: int, seed: int, gap := 15.0) -> Array:
	var d := holder_at - stall_at
	d = d.normalized() if d.length() > 0.01 else Vector2.DOWN
	var side := Vector2(-d.y, d.x)
	var out: Array = []
	for i in n:
		var row := 0 if i < 4 else 1
		var k := i if row == 0 else i - 4
		var across := (float(k) - 1.5) * gap + (gap * 0.47 if row == 1 else 0.0)
		var jitter := float(posmod(DayClock.mix(seed, i), 7) - 3)
		out.append(holder_at + d * (26.0 + 15.0 * row + jitter * 0.6) + side * (across + jitter))
	return out


## The world a thing came from: `pitches.keys` names built-in keys that belong to a world, otherwise the key's
## two-letter prefix if `pitches.worlds` knows it; a rare fish is "fish". "" when it belongs nowhere in particular.
static func world_of(key: String, category: String, pitches: Dictionary) -> String:
	var keys: Dictionary = pitches.get("keys", {})
	if keys.has(key):
		return String(keys[key])
	var cut := key.find("_")
	if cut > 0:
		var prefix := key.substr(0, cut)
		if (pitches.get("worlds", {}) as Dictionary).has(prefix):
			return prefix
	if category == "rare_fish":
		return "fish"
	return ""


## A pitch's wares read aloud: "a paper moth from Lanternfold, a pine cone from Drifthallow and a rare fish".
## `items` is [{ key, name, cat }].
static func describe_wares(items: Array, pitches: Dictionary) -> String:
	var worlds: Dictionary = pitches.get("worlds", {})
	var parts: Array = []
	for it in items:
		if not (it is Dictionary):
			continue
		var name := String(it.get("name", "")).to_lower()
		if name == "":
			continue
		var w := world_of(String(it.get("key", "")), String(it.get("cat", "")), pitches)
		var phrase := ("an " if "aeiou".contains(name.substr(0, 1)) else "a ") + name
		if worlds.has(w):
			phrase += " from " + String(worlds[w])
		parts.append(phrase)
	if parts.is_empty():
		return ""
	if parts.size() == 1:
		return parts[0]
	return ", ".join(parts.slice(0, parts.size() - 1)) + " and " + String(parts[-1])


## THE PEDLAR: which road Nim came by on UTC `day` (an index into `pedlar.roads`), or -1 when she isn't here. One day in
## every `every`, the road a hashed kind (DayClock.occasional). The server's twin is Server.Worlds.Bazaar.pedlar_road.
static func pedlar_road(day: int, pedlar: Dictionary) -> int:
	var roads: Array = pedlar.get("roads", [])
	if roads.is_empty():
		return -1
	return DayClock.occasional(day, maxi(1, int(pedlar.get("every", 4))), roads.size(), int(pedlar.get("salt", 0)))


## Whether the pedlar is due tomorrow (and isn't here today): what the lane says the day before.
static func pedlar_due(day: int, pedlar: Dictionary) -> bool:
	return pedlar_road(day, pedlar) < 0 and pedlar_road(day + 1, pedlar) >= 0


## The keys of the curios on the pedlar's barrow on UTC `day` (none when she isn't here).
static func pedlar_stock(day: int, pedlar: Dictionary) -> Array:
	var r := pedlar_road(day, pedlar)
	if r < 0:
		return []
	return ((pedlar.get("roads", []) as Array)[r] as Dictionary).get("stock", []).duplicate()


## The colour of a pitch's cloth, from who holds it (an index into `n` cloths), so a friend's pitch is always theirs.
static func cloth_of(owner: String, n: int) -> int:
	if n <= 0:
		return 0
	var h := 0
	for i in owner.length():
		h = (h * 31 + owner.unicode_at(i)) & 0x7FFFFFFF
	return h % n
