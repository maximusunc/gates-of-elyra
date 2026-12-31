class_name PlayerSheetPlan
extends RefCounted
## What pictures a live-drawn player's sheet holds, where each one is in it, and in what order they're drawn (PlayerSheets;
## docs/player-3d-look-plan.md, step 3). Pure: no nodes, nothing drawn.
##
## Its sizes are in data/rig3d/player.json ("sheets"): your own sheet holds everything; other people's fewer pictures of each
## movement; and in a packed place fewer directions too. The game's own people have one of their own, baked ahead, and a
## STILL is one picture, facing us, for a panel, drawn as finely as it needs. A sheet's columns are the actions' pictures one after another,
## its rows the directions. Lying down is only ever seen two ways, across the screen and up it, so it has one block of two
## columns at the end: across, two cells wide, in the first row, and up in the second.
##
## It's drawn a SHOT at a time: one pose, seen from every direction the sheet has. Standing comes first, so someone new is
## there almost at once; then the run, which is seen most.

const ROWS := ["down", "down_right", "right", "up_right", "up"]   # the facings, as in data/rig3d/player.json
const TURN := [0.0, 45.0, 90.0, 135.0, 180.0]                     # how far the model turns to its left for each
const RIGHT := 2
const SOLE := 1.0      # game px: looked down on, the soles show this far below the point between the feet. People are drawn that much higher, so they stand on it
const DENSITY := 2                                                # sheet pixels a game pixel
const FRAMES := {"idle": 16, "run": 16, "walk": 8}                # what the model has of each

var size_name := ""
var rows: PackedInt32Array = []    # which of ROWS this sheet has
var cell := Vector2i(32, 44)       # game pixels
var foot := 3
var density := DENSITY             # sheet pixels a game pixel in this one: more for a still
var columns := 0
var shots: Array[Dictionary] = []  # in order; see _add

var _first := {}                   # action -> its first column
var _count := {}                   # action -> how many

static var _plans := {}
static var _rules := {}


static func of(name: String, fine := DENSITY) -> PlayerSheetPlan:
	var key := "%s %d" % [name, fine]
	if not _plans.has(key):
		_plans[key] = PlayerSheetPlan.new(name, fine)
	return _plans[key]


## The plan a sheet of this size has in a style. A world that shows people more finely says so in "finer" (data/rig3d/player.json): how many
## sheet pixels a game pixel, and which size stands in for one that would come out too wide for a phone.
static func for_style(size: String, style: String) -> PlayerSheetPlan:
	var finer: Dictionary = (rules().get("finer", {}) as Dictionary).get(style, {})
	return of(String(finer.get(size, size)), int(finer.get("density", DENSITY)))


static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = WorldData.load_json("res://data/rig3d/player.json")["sheets"]
	return _rules


func _init(name: String, fine := DENSITY) -> void:
	size_name = name
	density = fine
	var live := rules()
	var size: Dictionary = live["sizes"][name]
	cell = Vector2i(int(live["cell"][0]), int(live["cell"][1]))
	foot = int(live["foot"])
	rows = PackedInt32Array(size["rows"])
	for action in ["idle", "run", "walk", "sit", "hold"]:
		var n := int(size.get(action, 1))
		if n > 0:
			_first[action] = columns
			_count[action] = n
			columns += n
	if int(size.get("lie", 1)) > 0:
		_first["lie"] = columns
		_first["lie_up"] = columns
		_count["lie"] = 1
		_count["lie_up"] = 1
		columns += 2
	_add("idle", 0)
	# a run fills in from far apart, so if it were shown early it would still be a run
	for action in ["run", "walk"]:
		if _count.has(action):
			for i in _spread(_count[action]):
				_add(action, i)
	for action in ["sit", "hold", "lie", "lie_up"]:
		if _count.has(action):
			_add(action, 0)
	for i in range(1, _count["idle"]):
		_add("idle", i)


## One pose's shot: the action and which of the model's own frames; where its pictures go (`at`, `size`, in cells); the
## facings, in the order they stand in the strip; and how many places in the strip each takes. `last`: with this one, the
## action is whole.
func _add(action: String, i: int) -> void:
	var shot := {
		"action": action, "frame": i * int(FRAMES.get(action, 1)) / int(_count[action]), "lying": action.begins_with("lie"),
		"at": Vector2i(_first[action] + i, 0), "size": Vector2i(1, rows.size()), "facings": rows, "wide": 1, "last": false,
	}
	if action == "lie":
		shot["size"] = Vector2i(2, 1)
		shot["facings"] = PackedInt32Array([RIGHT])
		shot["wide"] = 2
	elif action == "lie_up":
		shot["at"] = Vector2i(_first[action], 1)
		shot["size"] = Vector2i(1, 1)
		shot["facings"] = PackedInt32Array([0])
	shots.append(shot)
	for s in shots:
		if s["action"] == action:
			s["last"] = false
	shot["last"] = true


static func _spread(n: int) -> Array:
	var out := []
	var gap := n
	while gap >= 1:
		for i in range(0, n, gap):
			if not i in out:
				out.append(i)
		gap /= 2
	return out


## The sheet's size in its own pixels.
func pixels() -> Vector2i:
	return Vector2i(columns * cell.x, rows.size() * cell.y) * density


## How much graphics memory it takes.
func bytes() -> int:
	return pixels().x * pixels().y * 4


## How many pictures of this action it has (0: none).
func count(action: String) -> int:
	return _count.get(action, 0)


## Its first column (-1: it has none).
func column(action: String) -> int:
	return _first.get(action, -1)


## Where a picture is in the sheet, in its own pixels. `t`: how far through the action, 0 to 1. `facing`: one of ROWS; a
## sheet with fewer directions gives the nearest it has.
func rect(action: String, t: float, facing: int) -> Rect2:
	var at := Vector2i(_first[action], 0)
	var size := Vector2i.ONE
	if action == "lie":
		size.x = 2
	elif action == "lie_up":
		at.y = 1
	else:
		at += Vector2i(posmod(int(floor(t * _count[action] + 0.0001)), _count[action]), row_of(facing))
	return Rect2(Vector2(at * cell * density), Vector2(size * cell * density))


## Which of its rows shows a facing. Without diagonals, someone going diagonally is seen from the side.
func row_of(facing: int) -> int:
	var i := rows.find(facing)
	return i if i >= 0 else rows.find(RIGHT)
