class_name TablePerch
## WHERE YOUR COMPANION SITS when you sit at a table (Lingerlong's lounge; owner's decision: it depends on its shape).
## Pure: from its shape, your seat and which seats at the table are taken, the spot and how high it is.
##
##   * a CAT: a free chair at your table if there is one, else up on the table;
##   * a BIRD: up on the table, on your side of it;
##   * a RABBIT: the free chair nearest yours (the seat beside you), else at your feet as usual;
##   * a WOLF or a FOX: under the table, curled at your end of it;
##   * anything else (or a seat at no table): {} (it lies down beside you as always).
##
## The spot is where it is DRAWN (a y-sort position: on the table a hair in front of the table's foot, under it a hair
## behind, so the top covers it), `lift` how far up (px).

const ON_TABLE_IN := 9.0     # how far from the table's middle toward you it sits on the top
const UNDER_IN := 10.0       # ...and under it
const CHAIR_FRONT := 3.0     # a chair: a hair in front of the chair's anchor, so it draws over the seat


## { spot: Vector2, lift: float, kind: "table" | "chair" | "under" } or {}.
static func choose(species: String, mine: int, seats: SeatLogic, others: Array) -> Dictionary:
	if seats == null or mine < 0 or mine >= seats.size():
		return {}
	var s := seats.seat(mine)
	var t: Dictionary = s.get("table", {})
	if t.is_empty():
		return {}
	var table: Vector2 = t["at"]
	var me: Vector2 = s["at"]
	var toward := (me - table).normalized() if me.distance_to(table) > 0.5 else Vector2.DOWN
	match species:
		"cat":
			var c := _free_chair(mine, seats, others, float(t["seat_lift"]))
			return c if not c.is_empty() else _on_table(table, toward, float(t["lift"]))
		"bird":
			return _on_table(table, toward, float(t["lift"]))
		"rabbit":
			return _free_chair(mine, seats, others, float(t["seat_lift"]))
		"wolf", "fox":
			return { "spot": table + Vector2(toward.x * UNDER_IN, -2.0), "lift": 0.0, "kind": "under" }
	return {}


static func _on_table(table: Vector2, toward: Vector2, lift: float) -> Dictionary:
	return { "spot": table + Vector2(toward.x * ON_TABLE_IN, 1.0), "lift": lift - toward.y * 4.0, "kind": "table" }


static func _free_chair(mine: int, seats: SeatLogic, others: Array, lift: float) -> Dictionary:
	for j in seats.at_table(mine):
		if not seats.taken(j, others):
			return { "spot": (seats.seat(j)["at"] as Vector2) + Vector2(0, CHAIR_FRONT), "lift": lift, "kind": "chair" }
	return {}
