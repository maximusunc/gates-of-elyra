class_name FurnishRules
extends RefCounted
## FURNISHING YOUR HOUSE, the pure half (Server.Furnish has the rules that count). The house's spec lists its SPOTS
## (tools/gen_home_house.py), and what stands in each (`placed`: spot id -> { key, name, item_def_id }). From those
## two this works out everything the screen needs: the pieces to draw, what walls in, the rugs on the floor, and what
## in your bag would fit a spot. No nodes.

const RARE_WING := "rare_wing"
## The plain set draws with HouseFurniture's own kinds, so a house from before furnishing looks as it did.
const PLAIN := {
	"home_bed": "bed", "home_couch": "couch", "home_table": "table", "home_coffee_table": "coffee_table",
	"home_bookshelf": "bookshelf", "home_wardrobe": "wardrobe", "home_nightstands": "nightstand",
	"home_lamp": "lamp", "home_plant": "plant",
}


## What draws `key` at a piece that faces `face` ("" for most).
static func kind_of(key: String, face: String) -> String:
	if key == "home_armchairs":
		return "armchair_" + face
	if key == "home_chairs":
		return "chair_" + face
	return String(PLAIN.get(key, key))


static func key_at(placed: Dictionary, spot_id: String) -> String:
	var p: Variant = placed.get(spot_id, null)
	return String((p as Dictionary).get("key", "")) if p is Dictionary else ""


static func spot(spots: Array, spot_id: String) -> Dictionary:
	for s in spots:
		if String(s.get("id", "")) == spot_id:
			return s
	return {}


## Every standing piece to draw: [{ spot, room, key, kind, at [x, y], w, face, lift }].
static func pieces(spots: Array, placed: Dictionary) -> Array:
	var out: Array = []
	for s in spots:
		var key := key_at(placed, String(s["id"]))
		if key == "":
			continue
		for p in s.get("pieces", []):
			var face := String(p.get("face", ""))
			out.append({ "spot": s["id"], "room": s.get("room", ""), "key": key, "kind": kind_of(key, face), "at": p["at"],
				"w": p.get("w", 20), "face": face, "lift": p.get("lift", 0) })
	return out


## The house's walls and furniture as they stand: walls always, the fixtures once it's built, a spot's footprint only
## while something stands in it.
static func solids(house: Dictionary, placed: Dictionary, built: bool) -> Array:
	var out: Array = (house.get("walls", []) as Array).duplicate()
	if not built:
		return out
	out.append_array(house.get("furniture_solids", []))
	for s in house.get("spots", []):
		if key_at(placed, String(s["id"])) != "":
			out.append_array(s.get("solid", []))
	return out


## The laid rugs as floor plates (WorldArt), as Server.HomeWorld lays them.
static func rug_plates(spots: Array, placed: Dictionary) -> Array:
	var out: Array = []
	for s in spots:
		var key := key_at(placed, String(s["id"]))
		if key != "" and s.has("rug"):
			out.append({ "rect": s["rug"], "kind": "rug", "color": s.get("color", [0.6, 0.3, 0.3]), "style": key })
	return out


## The world's plates with the house's rugs as `placed` has them: under the plinths, the chest and the shelves.
static func with_rugs(plates: Array, spots: Array, placed: Dictionary) -> Array:
	var out: Array = plates.filter(func(p: Dictionary) -> bool: return String(p.get("kind", "")) != "rug")
	var at := out.size()
	for i in out.size():
		if String(out[i].get("kind", "")) in ["plinth", "chest", "shelf"]:
			at = i
			break
	for rug in rug_plates(spots, placed):
		out.insert(at, rug)
		at += 1
	return out


## What in the bag would go in a spot that takes `fits`.
static func that_fit(inventory: Array, fits: String) -> Array:
	return inventory.filter(func(it: Variant) -> bool:
		return it is Dictionary and int((it as Dictionary).get("quantity", 0)) > 0 \
			and String(((it as Dictionary).get("attrs", {}) as Dictionary).get("fits", "")) == fits)


## The spots filled now that weren't before (or filled with something else): for your companion to notice.
static func newly(before: Dictionary, after: Dictionary) -> Array:
	var out: Array = []
	for id in after:
		if key_at(after, id) != key_at(before, id):
			out.append(id)
	return out
