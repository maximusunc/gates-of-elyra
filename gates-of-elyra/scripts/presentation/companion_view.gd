class_name CompanionView
extends Node2D
## The companion's BODY — the presentation side of the logic/presentation split.
## Each frame it builds a context, asks CompanionBrain what it wants, and then
## brings that intent to life: eases toward the desired point, turns its eyes
## toward whatever it's attending to (the cheap-but-huge "it's looking at me/that"
## effect), bobs and hops, and pops when it notices something.
##
## It never decides behavior itself — that's the brain's job. It only renders the
## brain's intent.

## Emitted when the LOCAL companion shifts daemon form (a new animal), so the world can
## re-broadcast our identity and friends re-render the change. Never fired by a remote puppet.
signal form_changed
## The companion's mood has moved enough for friends to be told (M-1): rarely, the mood is slow.
signal mood_changed
## The LOCAL companion hopped up onto a chair or table, or back down (Lingerlong's tables), so the world can
## re-broadcast our identity and friends see it up there too. Never fired by a remote puppet.
signal perch_changed
## One-shot reaction cues from the brain ("love", "perk", ...), for mechanics that care WHEN the companion
## welcomed something (Dozewood's nap listens for a pet it welcomed).
signal reacted(kind: String)
## It has just become its own animal, or another one that how you play has made it (L-13), where you could see. `line`:
## what to say about it.
signal became_itself(line: String)

@export var config_path := "res://data/companion.json"

const SELF_SAVE_PATH := "user://companion_self.json"
const AUTOSAVE_INTERVAL := 15.0
const POINT_VIS_RATE := 8.0  # per-sec ease of the point's visual intensity toward its on/off target
# How fast a REMOTE puppet eases toward its latest received transform (matches PlayerView): the
# friend's companion lands ~20 Hz and we glide toward it at 60 fps so its motion stays smooth.
const REMOTE_LERP_RATE := 14.0
# A remote update this far away is a jump, not a walk: the puppet is put there at once (as PlayerView).
const REMOTE_SNAP_DIST := 256.0
# How often a remote companion near the screen repaints. Its sheet changes frame at about 10 a second walking
# and 5 resting, so 20 catches every frame without repainting a crowd's companions every frame.
const REMOTE_REDRAW_HZ := 20.0
# Remote puppets never change their tuning, so they share one parsed copy of the config.
static var _remote_cfg_cache: Dictionary = {}

## SPIKE (Horizon): turn the follow spot from straight behind you toward your side by this angle (radians),
## so in the "inside" perspective view your companion walks beside you, in frame. 0 = the usual trailing.
var follow_side := 0.0
var velocity := Vector2.ZERO

var _brain: CompanionBrain
var _cfg: Dictionary
var _player: PlayerView
var _events: Array = []
var _points_of_interest: Array = []
var _poi_meta: Array = []
var _world_id := ""
var _regions: Array = []
var _time := 0.0
var _autosave_accum := 0.0

var _look_dir := Vector2.DOWN
var _back_to: Variant = null   # a world point it keeps facing while it moves away from it (backing up), or null
var _eye_offset := Vector2.ZERO
var _hint_look_pos := Vector2.ZERO  # a world point to briefly glance at (subtle salamander hint)
var _hint_look_t := 0.0             # seconds of glance left; overrides the brain's look while > 0
var _point_pos := Vector2.ZERO      # world point of the detector "tell" — a hidden salamander nearby
var _point_t := 0.0                 # point target, set by the controller: 1 while holding a point, else 0
var _point_left := 0.0              # s until it lets go of a point by itself (0: whoever began it ends it)
var _rest_on := false    # held at rest in place (a nap, Dozewood): the body stops and lies down
# PERCHED (a table and chairs, Lingerlong's lounge; SeatDirector + TablePerch): while resting it hops onto a spot it
# couldn't walk to (a chair, the tabletop, under the table) and is drawn raised by that spot's height. Presentation:
# the brain never knows, and getting up hops it back down to where it hopped from.
const PERCH_HOP := 0.32         # s for the hop up (or down)
var _perch := Vector2.INF       # where it sits while perched (INF: not perched)
var _perch_lift := 0.0          # how high that spot is (px, drawn)
var _perch_from := Vector2.ZERO # where it hopped up from (and hops back down to)
var _perch_t := 1.0             # the hop's progress, 0 -> 1 (1: settled up there, or down again)
var _perch_down := false        # hopping back down
var _perch_shown := 0.0         # the lift drawn right now
var _under_side := 1.0          # which way it lies under a table (_side_on)
# A REMOTE puppet's perch, from its owner's identity: how high it sits (-1: not perched) and the hop toward it.
var _rperch := -1.0
var _rperch_from := 0.0
var _rperch_t := 1.0
var _rest_vis := 0.0     # eased 0..1 of the lying-down pose
var _rest_pose: RestPose = null  # A-3: how it holds itself when it isn't going anywhere (null: switched off)
var _told := ""                  # ...and on a puppet, what its owner says it's doing
var _point_vis := 0.0               # eased 0..1 visual intensity of the point (smooths the pose/"!"; motion-hold uses _point_t)
var _listen_pos := Vector2.ZERO     # world point it is listening toward (Steamhollow's faint bell)
var _listen_t := 0.0                # listen target 0..1, refreshed each frame by the director; decays if it stops
var _listen_vis := 0.0              # eased 0..1 visual intensity of the listening pose
var _bob := 0.0
var _hop_squash := 0.0   # 0..1, decays; squashes the body on a "hop"
var _bow_dip := 0.0      # ...and crouches it on a "bow" (come and play!), where it has no such pose
var _perk := 0.0         # 0..1, decays; pops the body on "perk"
var _sigh := 0.0         # 0..1, decays slowly; the body sinks a little on "sigh" (a want let go)
var _style: ArtStyle
var _sprite_tex: Texture2D = null  # set if the user dropped in their own companion art
# ITS FORM — the companion wears a real animal (cat/fox/rabbit/bird/wolf from data/pals.json): its own
# one, mostly (L-13), with short visits to the others. The LOCAL companion owns
# a CompanionForm that decides WHEN to shift; a remote puppet just renders whatever form its owner
# broadcast (apply_remote_form). _form_tex non-null means "draw as this animal" and takes precedence
# over the procedural rig. _form_sheet caches that species' sheet layout for PalSprite.
var _form: CompanionForm = null
# Form as feeling (L-1): the pure FormFeeling reads the moment (you still, just arrived, apart, the
# place's own mood) and the form answers it. null when the config turns it off (the old clock alone).
var _form_feeling: FormFeeling = null
var _form_avoid: Array = []      # species a feeling may not choose in this world (its secret's shape)
var _form_mood: Dictionary = {}  # the world's form_mood block, kept in case it arrives before the form
# BECOMING ANOTHER ANIMAL (L-13): over many hours, how you play may have made it one (PlayStyle). It waits for a quiet
# moment with you standing near, then comes right up to you, looks up, runs through its shapes and comes to rest as
# what it is.
const BECOME_BESIDE := 42.0     # px: right up to you
const BECOME_LOOK := 0.8        # s from then: it stands still, and looks at you
const BECOME_SHAPES := 2.6      # s: by now it has run through its shapes, slower and slower
const BECOME_DONE := 4.2        # s: and stands there as itself
const BECOME_NEAR := 130.0
## Whether what it does now would be seen: nothing over the world, no cutscene. The world says so each frame.
var in_sight := true
var _own_next := ""             # what it will be, as soon as there's a quiet moment ("" when it's staying as it is)
var _own_ask_t := 0.0
var _own_still_t := 0.0         # seconds you have been standing still beside it
var _becoming := ""
var _become_come_t := 0.0       # s it has been on its way to you
var _becoming_t := 0.0          # s since it got there
var _become_shape_t := 0.0
var _become_i := 0
var _become_line := ""
var _become_done := false       # it has come to rest as what it is, and only stands there a moment more
# Anticipation (L-2/L-3): the PLACES the player might be going to, as plain { id, kind, pos } facts for
# the brain's guess: things to examine (from the points of interest), seats, and the ways out. Rebuilt
# when one of those changes and on a slow timer (seats can be added while you're here), never per frame.
var _places: Array = []
var _place_ids: Dictionary = {}
var _things: WayThings = null    # what stands about in this world, by kind (L-12)
# IT TRIES THINGS ON YOU (L-14): where it could hide here, and seconds for which something in the world needs it as it is.
var _hiding: HidingPlaces = null
var _no_tricks_t := 0.0
var _shapes: Array = []          # the animals it might pretend to be here (not this world's secret's shape)
var _ways_out: Array = []        # [{ id, pos }] this world's doorways
var _places_dirty := true
var _places_accum := 0.0
var _was_sitting := false
# Memory (L-7): other pairs' companions near us, [{ id, pos }], asked of the presence director now and
# then (never per frame); and whether the brain has it settled at its favourite place.
const OTHERS_REFRESH := 0.5
const OTHERS_NEAR := 320.0
var _others_source := Callable()
var _others: Array = []
var _creatures_source := Callable()   # A-2: the world's creatures near a point, for its eyes to wander to
var _creatures: Array = []
var _gait: GaitRough           # A-5: rougher movement (null when off, or on a puppet)
var _others_accum := 0.0
var _settled := false
const PLACES_REFRESH := 2.0
# Only the places NEAR the player (plus any it has a habit about, wherever they are) go to the brain: a
# big world has hundreds of examinables, and the guess runs several times a second. Re-culled when the
# player has walked PLACES_RECULL px from where it was last done, or the list or the habits change.
var _near_places: Array = []
var _near_center := Vector2.INF
var _near_dirty := true
const PLACES_NEAR := 700.0
const PLACES_RECULL := 100.0
var _form_species := ""
var _form_variant := 0
var _form_tex: Texture2D = null
var _form_sheet: Dictionary = {}
var _stride := StrideClock.new()   # keeps its paws in step with the ground (an animal baked from a rig)
# DRAWN LIVE (LiveBody): the local companion's own body, posed and drawn from its 3D model instead of from its sheet,
# where its shape has one. null when that's off, on a friend's puppet, and without a screen.
var _live: LiveBody = null
var _look_to := Vector2.ZERO    # from it to what its eyes are on right now
var _at_you := false            # ...and that's its player
var _asleep := false            # out like a light (Dozewood's nap), not just lying down
var _solids: Array = []
var _bounds := Rect2()
var _body_radius := 6.0
var _margin := 2.0
var _collide := false
# Route-keeper around walls (local companion only). The brain stays geometry-blind: it
# still just names a point it wants to be at, and this is the body knowing how to get
# there — same layer as Solids collision. Null when nav is disabled in companion.json.
var _nav_agent: NavAgent = null
var _nav_grid: NavGrid = null  # the agent's grid, kept for player-anchored goal clamping
var _nav_behavior := ""      # last behavior routed for; a switch (whistle!) replans at once
var _nav_wander_detour := 2.0  # wander's route-length cap (x straight line); 0 = unlimited
var debug_draw_nav := false  # world controller flips this with the debug overlay
# Eased read of the brain's feeling surface, so body language glides instead of twitching.
var _mood_v := 0.0
var _mood_a := 0.0
var _mood_s := 0.0           # M-1: how secure it feels
var _lift := Vector3.ZERO    # M-1: its feelings with its usual self taken out (what shows), eased
# M-1: how the three numbers show in the body (CompanionFeelings.carriage_of), refreshed a few
# times a second from the eased values; the same for a friend's puppet, from the numbers sent.
var _carry: Dictionary = CompanionFeelings.carriage_of(0.0, 0.0, 0.0, {})
var _carry_t := 0.0
var _place_guard := 0.0      # what the place adds to feeling unsure (a dark world)
var _sent_mood := Vector3(9.0, 9.0, 9.0)
var _sent_mood_t := 0.0
const CARRY_REFRESH := 0.15
# Eased RESTING LOOK — the slow mirror of who the companion is becoming (its grown identity)
# and how bonded it is. Computed each frame by CompanionLook from identity+bond and glided
# toward here so it shifts over a play session, never popping. _look_inited snaps these to
# their target on the first frame (and after reset) so a loaded companion shows its current
# self immediately instead of easing in from neutral.
var _look_inited := false
var _look_ear := 0.0     # px subtracted from ear_offset (+ perks, - relaxes)
var _look_bounce := 0.0  # added to the idle bounce gain
var _look_wag := 0.0     # resting tail-wag amplitude floor
var _look_eye := 0.0     # px of upward gaze bias (procedural rig)
var _look_coat := 0.0    # 0..1 emergent coat warming
var _look_scale := 1.0   # body size multiplier over the bond arc
# Active floating emotes: each { kind: String, age: float, life: float }.
var _emotes: Array = []

# Networked PUPPET mode. The LOCAL companion (_is_local, the default) runs its brain, saves, and
# collides. A REMOTE puppet (set via set_remote() before it enters the tree) runs NONE of those:
# it carries no brain at all — it's a body driven purely by transforms over Net, its resting look
# pulled once from the friend's identity packet. This is exactly why the brain never needs a
# remote player's position: each brain only ever sees its own local player.
var _is_local := true
var _target_pos := Vector2.ZERO     # latest position received from the owner (remote only)
var _target_look := Vector2.DOWN    # latest attention/look direction received (remote only)
var _remote_awake := true           # near the screen (PresenceDirector decides); off it, no work at all
var _remote_settled := false        # arrived at the latest update: no easing until the next one
var _remote_redraw_t := 0.0         # time since the last repaint (remote only)


## Mark this companion a REMOTE puppet. MUST be called after instantiate() and before add_child(),
## so the flag is set before _ready runs (no brain is built, no local save is read).
func set_remote() -> void:
	_is_local = false


func is_local() -> bool:
	return _is_local


## The local companion's current attention direction, for the world to fold into its broadcast.
func look_dir() -> Vector2:
	return _look_dir


## The local companion's RESTING LOOK as plain floats (ear/bounce/tail/gaze biases, coat warmth,
## body size), for the world's identity packet — so a friend renders this companion's GROWN self
## without ever seeing its mind. Computed from the same CompanionLook mapping the local rig uses.
## Empty before the brain exists.
func resting_look_payload() -> Dictionary:
	if _brain == null:
		return {}
	var s := _brain.get_self()
	return CompanionLook.resting_look(s.identity, s.bond, _cfg)


## Apply a friend's resting-look floats to this puppet (remote only). The dict is UNTRUSTED input,
## so every value is clamped to a sane range before it touches the rig — a hostile packet can make
## the friend's companion look a little off, never break our render.
func apply_remote_look(look: Dictionary) -> void:
	_look_inited = true  # a puppet never eases this from the brain; we set it outright
	_look_ear = clampf(float(look.get("ear_rest", 0.0)), -40.0, 40.0)
	_look_bounce = clampf(float(look.get("bounce_base", 0.0)), 0.0, 20.0)
	_look_wag = clampf(float(look.get("wag_life", 0.0)), 0.0, 20.0)
	_look_eye = clampf(float(look.get("eye_lift", 0.0)), 0.0, 20.0)
	_look_coat = clampf(float(look.get("coat_warm", 0.0)), 0.0, 1.0)
	_look_scale = clampf(float(look.get("body_scale", 1.0)), 0.25, 4.0)


## The local companion's MOOD as three plain numbers [valence, arousal, security], for the world's
## identity packet (the slow mood alone, its temperament left out), so a friend's view of it
## carries itself the same way. Passing feelings are not sent. Empty when feelings are off.
func mood_payload() -> Array:
	if _brain == null or not _brain.get_self().feelings.enabled():
		return []
	var r := _brain.get_self().feelings.mood
	return [snappedf(r.x, 0.01), snappedf(r.y, 0.01), snappedf(r.z, 0.01)]


## Apply a friend's companion's mood to this puppet (remote only). UNTRUSTED: clamped, and anything
## that isn't three numbers is ignored.
func apply_remote_mood(mood: Variant) -> void:
	if _is_local or not (mood is Array) or (mood as Array).size() != 3:
		return
	for v in mood:
		if not (v is float or v is int):
			return
	_lift = Vector3(clampf(float(mood[0]), -1.0, 1.0), clampf(float(mood[1]), -1.0, 1.0), clampf(float(mood[2]), -1.0, 1.0))
	_carry = CompanionFeelings.carriage_of(_lift.x, _lift.y, _lift.z, _cfg.get("feelings", {}).get("carriage", {}))


## This companion's current DAEMON FORM as plain data, for the world's identity packet, so a friend
## renders our companion as the same animal we see. Empty species = "no form" (procedural fallback).
func companion_form_payload() -> Dictionary:
	return { "species": _form_species, "variant": _form_variant }


## The animal its portrait shows: the one it's wearing. But while it's pretending to be some other animal (L-14), its own:
## the picture in the corner mustn't give the joke away.
func portrait_form() -> Dictionary:
	if _is_local and _form != null and _form.pretending() != "":
		return { "species": own_species(), "variant": coat_of(own_species()) }
	return companion_form_payload()


## Apply a friend's daemon form to this puppet (remote only). UNTRUSTED input — an unknown or
## un-drawable species simply clears the form and falls back to the procedural rig, never crashes.
func apply_remote_form(species: String, variant: int) -> void:
	_set_form(species, variant)


## The player has INSTRUCTED a specific daemon form (from the radial). Switch to it and hold it — the
## hold length scales with bond inside CompanionForm, so a bonded companion "listens" longer. Local
## only; a no-op if the species isn't drawable. On a real switch we re-render and emit form_changed so
## peers re-render us too — the same path a drift shift uses, so the net relay is untouched.
## variant >= 0 pins the exact coat (the first-meeting reveal keeps the very animal you bonded);
## the default -1 rolls one, as every existing caller expects.
func instruct_form(species: String, variant: int = -1) -> void:
	if not _is_local or _form == null or _brain == null:
		return
	_let_becoming_go()
	if variant < 0 and not _form_avoid.has(species):
		_brain.get_self().style.asked(species)   # L-13: asking for the same one again and again counts a little
	if _form.instruct(species, _brain.get_self().bond, variant):
		_set_form(_form.species(), _form.variant())
		_perk = 1.0
		_spawn_emote("delight")
		form_changed.emit()


## Keep the shape it's wearing for at least `seconds` more (see CompanionForm.postpone_drift). Local
## only; a no-op for a remote puppet or when no form is worn.
func postpone_form_drift(seconds: float) -> void:
	if _is_local and _form != null:
		_form.postpone_drift(seconds)
		_no_tricks_t = maxf(_no_tricks_t, minf(seconds, 4.0))   # and it's no time for playing tricks (L-14)


## The animal the companion is WEARING right now — its current daemon form (F-1), whether instructed
## or drifted-into. Drives F-2 affordance resolution: what a tap does depends on this form. "" when no
## form is worn (procedural fallback), in which case a tapped object resolves no verb (a plain visit).
func current_form_species() -> String:
	return _form_species


## The species the local companion can actually wear right now (sheets imported), for the radial to
## offer as instruct options: its own animal first (L-13). Empty in a bare headless run with no pal art.
func available_form_species() -> Array:
	var out: Array = []
	var own := own_species()
	for f in _available_forms():
		if String(f["species"]) == own:
			out.push_front(own)
		else:
			out.append(String(f["species"]))
	return out


## The animal it is, whatever it's wearing just now (L-13). "" for a puppet, or when it has none of its own.
func own_species() -> String:
	return _form.own_species() if _is_local and _form != null else ""


## The one coat this companion has as `species` (0 when it has none in particular).
func coat_of(species: String) -> int:
	return maxi(0, _form.coat_of(species)) if _is_local and _form != null else 0


## Feed a remote puppet the owner's latest transform: where it is, and where it's attending. Stored
## only; _process eases the body toward it so motion stays smooth between the ~20 Hz samples.
func set_remote_state(pos: Vector2, look: Vector2) -> void:
	if look.length() > 0.01:
		_target_look = look.normalized()
	var jump := position.distance_to(pos) > REMOTE_SNAP_DIST
	_target_pos = pos
	_remote_settled = false
	if jump or not _remote_awake:
		_settle_remote()


## What a friend's companion is doing with itself, from their updates (remote only): one of RestPose.CODES. UNTRUSTED:
## anything else is nothing.
func apply_remote_pose(code: Variant) -> void:
	_told = "" if _is_local else RestPose.name_of(code)


## Wake this remote puppet (near the screen: it eases, animates and repaints) or put it to sleep (off screen:
## it is placed at each update and its node stops processing). As PlayerView.set_remote_awake.
func set_remote_awake(on: bool) -> void:
	if _is_local or on == _remote_awake:
		return
	_remote_awake = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if not on:
		_settle_remote()
	else:
		queue_redraw()


## Put a remote puppet exactly where its owner's companion is, standing, looking their way.
func _settle_remote() -> void:
	position = _target_pos
	velocity = Vector2.ZERO
	_look_dir = _target_look
	_remote_settled = true
	if _remote_awake:
		queue_redraw()


## Hand the avatar the world's barriers to collide against (trees, props, water, edge).
## The local companion also rasterizes them into its walkability grid here, so it can
## route AROUND walls (the maze) instead of only sliding along them. Re-calling this
## with changed solids (the Ruin's rising slabs) rebuilds the grid and drops any path
## planned against the old geometry.
func set_solids(solids: Array, bounds: Rect2, body_radius: float, margin: float, ground: Callable = Callable()) -> void:
	_solids = solids
	_bounds = bounds
	_body_radius = body_radius
	_margin = margin
	_collide = true
	if _is_local:
		var nav_cfg: Dictionary = _cfg.get("nav", {})
		if bool(nav_cfg.get("enabled", true)):
			if _nav_agent == null:
				_nav_agent = NavAgent.new(nav_cfg)
			_nav_wander_detour = float(nav_cfg.get("wander_detour_ratio", 2.0))
			_nav_grid = NavGrid.build(solids, bounds, body_radius, margin,
				float(nav_cfg.get("cell_size", 24.0)), ground)
			_nav_agent.set_grid(_nav_grid)
		else:
			_nav_agent = null
			_nav_grid = null


## Called by the world to hand the companion its player to follow.
func setup(player: PlayerView) -> void:
	_player = player


## The bond's growth multiplier: companion.json's bond.time_scale (the real game), or its dev_time_scale in
## developer mode. Written into the loaded config in place, which the brain holds by reference, so it reads
## the new rate from its next frame. A fresh _cfg is loaded per local companion, so nothing else shares it.
func _apply_dev_bond_rate(dev: bool) -> void:
	var bond_cfg: Dictionary = _cfg.get("bond", {})
	if not bond_cfg.has("normal_time_scale"):
		bond_cfg["normal_time_scale"] = float(bond_cfg.get("time_scale", 1.0))
	var normal := float(bond_cfg["normal_time_scale"])
	bond_cfg["time_scale"] = float(bond_cfg.get("dev_time_scale", normal)) if dev else normal


## Patch the companion's tuning for THIS world, on top of the global companion.json defaults — e.g.
## the riverbank quietens wandering and keeps the companion at your side for the hunt, without
## changing how it behaves in the open Vale. A shallow overwrite of top-level keys is enough (the
## wander/follow knobs are all top-level scalars). Safe to call after _ready (the brain reads _cfg
## at decision time, not at construction) and before the first _process. No-op on an empty dict.
func apply_config_overrides(overrides: Dictionary) -> void:
	for key in overrides:
		_cfg[key] = overrides[key]


## A presentation-only "subtle hint": briefly glance toward a world point (a nearby rock that
## hides a salamander) with a soft perk. It does NOT touch the brain — it only overrides where
## the eyes attend for a moment, then fades back to whatever the brain is looking at. The
## decision of *when* to nudge lives in world_controller (it knows where the salamanders are).
## Back up while facing `world_pos` (the Ruin's wedge, dragged in its mouth): it faces the point however it moves,
## and its walk plays in reverse. null to walk normally again. Presentation only; where it goes is unchanged.
func set_backing(world_pos: Variant) -> void:
	_back_to = world_pos if world_pos is Vector2 else null


func glance_toward(world_pos: Vector2) -> void:
	_hint_look_pos = world_pos
	_hint_look_t = 1.2
	_perk = maxf(_perk, 0.6)
	_cue("perk")


## A little hop where it stands (leaping for a bubble). Presentation only.
func hop() -> void:
	_hop_squash = 1.0
	_cue("hop")


## A small burst of delight at something, presentation only: it turns to look, perks right up and
## floats a happy glyph (a world secret just found, say). The brain isn't involved.
func delight_at(world_pos: Vector2) -> void:
	glance_toward(world_pos)
	_perk = 1.0
	_spawn_emote("delight")


## The salamander DETECTOR "tell" — a graded pointing/freeze, set every frame by the controller
## from the hunt's truth + the bond (see world_controller._update_hints). strength 0..1: 0 relaxes
## the pose, 1 is a full lock-on. Like glance_toward this is PRESENTATION ONLY — it never touches
## the brain, so the companion still never *knows* where the salamanders are or paths to them; its
## body just leans toward what it can sense nearby. The closer/more-bonded, the stronger the tell.
## A point holds the body still, so whoever begins one has to end it (strength 0), or say how many `seconds` to hold it for.
## It doesn't point while it's trying something on you (L-14): that would give it away, and a world soon hints again.
func point_at(world_pos: Vector2, strength: float, seconds: float = 0.0) -> void:
	_point_t = 0.0 if _is_trying() else clampf(strength, 0.0, 1.0)
	_point_left = seconds
	if _point_t > 0.0:
		_point_pos = world_pos
		_perk = maxf(_perk, 0.3 + 0.5 * _point_t)  # a graded alertness, stronger the surer it is


## LISTENING: the gaze turns toward a sound only the companion can hear, ears pricked and body stilled,
## held for as long as the director keeps refreshing it (call every frame; strength 0..1 is how clearly it
## hears). Unlike point_at it never stops the body, so it can't strand the companion: it only turns the
## eyes and eases the body language in, and relaxes by itself ~0.25 s after the refresh stops.
## PRESENTATION ONLY, like the detector tell: the brain is never told where the sound is.
func listen_toward(world_pos: Vector2, strength: float) -> void:
	_listen_t = clampf(strength, 0.0, 1.0)
	if _listen_t > 0.0:
		_listen_pos = world_pos
		_perk = maxf(_perk, float(_cfg.get("listen", {}).get("perk", 0.5)) * _listen_t)


## Romp with another companion (or just for joy): a circle round `centre`, if it's free to. See CompanionBrain.play_with.
func play_with(centre: Vector2, turn: float) -> void:
	if _is_local and _brain != null:
		_brain.play_with(centre, turn)
		_perk = 1.0


## In the middle of something you asked of it (a director that would ask more of it waits), or asleep or up on a chair.
func on_an_order() -> bool:
	return pending_command() != "" or behavior() in ["come", "pet", "visit", "lead", "guide", "seek"] or is_resting() or is_perched()


## The order the player has just given that the brain has not taken up yet ("come", "pet", ... or "").
func pending_command() -> String:
	return _brain.pending_command() if _brain != null else ""


## The route from where this body stands to `goal`, as waypoints through the world's walls (the same
## NavGrid it steers by), for a director that wants to LEAD with it (Underroot's root-heart). Each leg is a
## clear straight line. Empty when there is no walkability grid (nav off), the body cannot be placed on it,
## or it cannot get any nearer to the goal. Planned once per ask, so it may search far more than the
## per-frame steering is allowed to (`max_expansions`).
func plan_route(goal: Vector2, max_expansions: int = 40000) -> Array:
	if _nav_grid == null:
		return []
	return _nav_grid.find_path(position, goal, max_expansions)


## The companion's bond (0..max), read-only, for presentation that scales with the relationship
## (the detector tell sharpens as you bond). 0 before the brain exists.
func bond_value() -> float:
	if _brain == null:
		return 0.0
	return _brain.get_self().bond


## Warm the bond by `amount` (bond units, 0..1), for an errand the two of you did together (Thimblewick's
## fetch: each trip through the fence draws you closer). Local only. Not a bond SOURCE the brain's own growth
## knows about (so it fires no milestone), just a nudge; the director tapers it so it cannot be farmed.
func warm_bond(amount: float) -> void:
	if not _is_local or _brain == null or amount <= 0.0:
		return
	var s := _brain.get_self()
	s.bond = clampf(s.bond + amount, 0.0, float(_cfg.get("bond", {}).get("max", 1.0)))


## Lie down and stay put (true), or get up (false): Dozewood's nap. The body stops where it is, sinks into
## a low, slowly breathing pose and dims a little; the brain keeps thinking, it just isn't obeyed. A
## whistle, a pet or a step away is the director's cue to let go. Presentation, no saved state. On a REMOTE puppet it
## is the pose only (Shared Dreams: a friend's identity says their companion is asleep): its body still goes where
## its owner's updates put it.
func set_resting(on: bool) -> void:
	if not on and is_perched():
		unperch()   # it hops down first; the rest ends when it lands
		return
	_rest_on = on


func is_resting() -> bool:
	return _rest_on


## It has dropped off (true) or woken: it sleeps curled up, rather than just lying there. Presentation.
func set_asleep(on: bool) -> void:
	_asleep = on


## Draw the local companion LIVE from its 3D model (LiveBody), or from its sheet as everyone else's is. A shape with no
## model yet, a world that remakes everyone (_remade) and a machine with no screen keep the sheet either way.
func set_live_body(on: bool) -> void:
	if not _is_local or on == (_live != null) or (on and not LiveBody.can_draw()):
		return
	if not on:
		_live.queue_free()
		_live = null
		return
	_live = LiveBody.new()
	_live.name = "LiveBody"
	add_child(_live)
	_live.gave_up.connect(set_live_body.bind(false))
	_live.setup(_cfg.get("live_body", {}), available_form_species())
	_live.face(_look_dir)
	_live.wear(_form_species, _form_variant)


func is_live_body() -> bool:
	return _live != null


func live_body_by_default() -> bool:
	return bool(_cfg.get("live_body", {}).get("enabled", false))


## Sitting, lying down, asleep, or at one of its small acts (RestPose): what it's drawn doing, or "" on its feet.
func rest_pose() -> String:
	return _rest_pose.pose if _rest_pose != null and not _drawn_live() and not has_meta("lit_body") else ""


## Do one of its small acts now ("stretch", "sniff", "scratch", "shake"), if its animal has it. Only a picture: it goes
## on with whatever it was doing.
func show_act(name: String, rate := 1.0) -> bool:
	return _form_tex != null and _rest_pose != null and _rest_pose.act(name, _look_dir, rate)


# How it holds itself this frame. The poses are the sheet's: a room painted by light has none of its own (LitFigure), and
# a companion drawn live has all of them already.
func _hold(delta: float, facts: Dictionary) -> void:
	if _rest_pose == null or _form_tex == null:
		return
	facts["speed"] = velocity.length()
	facts["look"] = _side_on(_look_dir) if is_tucked_under() else _look_dir
	_rest_pose.update(delta, facts)


# The sheet it's drawn from right now: its pose's own while it's in one.
func _shown_sheet() -> Dictionary:
	var p := rest_pose()
	var posed := PalView.posed(_form_sheet, p) if p != "" else {}
	return posed["sheet"] if not posed.is_empty() else _form_sheet


## A beat for the live body to feel (the sheet has its squash instead).
func _cue(kind: String) -> void:
	if _live != null:
		_live.cue(kind)


## Is what's on the screen right now drawn live?
func _drawn_live() -> bool:
	return _live != null and _live.showing() and not _remade()


## Does this world remake whatever sheet it's drawn from: cut out of bricks (BrickLook), or redrawn in the world's own
## medium (ScratchLook)? Both do it once and keep it, so they need the sheet: a live picture would be kept as it was then.
func _remade() -> bool:
	return has_meta("brick_cell") or has_meta("redrawn_in") or has_meta("lit_body")


## Hop up onto `spot` (a chair, a tabletop; `lift` px above the floor) and rest there (set_resting(true) too).
## Presentation only: the body goes there past any furniture, and comes back down to where it was on unperch().
func perch(spot: Vector2, lift: float) -> void:
	if _perch == spot and not _perch_down:
		return
	_perch_from = position
	_perch = spot
	_perch_lift = maxf(0.0, lift)
	_perch_t = 0.0
	_perch_down = false
	set_resting(true)
	if _is_local:
		perch_changed.emit()


## Hop back down (and get up).
func unperch() -> void:
	if _perch == Vector2.INF or _perch_down:
		return
	_perch_down = true
	_perch_t = 0.0
	if _is_local:
		perch_changed.emit()


## On the wing right now (a bird in flight, not one hopping about), so off the ground and
## out of any water.
func is_airborne() -> bool:
	return _form_tex != null and velocity.length() > PalSprite.MOVE_GATE and _stride.in_air(_form_sheet)


## Where one of its parts is drawn (CharacterAnchors): its feet stand on the origin, lifted while it perches or flies.
func anchor(name: String) -> Vector2:
	if name == "ground":
		return Vector2.ZERO
	if _form_tex == null:   # the classic procedural rig, a small body
		return CharacterAnchors.DEFAULTS.get(name, Vector2.ZERO) * 0.7 - Vector2(0, _perch_shown)
	if _drawn_live():
		return CharacterAnchors.of_animal(_live.sheet(), name, _perch_shown)
	return CharacterAnchors.of_animal(_shown_sheet(), name, _perch_shown + _stride.up(_form_sheet))


func is_perched() -> bool:
	return _perch != Vector2.INF and not _perch_down


## Tucked in under a table (TablePerch's "under": perched, but on the floor), its own or a friend's companion.
func is_tucked_under() -> bool:
	return (is_perched() and _perch_lift < 0.5) if _is_local else (_rperch >= 0.0 and _rperch < 0.5)


## Side on, whichever way it's looking: an animal seen face on is so narrow that a table's leg would hide it. It only
## turns round when it looks well over to the other side.
func _side_on(look: Vector2) -> Vector2:
	if absf(look.x) > 0.5:
		_under_side = signf(look.x)
	return Vector2(_under_side, 0.0)


## Where it's perched (INF when it isn't).
func perch_spot() -> Vector2:
	return _perch if is_perched() else Vector2.INF


## For our identity packet: how high it sits while perched (px, a whole number), or -1 while it isn't.
func perch_payload() -> int:
	return roundi(_perch_lift) if is_perched() else -1


## A friend's companion's perch, from their identity (remote only): hop up to `lift` px (it's already where their
## updates put it: on the chair, the table, under it) and rest there, or (-1) hop down and stand. UNTRUSTED: clamped.
func apply_remote_perch(lift: Variant) -> void:
	if _is_local:
		return
	var l := clampf(float(lift), 0.0, 48.0) if (lift is int or lift is float) and float(lift) >= 0.0 else -1.0
	if l == _rperch:
		return
	_rperch_from = _perch_shown
	_rperch = l
	_rperch_t = 0.0
	_rest_on = l >= 0.0


func remote_perch() -> float:
	return _rperch


## The perch hop, in place of a step: true while it holds the body (so nothing else moves it).
func _step_perch(delta: float) -> bool:
	if _perch == Vector2.INF:
		return false
	_perch_t = minf(1.0, _perch_t + delta / PERCH_HOP)
	var e := _perch_t * _perch_t * (3.0 - 2.0 * _perch_t)
	var arc := sin(_perch_t * PI) * 5.0
	velocity = Vector2.ZERO
	if _perch_down:
		position = _perch.lerp(_perch_from, e)
		_perch_shown = _perch_lift * (1.0 - e) + arc
		if _perch_t >= 1.0:
			_perch = Vector2.INF
			_perch_down = false
			_perch_shown = 0.0
			set_resting(false)
			return false
		return true
	position = _perch_from.lerp(_perch, e)
	_perch_shown = _perch_lift * e + arc
	return true


## The eased feeling, Vector2(valence, arousal) in -1..1, for mechanics that read how settled it is.
func mood_snapshot() -> Vector2:
	return Vector2(_mood_v, _mood_a)


## The companion's current high-level behavior (idle/follow/wander/seek/come/...), straight from
## the brain — for mechanics that need to notice WHAT it's doing right now, e.g. the Ruin watching
## a delegated "go look" search end (whether it found a plate, gave up, or was whistled off).
## Empty for a remote puppet, which has no mind of its own.
func behavior() -> String:
	if _brain == null:
		return ""
	return _brain.behavior()


## The presentation-only "detector" tuning block from companion.json (sense range, tell ceiling,
## pose params), for the controller to read. Empty dict if unconfigured (callers default).
func detector_cfg() -> Dictionary:
	return _cfg.get("detector", {})


## Hand the avatar its shared art direction (palette + light). Called by the world.
func set_style(style: ArtStyle) -> void:
	_style = style
	_sprite_tex = SpriteSlot.resolve(style.character("companion"))


## Called by the world to tell the companion where the standing props are, so it
## can choose to wander over and investigate them on its own. `meta`, when supplied, is an
## index-aligned [{ pos, id, tags }] companion to `points` carrying each prop's identity, so
## the companion can lead the player to a specific, still-novel, appealing find.
func set_points_of_interest(points: Array, meta: Array = []) -> void:
	_places_dirty = true
	_points_of_interest = points
	_poi_meta = meta


## Called by the world to hand over its id and named regions, so the companion can resolve
## which area it's in (for the bond of reaching a new place). regions: [{ id, min, max }].
func set_world_areas(world_id: String, regions: Array) -> void:
	_world_id = world_id
	_regions = regions
	if _is_local and _brain != null:
		_brain.arrive(world_id)   # habits (L-2): "arrive" is what came before whatever you do next


## What stands about in this world (its spec), for the habits that are about something (L-12). `tide`: where there is
## water just now that comes and goes, (Vector2) -> bool. Local only.
func set_world_things(data: Dictionary, tide: Callable = Callable()) -> void:
	if not _is_local or not bool(_cfg.get("ways", {}).get("enabled", false)):
		return
	_things = WayThings.new(data, CompanionWays.book()["kinds"], tide)
	if _brain != null:
		_brain.set_things(_things)


## Where it could hide in this world, for the tricks it tries on you (L-14). `stands`: whether the spec's tree number so
## and so is up just now, (int) -> bool. Local only.
func set_hiding_places(data: Dictionary, stands: Callable = Callable()) -> void:
	if not _is_local or not bool(_cfg.get("tries", {}).get("enabled", false)):
		return
	_hiding = HidingPlaces.new(data, stands, _could_hide_at)
	if _brain != null:
		_brain.set_hiding_places(_hiding)


# Whether it could get to a place to hide, and stand there: a quick look along the way, with nothing on it but the tree
# itself. (Planning a real route is dear, and several trees may be looked at in a row. It plans one when it goes.)
func _could_hide_at(spot: Vector2) -> bool:
	if _nav_grid == null:
		return true
	if Solids.resolve(spot, _body_radius, _solids, _bounds, _margin).distance_to(spot) > 1.0 or _nav_grid.nearest_walkable(spot, 1).x < 0:
		return false
	var way := spot - position
	var steps := ceili(way.length() / 14.0)
	for i in range(2, steps):
		var p := position + way * (float(i) / steps)
		if p.distance_to(spot) > 44.0 and not _nav_grid.is_walkable(_nav_grid.cell_of(p)):
			return false
	return true


## It's in the middle of trying something on you (L-14).
func _is_trying() -> bool:
	return _is_local and _brain != null and _brain.get_self().tries.running()


## It's playing with you just now, or was a moment ago (L-14).
func is_playing() -> bool:
	return _is_local and _brain != null and _brain.get_self().tries.playing()


## It's hiding from you (L-14), so nothing should give it away.
func is_hiding() -> bool:
	return _is_local and _brain != null and _brain.get_self().tries.hidden()


## How far off you can pet it from: right beside it, unless it's dodging about playing with you, when it comes in for it.
func pet_reach(usual: float) -> float:
	return maxf(usual, float(_cfg.get("tries", {}).get("pet_reach", 210.0))) if is_playing() else usual


## Developer mode: the next of its tricks, played as soon as you do what it waits for. Returns what that is, in words.
func try_one_on_you(id: String = "") -> String:
	if not _is_local or _brain == null or not _brain.get_self().tries.enabled():
		return ""
	var t := _brain.get_self().tries
	return t.ask_for(id) if id != "" else t.ask_for_next()


## It is at one of its small habits just now (L-12), so whatever would hold it still can wait a moment.
func is_at_a_habit() -> bool:
	return _is_local and _brain != null and _brain.get_self().ways.engaged()


## You've sat down and it is beside you: let it lie down its own way (L-12). Ask each frame: true while it is still at
## it, false once it lies there, and then it can be held at rest.
func lie_down_by_you() -> bool:
	return _is_local and _brain != null and _brain.lie_down_by_you()


## This world's doorways, [{ id, pos }] (L-2): places the player might be heading for, so the companion
## can learn when you usually leave and by which way. Local only.
func set_ways_out(ways: Array) -> void:
	_ways_out = ways
	_places_dirty = true


## Who to ask for the other pairs' companions near a point (L-7): a Callable(pos, radius) -> [{ id, pos }].
func set_others_source(source: Callable) -> void:
	_others_source = source


## Who to ask for the world's creatures near a point (A-2): a Callable(pos, radius) -> [{ id, pos }].
func set_creatures_source(source: Callable) -> void:
	_creatures_source = source


## Something was felt here that it may remember (L-7): "catch". Local only.
func note_moment(kind: String, pos: Variant = null) -> void:
	if _is_local and _brain != null:
		_brain.note_moment(kind, pos)


## You blocked this player: their companion is forgotten (L-7).
func forget_pair(id: String) -> void:
	if _is_local and _brain != null:
		_brain.forget_pair(id)


## The player did something the companion learns its habits from (L-2): a habit key, see PlayerHabits
## ("examine:<id>", "sit:<id>", "fish:<cell>", "leave:<id>", or the context "rod"). `pos` only for a
## place the world doesn't list (a fishing spot). Local only; a no-op for a puppet.
func note_player_event(key: String, pos: Variant = null) -> void:
	if _is_local and _brain != null:
		_brain.note_player_event(key, pos)
		_near_dirty = true   # a place it now has a habit about stays a candidate from anywhere


## Gather the places the player might go to. Cheap, and only run when something changed or on the slow
## timer: a few dictionary entries per examinable, seat and doorway.
func _rebuild_places() -> void:
	_places = []
	_place_ids = {}
	for m in _poi_meta:
		var pid := String(m.get("id", ""))
		if pid == "":
			continue
		_places.append({ "id": "examine:" + pid, "kind": "examine", "pos": m["pos"], "tags": m.get("tags", []) })
		_place_ids["examine:" + pid] = true
	var seats: SeatLogic = PlayerView.seats
	if seats != null:
		for i in seats.size():
			if not seats.is_enabled(i):
				continue
			var seat: Dictionary = seats.seat(i)
			_places.append({ "id": _seat_key(seat, i), "kind": "sit", "pos": seat["at"], "tags": ["rest"] })
	for w in _ways_out:
		_places.append({ "id": "leave:" + String(w["id"]), "kind": "leave", "pos": w["pos"] })
	_places_dirty = false
	_places_accum = 0.0
	_near_dirty = true


func _cull_places() -> void:
	_near_places = []
	_near_center = _player.position
	_near_dirty = false
	var habits := _brain.get_self().habits
	var r2 := PLACES_NEAR * PLACES_NEAR
	for p in _places:
		if _near_center.distance_squared_to(p["pos"]) <= r2 or habits.knows(_world_id, String(p["id"])):
			_near_places.append(p)


static func _seat_key(seat: Dictionary, index: int) -> String:
	var sid := String(seat.get("id", ""))
	return "sit:" + (sid if sid != "" else str(index))


## The world's say in the companion's shape (L-1), from its spec's `form_mood` block:
## `feelings` adds to a feeling's strength here ({ "guarding": 0.5 } for a dark place), and `avoid`
## lists species a feeling may not choose here (the shape the world's secret needs, so the place
## never gives it away). Also marks the arrival, which is a lively moment. Local only.
func set_world_form_mood(mood: Dictionary) -> void:
	_form_mood = mood
	var av: Variant = mood.get("avoid", [])
	_form_avoid = av if av is Array else []
	_shapes = _form_names().filter(func(sp): return not _form_avoid.has(sp))
	var fe: Variant = mood.get("feelings", {})
	_place_guard = clampf(float((fe as Dictionary).get("guarding", 0.0)), 0.0, 1.0) if fe is Dictionary else 0.0
	if _form_feeling == null:
		return
	_form_feeling.set_world(fe if fe is Dictionary else {})
	# Memory (L-7): arriving is a lively moment on new ground, much less so where it has been often.
	var scale := 1.0
	if _brain != null and bool(_cfg.get("memory", {}).get("enabled", false)):
		scale = lerpf(float(_cfg["memory"].get("known_world_lively", 1.0)), 1.0, _brain.get_self().memory.newness())
	_form_feeling.arrive(scale)


## Called by the world when the player interacts with something — the brain may
## decide to grow curious about it. The stable prop `id` lets the companion tell one
## thing from another (habituation/memory); the neutral `tags` let it appraise how it
## feels about the thing (see CompanionAppraisal).
func notify_interaction(world_position: Vector2, id: String = "", tags: Array = []) -> void:
	# Habits (L-2): examining one of the world's standing things is a place you went to.
	if id != "" and _place_ids.has("examine:" + id):
		note_player_event("examine:" + id)
	_events.append({ "type": "interaction", "position": world_position, "id": id, "tags": tags })


## Called by the world when the player issues an order — a call/whistle ("come"), a pet ("pet"),
## or a "go look" search ("seek", and the controller's follow-up "settle" carrying the revealed
## plate point). Pure passthrough to the brain's command seam; the brain (and the bond) decide
## what actually happens.
func issue_command(command: String, point = null, meta: Dictionary = {}) -> void:
	_let_becoming_go()   # any order comes first
	if is_perched():
		unperch()   # any order: down off the chair first
	if _brain != null:
		_brain.issue_command(command, point, meta)


func _ready() -> void:
	# Crisp pixel art: nearest-neighbour sampling on this node only (matches PlayerView), so a
	# dropped-in companion sheet stays sharp when scaled, without touching the procedural world.
	# (An animal baked from a 3D rig has its own sampling, chosen when it's worn: CrispPixels, in _set_form.)
	CrispPixels.dress(self, _form_sheet)
	if _is_local:
		_cfg = WorldData.load_json(config_path)
		# Developer mode grows the bond at the fast rate; switching it mid-session applies at once.
		# Looked up by path, not by name: headless unit tests build companions with no autoloads.
		var dev := get_node_or_null("/root/DevMode")
		_apply_dev_bond_rate(dev != null and bool(dev.get("on")))
		if dev != null:
			dev.connect("changed", _apply_dev_bond_rate)
	else:
		if not _remote_cfg_cache.has(config_path):
			_remote_cfg_cache[config_path] = WorldData.load_json(config_path)
		_cfg = _remote_cfg_cache[config_path]
	# A REMOTE puppet has no mind of its own — it's a body driven over the wire — so it builds no
	# brain and reads no save (that save belongs to THIS machine's companion, not the friend's).
	# Its resting look arrives via apply_remote_look. The config is still loaded above, since the
	# rig (_draw) reads expression/detector/coat tuning from it for everyone.
	if _is_local:
		# The companion's grown self lives on the SERVER now (online-only). Until the server's
		# 'load' arrives (replace_self), render a fresh placeholder so the world has a body
		# immediately — and so headless/smoke runs work with no server attached.
		var placeholder := CompanionSelf.make_random(_cfg, RandomNumberGenerator.new())
		_brain = CompanionBrain.new(_cfg, 0, placeholder)
		_brain.set_things(_things)
		_brain.set_hiding_places(_hiding)
		if bool(_cfg.get("gait", {}).get("enabled", false)):
			_gait = GaitRough.new(_cfg["gait"])
	if bool(_cfg.get("rest_pose", {}).get("enabled", false)):
		_rest_pose = RestPose.new(_cfg["rest_pose"], (PalView.registry().get("poses", {}) as Dictionary).get("list", {}))
	if _is_local:
		_init_daemon_form()
		set_live_body(live_body_by_default())
	if _style == null:
		_style = ArtStyle.load_style()


func _process(delta: float) -> void:
	_time += delta
	if not _is_local:
		_process_remote(delta)
		return
	if _player == null:
		return

	# Anticipation (L-2/L-3): keep the list of places fresh (slowly), and notice the moment you sit down.
	_places_accum += delta
	if _places_dirty or _places_accum >= PLACES_REFRESH:
		_rebuild_places()
	var sitting: bool = _player.has_method("is_sitting") and _player.is_sitting()
	if sitting and not _was_sitting and PlayerView.seats != null:
		var si: int = _player.seat_index()
		if si >= 0 and si < PlayerView.seats.size():
			note_player_event(_seat_key(PlayerView.seats.seat(si), si))
	_was_sitting = sitting
	if _near_dirty or _player.position.distance_squared_to(_near_center) > PLACES_RECULL * PLACES_RECULL:
		_cull_places()

	_others_accum += delta
	if _others_accum >= OTHERS_REFRESH:
		_others_accum = 0.0
		_others = _others_source.call(position, OTHERS_NEAR) if _others_source.is_valid() else []
		_creatures = _creatures_source.call(position, OTHERS_NEAR) if _creatures_source.is_valid() else []

	var context := {
		"places": _near_places,
		# L-6: it doesn't ask you along while you're sat down or have a line out.
		"place_guard": _place_guard,
		"player_busy": (_player.has_method("is_sitting") and _player.is_sitting()) or (_player.has_method("is_holding") and _player.is_holding()),
		"others": _others,
		"creatures": _creatures,
		"companion_pos": position,
		"player_pos": _player.position,
		"player_velocity": _player.velocity,
		"follow_side": follow_side,
		"delta": delta,
		"events": _events,
		"time": _time,
		"points_of_interest": _points_of_interest,
		"poi_meta": _poi_meta,
		"current_area": WorldAreas.resolve(position, _world_id, _regions),
		# L-12: something has its body still just now (a perch, a nap, a point, a listen), so no habit begins.
		"held": _rest_on or is_perched() or _point_t > 0.0 or _becoming != "",
		"lying": _rest_on and not is_perched(),
		"listening": _listen_t > 0.0,
		# L-14: whether you'd see it, whether the world needs it as it is, what it's wearing, and what else it could.
		"in_sight": in_sight,
		"no_tricks": _no_tricks_t > 0.0,
		"wearing": _form_species,
		"shapes": _shapes if _form != null and _form.is_at_home() else [],
	}
	_no_tricks_t = maxf(0.0, _no_tricks_t - delta)
	_events = []

	var intent := _brain.update(context)
	_settled = String(intent["behavior"]) == "at_favourite" or String(intent["behavior"]) == "at_rest"
	_apply_movement(intent, delta)
	_apply_attention(intent, delta)
	_apply_reactions(intent["reactions"])
	_apply_feeling(intent.get("feeling", {}), delta)
	_refresh_carriage(delta)
	_apply_look(delta)
	_update_daemon_form(delta)
	_decay_animation(delta)
	_hold(delta, {
		"behavior": String(intent["behavior"]),
		"staying": _brain.staying_for(),
		"busy": _point_t > 0.0 or _listen_t > 0.0 or _becoming != "" or _perch_t < 1.0 or _back_to is Vector2 or is_hiding(),
		"rest": _rest_on or _settled,
		"asleep": _asleep and _rest_on,
		"up": is_perched() and not is_tucked_under(),
		"thing": not _at_you and _look_to.length() < float(_cfg.get("rest_pose", {}).get("sniff_within", 34.0)),
		"energy": _brain.get_self().needs.energy,
	})
	if _live != null and visible and not _remade() and _live.due(delta):
		_hold_live(String(intent["behavior"]))
	queue_redraw()


## How it holds itself, drawn live: the plain facts its body goes by (LivePose.update lists them).
func _hold_live(behavior: String) -> void:
	_live.hold({
		"velocity": velocity,
		"face": ((_back_to as Vector2) - position) if _back_to is Vector2 else null,
		"look": _look_to,
		"you": _player.position - position,
		"at_you": _at_you,
		"mood": _lift,
		"behavior": behavior,
		"staying": _brain.staying_for(),
		"rest": _rest_on or _settled,
		"asleep": _asleep and _rest_on,
		"point": _point_vis,
		"point_to": _point_pos - position,
		"listen": _listen_vis,
		"view_yaw": PerspectiveView.view_yaw,
	})


## A REMOTE puppet: no brain, no save, no collision. We glide toward the latest received position
## (deriving velocity so the same walk/bob animation plays) and ease the eyes toward the owner's
## reported attention direction. Its resting-look offsets were set once from the friend's identity
## packet (apply_remote_look); its mood simply rests neutral. Enough to read as alive and "theirs".
## Once it has arrived it stops easing (it still breathes and blinks, repainting REMOTE_REDRAW_HZ times a
## second), and off screen it does nothing at all.
func _process_remote(delta: float) -> void:
	if not _remote_settled:
		var before := position
		position = position.lerp(_target_pos, 1.0 - exp(-REMOTE_LERP_RATE * delta))
		velocity = (position - before) / maxf(delta, 0.0001)
		if position.distance_squared_to(_target_pos) < 0.01:
			position = _target_pos
			velocity = Vector2.ZERO
			_remote_settled = true
	if _target_look.length() > 0.01:
		_look_dir = _look_dir.lerp(_target_look, 1.0 - exp(-6.0 * delta))
	_eye_offset = _look_dir.normalized() * 2.4
	_decay_animation(delta)
	if _rperch_t < 1.0:
		# the hop up onto (or down off) the perch its owner's identity says, drawn as the local one is
		_rperch_t = minf(1.0, _rperch_t + delta / PERCH_HOP)
		var e := _rperch_t * _rperch_t * (3.0 - 2.0 * _rperch_t)
		_perch_shown = lerpf(_rperch_from, maxf(0.0, _rperch), e) + sin(_rperch_t * PI) * 5.0
		_remote_redraw_t = 1.0
	_hold(delta, { "told": _told, "busy": _rperch_t < 1.0, "rest": _rest_on, "up": _rperch >= 0.5 })
	_remote_redraw_t += delta
	if _remote_redraw_t >= 1.0 / REMOTE_REDRAW_HZ:
		_remote_redraw_t = 0.0
		queue_redraw()


## Whether the player has MET this companion yet (the first-meeting beat — see EncounterDirector).
## A remote puppet is always "met": its owner's meeting is none of our business, and answering true
## keeps every is_met() gate a no-op for puppets.
func is_met() -> bool:
	if not _is_local or _brain == null:
		return true
	return _brain.get_self().met


## The first meeting just happened: mark the self met (persisted with the next save push) and seed
## the bond with the meeting's own small warmth, so the fresh companion starts a shade closer than
## a stranger. Interactions queued while the body was hidden are dropped — the companion's life
## with the player starts NOW, not with a backlog of events it never saw.
func mark_met(bond_seed: float = 0.0) -> void:
	if not _is_local or _brain == null:
		return
	var s := _brain.get_self()
	s.met = true
	if bond_seed > 0.0:
		s.bond = maxf(s.bond, clampf(bond_seed, 0.0, float(_cfg.get("bond", {}).get("max", 1.0))))
	_events.clear()


## Whether the bond has reached its maximum — used by the world to reveal the
## "start over" affordance only once there's a fully bonded companion to reset.
func is_fully_bonded() -> bool:
	if _brain == null:
		return false
	var max_bond := float(_cfg.get("bond", {}).get("max", 1.0))
	return _brain.get_self().bond >= max_bond


## A single read surface for the debug overlay: the brain's last decision merged
## with the persistent self's state and a couple of presentation facts. Read-only —
## the overlay only displays this; it never writes back. Empty before the brain exists.
func debug_state() -> Dictionary:
	if _brain == null:
		return {}
	var d := _brain.debug_state().duplicate(true)
	var self_state := _brain.get_self().debug_state(_cfg)
	for key in self_state:
		d[key] = self_state[key]
	# The mood-overlaid trait values, so the overlay can show how the current mood is
	# bending behavior versus the underlying (raw) traits.
	d["effective"] = CompanionTraits.effective_snapshot(_brain.get_self(), _cfg, ["energy", "clinginess"])
	d["companion_pos"] = position
	d["speed"] = velocity.length()
	var me := _brain.get_self()
	if me.style.enabled() and not me.own.is_empty():
		d["style"] = me.style.snapshot(String(me.own["born"]), String(me.own["species"]), _form_names())
		d["style"]["born"] = me.own["born"]
	if _form_feeling != null:
		d["form_feeling"] = { "feeling": _form_feeling.feeling(), "strengths": _form_feeling.strengths().duplicate(), "own": own_species() }
	# The eased resting-look offsets, so the overlay can show how the grown identity + bond are
	# bending the pose (and how big the companion has grown) alongside the traits driving them.
	d["look"] = {
		"ear": _look_ear, "bounce": _look_bounce, "wag": _look_wag,
		"eye": _look_eye, "coat": _look_coat, "scale": _look_scale,
	}
	# How many corners the route-keeper is currently steering through (0 = direct line).
	d["nav_corners"] = _nav_agent.active_path().size() if _nav_agent != null else 0
	d["pose"] = rest_pose()
	if _live != null and _remade():
		d["body"] = { "sheet": "this world remakes everyone" }
	elif _live != null:
		d["body"] = _live.debug_state()
	elif _is_local:
		d["body"] = { "sheet": "this device can't draw it live" if LiveBody.failed() else "not drawn live" }
	return d


## Start a whole new companion: wipe the save and spawn a freshly randomized partner
## so the bond arc can be played again from zero without reinstalling. Replacing the
## brain outright also clears every drive's internal timers, so it truly begins anew.
func reset() -> void:
	var fresh := CompanionSelf.make_random(_cfg, RandomNumberGenerator.new())
	_brain = CompanionBrain.new(_cfg, 0, fresh)
	_brain.set_things(_things)
	_brain.set_hiding_places(_hiding)
	_be_its_own_animal()
	_autosave_accum = 0.0
	# Re-snap the resting look to the fresh companion next frame (it begins small and unshaped),
	# rather than easing down from the previous, bonded partner's grown look.
	_look_inited = false


## A JSON-ready snapshot of the companion's grown self, for the world to push to the server
## (the sole save). Empty for a remote puppet (no brain of its own).
func self_dict() -> Dictionary:
	if not _is_local or _brain == null:
		return {}
	return _brain.get_self().to_dict()


## Adopt the server's canonical companion self (grown identity, bond, observations…) — on
## connect or when hopping worlds. Replacing the brain outright, the same swap reset() does,
## also re-snaps the resting look so the loaded companion shows its current self immediately.
func replace_self(data: Dictionary) -> void:
	if not _is_local or _brain == null or data.is_empty():
		return
	_brain = CompanionBrain.new(_cfg, 0, CompanionSelf.from_dict(data, _cfg))
	_brain.set_things(_things)
	_brain.set_hiding_places(_hiding)
	_be_its_own_animal()
	if _world_id != "":
		_brain.arrive(_world_id)   # the self the server sent is the one that learns this visit
	_near_dirty = true
	_autosave_accum = 0.0
	_look_inited = false


## Build the LOCAL companion's daemon form from the pal registry: the animals whose sheets are
## actually imported become the pool it shifts between. With none available (no art in a bare
## headless run), _form is inert and the companion keeps its procedural rig. Tuned by the
## "daemon_form" block in companion.json.
func _init_daemon_form() -> void:
	var form_cfg: Dictionary = _cfg.get("daemon_form", {})
	_form = CompanionForm.new(_available_forms(), form_cfg, RandomNumberGenerator.new())
	var feel_cfg: Variant = form_cfg.get("feeling", {})
	if feel_cfg is Dictionary and bool((feel_cfg as Dictionary).get("enabled", false)):
		_form_feeling = FormFeeling.new(feel_cfg)
		set_world_form_mood(_form_mood)
	_shapes = _form_names().filter(func(sp): return not _form_avoid.has(sp))
	if _form.species() != "":
		_set_form(_form.species(), _form.variant())
	_be_its_own_animal()


## L-13: this companion's own animal, in its own coat, from the moment it appears (a new self, or the one the server
## sent). Nothing happens when that's switched off or there's no art to draw.
func _be_its_own_animal() -> void:
	if _form == null or _brain == null:
		return
	var s := _brain.get_self()
	var own := s.find_own(_available_forms(), _cfg)
	_becoming = ""
	_own_next = ""
	_own_ask_t = 0.0
	if own.is_empty() or not _form.set_own(String(own["species"]), own["coats"], s.bond):
		return
	_set_form(_form.species(), _form.variant())


# L-13: every few seconds, whether how you've played has made it another animal; and, when it has (or you have yet to be
# told which it is), whether now is a moment you'd see it.
func _update_own_animal(delta: float) -> void:
	var s := _brain.get_self()
	if s.own.is_empty() or not s.met or _player == null:
		return
	var near := position.distance_to(_player.position) <= BECOME_NEAR and _player.velocity.length() < 12.0
	_own_still_t = _own_still_t + delta if near else 0.0
	_own_ask_t += delta
	if _own_ask_t >= 5.0:
		_own_ask_t = 0.0
		_own_next = s.next_own(_form_names())
		_form.set_lean(s.style.leaning())
		if _own_next == "" and not bool(s.own["told"]):
			_own_next = String(s.own["species"])
	if _own_next == "" or _own_still_t < 1.5 or _time < 20.0 or not in_sight:
		return
	if _form.is_at_home() and _brain.at_leisure() and not _rest_on and not is_perched() and _point_t <= 0.0 and _listen_t <= 0.0 \
			and not (_player.has_method("is_holding") and _player.is_holding()):
		_begin_becoming(_own_next)


func _form_names() -> Array:
	return _available_forms().map(func(f): return String(f["species"]))


func _begin_becoming(species: String) -> void:
	var s := _brain.get_self()
	var words: Dictionary = _cfg.get("play_style", {}).get("words", {})
	var told := species == String(s.own["species"])
	_become_line = String(words.get("told" if told else "became", "")).replace("{animal}", CompanionForm.in_words(species))
	if not told:
		var why := s.style.why(species, String(s.own["born"]))
		_become_line = (_become_line + " " + String((words.get("why", {}) as Dictionary).get(why, ""))).strip_edges()
	_becoming = species
	_become_come_t = 0.0
	_becoming_t = 0.0
	_become_shape_t = 0.0
	_become_i = 0
	_become_done = false
	_own_next = ""
	_perk = 1.0


# One frame of it: over to you, still and looking at you, then every shape it has in turn, then what it is.
func _step_becoming(delta: float) -> void:
	if _becoming_t <= 0.0 and position.distance_to(_player.position) > BECOME_BESIDE and _become_come_t < 4.0:
		_become_come_t += delta
		if _player.velocity.length() > 12.0:
			_becoming = ""   # you're off again: another time
		return
	_becoming_t += delta
	if _becoming_t < BECOME_LOOK:
		return
	if _becoming_t < BECOME_SHAPES:
		_become_shape_t -= delta
		if _become_shape_t <= 0.0:
			var others := _form_names().filter(func(n): return n != _becoming)
			if not others.is_empty():
				var sp := String(others[_become_i % others.size()])
				_set_form(sp, coat_of(sp))
				_hop_squash = 0.35
			_become_i += 1
			_become_shape_t = lerpf(0.13, 0.4, (_becoming_t - BECOME_LOOK) / (BECOME_SHAPES - BECOME_LOOK))
		return
	if not _become_done:
		_become_now()
	elif _becoming_t >= BECOME_DONE:
		_becoming = ""


# You asked something of it. On its way over to you nothing has shown yet, so there will be another time; after that it
# is what it was going to be, at once.
func _let_becoming_go() -> void:
	if _becoming == "":
		return
	if _becoming_t <= 0.0:
		_becoming = ""
	else:
		_become_now()


# It is that animal from now on, and glad of it.
func _become_now() -> void:
	if _become_done:
		_becoming = ""   # it had already: only the last of the moment is cut short
		return
	_become_done = true
	var s := _brain.get_self()
	s.be_own(_becoming)
	_form.set_own(_becoming, s.own["coats"], s.bond)
	_set_form(_form.species(), _form.variant())
	_hop_squash = 1.0
	_perk = 1.0
	_spawn_emote("love")
	_spawn_emote("delight")
	form_changed.emit()
	became_itself.emit(_become_line)


## The drawable animal forms: each pal-registry species whose sheet(s) imported, with how many
## coat variants are available. Empty when no pal art is present.
func _available_forms() -> Array:
	return PalView.available_forms()


## Tick the local form's shift timer; on a shift, wear the new animal and sell it with a little
## perk pop + a delight glyph, then tell the world so friends re-render us as the new form.
func _update_daemon_form(delta: float) -> void:
	if _form == null:
		return
	if _becoming != "":
		_step_becoming(delta)
		return
	_update_own_animal(delta)
	if _brain.get_self().tries.guise() != _form.pretending():
		_put_on(_brain.get_self().tries.guise())
	# Bond + identity steer the drift's pull toward the temperament-derived signature form (see
	# CompanionForm._drift_pick); a directed hold, if active, overrides the drift from inside update().
	var s := _brain.get_self()
	# Form as feeling (L-1): a few plain facts in, a feeling out; null keeps the old clock alone.
	var feeling: Variant = null
	if _form_feeling != null and _player != null:
		_form_feeling.update(delta, {
			"player_speed": _player.velocity.length(),
			"apart": position.distance_to(_player.position),
			"seated": _player.has_method("is_sitting") and _player.is_sitting(),
			"comfort": CompanionPerception.effective_follow_near(_cfg, s.bond) if _form.own_species() != "" else 0.0,
		})
		feeling = _form_feeling.feeling()
	if _form.update(delta, s.bond, s.identity, feeling, _form_avoid):
		_set_form(_form.species(), _form.variant())
		if _form.species() == _form.own_species():
			_perk = 0.6   # itself again: no fuss about it
		else:
			_perk = 1.0
			_spawn_emote("delight")
		form_changed.emit()


# L-14: pretend to be another animal, or drop the act. It goes behind a tree to change, so nothing marks the moment;
# being itself again is the point of the joke.
func _put_on(guise: String) -> void:
	if not _form.pretend(guise, _brain.get_self().bond):
		return
	_set_form(_form.species(), _form.variant())
	_perk = 1.0
	if guise == "":
		_hop_squash = 0.6
		_spawn_emote("delight")
	form_changed.emit()


## Wear a species + coat: validate it's drawable, load the sheet, and cache that species' layout for
## PalSprite. An unknown/un-drawable species clears the form so the procedural rig takes over again.
## The coat is clamped to the species' real range inside sheet_info, so an out-of-range or untrusted
## remote variant lands on a valid sheet instead of a missing file.
func _set_form(species: String, variant: int) -> void:
	var info := PalView.sheet_info(species, variant)
	if species == "" or info.is_empty():
		_form_species = ""
		_form_variant = 0
		_form_tex = null
		_form_sheet = {}
	else:
		_form_species = species
		_form_variant = int(info["variant"])
		_form_tex = info["tex"]
		_form_sheet = info["sheet"]
	CrispPixels.dress(self, _form_sheet)
	if _live != null:
		_live.wear(_form_species, _form_variant)


func _apply_movement(intent: Dictionary, delta: float) -> void:
	if _step_perch(delta):
		return
	var target: Vector2 = intent["move_target"]
	var speed: float = intent["desired_speed"]
	if _becoming != "":
		target = _player.position
		speed = float(_cfg["walk_speed"]) * 1.5 if _becoming_t <= 0.0 else 0.0
	# Route the brain's wish through the nav agent: while the straight line is clear this
	# returns the target untouched (open-field behavior is byte-identical to before); when
	# a wall is in the way it returns the next corner of a path around it instead. Not
	# while deliberately still (idle intent, or the point-hold below) — a frozen body that
	# "means to move" would trip the stuck detector into pointless replanning — and a
	# behavior switch (a whistle mid-route!) drops the old goal's route the same frame.
	if _nav_agent != null and _collide:
		var behavior := String(intent.get("behavior", ""))
		if behavior != _nav_behavior:
			_nav_behavior = behavior
			_nav_agent.reset()
		# The follow point is picked geometry-blind behind the player (perception), so in
		# a maze it can land across a hedge — a phantom goal in a neighboring corridor.
		# Clamp it to the PLAYER's walled region first: the companion then trails to the
		# hedge on the player's side instead of setting off around the maze. Only follow
		# is player-anchored like this (come/checkin target the player's own position).
		if behavior == "follow" and _player != null:
			target = _nav_grid.clamp_to_visible(_player.position, target)
		if speed > 0.0 and _point_t <= 0.0 and not _rest_on:
			# Wandering also declines long-way-around routes (see steer_target) — an idle
			# amble to a spot across a hedge shouldn't become a trek around the maze.
			var detour := _nav_wander_detour if behavior == "wander" or behavior == "way" or behavior == "try" else 0.0
			target = _nav_agent.steer_target(position, target, delta, detour)
		elif not _nav_agent.active_path().is_empty():
			_nav_agent.reset()
	var to_target := target - position
	var desired_velocity := Vector2.ZERO
	if _gait != null and _is_local:
		# A-5: the same destination, walked a little less like a machine (never while a route
		# round a wall is being followed, or under an order: GaitRough leaves those exact).
		desired_velocity = _gait.desired(delta, position, target, speed, velocity, {
			"behavior": String(intent.get("behavior", "")),
			"routing": target != (intent["move_target"] as Vector2) or bool(intent.get("exact", false)),
			"energy": _brain.get_self().needs.energy,
			"walk_speed": float(_cfg["walk_speed"]),
			"loose": float(_carry["gait"]),
		})
	elif to_target.length() > 2.0 and speed > 0.0:
		desired_velocity = to_target.normalized() * speed
	# Hold still while pointing: the companion stops to point out a salamander. We zero the DESIRED
	# velocity (not the velocity itself) so the body decelerates to a stop through the same accel ease
	# — settling onto point rather than snapping — and re-accelerates from ~0 on release, no lurch.
	# Keyed off the crisp binary _point_t (the controller's stop/go), not the eased _point_vis.
	if _point_t > 0.0 or _rest_on:
		desired_velocity = Vector2.ZERO
	velocity = velocity.lerp(desired_velocity, 1.0 - exp(-float(_cfg["accel"]) * delta))
	var before := position
	# Keep out of barriers. With the nav agent steering around walls this is the last-inch
	# safety net (residual clearance the grid doesn't model); without it, it's the old
	# slide-along-obstacles behavior.
	if _collide:
		position = Solids.walk(before, velocity * delta, _body_radius, _solids, _bounds, _margin)
		velocity = (position - before) / maxf(delta, 0.0001)
	else:
		position += velocity * delta


func _apply_attention(intent: Dictionary, delta: float) -> void:
	# The detector tell (strongest) and the legacy hint glance both take the eyes over from the
	# brain's chosen target while active — a pointing companion locks onto the rock it senses.
	var look_target := intent["look_at"] as Vector2
	if _point_t > 0.0:
		look_target = _point_pos
	elif _hint_look_t > 0.0:
		look_target = _hint_look_pos
	elif _listen_t > 0.0:
		look_target = _listen_pos
	elif _becoming != "":
		look_target = _player.position
	var to_look := look_target - position
	_look_to = to_look
	_at_you = look_target.distance_squared_to(_player.position) < 256.0
	if to_look.length() > 1.0:
		_look_dir = _look_dir.lerp(to_look.normalized(), 1.0 - exp(-6.0 * delta))
	_eye_offset = _look_dir.normalized() * 2.4


func _apply_reactions(reactions: Array) -> void:
	for r in reactions:
		reacted.emit(String(r))
		match r:
			"hop":
				_hop_squash = 1.0
				_cue("hop")
			"perk":
				_perk = 1.0
				_cue("perk")
			"sigh":
				_sigh = 1.0
				_cue("sigh")
			"bow":   # front down, rump up: come and play
				if not show_act("stretch", 2.0):   # a quick stretch is that very pose; without one, it crouches
					_bow_dip = 1.0
				_cue("bow")
			"love":
				_spawn_emote("love")
			"delight":
				_spawn_emote("delight")


## Ease the eased mood toward the brain's current feeling (frame-rate independent). The
## mood already moves slowly in the sim; this just smooths per-frame jitter so the tail,
## ears and bounce glide rather than snap.
func _apply_feeling(feeling: Dictionary, delta: float) -> void:
	if feeling.is_empty():
		return
	var ease := 1.0 - exp(-float(_cfg.get("expression", {}).get("ease_rate", 3.0)) * delta)
	_mood_v += (float(feeling.get("valence", 0.0)) - _mood_v) * ease
	_mood_a += (float(feeling.get("arousal", 0.0)) - _mood_a) * ease
	_mood_s += (float(feeling.get("security", 0.0)) - _mood_s) * ease
	var lift: Variant = feeling.get("lift")
	if lift is Vector3:
		_lift += ((lift as Vector3) - _lift) * ease


## M-1: a few times a second, work out how its feelings show (posture, spring, liveliness), lean
## the shape it wants toward them, and tell friends when its mood has really moved.
func _refresh_carriage(delta: float) -> void:
	_carry_t += delta
	_sent_mood_t += delta
	if _carry_t < CARRY_REFRESH:
		return
	_carry_t = 0.0
	var fc: Dictionary = _cfg.get("feelings", {})
	_carry = CompanionFeelings.carriage_of(_lift.x, _lift.y, _lift.z, fc.get("carriage", {}))
	var fl := _brain.get_self().feelings
	if not fl.enabled():
		return
	if _form_feeling != null:
		_form_feeling.set_lean(fl.form_lean())
	if _sent_mood_t >= float(fc.get("relay_every", 20.0)):
		var r := fl.mood
		var step := float(fc.get("relay_step", 0.12))
		if absf(r.x - _sent_mood.x) >= step or absf(r.y - _sent_mood.y) >= step or absf(r.z - _sent_mood.z) >= step:
			_sent_mood = r
			_sent_mood_t = 0.0
			mood_changed.emit()


## The body's squash this frame: the reaction beats, the lying-down pose, and (M-1) how it carries
## itself: a little taller when glad and sure of things, a little lower when not.
func _squash() -> float:
	return 0.16 * _perk - 0.12 * _hop_squash - 0.14 * sin(_sigh * PI) - 0.2 * minf(1.0, sin(_bow_dip * PI) * 1.6) + _rest_squash() \
		+ float(_carry["posture"]) * (1.0 - _rest_vis)


## Glide the eased RESTING LOOK toward who the companion is becoming. CompanionLook turns its
## grown identity + bond into small pose offsets (ear/bounce/tail/gaze biases, a coat warming,
## and a size that grows over the bond arc); we ease toward them slowly so the change is felt
## across a session, not seen frame to frame. The eased values are threaded into the rig in
## _draw(). The first frame (and after reset) snaps, so a loaded companion shows its current
## self at once rather than easing in from neutral on every launch.
func _apply_look(delta: float) -> void:
	if _brain == null:
		return
	var s := _brain.get_self()
	var target := CompanionLook.resting_look(s.identity, s.bond, _cfg)
	if not _look_inited:
		_look_inited = true
		_look_ear = float(target["ear_rest"])
		_look_bounce = float(target["bounce_base"])
		_look_wag = float(target["wag_life"])
		_look_eye = float(target["eye_lift"])
		_look_coat = float(target["coat_warm"])
		_look_scale = float(target["body_scale"])
		return
	var k := 1.0 - exp(-float(_cfg.get("identity_look", {}).get("ease_rate", 0.6)) * delta)
	_look_ear += (float(target["ear_rest"]) - _look_ear) * k
	_look_bounce += (float(target["bounce_base"]) - _look_bounce) * k
	_look_wag += (float(target["wag_life"]) - _look_wag) * k
	_look_eye += (float(target["eye_lift"]) - _look_eye) * k
	_look_coat += (float(target["coat_warm"]) - _look_coat) * k
	_look_scale += (float(target["body_scale"]) - _look_scale) * k


## The emergent coat warming as a node self_modulate tint, for the pixel rig. White when the
## warming is off (the common case), easing toward a gentle warm/bright tint built from the
## same RGB delta the procedural rig adds to its body color. _look_coat gates how far in it is.
func _coat_modulate() -> Color:
	if _look_coat <= 0.0:
		return Color.WHITE
	var warm: Array = _cfg.get("identity_look", {}).get("coat", {}).get("warm", [0.0, 0.0, 0.0])
	var tint := Color(1.0 + float(warm[0]), 1.0 + float(warm[1]), 1.0 + float(warm[2]))
	return Color.WHITE.lerp(tint, _look_coat)


## Warm a base coat color by the emergent coat tint, for the procedural rig: adds the configured
## RGB delta over the body color, eased in by _look_coat. A no-op (returns the input) when off.
func _warm_coat(base: Color) -> Color:
	if _look_coat <= 0.0:
		return base
	var warm: Array = _cfg.get("identity_look", {}).get("coat", {}).get("warm", [0.0, 0.0, 0.0])
	var target := Color(
		clampf(base.r + float(warm[0]), 0.0, 1.0),
		clampf(base.g + float(warm[1]), 0.0, 1.0),
		clampf(base.b + float(warm[2]), 0.0, 1.0))
	return base.lerp(target, _look_coat)


## Float a fresh emote glyph above the companion. Capped so a pathological burst can't grow
## the list without bound (in practice these are rare, earned beats).
func _spawn_emote(kind: String) -> void:
	_cue(kind)
	if _emotes.size() >= 4:
		_emotes.pop_front()
	_emotes.append({ "kind": kind, "age": 0.0, "life": float(_cfg.get("expression", {}).get("emote_life", 1.8)) })


func _decay_animation(delta: float) -> void:
	_bob = sin(_time * 3.0)
	_hop_squash = maxf(0.0, _hop_squash - delta * 2.5)
	_perk = maxf(0.0, _perk - delta * 2.0)
	_sigh = maxf(0.0, _sigh - delta * 0.8)
	_bow_dip = maxf(0.0, _bow_dip - delta)
	_hint_look_t = maxf(0.0, _hint_look_t - delta)
	_rest_vis += ((1.0 if _rest_on or _settled else 0.0) - _rest_vis) * (1.0 - exp(-2.2 * delta))
	if _point_left > 0.0:
		_point_left -= delta
		if _point_left <= 0.0:
			_point_t = 0.0
	# Ease the point's VISUAL intensity toward its on/off target so the lean/freeze/"!" glide,
	# while the motion-hold below keys off the crisp binary _point_t for an exact stop/go.
	_point_vis += (_point_t - _point_vis) * (1.0 - exp(-POINT_VIS_RATE * delta))
	# The listening pose eases the same way; its target decays by itself unless the director keeps it up.
	_listen_vis += (_listen_t - _listen_vis) * (1.0 - exp(-float(_cfg.get("listen", {}).get("ease_rate", 3.0)) * delta))
	_listen_t = maxf(0.0, _listen_t - delta * 4.0)
	# Age out floating emotes; keep only those still alive.
	if not _emotes.is_empty():
		var alive: Array = []
		for e in _emotes:
			e["age"] = float(e["age"]) + delta
			if float(e["age"]) < float(e["life"]):
				alive.append(e)
		_emotes = alive


func _draw() -> void:
	# Dev-only: the route the nav agent is currently steering through, drawn as a faint
	# polyline from the body to the goal — so a playtester can see WHY it's cutting
	# around a hedge. Only visible alongside the debug overlay.
	if debug_draw_nav and _nav_agent != null:
		var route: Array = _nav_agent.active_path()
		var prev := Vector2.ZERO  # local origin = the body itself
		for p in route:
			var lp := to_local(p)
			draw_line(prev, lp, Color(0.45, 0.9, 1.0, 0.45), 1.5)
			draw_circle(lp, 2.5, Color(0.45, 0.9, 1.0, 0.55))
			prev = lp
	# It faces where it walks when moving, and where it's looking (attending) when
	# still; the brain-driven hop/perk become the actor's squash/stretch, and the
	# eased eye_offset keeps the eyes tracking whatever it's attending to. The eased
	# mood becomes continuous body language: a wagging tail, ear posture and idle bounce.
	var cfg := _style.character("companion")
	var facing := _look_dir
	var backing := _back_to is Vector2 and (_back_to as Vector2).distance_to(position) > 1.0
	if backing:
		facing = ((_back_to as Vector2) - position).normalized()
	elif velocity.length() > 6.0:
		facing = velocity.normalized()
	elif is_tucked_under():
		facing = _side_on(facing)
	# DAEMON FORM takes precedence over every other rig: the companion IS a real animal right now, so
	# draw its pal sheet (shared with the ambient pals). The rich per-part mood language of the
	# procedural rig doesn't map onto a flat sheet, but the reaction beats still read — a perk pops it
	# up, a hop dips it — and the idle/walk bounce keeps it breathing. Emergent coat warmth still tints
	# the whole sprite at a high bond, exactly as the pixel-rig path does.
	if _drawn_live():
		# Its pose says it all: no squash, sway or dimming on top, only a hop off the ground and a glad one's springy step.
		self_modulate = _coat_modulate()
		var rise := 5.0 * sin(_hop_squash * PI) + float(_carry["spring"]) * _live.spring()
		PalSprite.draw(self, _live.texture(), { "offset": Vector2(0.0, -_perch_shown - rise) }, _live.sheet())
		_draw_emotes()
		_draw_point_alert()
		return
	if _form_tex != null:
		var spd := velocity.length()
		var moving := spd > 6.0
		# The sheet's gait carries the stride bob now (tools/pixelart/gait.py), so only a resting sway here.
		# M-1: at rest it sways more when stirred up and hardly at all when low; walking, a glad
		# companion has a spring in its step.
		var lively := float(_carry["liveliness"])
		var bounce := sin(_time * 2.4 * lerpf(0.8, 1.3, clampf(lively - 0.4, 0.0, 1.0))) * 0.6 * lively
		if moving:
			bounce = -_stride.lift(_form_sheet) * float(_carry["spring"]) * clampf(spd / 60.0, 0.0, 1.0)   # up only while its paws are
		var pose := rest_pose()
		self_modulate = _coat_modulate() * (_rest_dim() if pose == "" else Color.WHITE)
		if pose != "":
			facing = _rest_pose.facing
			bounce = 0.0
		PalSprite.draw(self, _form_tex, {
			"pose": pose,
			"pose_frame": _rest_pose.frame() if pose != "" else 0,
			"look": facing,
			"speed": spd,
			"time": _time,
			"bounce": bounce * (1.0 - float(_cfg.get("listen", {}).get("freeze", 0.6)) * _listen_vis),
			"squash": _squash(),
			"tilt": _listen_tilt(),
			"reverse": backing and velocity.dot(facing) < 0.0,
			"stride": _stride,
			"offset": Vector2(0.0, -_perch_shown),
		}, _form_sheet)
		_draw_emotes()
		_draw_point_alert()
		return
	var expr: Dictionary = _cfg.get("expression", {})
	var arousal01 := clampf((_mood_a + 1.0) * 0.5, 0.0, 1.0)
	var pos_valence := clampf(_mood_v, 0.0, 1.0)   # only positive valence reads as "happy"
	var neg_valence := clampf(-_mood_v, 0.0, 1.0)  # withdrawn → tucked tail, drooping ears
	var wag_range: Array = expr.get("tail_wag_rate", [3.0, 11.0])
	var wag_rate := lerpf(float(wag_range[0]), float(wag_range[1]), arousal01)
	var wag_amp := pos_valence * float(expr.get("tail_wag_amp", 0.9)) * (0.4 + 0.6 * arousal01)
	var ear_offset := float(expr.get("ear_droop", 3.0)) * neg_valence - float(expr.get("ear_raise", 4.0)) * pos_valence * (0.5 + 0.5 * arousal01)
	var bounce_range: Array = expr.get("idle_bounce_gain", [0.6, 2.2])
	var bounce_gain := lerpf(float(bounce_range[0]), float(bounce_range[1]), arousal01)
	# Identity RESTING LOOK: a slow bias toward the companion's grown self, layered onto the
	# mood-derived pose (see CompanionLook / _apply_look). Subtle and additive — a curious
	# companion rests with ears a touch perked and eyes carried higher, an energetic one with a
	# livelier idle and a little resting tail-life, a clingy one softer. Applied BEFORE the
	# detector freeze below so an on-point companion still freezes regardless of temperament.
	ear_offset -= _look_ear
	bounce_gain += _look_bounce
	wag_amp = maxf(wag_amp, _look_wag)
	# The detector "point": as the point eases in, freeze the idle body language — a still body and a
	# stiff (un-wagging) tail, the classic on-point hold — and prick the ears forward (a negative
	# ear_offset raises/forwards them). Driven by the EASED _point_vis so the pose glides on/off.
	var det: Dictionary = _cfg.get("detector", {})
	var freeze := 1.0 - float(det.get("point_freeze", 0.85)) * _point_vis
	wag_amp *= freeze
	bounce_gain *= freeze
	ear_offset -= float(det.get("point_ear_forward", 5.0)) * _point_vis
	# Listening: ears prick forward and the idle body language stills, gently (it never stops the body).
	var lis: Dictionary = _cfg.get("listen", {})
	ear_offset -= float(lis.get("ear_forward", 5.0)) * _listen_vis
	var lfreeze := 1.0 - float(lis.get("freeze", 0.6)) * _listen_vis
	wag_amp *= lfreeze
	bounce_gain *= lfreeze
	# Direction toward the rock it senses, in the actor's local space (the node isn't rotated, so the
	# world-delta is the local-delta). VectorActor leans the upper body this way while pointing.
	var point_dir := Vector2.ZERO
	if _point_vis > 0.001:
		point_dir = (_point_pos - position).normalized()
	# Expressive pixel-art rig (e.g. the foxlike-kit sheet): the same mood signals drive a
	# wagging tail, perking/drooping ears and an idle bounce, just rendered as sprite layers.
	if _sprite_tex != null:
		# Emergent coat warmth on the pixel rig: there's no per-pixel recolor path, so warm the
		# whole sprite via the node's self_modulate — a gentle warm/bright tint that only appears
		# at a high bond. White (no tint) until then; the warm delta brightens-and-warms toward it.
		self_modulate = _coat_modulate() * _rest_dim()
		CompanionSprite.draw(self, _sprite_tex, {
			"facing": facing,
			"speed": velocity.length(),
			"time": _time,
			"squash": _squash(),
			"wag_rate": wag_rate,
			"wag_amp": wag_amp,
			"ear_offset": ear_offset,
			"bounce_gain": bounce_gain,
			"body_scale": _look_scale,
		}, cfg)
		_draw_emotes()
		_draw_point_alert()
		return
	VectorActor.draw(self, _style, {
		"facing": facing,
		"speed": velocity.length(),
		"time": _time,
		"squash": _squash(),
		"body_color": _warm_coat(WorldData.to_color(cfg.get("body", [0.56, 0.62, 0.86]))),
		"accent_color": WorldData.to_color(cfg.get("accent", [0.34, 0.37, 0.54])),
		"radius": 9.0 * _look_scale,
		"ears": true,
		"eye_offset": _eye_offset + Vector2(0.0, -_look_eye),
		"width": float(cfg.get("width", 1.0)),
		"tail": true,
		"wag_rate": wag_rate,
		"wag_amp": wag_amp,
		"ear_offset": ear_offset,
		"bounce_gain": bounce_gain,
		"point": _point_vis,
		"point_dir": point_dir,
	})
	_draw_emotes()
	_draw_point_alert()


## The lying-down pose's squash: a low, curled-up body that rises and falls with a slow breath.
func _rest_squash() -> float:
	if _rest_vis < 0.001 or rest_pose() != "":   # it's drawn lying down
		return 0.0
	return _rest_vis * (-0.30 + 0.025 * sin(_time * 1.3))


## A gentle dimming while it dozes (the node's self_modulate; white when awake).
func _rest_dim() -> Color:
	var k := 1.0 - 0.16 * _rest_vis
	return Color(k, k, 1.0 - 0.10 * _rest_vis, 1.0)


## A slow head-cock while listening, for the animal forms (their flat sheets have no ears to prick): the
## whole sprite rocks a few hundredths of a radian, in proportion to how clearly it hears.
func _listen_tilt() -> float:
	if _listen_vis <= 0.01:
		return 0.0
	var lis: Dictionary = _cfg.get("listen", {})
	return sin(_time * TAU * float(lis.get("tilt_rate", 0.45))) * float(lis.get("tilt", 0.07)) * _listen_vis


## The detector "!" — floats over the companion's head while it's stopped and pointing at a hidden
## salamander, at FULL opacity (it's a discrete event, not a proximity readout). Driven by the eased
## _point_vis so it fades in/out cleanly with the pose but holds full while on-point. Not the one-shot
## _emotes queue — it holds for exactly as long as the point does, then releases. Presentation only.
func _draw_point_alert() -> void:
	if _point_vis <= 0.01:
		return
	var alpha := _point_vis                    # eases to full (1.0) during the hold, fades on release
	var scale := 0.85 + 0.5 * _point_vis
	var bob := sin(_time * 6.0) * 1.2 * _point_vis  # a little excited quiver while it holds
	EmoteGlyphs.draw(self, "alert", Vector2(0.0, _head_y(-30.0) + bob), alpha, scale)


## A height above the companion (a glyph's anchor, tuned for a wolf-sized body whose head tops its cell at row 3)
## brought down to the head of a smaller animal form (a rabbit or a little bird is drawn smaller in its art, and
## may be scaled by its "size" in data/pals.json), so emotes sit just over it instead of floating far above.
func _head_y(full_y: float) -> float:
	if _form_tex == null:
		return full_y
	if _drawn_live():
		return anchor("top").y + full_y + 21.0   # over its head, wherever this pose has it
	# `full_y` was tuned over a head 21 px up (a 32 px cell, its bottom 8 px below the origin, the head at row 3)
	return anchor("top").y + (full_y + 21.0) * float(_form_sheet.get("size", 1.0))


## Render the floating emotes: each fades in fast, drifts upward, then fades out, drawn
## above the companion's head. Pure presentation over the brain-supplied cue.
func _draw_emotes() -> void:
	for e in _emotes:
		var life := maxf(float(e["life"]), 0.0001)
		var p := clampf(float(e["age"]) / life, 0.0, 1.0)
		var fade_in := clampf(p / 0.15, 0.0, 1.0)
		var fade_out := 1.0 - clampf((p - 0.6) / 0.4, 0.0, 1.0)
		var alpha := fade_in * fade_out
		var rise := _head_y(-18.0) - p * 16.0
		var pop := 0.7 + 0.5 * clampf(p / 0.25, 0.0, 1.0)
		EmoteGlyphs.draw(self, String(e["kind"]), Vector2(0.0, rise), alpha, pop)


## The sheet the companion is drawing its animal from right now, read-only: { tex, sheet } (the PalSprite layout),
## or {} when no form is worn. For things that draw the SAME animal elsewhere: Lanternfold's shadow on the screen.
func form_sheet_info() -> Dictionary:
	if _form_tex == null:
		return {}
	return { "tex": _form_tex, "sheet": _form_sheet }


## Read-only, for a REFLECTION of this companion (Stillglass's mirror lake): the animal sheet it wears and
## how its pose looks right now. { tex, sheet, look, speed, time }; empty when no animal is worn (the
## procedural rig has no sheet to mirror).
func reflection_pose() -> Dictionary:
	if _form_tex == null:
		return {}
	if _drawn_live():
		return { "tex": _live.texture(), "sheet": _live.sheet(), "look": _look_dir, "speed": 0.0, "time": _time }
	var facing := velocity.normalized() if velocity.length() > 6.0 else _look_dir
	var pose := rest_pose()
	return { "tex": _form_tex, "sheet": _form_sheet, "look": facing if pose == "" else _rest_pose.facing, "speed": velocity.length(),
		"time": _time, "stride": _stride, "pose": pose, "pose_frame": _rest_pose.frame() if pose != "" else 0 }
