extends SceneTree
## Dev tool: how the live companion holds itself (LivePose drawn by LiveRig), as strips to LOOK at. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 640x480x24" godot --path gates-of-elyra --audio-driver Dummy \
##     --script res://tests/shot_live_pose.gd -- <kind> <out_dir> [moment ...]
## Each moment is a few seconds of made-up facts (MOMENTS), worked out and drawn as the game does: <out_dir>/<moment>.png
## has its pictures in order, one cell each, the feet on the same line. "held" draws every pose in HELD instead, once for
## each of the eight ways it might have been standing: <out_dir>/held_<pose>.png.

const SECONDS := 4.0

## name -> what the companion is told at time t (LivePose.update's facts), the beats ("cue") along the way, and, to skip
## the waiting, how long it has already stood ("stood") or lain down ("lain").
var MOMENTS := {
	"stand": func(t: float) -> Dictionary: return { "behavior": "idle", "look": Vector2(60, 30), "you": Vector2(60, 30), "at_you": true },
	"sit_with_you": func(t: float) -> Dictionary: return { "behavior": "idle", "look": Vector2(30, 14), "you": Vector2(30, 14), "at_you": true, "stood": 20.0 },
	"look_about": func(t: float) -> Dictionary:
		var ways := [Vector2(80, 0), Vector2(40, 80), Vector2(-80, 40), Vector2(60, -60)]
		return { "behavior": "idle", "look": ways[int(t) % 4], "you": Vector2(60, 30) },
	"walk_beside_you": func(t: float) -> Dictionary: return { "behavior": "follow", "velocity": Vector2(60, 0), "look": Vector2(10, 40), "you": Vector2(10, 40), "at_you": true },
	"run": func(t: float) -> Dictionary: return { "behavior": "come", "velocity": Vector2(150, 40), "look": Vector2(100, 20), "you": Vector2(100, 20), "at_you": true },
	"turn_round": func(t: float) -> Dictionary:
		var v := Vector2(70, 0) if t < 1.0 else Vector2(-70, 0) if t < 2.2 else Vector2(0, 70) if t < 3.0 else Vector2(0, -70)
		return { "behavior": "wander", "velocity": v, "look": v, "you": Vector2(60, 30) },
	"glad": func(t: float) -> Dictionary: return { "behavior": "idle", "look": Vector2(34, 10), "you": Vector2(34, 10), "at_you": true, "mood": Vector3(0.4, 0.3, 0.1), "cue": "delight" if t < 0.05 else "" },
	"low": func(t: float) -> Dictionary: return { "behavior": "idle", "look": Vector2(34, 10), "you": Vector2(34, 10), "at_you": true, "mood": Vector3(-0.25, -0.1, -0.2) },
	"petted": func(t: float) -> Dictionary: return { "behavior": "pet" if t < 1.4 else "idle", "look": Vector2(20, 10), "you": Vector2(20, 10), "at_you": true, "cue": "love" if t < 0.05 else "" },
	"shies": func(t: float) -> Dictionary: return { "behavior": "pet" if t < 1.4 else "idle", "look": Vector2(20, 10), "you": Vector2(20, 10), "at_you": true, "cue": "perk" if t < 0.05 else "" },
	"sigh": func(t: float) -> Dictionary: return { "behavior": "idle", "look": Vector2(60, 10), "you": Vector2(60, 10), "at_you": true, "cue": "sigh" if t < 0.05 else "" },
	"rest_and_up": func(t: float) -> Dictionary: return { "behavior": "rest" if t < 2.4 else "idle", "rest": t < 2.4, "look": Vector2(40, 20), "you": Vector2(40, 20), "at_you": true, "lain": 60.0 if t > 2.0 and t < 2.4 else 0.0 },
	"called_from_rest": func(t: float) -> Dictionary: return { "behavior": "rest" if t < 1.6 else "come", "rest": t < 1.6, "velocity": Vector2.ZERO if t < 1.6 else Vector2(90, 0), "look": Vector2(60, 0), "you": Vector2(60, 0), "at_you": true },
	"asleep": func(t: float) -> Dictionary: return { "behavior": "idle", "asleep": true, "look": Vector2(60, 0), "you": Vector2(60, 0) },
	"point": func(t: float) -> Dictionary: return { "behavior": "idle", "point": 1.0 if t > 0.5 else 0.0, "point_to": Vector2(60, 10), "look": Vector2(60, 10), "you": Vector2(-40, 30) },
	"listen": func(t: float) -> Dictionary: return { "behavior": "idle", "listen": 1.0, "look": Vector2(60, 40), "you": Vector2(-40, 30) },
	"frisk_and_bow": func(t: float) -> Dictionary: return { "behavior": "frisk" if t < 1.0 else "idle", "velocity": Vector2.from_angle(t * 4.0) * 160.0 if t < 1.0 else Vector2.ZERO, "look": Vector2(40, 10), "you": Vector2(40, 10), "at_you": true },
}


## Poses to see from every side: held two seconds, then one picture for each way it might have been standing. "you_at" is
## where you are (else its eyes are straight ahead); "with" sets parts of LivePose that pass by themselves.
var HELD := {
	"stand": { "behavior": "idle" },
	"stand_at_you": { "behavior": "idle", "you_at": Vector2(12, 40) },
	"stand_you_beyond": { "behavior": "idle", "you_at": Vector2(-40, -40) },
	"sit": { "behavior": "idle", "with": { "_still": 60.0 } },
	"sit_at_you": { "behavior": "idle", "you_at": Vector2(12, 40), "with": { "_still": 60.0 } },
	"sit_you_beyond": { "behavior": "idle", "you_at": Vector2(-40, -40), "with": { "_still": 60.0 } },
	"lie": { "behavior": "rest", "rest": true, "you_at": Vector2(12, 40) },
	"asleep": { "behavior": "idle", "asleep": true },
	"bow": { "behavior": "idle", "at_you": true, "with": { "_bow": 1.0 } },
	"stretch": { "behavior": "idle", "with": { "_stretch": 1.0 } },
	"point": { "behavior": "idle", "point": 1.0 },
	"glad": { "behavior": "idle", "mood": Vector3(0.45, 0.2, 0.1) },
	"low": { "behavior": "idle", "mood": Vector3(-0.25, -0.1, -0.2) },
	"wary": { "behavior": "pet", "with": { "_wary": 1.0 } },
}

var _rig: LiveRig
var _cfg: Dictionary
var _out := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_rig = LiveRig.make(args[0])
	root.add_child(_rig)
	_out = args[1]
	DirAccess.make_dir_recursive_absolute(_out)
	_cfg = WorldData.load_json("res://data/companion.json").get("live_body", {})
	var only := args.slice(2)
	for moment in MOMENTS:
		if only.is_empty() or only.has(moment):
			await _moment(moment)
	if only.is_empty() or only.has("held"):
		for held in HELD:
			await _held(held)
	quit()


func _moment(moment: String) -> void:
	var pose := LivePose.new(_cfg, 7)
	pose.face(Vector2(1, 0.9))
	var cells: Array[Image] = []
	var t := 0.0
	while t < SECONDS:
		var f: Dictionary = MOMENTS[moment].call(t)
		f["staying"] = 20.0 if f.has("stood") else 0.0   # it only sits where that's what we're looking at
		pose._still = maxf(pose._still, f.get("stood", 0.0))
		pose._down = maxf(pose._down, f.get("lain", 0.0))
		pose.cue(f.get("cue", ""))
		var dt := 1.0 / pose.rate()
		pose.update(dt, f)
		cells.append(await _picture(pose))
		t += dt
	_strip(cells, moment)


func _held(held: String) -> void:
	var cells: Array[Image] = []
	for way in 8:
		var ahead := Vector2.from_angle(way * PI / 4.0)
		var pose := LivePose.new(_cfg, 7)
		pose.face(ahead)
		var f: Dictionary = HELD[held].duplicate()
		f["look"] = f.get("you_at", ahead * 90.0)
		f["you"] = f["look"]
		f["at_you"] = f.get("at_you", f.has("you_at"))
		f["point_to"] = ahead * 60.0
		f["staying"] = 20.0 if held.begins_with("sit") else 0.0
		for i in 24:
			for part in f.get("with", {}):
				pose.set(part, f["with"][part])
			pose._blink_in = 9.0   # none of its own small movements in the way
			pose._flick_in = 9.0
			pose._tilt_in = 9.0
			pose.update(1.0 / 12.0, f)
		cells.append(await _picture(pose))
	_strip(cells, "held_" + held)


## The pose as the game would draw it, its feet on the same line whichever way it faces.
func _picture(pose: LivePose) -> Image:
	_rig.show_pose(pose.dials, pose.facing, pose.stride, pose.frame)
	await RenderingServer.frame_post_draw
	var img := _rig.texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var cell := Image.create(_rig.kind.cell, _rig.kind.cell, false, Image.FORMAT_RGBA8)
	cell.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(0, 3 - int(_rig.foot_gap(pose.facing))))
	return cell


func _strip(cells: Array[Image], as_name: String) -> void:
	var side := _rig.kind.cell
	var strip := Image.create(side * cells.size(), side, false, Image.FORMAT_RGBA8)
	for i in cells.size():
		strip.blit_rect(cells[i], Rect2i(0, 0, side, side), Vector2i(i * side, 0))
	strip.save_png(_out.path_join(as_name + ".png"))
	print(as_name, " ", cells.size(), " pictures")
