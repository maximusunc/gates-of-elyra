class_name CompanionBrain
extends RefCounted
## The companion's MIND — a small AGENT LOOP rather than a fixed if/elif chain.
## Each frame it runs: PERCEIVE (build facts) -> REMEMBER (update its persistent
## self) -> DECIDE (the arbiter scores competing actions and picks one) -> ACT (emit
## the winner's intent). It stays pure: zero UI / render / scene-tree references,
## working in abstract Vector2 geometry, so it could later run on a server or under a
## different presentation. Decision logic is split three ways for growth: CompanionActions
## (each action scores only itself), CompanionArbiter (all cross-action priority/anti-jitter),
## and CompanionConsiderations + CompanionTraits (declarative, data-driven desire).
##
## context (Dictionary):
##   { "companion_pos": Vector2, "player_pos": Vector2, "player_velocity": Vector2,
##     "delta": float, "events": Array, "time": float }
##   events: [ { "type": "interaction", "position": Vector2 }, ... ]
##
## intent (Dictionary):
##   { "move_target": Vector2, "desired_speed": float, "look_at": Vector2,
##     "behavior": "idle"|"follow"|"wander"|"curious", "reactions": Array[String],
##     "feeling": { "valence": float, "arousal": float, "bond": float } }
##   reactions are one-shot cues for presentation: "perk", "hop", "look", "love".
##   feeling is a continuous read surface (mood -1..1, bond 0..1) for body language —
##   the presentation reads it to express how the companion feels, never to decide behavior.

var _cfg: Dictionary
var _rng := RandomNumberGenerator.new()
# Mood's random walk runs on its OWN stream so it never perturbs the action RNG — the
# companion's decisions stay reproducible from the seed; only the affective overlay moves.
var _mood_rng := RandomNumberGenerator.new()
# Social referencing keeps its own stream too: the brain pre-rolls the glance/approach
# dice here and hands them to the actions via perception, so adding this feature leaves the
# action RNG sequence (and every seeded test that depends on it) byte-for-byte unchanged.
var _ref_rng := RandomNumberGenerator.new()
# Whether to bother coming over to investigate is its own pre-rolled decision, on yet another
# dedicated stream, so adding the hesitation leaves both the action RNG and the social-
# referencing stream (and every seeded test that leans on them) byte-for-byte unchanged.
var _consider_rng := RandomNumberGenerator.new()
# Player COMMANDS (call/whistle, pet) carry a BOND-GATED chance — whether it comes when
# whistled, whether it accepts a pet or shies away. That randomness rides its OWN dedicated
# stream, pre-rolled here and handed to the command actions via perception, so adding these
# verbs leaves the action RNG and every other stream (and the seeded tests on them) untouched.
var _command_rng := RandomNumberGenerator.new()
# ANTICIPATION (L-2/L-3): whether it glances at, or goes ahead to, the place it thinks you're
# heading for is one more pre-rolled decision on its own stream, so every other stream (and the
# seeded tests on them) is untouched.
var _anticipate_rng := RandomNumberGenerator.new()
# What you did last, as a habit key or context ("arrive", "rod", "examine:well"...): the "from" of
# the next habit it learns, and what its guess of your next place starts from.
var _habit_world := ""
var _habit_from := "arrive"
var _intent := IntentGuess.new()
var _guess_accum := 0.0
var _spots: Array = []          # places the habits know the position of themselves (fishing spots)
var _spots_stale := true
# MEMORY (L-7): what it recalls right now, refreshed a few times a second and handed to RecallAction
# as plain facts, with its own pre-rolled die on its own stream.
var _memory_rng := RandomNumberGenerator.new()
var _memory_accum := 0.0
var _mem_favourite: Dictionary = {}
var _mem_sour: Dictionary = {}
var _mem_meet: Dictionary = {}
var _mem_greeted: Dictionary = {}   # other pairs already reacted to this visit
const _OWN_BEHAVIOURS := ["follow", "wander", "idle", "at_rest"]
# BEING ALIVE (A-1 needs, A-2 always-on attention): its own speed (for tiring), the wandering gaze,
# and one more dice stream.
var _needs_rng := RandomNumberGenerator.new()
var _want_rng := RandomNumberGenerator.new()   # L-6: whether it asks, and for where
var _compose_rng := RandomNumberGenerator.new()   # M-4: whether it starts a chain, and which
var _compose_accum := 1.0
var _compose_targets: Array = []
var _ways_rng := RandomNumberGenerator.new()   # L-12: which side of "nearly always" a habit falls, and how long to the next
var _tries_rng := RandomNumberGenerator.new()   # L-14: which trick it thinks of, and when
var _way_facts: Dictionary = {}      # what its habits go by this frame ({} when it has none)
var _way_paces: Dictionary = {}
var _try_paces: Dictionary = {}
var _grow_t := 0.0                   # until it next looks whether it has picked up a new one
var _lie_ask := 0.0                  # seconds it is still asked to lie down by you (lie_down_by_you)
var _feel_rng := RandomNumberGenerator.new()   # M-1: the mood's weather, and when its eyes come to you
var _apart_t := 0.0          # M-1: seconds it has been properly apart from you
var _busy_t := 0.0           # M-1: seconds you have been sat down or fishing
var _you_gap := 3.0          # M-1: until its idle eyes may next come to you
var _you_hold := 0.0
var _feel_look := 0.0        # M-1: seconds left looking at what it has a feeling about
var _feel_look_at := Vector2.ZERO
var _gaze := CompanionGaze.new()
# M-3, its model of you: when it last looked over the places near you, the places it was last given
# (to find a place's tags by its id), which of its own behaviours is running (for learning what you
# answer warmly) and how long ago it stopped.
var _you_accum := 0.0
var _style_accum := 0.0
var _you_places: Array = []
var _like_key := ""
var _like_age := 0.0
var _like_far := false
var _like_called := false
# M-2, what it expects of you: the place you are staying at and for how long, how long you have
# stood in the open, how long you have been in this world, and what the last surprise was.
var _stay_key := ""
var _stay_pos := Vector2.ZERO
var _stay_t := 0.0
var _stay_exp: Dictionary = {}
var _pause_t := 0.0
var _visit_t := 0.0
var _player_at := Vector2.ZERO
var _expect_cues: Array = []
var _surprise_last := ""
var _surprise_cd := 0.0
var _last_perception_ask := 1.0   # what expect_ask last was (for tests and the readout)
var _gaze_accum := 0.0
var _last_pos := Vector2.ZERO
var _has_last_pos := false
var _social_band := 2
const _RESTING := ["at_rest", "at_favourite"]
# A one-frame latch for a player order; consumed (and cleared) by update() the next frame, so
# a command is a single edge the command-band actions can catch, exactly like an interaction.
var _pending_command := ""
var _play: Variant = null             # [centre, turn]: offered to the next decision (play_with)
# Some orders carry a world POINT (e.g. "settle" on a plate the search just revealed). Latched
# alongside the command and handed to the action via perception["command_point"]; null when the
# pending order has no point (a bare "come"/"pet"/"seek"). Cleared with the command each frame.
var _pending_command_point = null
# Some orders carry a small META bag beyond a point — notably the VERB an order performs (F-2): the
# form-resolved action the companion should carry out on arrival, e.g. { "verb": "unearth",
# "object_id": "dig_mound" }. Handed to the action via perception["command_meta"]; {} when the
# pending order carries no meta. Cleared with the command each frame, like the point.
var _pending_command_meta: Dictionary = {}
var _attention := CompanionAttention.new()
var _self: CompanionSelf
var _actions: Array
var _roaming: CompanionActions.WanderAction = null
var _arbiter: CompanionArbiter
var _behavior := "idle"
# A read-only snapshot of the last decision, for the debug overlay. Plain numbers
# and strings only — nothing here couples the brain to a presentation.
var _last_frame: Dictionary = {}   # what debug_state() works from


func _init(cfg: Dictionary, seed_value: int = 0, existing_self: CompanionSelf = null) -> void:
	_cfg = cfg
	if seed_value != 0:
		_rng.seed = seed_value
		_mood_rng.seed = seed_value + 1  # distinct, still deterministic
		_ref_rng.seed = seed_value + 2
		_consider_rng.seed = seed_value + 3
		_command_rng.seed = seed_value + 4
		_anticipate_rng.seed = seed_value + 5
		_memory_rng.seed = seed_value + 6
		_needs_rng.seed = seed_value + 7
		_want_rng.seed = seed_value + 8
		_feel_rng.seed = seed_value + 9
		_compose_rng.seed = seed_value + 10
		_ways_rng.seed = seed_value + 11
		_tries_rng.seed = seed_value + 12
	else:
		_rng.randomize()
		_mood_rng.randomize()
		_ref_rng.randomize()
		_consider_rng.randomize()
		_command_rng.randomize()
		_anticipate_rng.randomize()
		_memory_rng.randomize()
		_needs_rng.randomize()
		_want_rng.randomize()
		_feel_rng.randomize()
		_compose_rng.randomize()
		_ways_rng.randomize()
		_tries_rng.randomize()
	# A loaded self carries the companion across sessions; otherwise start fresh.
	_self = existing_self if existing_self != null else CompanionSelf.make_default(cfg)
	_actions = CompanionActions.make_all(cfg, _rng)
	for action in _actions:
		if action is CompanionActions.WanderAction:
			_roaming = action
	_arbiter = CompanionArbiter.new()
	_intent = IntentGuess.new(cfg.get("anticipate", {}).get("guess", {}))
	_gaze = CompanionGaze.new(cfg.get("alive", {}).get("gaze", {}))
	_social_band = int(cfg.get("arbiter", {}).get("bands", {}).get("social", 2))


func behavior() -> String:
	return _behavior


## How long it means to stay about where it is before it potters off by itself (seconds). Read-only, for its pose: one
## that's staying sits down. You setting off, an order or something it notices can change it, of course.
func staying_for() -> float:
	if _self.tries.running():
		return 60.0 if _self.tries.sits() else 0.0   # L-14: plonked down in your path, or up to something
	return _roaming.staying_for(_cfg) if _roaming != null else 0.0


## Whether it is just pottering about with you: nothing it was asked, wants, is in the middle of or is lying down for.
func at_leisure() -> bool:
	return _behavior in ["follow", "wander", "idle"] and not _self.wants.active() and not _self.composer.active() \
		and not _self.ways.running() and not _self.tries.running()


## The companion's persistent identity, for the presentation layer to save.
func get_self() -> CompanionSelf:
	return _self


## A player ORDER for the next decision — the implementation of the reserved `command`-band
## seam. The presentation calls this (e.g. from a Call or Pet button); it's latched and folded
## into the next frame's perception, where a command-band action may catch it. Whether the
## companion actually obeys is up to that action and the bond — issuing a command never forces
## the outcome, it just offers one (see ComeAction / PetAction).
func issue_command(command: String, point = null, meta: Dictionary = {}) -> void:
	_self.style.together(command)   # L-13: how much you have to do with it is part of how you play
	_pending_command = command
	_pending_command_point = point
	_pending_command_meta = meta


## Somebody to play with (food's good company): the next decision may frisk round `centre`, turning `turn` (1 or -1). It is
## only an offer on its own time: an order, a want or a try comes first.
func play_with(centre: Vector2, turn: float) -> void:
	_play = [centre, turn]


## The command offered but not yet taken up ("" when none): lets a director that re-issues its own order
## every frame (a lead, a hold) see a whistle or a pet the player has just made, rather than overwrite it.
func pending_command() -> String:
	return _pending_command


## You have just come into a world (L-2): its habits fade a little, and "arrive" is what came before
## whatever you do next.
func arrive(world_id: String) -> void:
	# M-2: how long you stayed in the world you have just left.
	_end_stay(false)
	if _habit_world != "" and _visit_t >= float(_cfg.get("expect", {}).get("min_visit", 30.0)):
		_self.expects.note("visit:" + _habit_world, _visit_t)
	_visit_t = 0.0
	_pause_t = 0.0
	_habit_world = world_id
	_habit_from = "arrive"
	_self.habits.arrive(world_id)
	_intent.reset()
	_spots_stale = true
	if bool(_cfg.get("memory", {}).get("enabled", false)):
		_self.memory.arrive(world_id)   # L-7: one more visit; this world's memories fade a little
	_mem_greeted = {}
	_mem_favourite = {}
	_mem_sour = {}
	_mem_meet = {}
	if bool(_cfg.get("alive", {}).get("enabled", false)):
		_self.needs.arrive(_self.memory.newness())   # a new place wakes it up and makes it curious
	_gaze.reset()
	_has_last_pos = false
	_self.wants.arrive()
	_apart_t = 0.0
	_busy_t = 0.0
	_self.you.arrive()   # M-3: what you noticed is per visit
	_self.style.arrive()
	_self.composer.arrive()
	_self.ways.arrive()
	_self.ways.note("travel", 3.0)
	_self.tries.arrive()
	_compose_accum = 1.0
	_like_key = ""
	# M-1: somewhere new is stirring; new ground more so.
	_self.feelings.feel("arrive", { "scale": lerpf(0.5, 1.0, _self.memory.newness()), "cause": "arriving" })


## Something was felt at a spot (L-7), told by a director: "catch" (a fish landed). `pos` defaults to
## where the companion is.
func note_moment(kind: String, pos: Variant = null) -> void:
	if bool(_cfg.get("memory", {}).get("enabled", false)):
		_self.memory.mark(kind, pos)
	_self.feelings.feel("moment_" + kind, { "cause": kind, "pos": pos })   # M-1: felt, if the table knows it
	_self.ways.tell(kind)   # L-12


## What stands about in this world (L-12), for the habits that are about something. `find`: it may not have any habits
## yet (a new companion, or one from before there were any), so give it those it was born with.
func set_things(things: WayThings) -> void:
	_self.ways.find(_self.birth)
	_self.ways.set_things(things)


## Where it could hide in this world (L-14), for the tricks that need somewhere.
func set_hiding_places(places: HidingPlaces) -> void:
	_self.tries.find(_self.birth)
	_self.tries.places = places


## You have sat down and it is beside you: it lies down now, its own way (L-12: at its own spot, turning round first),
## not just where it happens to stand. Ask each frame: true until it lies there; false at once when it has no way of its
## own about it.
func lie_down_by_you() -> bool:
	if not _self.met or not _self.ways.enabled() or _self.ways.is_lying():
		_lie_ask = 0.0
		return false
	_lie_ask = 0.3
	return true


## You blocked a player: their companion is forgotten.
func forget_pair(id: String) -> void:
	_self.memory.forget_pair(id)
	_mem_greeted.erase(id)


## The player did something the companion learns from (L-2). `key` is a habit key: a PLACE you went
## to ("examine:<id>", "sit:<id>", "fish:<cell>", "leave:<id>") or a CONTEXT ("rod"). A place is
## counted, with what came before it; either becomes the "before" of the next. `pos` is only for
## places the world doesn't list (a fishing spot).
func note_player_event(key: String, pos: Variant = null) -> void:
	if key == "":
		return
	# M-2: a stay begins (even at the place you were last at, which habit itself doesn't count twice).
	if not PlayerHabits.CONTEXTS.has(PlayerHabits.kind_of(key)):
		_begin_stay(key, pos)
		_tell_ways(key, pos)
	if key == _habit_from:
		return
	if not PlayerHabits.CONTEXTS.has(PlayerHabits.kind_of(key)):
		_expect_place(key)   # M-2: was this where it thought you'd go?
		_self.habits.note(_habit_world, _habit_from, key, pos)
		_spots_stale = true
		# M-3: it has had your attention, and it is the kind of thing you go to.
		_self.you.attended(key)
		var tags: Array = ["water"] if PlayerHabits.kind_of(key) == "fish" else []
		for p in _you_places:
			if String(p["id"]) == key:
				tags = p.get("tags", [])
				break
		_self.you.liked(tags, float(_cfg.get("you", {}).get("tastes", {}).get("went", 1.0)))
	_habit_from = key
	_intent.reset()


## A snapshot of the last frame's decision for diagnostics: the winning behavior,
## the spatial facts that drove it, and every drive's score this frame. Read-only;
## the brain never reads this back, so it can't affect behavior. Put together only when someone asks: hardly anyone is
## ever looking, and it's a good part of a frame's work.
func debug_state() -> Dictionary:
	if _last_frame.is_empty():
		return {}
	var perception: Dictionary = _last_frame["perception"]
	var alive := bool(_last_frame["alive"])
	return {
		"behavior": _behavior,
		"dist_to_player": perception["dist_to_player"],
		"follow_near": perception["follow_near"],
		"scores": _last_frame["scores"],
		"winner": _last_frame["winner"],
		"has_attended": perception["has_attended"],
		"attention_strength": perception["attention_strength"],
		"current_area": perception["current_area"],
		"player_goal": perception["player_goal"],
		"habit_from": _habit_from,
		"needs": _self.needs.snapshot() if alive else {},
		"gaze": _last_frame["gaze"],
		"wants": _self.wants.snapshot() if alive else {},
		"feelings": _self.feelings.snapshot() if _self.feelings.enabled() else {},
		"you": _self.you.snapshot() if _self.you.enabled() else {},
		"expects": _expect_snapshot() if _self.expects.enabled() else {},
		"compose": _self.composer.snapshot() if _self.composer.enabled() else {},
		"ways": _self.ways.snapshot() if not _way_facts.is_empty() else {},
		"tries": _self.tries.snapshot() if _self.tries.enabled() else {},
		"memory": {
			"favourite": perception["memory_favourite"],
			"sour": perception["memory_sour"],
			"meet": perception["memory_meet"],
			"newness": perception["world_newness"],
			"places": _self.memory.places().size(),
			"pairs": _self.memory.pair_count(),
		},
	}


## Decide what the companion wants this frame.
func update(context: Dictionary) -> Dictionary:
	var delta: float = context["delta"]
	var perception := CompanionPerception.perceive(context, _self, _cfg)

	# SOCIAL REFERENCING: read what the player seems focused on and pre-roll the glance /
	# approach dice on the dedicated stream, merging both into perception. Actions consume
	# these rolls instead of drawing from the action RNG, so the decision stream is intact.
	var attention := _attention.update(context, _cfg, delta)
	perception["has_attended"] = attention["has_attended"]
	perception["attended_object"] = attention["attended_object"]
	perception["attention_strength"] = attention["attention_strength"]
	perception["noticed_strength"] = attention["noticed_strength"]
	perception["glance_roll"] = _ref_rng.randf()
	perception["cue_roll"] = _ref_rng.randf()
	perception["investigate_roll"] = _consider_rng.randf()

	# PLAYER COMMAND: hand this frame's pending order (if any) to the command-band actions,
	# along with their pre-rolled bond-gated dice on the dedicated stream, then clear the latch
	# so the order is a single edge (caught this frame or not at all). Both dice are rolled every
	# frame so the stream advances uniformly whether or not a command is pending — the command
	# action consumes the current value when it latches.
	perception["command"] = _pending_command
	perception["command_point"] = _pending_command_point
	perception["command_meta"] = _pending_command_meta
	perception["play"] = _play
	_play = null
	perception["command_roll"] = _command_rng.randf()
	perception["pet_roll"] = _command_rng.randf()
	_pending_command = ""
	_pending_command_point = null
	_pending_command_meta = {}

	# ANTICIPATION (L-2/L-3): a few times a second, guess where the player is heading from their
	# habits and their path. The guess is a plain fact in perception; AnticipateAction decides what
	# (if anything) to do about it, on its own pre-rolled dice.
	var ant: Dictionary = _cfg.get("anticipate", {})
	if bool(ant.get("enabled", false)) and context.has("places"):
		_guess_accum += delta
		if _guess_accum >= float(ant.get("interval", 0.2)):
			if _spots_stale:
				_spots = _self.habits.spots(_habit_world)
				_spots_stale = false
			var places: Array = context["places"]
			if not _spots.is_empty():
				places = places + _spots
			var habit := _self.habits.habit(_habit_world, _habit_from, places, perception["player_pos"])
			_intent.update(_guess_accum, perception["player_pos"], perception["player_velocity"], places, habit)
			_guess_accum = 0.0
		perception["player_goal"] = _intent.goal()
	else:
		perception["player_goal"] = {}
	perception["anticipate_roll"] = _anticipate_rng.randf()

	_update_expectations(perception, context, delta)
	_update_compose(perception, context, delta)

	# A MODEL OF YOU (M-3): how you seem from how you are moving, and a few times a second which of
	# the places near you have had your attention and which you walked past.
	var you := _self.you
	var you_on := you.enabled()
	if you_on:
		var taps := 0
		for e in context["events"]:
			if e["type"] == "interaction":
				taps += 1
		var pv: Vector2 = perception["player_velocity"]
		you.update(delta, { "speed": pv.length(), "velocity": pv, "busy": bool(context.get("player_busy", false)), "taps": taps })
		_you_accum += delta
		if _you_accum >= float(_cfg["you"].get("interval", 0.2)):
			_you_places = context.get("places", [])
			var linger := float(_cfg["you"].get("tastes", {}).get("lingered", 0.4))
			for p in you.observe(_you_accum, perception["player_pos"], pv.length(), _you_places):
				you.liked(p.get("tags", []), linger)
			_you_accum = 0.0

	# HOW YOU PLAY, over the long run (L-13): what its own animal leans toward.
	for e in context["events"]:
		if e["type"] == "interaction":
			_self.style.looked(String(e.get("id", "")))
	_style_accum += delta
	if _style_accum >= 0.5:
		_self.style.count(_style_accum, {
			"pos": perception["player_pos"],
			"speed": (perception["player_velocity"] as Vector2).length(),
			"busy": bool(context.get("player_busy", false)),
			"company": not (context.get("others", []) as Array).is_empty(),
		})
		_style_accum = 0.0

	# BEING ALIVE (A-1): its needs build and are spent, and bend how near it keeps (the rest of
	# their pull is read by the actions, and by the pace below).
	var al: Dictionary = _cfg.get("alive", {})
	var alive := bool(al.get("enabled", false))
	if alive:
		var cp: Vector2 = perception["companion_pos"]
		var own_speed := cp.distance_to(_last_pos) / maxf(delta, 0.0001) if _has_last_pos else 0.0
		_last_pos = cp
		_has_last_pos = true
		_self.needs.update(delta, {
			"speed": own_speed,
			"walk_speed": float(_cfg["walk_speed"]),
			"dist": perception["dist_to_player"],
			"behavior": _behavior,
			"resting": _RESTING.has(_behavior),
			"bond": _self.bond,
			"newness": _self.memory.newness(),
			"valence": _self.mood_valence,
			"energy_trait": _self.trait_value("energy", 0.5),
			# M-3: you poking about makes it curious; you dithering makes it playful.
			"curiosity_gain": you.manner("curiosity"),
			"play_gain": you.manner("play"),
		})
		# M-1: and how it feels: unsure of things it keeps nearer, sure of them a little looser.
		var fs := _self.needs.follow_scale() * _self.feelings.carry("follow")
		# M-3: a companion that steadies rather than matches you keeps nearer when you hurry or dither.
		if you_on:
			fs *= lerpf(1.0, you.manner("press"), 1.0 - _match())
		if fs != 1.0:
			perception["follow_near"] = float(perception["follow_near"]) * fs
			perception["follow_point"] = CompanionPerception._follow_point(cp, perception["player_pos"],
				perception["player_velocity"], perception["follow_near"], float(context.get("follow_side", 0.0)))
		# A-2: a few times a second, take in what is around for its eyes to wander to.
		_gaze_accum += delta
		if _gaze_accum >= float(al.get("gaze_interval", 0.3)):
			_gaze.observe(_gaze_accum, _gaze_things(context, cp, float(al.get("gaze", {}).get("radius", 260.0))))
			_gaze_accum = 0.0
	perception["needs_roll"] = _needs_rng.randf()
	# L-6: what a want needs to see: the places about, which world, and whether you're busy.
	perception["places"] = context.get("places", [])
	perception["world_id"] = _habit_world
	perception["player_busy"] = bool(context.get("player_busy", false))
	perception["want_roll"] = _want_rng.randf()
	perception["want_roll_b"] = _want_rng.randf()
	var gaze_roll := _needs_rng.randf()
	var gaze_roll_b := _needs_rng.randf()

	# MEMORY (L-7): lay down what is being felt here, and a few times a second recall what matters
	# right now: its favourite place in this world, a sour spot it is standing near, and another
	# pair's companion it hasn't yet reacted to this visit. RecallAction decides what to do.
	var mc: Dictionary = _cfg.get("memory", {})
	if bool(mc.get("enabled", false)):
		var mem := _self.memory
		var c_pos: Vector2 = perception["companion_pos"]
		mem.update(delta, {
			"companion_pos": c_pos,
			"player_speed": (perception["player_velocity"] as Vector2).length(),
			"dist": perception["dist_to_player"],
			"own": _OWN_BEHAVIOURS.has(_behavior),
		})
		_memory_accum += delta
		if _memory_accum >= float(mc.get("interval", 0.25)):
			_mem_favourite = mem.favourite()
			_mem_sour = mem.sour_near(c_pos, float(mc.get("sour_radius", 70.0)))
			_mem_meet = {}
			var reach := float(mc.get("meet_distance", 150.0))
			var best_d := reach * reach
			for o in context.get("others", []):
				var o_pos: Vector2 = o["pos"]
				var d := minf(o_pos.distance_squared_to(c_pos), o_pos.distance_squared_to(perception["player_pos"]))
				if d > reach * reach:
					continue
				var oid := String(o["id"])
				if d <= best_d and not _mem_greeted.has(oid):
					best_d = d
					_mem_meet = { "id": oid, "pos": o_pos, "familiarity": mem.familiarity(oid) }
				mem.near_pair(oid, _memory_accum)
			_memory_accum = 0.0
		perception["memory_favourite"] = _mem_favourite
		perception["memory_sour"] = _mem_sour
		perception["memory_meet"] = _mem_meet
		perception["world_newness"] = mem.newness()
	else:
		perception["memory_favourite"] = {}
		perception["memory_sour"] = {}
		perception["memory_meet"] = {}
		perception["world_newness"] = 0.0
	perception["memory_greeted"] = _mem_greeted
	perception["others"] = context.get("others", [])
	perception["memory_roll"] = _memory_rng.randf()

	# REMEMBER: fold this frame into the persistent self, advance the fast mood (reads the
	# discovery novelty observe just recorded), then let traits drift slowly toward how the
	# player actually plays.
	_self.observe(perception, _cfg, delta)
	_self.update_mood(perception, _cfg, delta, _mood_rng)
	_self.apply_drift(_cfg, delta)
	var feel_reactions := _update_feelings(perception, context, delta)
	_update_ways(perception, context, delta)
	_update_tries(perception, context, delta)
	_lie_ask -= delta
	perception["lie_down"] = _lie_ask > 0.0
	var you_roll := _feel_rng.randf()
	var you_roll_b := _feel_rng.randf()

	# DECIDE: tick every action first (so always-running timers like cooldowns advance
	# even when the action doesn't win), then let the arbiter score them and pick a
	# winner — bands, tie-breaks, anti-jitter and interruption all live in there.
	for action in _actions:
		action.tick(delta)
	var decision: Dictionary = _arbiter.decide(_actions, perception, _self, _cfg, _rng)
	var winner = decision["winner"]

	# ACT: only the winner produces the intent.
	var proposal: Dictionary = winner.act(perception, _self, _cfg, _rng, delta)
	_behavior = proposal["behavior"]
	# Affective cues ride alongside the winner's reactions: a bond milestone crossed this
	# frame (set during observe) becomes a one-off "love" beat. Duplicate first so we never
	# mutate the action's own reactions array.
	var reactions: Array = (proposal["reactions"] as Array).duplicate()
	if _self.bond_event == "milestone":
		reactions.append("love")
	reactions.append_array(feel_reactions)
	if not _expect_cues.is_empty():
		reactions.append_array(_expect_cues)   # M-2: a double-take
		_expect_cues = []
	# BEING ALIVE: tiredness shows in its pace (never under an order), and while it is only
	# following, pottering or lying about its eyes go where its own attention takes them.
	var out_speed := float(proposal["desired_speed"])
	var out_look: Vector2 = proposal["look_at"]
	if bool(context.get("lying", false)) and _self.ways.lies_facing() == "away" and float(perception["dist_to_player"]) > 1.0:
		out_look = perception["companion_pos"] + (perception["companion_pos"] - perception["player_pos"]).normalized() * 120.0   # L-12
	var gaze_on := ""
	if alive:
		if int(winner.band) <= _social_band and out_speed > 0.0:
			var running := out_speed > float(_cfg["walk_speed"]) * 1.3
			out_speed *= _self.needs.speed_scale(running)
			if not running:
				out_speed *= _self.feelings.carry("pace")   # M-1: glad it steps out, low it trails a little
				out_speed *= you.manner("pace")              # M-3: gentle when you amble
		if _OWN_BEHAVIOURS.has(_behavior):
			var keen := _self.needs.curiosity * lerpf(0.5, 1.0, _self.needs.energy)
			var g: Variant = _gaze.tick(delta, perception["companion_pos"], keen, gaze_roll, gaze_roll_b)
			if g is Vector2:
				out_look = g
				gaze_on = _gaze.target()
				if gaze_on.find(":") != 1:   # a place, not a person (p:), companion (c:) or creature (a:)
					you.it_saw(gaze_on)   # M-3: what IT has noticed, kept apart from what you have
				if _gaze.startled():
					reactions.append("perk")
			# M-1: with nothing else to look at, its eyes come to you now and then: more when it
			# is unsure of things or glad of you. And when a feeling begins, it looks at the cause.
			var fl := _self.feelings
			if fl.fresh:
				fl.seen()
				if fl.where is Vector2:
					_feel_look = float(_cfg.get("feelings", {}).get("look_time", 1.1))
					_feel_look_at = fl.where
			if _feel_look > 0.0:
				_feel_look -= delta
				out_look = _feel_look_at
				gaze_on = "its feeling"
			elif not (g is Vector2) and fl.enabled():
				if _you_hold > 0.0:
					_you_hold -= delta
					out_look = perception["player_pos"]
					gaze_on = "you"
				else:
					_you_gap -= delta
					if _you_gap <= 0.0:
						_you_gap = lerpf(2.5, 6.0, you_roll_b)
						if you_roll < fl.carry("look_you"):
							_you_hold = lerpf(0.8, 2.0, you_roll_b)
	_self.feelings.seen()
	# L-12: how it walks with you is its own. (After the rest: a place at your side has to be kept exactly.)
	var move_target: Vector2 = proposal["move_target"]
	var exact := false
	if not _way_facts.is_empty():
		if _behavior == "follow":
			var w := _self.ways.walk(delta, _way_facts)
			exact = w.has("move_target")
			move_target = w.get("move_target", move_target)
			out_speed = float(w.get("desired_speed", out_speed))
			out_look = w.get("look_at", out_look)
			reactions.append_array(w.get("reactions", []))
		if _self.ways.just_ended() and _roaming != null:
			_roaming.put_off(float(_cfg["ways"].get("stay_after", 6.0)))
	# L-14: you joined in, and it's delighted. (Out of sight behind a tree, nothing may give it away.)
	if _self.tries.take_joy():
		reactions.append_array(["hop", "delight"])
		_self.feelings.feel("played", { "expected": _self.tries.guess(_self.tries.last_one()), "cause": "you played along", "pos": perception["player_pos"] })
		if bool(mc.get("enabled", false)):
			_self.memory.mark("played", perception["player_pos"])
	if _self.tries.hidden():
		reactions.clear()
	if you_on:
		_learn_liking(winner, perception, delta)
	_last_frame = { "perception": perception, "scores": decision["scores"], "winner": winner.id, "gaze": gaze_on, "alive": alive }
	return {
		"move_target": move_target,
		"exact": exact,   # a place kept beside you: walked just as it says, not roughened on the way (GaitRough)
		"desired_speed": out_speed,
		"look_at": out_look,
		"behavior": _behavior,
		"reactions": reactions,
		"feeling": {
			"valence": _self.mood_valence,
			"arousal": _self.mood_arousal,
			"security": _self.feelings.security,
			"lift": _self.feelings.shown(),
			"bond": _self.bond,
		},
	}


# M-1: one frame of the emotional core. The continuous part (CompanionFeelings.update), and the
# moments the brain itself can see: you coming back after being apart, and you getting up after a
# long sit or a long fish. Returns the cues those moments show with.
func _update_feelings(perception: Dictionary, context: Dictionary, delta: float) -> Array:
	var fl := _self.feelings
	var out: Array = []
	if not fl.enabled():
		return out
	var fc: Dictionary = _cfg.get("feelings", {})
	var dist := float(perception["dist_to_player"])
	var speed := (perception["player_velocity"] as Vector2).length()
	var near := dist <= float(fc.get("near_distance", 150.0))
	fl.update(delta, {
		"closeness": _self.needs.closeness,
		"energy": _self.needs.energy,
		"curiosity": _self.needs.curiosity,
		"near": near,
		"bond": _self.bond,
		"player_still": speed < float(fc.get("still_speed", 12.0)),
		"newness": _self.memory.newness(),
		"guard": float(context.get("place_guard", 0.0)),
		"you_stir": _self.you.stir() * _match(),
	}, _feel_rng)
	if not _self.met:
		return out

	# REUNION: it was apart from you a while (or you were away from the game) and here you are.
	var away := fl.take_reunion()
	var back := 0.0
	if away >= float(fc.get("away_min", 600.0)):
		back = clampf(away / maxf(float(fc.get("away_full", 28800.0)), 1.0), 0.35, 1.0)
	if dist >= float(fc.get("apart_distance", 360.0)):
		_apart_t += delta
	elif near:
		if _apart_t >= float(fc.get("apart_min", 10.0)):
			back = maxf(back, clampf(_apart_t / maxf(float(fc.get("apart_full", 60.0)), 1.0), 0.2, 1.0))
		_apart_t = 0.0
	# ATTENTION BACK: you were sat down or fishing a good while, and now you are up.
	var busy := bool(context.get("player_busy", false))
	if busy:
		_busy_t += delta
	else:
		if _busy_t >= float(fc.get("busy_min", 40.0)):
			var s := clampf(_busy_t / maxf(float(fc.get("busy_full", 240.0)), 1.0), 0.25, 1.0) * lerpf(0.4, 1.0, _self.bond)
			var r := fl.feel("up_again", { "scale": s, "cause": "you're up", "pos": perception["player_pos"] })
			if float(r["strength"]) >= float(fc.get("show_at", 0.3)):
				out.append("hop")
		_busy_t = 0.0
	if back > 0.0:
		_self.ways.note("reunion", 4.0)
		_self.ways.tell("reunion")   # L-12
		# The longer apart the less it was expecting you just then; the deeper the bond the more it wanted you.
		var s2 := back * lerpf(0.35, 1.0, _self.bond)
		var r2 := fl.feel("reunion", { "scale": s2, "expected": lerpf(0.7, 0.15, back), "cause": "you're back", "pos": perception["player_pos"] })
		if float(r2["strength"]) >= float(fc.get("show_at", 0.3)):
			out.append("hop")
		if float(r2["strength"]) >= float(fc.get("show_big", 0.6)):
			out.append("delight")
	return out


# ---- L-12: ways of its own ----------------------------------------------------------------------

# One frame for its habits: what you're doing, and everything they go by, gathered into perception for WayAction,
# RestAction and ComeAction. Nothing at all for a companion that has none.
func _update_ways(perception: Dictionary, context: Dictionary, delta: float) -> void:
	var roll := _ways_rng.randf()
	var roll_b := _ways_rng.randf()
	var ways := _self.ways
	_way_facts = {}
	if ways.enabled() and _self.met:
		if _way_paces.is_empty():
			_way_paces = _paces("ways")
		_way_facts = {
			"companion_pos": perception["companion_pos"],
			"player_pos": perception["player_pos"],
			"player_velocity": perception["player_velocity"],
			"dist": perception["dist_to_player"],
			"paces": _way_paces,
			"top_speed": float(_way_paces["dash"]),
			"side": float(context.get("follow_side", 0.0)),
			"creatures": context.get("creatures", []),
			# Only from its own idle life: never over a want, a chain of its own, a rest or anything it was asked.
			"free": (_behavior == "follow" or _behavior == "wander" or _behavior == "idle") and not bool(context.get("held", false)) \
				and not _self.wants.active() and not _self.composer.active(),
			"hurried": _self.you.enabled() and _self.you.manner("ask") < 0.5,
			"listening": bool(context.get("listening", false)),
			"roll": roll,
			"roll_b": roll_b,
		}
		if ways.waiting() == "arrive":
			var door: Variant = _door_near(perception["player_pos"])
			if door is Vector2:
				_way_facts["door"] = door
		ways.watch(delta, _way_facts, float(_cfg.get("bond", {}).get("time_scale", 1.0)))
		_grow_t -= delta
		if _grow_t <= 0.0 and bool(_way_facts["free"]):
			_grow_t = 10.0
			ways.grow(roll_b)
	perception["way_facts"] = _way_facts


# Its paces by name, in px/s, with what a block of the config says of them.
func _paces(block: String) -> Dictionary:
	var out := { "creep": 26.0, "walk": float(_cfg["walk_speed"]), "trot": 96.0, "run": float(_cfg["run_speed"]), "dash": 175.0 }
	out.merge(_cfg.get(block, {}).get("paces", {}), true)
	return out


# The way out nearest to you, if it's close by: where you have just come in.
func _door_near(at: Vector2) -> Variant:
	var best: Variant = null
	var best_d := 300.0
	for p in _you_places:
		if String(p.get("kind", "")) == "leave" and at.distance_to(p["pos"]) < best_d:
			best_d = at.distance_to(p["pos"])
			best = p["pos"]
	return best


# What you have just done, for the habits about it; and counted, for the ones it may yet pick up.
func _tell_ways(key: String, pos: Variant) -> void:
	var ways := _self.ways
	match PlayerHabits.kind_of(key):
		"examine":
			var at: Variant = pos
			for p in _you_places:
				if at == null and String(p["id"]) == key:
					at = p["pos"]
			ways.tell("examine", at)
			ways.note("examine")
			var kind := ways.things.kind_of_id(key.trim_prefix("examine:")) if ways.things != null else ""
			if kind != "":
				ways.note("kind:" + kind, 2.0)
		"sit":
			ways.tell("sit")
			ways.note("sit", 4.0)
		"fish":
			ways.tell("cast")
			ways.note("fish")


# ---- L-14: it tries things on you ---------------------------------------------------------------

# One frame for its tricks: what you're doing (and so what you make of the one it's playing), and everything it goes by
# in choosing one, gathered into perception for TryAction. `playing`: it's in the middle of one, or was a moment ago.
func _update_tries(perception: Dictionary, context: Dictionary, delta: float) -> void:
	var roll := _tries_rng.randf()
	var roll_b := _tries_rng.randf()
	var t := _self.tries
	perception["try_facts"] = {}
	perception["playing"] = false
	if not t.enabled() or not _self.met:
		return
	if _try_paces.is_empty():
		_try_paces = _paces("tries")
	var f := {
		"companion_pos": perception["companion_pos"],
		"player_pos": perception["player_pos"],
		"player_velocity": perception["player_velocity"],
		"dist": perception["dist_to_player"],
		"paces": _try_paces,
		"bond": _self.bond,
		"play": _self.needs.play,
		"energy": _self.needs.energy,
		"free": (_behavior == "follow" or _behavior == "wander" or _behavior == "idle") and not bool(context.get("held", false)) \
			and not bool(context.get("no_tricks", false)) and not _self.wants.active() and not _self.composer.active() and not _self.ways.running(),
		"hurried": _self.you.enabled() and _self.you.manner("ask") < 0.5,
		"busy": bool(context.get("player_busy", false)),
		"listening": bool(context.get("listening", false)),
		"seen": bool(context.get("in_sight", true)),
		"side": float(context.get("follow_side", 0.0)),
		"wearing": String(context.get("wearing", "")),
		"shapes": context.get("shapes", []),
		"creatures": context.get("creatures", []),
		"taps": (context["events"] as Array).size(),
		"roll": roll,
		"roll_b": roll_b,
	}
	t.watch(delta, f)
	perception["try_facts"] = f
	perception["playing"] = t.playing()


# ---- M-4: composed behaviour --------------------------------------------------------------------

# Once a second, what is about for it to do something with: you, the nearest few things, a creature
# and a place it has warm feelings about. Plain dictionaries for the composer; what it does with
# them is ComposeAction's business.
func _update_compose(perception: Dictionary, context: Dictionary, delta: float) -> void:
	perception["compose_roll"] = _compose_rng.randf()
	perception["compose_roll_b"] = _compose_rng.randf()
	var c := _self.composer
	if not c.enabled():
		return
	var cc: Dictionary = _cfg.get("compose", {})
	var pp: Vector2 = perception["player_pos"]
	if c.active():
		# A creature moves: say where its target is now.
		var where := { }
		for cr in context.get("creatures", []):
			where["a:" + String(cr["id"])] = cr["pos"]
		perception["compose_where"] = where
	_compose_accum += delta
	if _compose_accum >= float(cc.get("look_every", 1.0)) and not c.active():
		_compose_accum = 0.0
		var reach := float(cc.get("reach", 240.0))
		var by := float(cc.get("with_you", 110.0))
		var out: Array = [{ "id": "you", "kind": "you", "pos": pp, "appeal": 1.0, "new": 1.0, "by_you": true }]
		var things: Array = []
		var curiosity := _self.trait_value("curiosity", 0.5)
		var neutral := maxf(float(_cfg.get("appraisal", {}).get("neutral", 0.5)), 0.01)
		for pl in context.get("places", []):
			var kind := String(pl.get("kind", ""))
			if kind != "examine" and kind != "sit":
				continue
			var d := pp.distance_to(pl["pos"])
			if d > reach:
				continue
			var tags: Array = pl.get("tags", [])
			# How much IT likes the thing, leaning a little toward what YOU like.
			var appeal := clampf(CompanionAppraisal.appeal(tags, _cfg, curiosity) / neutral, 0.4, 1.6) * lerpf(1.0, _self.you.taste(tags), 0.5)
			var id := String(pl["id"])
			things.append({ "id": id, "kind": "thing", "pos": pl["pos"], "appeal": appeal, "new": c.freshness(id),
				"by_you": d <= by, "d": d })
		things.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
		out.append_array(things.slice(0, int(cc.get("max_things", 4))))
		var best_d := reach
		var creature: Dictionary = {}
		for cr in context.get("creatures", []):
			var d2 := pp.distance_to(cr["pos"])
			if d2 < best_d:
				best_d = d2
				var cid := "a:" + String(cr["id"])
				creature = { "id": cid, "kind": "creature", "pos": cr["pos"], "appeal": 1.0, "new": c.freshness(cid), "by_you": d2 <= by }
		if not creature.is_empty():
			out.append(creature)
		var warm: Dictionary = {}
		for m in _self.memory.places():
			var at := Vector2(float(m["x"]), float(m["y"]))
			var w := float(m.get("w", 0.0))
			if w >= float(cc.get("warm_min", 0.5)) and pp.distance_to(at) <= reach and (warm.is_empty() or w > float(warm["appeal"])):
				var wid := "warm:%d,%d" % [int(at.x / 40.0), int(at.y / 40.0)]
				warm = { "id": wid, "kind": "place", "pos": at, "appeal": minf(w, 1.5), "new": c.freshness(wid), "by_you": pp.distance_to(at) <= by }
		if not warm.is_empty():
			out.append(warm)
		_compose_targets = out
	perception["compose_targets"] = _compose_targets


# ---- M-2: prediction ----------------------------------------------------------------------------

# You have gone to a place. If habit was sure you'd go somewhere else, that is a surprise.
func _expect_place(key: String) -> void:
	var ex := _self.expects
	if not ex.enabled():
		return
	var ec: Dictionary = _cfg.get("expect", {})
	var h := _self.habits.habit(_habit_world, _habit_from, _you_places, _player_at)
	var best := 0.0
	var best_id := ""
	for id in h:
		if float(h[id]) > best:
			best = float(h[id])
			best_id = String(id)
	if best_id != "" and best_id != key and best >= float(ec.get("habit_sure", 0.5)) and float(h.get(key, 0.0)) < best * 0.5:
		_surprise(best, "you broke a habit")


func _begin_stay(key: String, pos: Variant) -> void:
	var ex := _self.expects
	if not ex.enabled():
		return
	_end_stay(false)
	var kind := PlayerHabits.kind_of(key)
	if kind == "leave":
		return
	_stay_key = key
	_stay_t = 0.0
	_stay_pos = _player_at
	if pos is Vector2:
		_stay_pos = pos
	else:
		for p in _you_places:
			if String(p["id"]) == key:
				_stay_pos = p["pos"]
				break
	_stay_exp = ex.expect_any(["stay:%s:%s" % [_habit_world, key], "stay:kind:" + kind])


# The stay is over: it is counted, and leaving much sooner than usual is a surprise.
func _end_stay(may_surprise: bool) -> void:
	if _stay_key == "":
		return
	var ex := _self.expects
	if _stay_t >= float(_cfg.get("expect", {}).get("min_stay", 2.0)):
		if may_surprise and _stay_t < float(_stay_exp["value"]):
			_surprise(ex.surprise_of(_stay_exp, _stay_t), "you're off already")
		ex.note("stay:%s:%s" % [_habit_world, _stay_key], _stay_t)
		ex.note("stay:kind:" + PlayerHabits.kind_of(_stay_key), _stay_t)
	_stay_key = ""


# Something you did was not what it expected. One cause for several effects: it is felt (M-1), its
# eyes come to you (the feeling's cause is where you are), its ears go up, and it is the more curious.
func _surprise(amount: float, cause: String) -> void:
	var ec: Dictionary = _cfg.get("expect", {})
	if amount < float(ec.get("show_at", 0.35)) or _surprise_cd > 0.0 or not _self.met:
		return
	_surprise_cd = float(ec.get("cooldown", 8.0))
	_surprise_last = "%s (%.2f)" % [cause, amount]
	_self.feelings.feel("surprise", { "scale": 0.5 + 0.5 * amount, "expected": 1.0 - amount, "cause": cause, "pos": _player_at })
	_self.needs.curiosity = minf(1.0, _self.needs.curiosity + float(ec.get("curiosity_gain", 0.25)) * amount)
	_expect_cues.append("perk")


# One frame of expecting: time the stay or the pause, and turn what it expects into two plain facts
# for the actions: how soon to lie down (expect_rest) and whether to ask you along (expect_ask).
func _update_expectations(perception: Dictionary, context: Dictionary, delta: float) -> void:
	perception["expect_rest"] = 1.0
	perception["expect_ask"] = 1.0
	var ex := _self.expects
	if not ex.enabled():
		return
	var ec: Dictionary = _cfg.get("expect", {})
	_player_at = perception["player_pos"]
	_you_places = context.get("places", _you_places)
	_visit_t += delta
	_surprise_cd = maxf(0.0, _surprise_cd - delta)
	var sure := float(ec.get("min_confidence", 0.3))
	var busy := bool(context.get("player_busy", false))
	var moving := (perception["player_velocity"] as Vector2).length() > float(ec.get("still_speed", 12.0))
	var e: Dictionary = {}
	if _stay_key != "":
		if not busy and _player_at.distance_to(_stay_pos) > float(ec.get("stay_leave", 110.0)):
			_end_stay(true)
		else:
			_stay_t += delta
			e = _stay_exp
	if _stay_key == "":
		if moving:
			if _pause_t >= float(ec.get("min_pause", 1.5)):
				ex.note("pause", _pause_t)
			_pause_t = 0.0
		else:
			_pause_t += delta
			e = ex.expect("pause")
	if not e.is_empty() and float(e["confidence"]) >= sure:
		if float(e["value"]) >= float(ec.get("long_stay", 30.0)):
			perception["expect_rest"] = float(ec.get("settle_in", 0.3))
		elif float(e["value"]) <= float(ec.get("short_stay", 8.0)):
			perception["expect_rest"] = float(ec.get("stay_up", 2.0))
	var v := ex.expect("visit:" + _habit_world)
	if float(v["confidence"]) >= sure and _visit_t >= float(v["value"]) * float(ec.get("leaving_from", 0.85)) \
			and _visit_t <= float(v["value"]) * float(ec.get("leaving_until", 1.6)):
		perception["expect_ask"] = 0.0
	_last_perception_ask = float(perception["expect_ask"])


func _expect_snapshot() -> Dictionary:
	var v := _self.expects.expect("visit:" + _habit_world)
	return {
		"stay": _stay_key,
		"stay_t": _stay_t,
		"stay_usual": float(_stay_exp.get("value", 0.0)) if _stay_key != "" else 0.0,
		"stay_sure": float(_stay_exp.get("confidence", 0.0)) if _stay_key != "" else 0.0,
		"visit_t": _visit_t,
		"visit_usual": float(v["value"]),
		"visit_sure": float(v["confidence"]),
		"last": _surprise_last,
		"keys": _self.expects.size(),
	}


# M-3: how far this companion MATCHES how you seem (1) rather than steadying you (0): by temperament,
# an energetic one is carried along by your hurry, a calm one keeps level and keeps close.
func _match() -> float:
	var yc: Dictionary = _cfg.get("you", {})
	return lerpf(float(yc.get("match_low", 0.2)), float(yc.get("match_high", 1.0)), clampf(_self.trait_value("energy", 0.5), 0.0, 1.0))


# M-3: learning which of its own behaviours you answer warmly. While one of them runs, and for a few
# seconds after, a pet is a yes. A Call while it is at it is a mild no (for a roam, only if it had
# gone off some way); a roam it finishes uncalled is a small yes. Wants, leads and going ahead report
# their own endings from the actions.
func _learn_liking(winner, perception: Dictionary, delta: float) -> void:
	if _self.tries.running():
		_like_key = ""   # L-14: what you make of its tricks, it keeps count of itself
		return
	var lc: Dictionary = _cfg.get("you", {}).get("likes", {})
	var command := String(perception.get("command", ""))
	# The order first, against whatever it was doing when the order came.
	if _like_key != "" and command == "pet":
		_self.you.answer(_like_key, float(lc.get("pet_yes", 0.6)))
	elif _like_key != "" and command == "come" and _like_age <= 0.5 and not _like_called \
			and _like_key != "show" and _like_key != "rest" and (_like_key != "roam" or _like_far):
		_like_called = true
		_self.you.answer(_like_key, -float(lc.get("call_no", 0.6)))
	var key: String = winner.liking_key() if int(winner.band) <= _social_band else ""
	if key != "":
		if key != _like_key:
			_like_key = key
			_like_far = false
			_like_called = false
		_like_age = 0.0
		if float(perception["dist_to_player"]) >= float(lc.get("roam_far", 150.0)):
			_like_far = true
	elif _like_key != "":
		if _like_age == 0.0 and _like_key == "roam" and _like_far and not _like_called:
			_self.you.answer("roam", float(lc.get("roam_yes", 0.15)))
		_like_age += delta
		if _like_age > float(lc.get("window", 6.0)):
			_like_key = ""


# What is near enough for its eyes to wander to: other people and their companions, creatures, and
# the places the world lists. Plain { id, kind, pos }.
func _gaze_things(context: Dictionary, at: Vector2, radius: float) -> Array:
	var out: Array = []
	var r2 := radius * radius
	for o in context.get("others", []):
		if (o["pos"] as Vector2).distance_squared_to(at) <= r2:
			out.append({ "id": "c:" + String(o["id"]), "kind": "companion", "pos": o["pos"] })
		var pp: Variant = o.get("ppos")
		if pp is Vector2 and (pp as Vector2).distance_squared_to(at) <= r2:
			out.append({ "id": "p:" + String(o["id"]), "kind": "person", "pos": pp })
	for c in context.get("creatures", []):
		if (c["pos"] as Vector2).distance_squared_to(at) <= r2:
			out.append({ "id": "a:" + String(c["id"]), "kind": "creature", "pos": c["pos"] })
	for pl in context.get("places", []):
		if (pl["pos"] as Vector2).distance_squared_to(at) <= r2:
			out.append({ "id": String(pl["id"]), "kind": "thing", "pos": pl["pos"] })
	return out
