class_name CompanionActions
## The library of things the companion can DO, and the interface they share. This
## replaces the old companion_drives.gd. The decisive change is that an action now only
## ever reasons about ITSELF: it scores its own desire from perception + its own state +
## its own config, and never reaches into another action's math. (The old WanderDrive
## recomputed FollowDrive's entire eager+leash formula to find a score "crossover" — the
## exact coupling that made the brain hard to grow. That is gone: Wander now keeps to its
## OWN range and yields to Follow purely through the arbiter's bands + commitment.)
##
## All cross-action concerns — priority, tie-breaks, anti-jitter, interruption — live in
## CompanionArbiter, not here. So adding an action (cook, farm, run an errand) is: write
## one self-contained CompanionAction, give it a band, declare its considerations in
## companion.json. Nothing existing needs to change.
##
## An action is a small stateful object:
##   tick(delta)                       advance always-running timers
##   score(perception, self, cfg, rng) its OWN desire to act now (0 = don't bid); may
##                                     latch internal state when it decides to start
##   act(perception, self, cfg, rng, delta) only the winner is asked; returns the intent
##                                     { behavior, move_target, desired_speed, look_at, reactions }
##   commitment(cfg)                   how hard it resists being abandoned right now, in
##                                     desire units (default = a small anti-jitter nudge; a
##                                     committed beat returns a large value so it finishes)
##
## SEAM — player COMMANDS (not built): a future order ("go run an errand") slots in as one
## CompanionAction on the reserved `command` band (above interrupt), whose score() bids
## only while a command is queued and whose commitment() is large until it's done. Because
## the arbiter compares band first, it would preempt even Investigate with no arbiter change.
## The intended entry point is CompanionBrain.issue_command(...).
##
## SEAM — multi-step / long-running TASKS (not built): the interface already suffices — an
## action owns its own tick()+state, so a RunErrandAction would hold its own sub-step
## machine exactly as WanderAction holds PAUSE/ROAM today. The convention is: take the
## reserved `task` band, and return a large commitment() during a critical step and the base
## nudge at safe checkpoints, so a command or Investigate can still break in but idle chatter
## can't. (Commitment is also where a future graded danger-era salience would generalize.)


## A-4, A LOOK BEFORE IT GOES: how long a deliberate beat (going ahead, its favourite place, a
## greeting) stands first, and where it looks meanwhile: at the place, then back at you.
## The comfort bubble past the follow distance, inside which Follow only pulls gently: wide when
## fresh (follow_deadzone), tighter with bond (follow_deadzone_bonded), so a bonded companion
## drifts back to your side sooner. Without the bonded value it is the same at every bond.
static func comfort_bubble(cfg: Dictionary, bond: float) -> float:
	var wide := float(cfg.get("follow_deadzone", 0.0))
	return lerpf(wide, float(cfg.get("follow_deadzone_bonded", wide)), clampf(bond, 0.0, 1.0))


## How fast to follow. The old rule alone (walk until run_distance behind, then run) made a
## companion at your side trail a walking player by 120 to 170 px, falling back and sprinting up
## in turn. With bond it now MATCHES your pace instead: your speed, plus a little for every px it
## is behind its place (steady.pace_gain, up to steady.catch_up_speed), starting from a slack that shrinks with bond
## (run_distance fresh, so a fresh one is unchanged; steady.pace_slack bonded).
static func follow_speed(cfg: Dictionary, perception: Dictionary, bond: float) -> float:
	var dist: float = perception["dist_to_player"]
	var pv := (perception.get("player_velocity", Vector2.ZERO) as Vector2).length()
	var run := maxf(float(cfg["run_speed"]), pv * 1.08)   # it can always outrun you, even with a spring in your step
	var run_at := float(cfg.get("run_distance", cfg.get("follow_far", 200.0)))
	var speed := run if dist > run_at else float(cfg["walk_speed"])
	var st: Dictionary = cfg.get("steady", {})
	if not bool(st.get("enabled", false)) or not st.has("pace_slack") or pv < float(st.get("walking_speed", 20.0)):
		return speed
	var slack := lerpf(run_at, float(st["pace_slack"]), clampf(bond, 0.0, 1.0))
	var behind := dist - float(perception.get("follow_near", 0.0)) - slack
	if behind <= 0.0:
		return speed
	var top := lerpf(run, float(st.get("catch_up_speed", run)), clampf(bond, 0.0, 1.0))
	return maxf(speed, minf(top, pv + behind * float(st.get("pace_gain", 1.0))))


static func look_first(cfg: Dictionary) -> float:
	var st: Dictionary = cfg.get("steady", {})
	return float(st.get("look_first", 0.0)) if bool(st.get("enabled", false)) else 0.0


static func look_first_at(cfg: Dictionary, left: float, place: Vector2, player_pos: Vector2) -> Vector2:
	var total := maxf(float(cfg.get("steady", {}).get("look_first", 0.0)), 0.001)
	return place if left / total > float(cfg.get("steady", {}).get("look_back_at", 0.4)) else player_pos


static func make_all(cfg: Dictionary, rng: RandomNumberGenerator) -> Array:
	# Array order breaks exact ties in the arbiter (earlier wins), which is why Follow is
	# listed before Wander: the leash backstop should never lose a coin-flip to a roam.
	var bands: Dictionary = cfg.get("arbiter", {}).get("bands", {})
	var b_auto := int(bands.get("autonomous", 1))
	var b_social := int(bands.get("social", 2))
	var b_interrupt := int(bands.get("interrupt", 4))
	var b_command := int(bands.get("command", 5))
	return [
		ComeAction.new(b_command),
		PetAction.new(b_command),
		SeekAction.new(b_command),
		VisitAction.new(b_command),
		GuideAction.new(b_command),
		InvestigateAction.new(b_interrupt),
		AnticipateAction.new(b_social),
		RecallAction.new(b_social),
		WantAction.new(b_social),
		ComposeAction.new(b_social),
		WayAction.new(b_social),
		TryAction.new(b_social),
		CheckInAction.new(cfg, rng, b_social),
		LeadAction.new(cfg, b_social),
		FollowAction.new(b_auto),
		RestAction.new(b_auto),
		FriskAction.new(b_auto),
		WanderAction.new(cfg, rng, b_auto),
		IdleAction.new(cfg, rng, b_auto),
	]


## The interface + safe defaults so an action only overrides what it needs.
class CompanionAction extends RefCounted:
	var id := ""
	var band := 0
	var behavior := ""

	func tick(_delta: float) -> void:
		pass

	func score(_perception: Dictionary, _s: CompanionSelf, _cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		return 0.0

	func act(_perception: Dictionary, _s: CompanionSelf, _cfg: Dictionary, _rng: RandomNumberGenerator, _delta: float) -> Dictionary:
		return {}

	# How strongly this action resists being abandoned RIGHT NOW, in desire units, while it's
	# the one running. The arbiter adds it to this action's own desire, so a SAME-band rival
	# must clear desire + commitment to take over — graded "commitment inertia" that replaces
	# the old fixed commit_bonus and the binary interruptible() flag both. The default is the
	# small universal anti-jitter nudge; a committed beat overrides this to return much more
	# (commit_bonus + committed_inertia) so it finishes rather than being yanked at a score
	# crossover. Higher BANDS still preempt regardless — commitment is within-band only.
	## M-3: which of its own behaviours this is right now, for learning what you answer warmly
	## ("" when it isn't one of them). See PlayerModel.answer / liking.
	func liking_key() -> String:
		return ""

	func commitment(cfg: Dictionary) -> float:
		return float(cfg.get("arbiter", {}).get("commit_bonus", 0.0))

	# This action's declared considerations from companion.json, or [] if none.
	func _considerations(cfg: Dictionary) -> Array:
		return cfg.get("actions", {}).get(id, {}).get("considerations", [])


## Player-triggered curiosity: something the player did nearby caught its attention — the
## sacred "it noticed what I did" beat. The NOTICE is instant (it perks and turns to look),
## but coming over is a CONSIDERED choice, not a reflex: it pauses for a beat to weigh it up,
## then sometimes ambles over and sometimes doesn't. The pause and the odds of going both
## scale with bond — a fresh companion hesitates longer and often stays put; a bonded one
## barely pauses and reliably comes — with appeal and current mood tipping the marginal calls
## (a loved find, or a bright/energized mood, makes it readier to go). Even fully bonded a
## slight delay remains, so coming over always reads as a live decision. On a cooldown so a
## flurry of pokes doesn't spam it. On the interrupt band, so it preempts any autonomous beat;
## carries a large commitment while it lasts (consider AND approach) so the beat reads as deliberate.
class InvestigateAction extends CompanionAction:
	var _active := false
	var _target := Vector2.ZERO
	var _linger := 0.0
	var _cooldown := 0.0
	var _just_triggered := false
	# The hesitation: while considering, it stands and looks but doesn't move; _will_approach is
	# the (bond/appeal/mood-weighted) decision rolled when it first notices.
	var _considering := false
	var _consider_timer := 0.0
	var _will_approach := false

	func _init(band_value: int) -> void:
		id = "investigate"
		band = band_value
		behavior = "curious"

	func tick(delta: float) -> void:
		_cooldown = maxf(0.0, _cooldown - delta)

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		# Not in the middle of a trick (L-14): worlds point things out to it too, and it's busy with you.
		if perception["has_interaction"] and _cooldown <= 0.0 and not _active and not s.tries.running():
			_active = true
			_target = perception["interaction_point"]
			# Notice now; decide whether/when to actually go during the pause that follows.
			_considering = true
			var cc: Dictionary = cfg.get("curiosity_consider", {})
			_consider_timer = lerpf(float(cc.get("delay_low", 1.3)), float(cc.get("delay_high", 0.4)), s.bond)
			_will_approach = float(perception.get("investigate_roll", 0.0)) < _approach_chance(perception, s, cfg, cc)
			# Set the admiring linger now, while the thing's appraised appeal is still in
			# perception — it lingers longer over a thing it likes. Only spent once it actually
			# goes (the engage branch counts it down), so the pause doesn't eat into it.
			var la: Array = cfg.get("appraisal", {}).get("linger_appeal", [1.0, 1.0])
			var appeal := float(perception.get("interaction_appeal", 1.0))
			_linger = float(cfg["curiosity_linger"]) * lerpf(float(la[0]), float(la[1]), appeal)
			_just_triggered = true
			_cooldown = float(cfg["curiosity_cooldown"])
		return 1.0 if _active else 0.0

	# The odds of coming over: bond is the primary axis; a tempting thing (appeal) and a
	# bright/energized mood nudge it up, a dull thing or a withdrawn mood down. Clamped to a
	# probability. Weights are small so bond stays dominant — appeal and mood only tip the
	# marginal calls (and mood's random walk gives the decision its day-to-day variability).
	func _approach_chance(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, cc: Dictionary) -> float:
		var base := lerpf(float(cc.get("approach_low", 0.35)), float(cc.get("approach_high", 1.0)), s.bond)
		var neutral := float(cfg.get("appraisal", {}).get("neutral", 0.5))
		var appeal := float(perception.get("interaction_appeal", neutral))
		var chance := base
		chance += (appeal - neutral) * float(cc.get("appeal_weight", 0.5))
		chance += s.mood_valence * float(cc.get("valence_weight", 0.15))
		chance += s.mood_arousal * float(cc.get("arousal_weight", 0.15))
		return clampf(chance, 0.0, 1.0)

	func commitment(cfg: Dictionary) -> float:
		# A look in progress is a committed beat, so it reads as deliberate, not a twitch.
		if _active:
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func act(perception: Dictionary, _s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var reactions: Array = []
		if _just_triggered:
			reactions.append("perk")
			_just_triggered = false
		var companion_pos: Vector2 = perception["companion_pos"]
		var move_target := companion_pos
		var speed := 0.0
		if _considering:
			# Pause and weigh it up — stand still, keep looking at the thing.
			_consider_timer -= delta
			if _consider_timer <= 0.0:
				_considering = false
				if not _will_approach:
					_active = false  # considered it, decided to stay put
		else:
			# Decided to go: amble over, then admire until the linger runs out.
			_linger -= delta
			if companion_pos.distance_to(_target) > float(cfg["curiosity_stop_distance"]):
				move_target = _target
				speed = float(cfg["walk_speed"])
			if _linger <= 0.0:
				_active = false
		return {
			"behavior": behavior,
			"move_target": move_target,
			"desired_speed": speed,
			"look_at": _target,
			"reactions": reactions,
		}


## Its own idea to come say hi — the heart of feeling attended-to during the independent,
## pre-bond phase. It sets off only when it ISN'T already close and the player is in reach;
## how eager it is fades with the bond (by then Follow keeps it at your side). On the
## social band, above the autonomous beats, so a visit it decides to make wins over
## following/wandering; carries a large commitment while the visit is underway so it commits to it.
class CheckInAction extends CompanionAction:
	var _cooldown := 0.0
	var _active := false
	var _target := Vector2.ZERO
	var _linger := 0.0
	var _just_triggered := false

	func _init(cfg: Dictionary, rng: RandomNumberGenerator, band_value: int) -> void:
		id = "checkin"
		band = band_value
		behavior = "checkin"
		# Stagger the first possible visit so it isn't an instant lurch on spawn.
		_cooldown = _roll_interval(cfg, rng)

	func tick(delta: float) -> void:
		_cooldown = maxf(0.0, _cooldown - delta)

	func commitment(cfg: Dictionary) -> float:
		# A visit underway is committed, so it follows through instead of half-turning back.
		if _active:
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, rng: RandomNumberGenerator) -> float:
		var far := float(cfg["follow_far"])
		if _active:
			# Player walked out of reach mid-visit: give up, let Follow's leash take over.
			if perception["dist_to_player"] > far:
				_active = false
				_cooldown = _roll_interval(cfg, rng)
				return 0.0
			return 1.0
		if _cooldown > 0.0 or s.tries.running():
			return 0.0
		# Window elapsed: queue the next one regardless, then maybe set off now.
		_cooldown = _roll_interval(cfg, rng)
		var dist: float = perception["dist_to_player"]
		var near: float = perception["follow_near"]
		# Only worth a visit when not already close, and only if the player is in reach.
		if dist <= near or dist > far:
			return 0.0
		# How likely it is to bother right now: eager when fresh, fading to ~0 once bonded;
		# keener the further away; coloured by how sociable this companion is. The SHAPE of
		# each axis is authored as considerations in companion.json (defaults to a plain
		# product, reproducing the old pull * distance * clinginess).
		var inputs := {
			"checkin_pull": lerpf(float(cfg.get("checkin_pull_low", 1.0)), float(cfg.get("checkin_pull_high", 0.0)), s.bond),
			"dist_factor": clampf((dist - near) / maxf(far - near, 1.0), 0.0, 1.0),
			"clinginess": CompanionTraits.value(s, cfg, "clinginess"),
		}
		var specs := _considerations(cfg)
		var chance: float
		if specs.is_empty():
			chance = inputs["checkin_pull"] * inputs["dist_factor"] * inputs["clinginess"]
		else:
			chance = CompanionConsiderations.product(CompanionConsiderations.appeals(specs, inputs))
		if rng.randf() >= chance:
			return 0.0
		_active = true
		_target = perception["player_pos"]
		_linger = float(cfg.get("checkin_linger", 2.5))
		_just_triggered = true
		return 1.0

	func act(perception: Dictionary, _s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var reactions: Array = []
		if _just_triggered:
			reactions.append("perk")
			reactions.append("look")
			_just_triggered = false
		# Head toward where the player IS now, not where they were when it set off.
		_target = perception["player_pos"]
		var companion_pos: Vector2 = perception["companion_pos"]
		var move_target := companion_pos
		var speed := 0.0
		if companion_pos.distance_to(_target) > float(cfg.get("checkin_stop_distance", 80.0)):
			move_target = _target
			speed = float(cfg["walk_speed"])
		else:
			# Arrived: settle in to say hi for a moment, then the visit ends.
			_linger -= delta
			if _linger <= 0.0:
				_active = false
		return {
			"behavior": behavior,
			"move_target": move_target,
			"desired_speed": speed,
			"look_at": _target,
			"reactions": reactions,
		}

	func _roll_interval(cfg: Dictionary, rng: RandomNumberGenerator) -> float:
		var window: Array = cfg.get("checkin_interval", [14.0, 26.0])
		return rng.randf_range(float(window[0]), float(window[1]))


## Stay with the player: trail behind, strolling when just behind, hustling when far.
## Desire is eagerness (rises with the bond, coloured by clinginess) PLUS a distance leash
## past the bond-scaled comfort distance. A comfort-bubble deadzone keeps it from rigidly
## snapping to one trailing point. Stateless — the arbiter's commitment bonus gives it
## whatever hysteresis it needs, so it carries no anti-jitter logic of its own.
class FollowAction extends CompanionAction:
	func _init(band_value: int) -> void:
		id = "follow"
		band = band_value
		behavior = "follow"

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		var dist: float = perception["dist_to_player"]
		var near := float(perception["follow_near"])
		# A-4 (steadier): while you are walking, a bonded companion KEEPS PACE: it goes on
		# following inside its comfort distance instead of stopping the instant it catches up
		# (which made it stop, potter off and chase again every few seconds).
		var st: Dictionary = cfg.get("steady", {})
		var pace := 0.0
		if bool(st.get("enabled", false)) and (perception.get("player_velocity", Vector2.ZERO) as Vector2).length() >= float(st.get("walking_speed", 20.0)):
			pace = lerpf(0.0, float(st.get("keep_pace", 2.0)), s.bond)
		if dist <= near:
			return pace
		var eager_high := float(cfg.get("follow_eager_high", 5.0))
		# Inside the comfort bubble just past the comfort distance, pull only gently so the
		# autonomous beats can win and the companion mills about instead of snapping rigid.
		var deadzone := CompanionActions.comfort_bubble(cfg, s.bond)
		if dist <= near + deadzone:
			return maxf(pace, lerpf(0.0, eager_high * 0.25, s.bond))
		# Eagerness rises with the bond and is coloured by the clinginess trait.
		var eager := lerpf(float(cfg.get("follow_eager_low", 5.0)), eager_high, s.bond)
		eager = CompanionTraits.apply_mult(eager, { "trait": "clinginess", "lo": 0.8, "hi": 1.2 }, s, cfg)
		var far := float(cfg["follow_far"])
		var over := clampf((dist - near) / maxf(far - near, 1.0), 0.0, 1.0)
		var leash := over * float(cfg.get("follow_leash", 0.0))
		return eager + leash

	func act(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator, _delta: float) -> Dictionary:
		var speed := CompanionActions.follow_speed(cfg, perception, s.bond)
		return {
			"behavior": behavior,
			"move_target": perception["follow_point"],
			"desired_speed": speed,
			"look_at": perception["player_pos"],
			"reactions": [],
		}


## Its own life — the engine of the independent, pre-bond phase. It moseys to a little
## spot, pauses to look around, then picks somewhere new. A PAUSE/ROAM machine: PAUSE bids
## nothing (Idle owns the beat), ROAM bids the bond-scaled roam score (high when fresh,
## fading as you bond). Crucially it roams only within its OWN range (wide when fresh, snug
## when bonded) and abandons a target the player has dragged out of that range — it never
## consults Follow's scoring; it just yields its band to Follow when it stops bidding. A
## roam is a COMMITTED beat (see commitment()): once set off its large commitment keeps the
## same-band Follow from out-bidding it, only a higher band breaks in — so it finishes its
## excursion (or gives up because you left) rather than getting yanked at the score crossover.
class WanderAction extends CompanionAction:
	enum { PAUSE, ROAM }
	var _state := PAUSE
	var _pause_timer := 0.0
	var _target := Vector2.ZERO
	var _linger := 0.0
	var _just_set_off := false
	# Stuck-guard bookkeeping: the body's position last act() and how long it's been
	# trying-but-failing to make headway toward a roam target (see act()).
	var _prev_pos := Vector2.ZERO
	var _has_prev := false
	var _stuck := 0.0
	# L-7: how new this world is to it (1 never been, 0 old ground). On new ground it ranges a little
	# wider and sets off sooner; where it has been often it potters as it always did.
	var _newness := 0.0
	# A-1: its needs bend the roam (how far when tired or curious, how soon it sets off again).
	var _alive := false
	var _need_pause := 1.0

	func _init(cfg: Dictionary, rng: RandomNumberGenerator, band_value: int) -> void:
		id = "wander"
		band = band_value
		behavior = "wander"
		# Start on a pause so the very first frame is calm, not a lurch into motion.
		_pause_timer = _roll_pause(cfg, rng, 0.0, 0.5)

	func tick(delta: float) -> void:
		# Count down toward the next roam only while paused; the roam's own linger is
		# advanced in act(), so it never elapses unseen while another action holds control.
		if _state == PAUSE:
			_pause_timer = maxf(0.0, _pause_timer - delta)

	# A roam is a COMMITTED BEAT: while ROAM it returns a large commitment, so the same-band
	# Follow can't out-bid it and yank it off mid-excursion. This is what kills the
	# wander<->follow limit cycle — without it, Follow unseats a roam at the score crossover,
	# the companion's own motion re-crosses the threshold, and it paces in a shell around the
	# player. The inertia must exceed any same-band rival's plausible desire, so the roam is
	# released only by its own state (the give-up check in score() drops to PAUSE / bids 0
	# when the player leaves the target behind), never by a desire crossover — that
	# state-based release is what stops the cycle from simply re-forming at a higher threshold.
	# A strictly higher band (a look, a visit, a future command) still preempts. While PAUSED
	# we're idle and carry only the base nudge.
	func liking_key() -> String:
		return "roam" if _state == ROAM else ""

	func commitment(cfg: Dictionary) -> float:
		if _state == ROAM:
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, rng: RandomNumberGenerator) -> float:
		_newness = float(perception.get("world_newness", 0.0))
		_alive = bool(cfg.get("alive", {}).get("enabled", false))
		_need_pause = (s.needs.pause_scale() if _alive else 1.0) * s.feelings.carry("pause") * s.you.manner("pause")
		# A-4 (steadier): a bonded companion stays put by you longer between potters.
		var st0: Dictionary = cfg.get("steady", {})
		if bool(st0.get("enabled", false)):
			_need_pause *= lerpf(1.0, float(st0.get("bonded_pause", 1.0)), clampf(s.bond, 0.0, 1.0))
		if _state == ROAM:
			# Give up a target the player has dragged out of our OWN reachable range (range
			# + a slack margin, seeded from the comfort bubble so a small drift never trips
			# it). Then pause and bid nothing — the arbiter hands the band to Follow, which
			# is now the keener bid, with no need to know Follow's formula.
			var slack := float(cfg.get("roam_slack", CompanionActions.comfort_bubble(cfg, s.bond)))
			if _target.distance_to(perception["player_pos"]) > _wander_range(s, cfg) + slack:
				_state = PAUSE
				_pause_timer = _roll_pause(cfg, rng, s.bond, CompanionTraits.value(s, cfg, "energy"))
				return 0.0
			return _roam_score(s, cfg)
		# A-4 (steadier): while you are walking, a bonded companion's wish to roam builds much more
		# slowly (tick() already took the full delta; give most of it back).
		var st: Dictionary = cfg.get("steady", {})
		if _pause_timer > 0.0 and bool(st.get("enabled", false)):
			var back := 0.0
			if (perception.get("player_velocity", Vector2.ZERO) as Vector2).length() >= float(st.get("walking_speed", 20.0)):
				back = 1.0 - lerpf(1.0, float(st.get("walking_roam_rate", 0.25)), clampf(s.bond, 0.0, 1.0))
			# The pause is time spent settled: it doesn't run down while it is still on its way
			# back to you from the last roam (or it would be off again the moment it arrived).
			if float(perception["dist_to_player"]) > float(perception.get("follow_near", 0.0)) + CompanionActions.comfort_bubble(cfg, s.bond):
				back = 1.0
			_pause_timer += float(perception.get("delta", 0.0)) * back
		# Paused: ready to set off once the timer elapses and the player is close enough
		# that wandering, not following, is the thing to be doing.
		if _pause_timer <= 0.0 and perception["dist_to_player"] <= float(cfg["follow_far"]):
			_target = _pick_target(perception, s, rng, cfg)
			_state = ROAM
			_linger = 0.0
			_just_set_off = true
			_has_prev = false
			_stuck = 0.0
			return _roam_score(s, cfg)
		return 0.0

	func act(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var reactions: Array = []
		if _just_set_off:
			reactions.append("look")
			if rng.randf() < CompanionTraits.value(s, cfg, "energy") * 0.4:
				reactions.append("hop")
			_just_set_off = false

		var companion_pos: Vector2 = perception["companion_pos"]
		var move_target := companion_pos
		var speed := 0.0
		if companion_pos.distance_to(_target) > float(cfg["curiosity_stop_distance"]):
			move_target = _target
			speed = float(cfg["walk_speed"])
			# Stuck-guard. A roam target can land somewhere genuinely unreachable — beyond
			# the border treeline, deep in a pond, past the map edge. The BODY routes
			# around ordinary walls on its own now (the view's NavAgent, see the "nav"
			# block in companion.json), so this guard is the brain-level GIVE-UP for
			# targets no route can reach: if we mean to walk yet barely move for a moment,
			# abandon the roam and pause rather than grinding forever. wander_stuck_time is
			# tuned LONGER than nav's stuck_time, so the body always gets its repair
			# attempt (a re-plan) in before we give up on the destination. (Pure
			# self-observation, so the brain stays geometry-blind: it reads its own
			# position each frame, never the world's solids.)
			if _has_prev:
				var moved := companion_pos.distance_to(_prev_pos)
				var expected := float(cfg["walk_speed"]) * delta
				if moved < expected * float(cfg.get("wander_stuck_fraction", 0.3)):
					_stuck += delta
				else:
					_stuck = 0.0
			_prev_pos = companion_pos
			_has_prev = true
			if _stuck >= float(cfg.get("wander_stuck_time", 0.5)):
				_state = PAUSE
				_pause_timer = _roll_pause(cfg, rng, s.bond, CompanionTraits.value(s, cfg, "energy"))
				move_target = companion_pos
				speed = 0.0
		else:
			_linger += delta
			if _linger >= float(cfg.get("wander_linger", 2.5)):
				_state = PAUSE
				_pause_timer = _roll_pause(cfg, rng, s.bond, CompanionTraits.value(s, cfg, "energy"))

		return {
			"behavior": behavior,
			"move_target": move_target,
			"desired_speed": speed,
			"look_at": _target,
			"reactions": reactions,
		}

	# How strongly a self-directed roam competes: high at low bond, fading toward your side
	# as the bond deepens (kept above 0 so a bonded companion still potters).
	func _roam_score(s: CompanionSelf, cfg: Dictionary) -> float:
		return lerpf(float(cfg.get("wander_score_low", 7.0)), float(cfg.get("wander_score_high", 2.0)), s.bond)

	# The companion's OWN roaming range around the player: wide when fresh (roam_radius),
	# shrinking toward a floor (wander_min_radius) as the bond grows, with an energetic
	# companion using a touch more of it. No reference to Follow — anti-jitter is the
	# arbiter's job now, not a hand-computed crossover.
	func _wander_range(s: CompanionSelf, cfg: Dictionary) -> float:
		var wide := float(cfg.get("roam_radius", 90.0))
		var snug := float(cfg.get("wander_min_radius", wide))
		var r := lerpf(wide, snug, clampf(s.bond, 0.0, 1.0))
		r *= lerpf(0.8, 1.25, CompanionTraits.value(s, cfg, "energy"))
		r = clampf(r, snug, wide) * lerpf(1.0, float(cfg.get("memory", {}).get("new_world_range", 1.0)), _newness)
		# M-3: and by how you seem (it keeps with you when you hurry), and whether you like it off roaming.
		return r * (s.needs.range_scale() if _alive else 1.0) * s.feelings.carry("range") * s.you.manner("range") * s.you.liking("roam")

	# Where to potter off to, within our own range: a standing prop if a curious companion
	# fancies it, otherwise an interesting patch of nearby ground.
	func _pick_target(perception: Dictionary, s: CompanionSelf, rng: RandomNumberGenerator, cfg: Dictionary) -> Vector2:
		var player_pos: Vector2 = perception["player_pos"]
		var radius := _wander_range(s, cfg)
		# Social referencing — the player-cue bias: when bonded, often go potter over to
		# whatever the player is attending to, so your focus gradually steers where it
		# explores (the cozy version of "leading it through content", no command needed).
		# Strictly BOND-GATED — a fresh companion ignores the cue — and scaled by signal
		# strength. Pre-rolled die, so no action-RNG draw. This stays layered ON TOP of the
		# independent target logic below, which never switches off (anti-mirroring).
		if bool(perception.get("has_attended", false)) and s.bond > 0.0:
			var cue_chance := s.bond * float(perception.get("attention_strength", 0.0)) * float(cfg.get("attention", {}).get("cue_weight", 0.8))
			if float(perception.get("cue_roll", 1.0)) < cue_chance:
				return perception["attended_object"]
		if perception["has_poi"] and perception["nearest_poi"].distance_to(player_pos) <= radius:
			if rng.randf() < CompanionTraits.value(s, cfg, "curiosity"):
				return perception["nearest_poi"]
		var angle := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(radius * 0.1, radius)
		return player_pos + Vector2(cos(angle), sin(angle)) * dist

	# L-12: it has just done something else of its own, so it needn't potter off for a while (and any roam that broke
	# into is forgotten).
	func put_off(seconds: float) -> void:
		_state = PAUSE
		_pause_timer = maxf(_pause_timer, seconds)

	# How long before it next sets off by itself: what's left of its pause, or of its look about where it has got to.
	func staying_for(cfg: Dictionary) -> float:
		return _pause_timer if _state == PAUSE else maxf(0.0, float(cfg.get("wander_linger", 2.5)) - _linger)

	# Seconds to stand about before the next roam: a base window, stretched as the bond
	# grows (bonded -> ranges less) and shortened for an energetic companion.
	func _roll_pause(cfg: Dictionary, rng: RandomNumberGenerator, bond: float, energy: float) -> float:
		var window: Array = cfg.get("roam_pause", [1.5, 4.0])
		var base := rng.randf_range(float(window[0]), float(window[1]))
		var bond_stretch := lerpf(1.0, float(cfg.get("roam_pause_bond_scale", 2.0)), clampf(bond, 0.0, 1.0))
		var energy_scale := lerpf(1.4, 0.6, clampf(energy, 0.0, 1.0))
		return base * bond_stretch * energy_scale * lerpf(1.0, float(cfg.get("memory", {}).get("new_world_pause", 1.0)), _newness) * _need_pause


## The baseline pause beat: stand, breathe, glance back at the player (clinginess), look
## around now and then, hop when energetic. The lowest of the autonomous beats — it wins
## whenever nothing else is bidding, filling the quiet moments.
class IdleAction extends CompanionAction:
	var _look_timer := 0.0
	var _look_at := Vector2.ZERO
	var _has_look := false

	func _init(cfg: Dictionary, rng: RandomNumberGenerator, band_value: int) -> void:
		id = "idle"
		band = band_value
		behavior = "idle"
		_look_timer = _roll_interval(cfg, rng)

	func _roll_interval(cfg: Dictionary, rng: RandomNumberGenerator) -> float:
		var interval: Array = cfg["idle_look_interval"]
		return rng.randf_range(float(interval[0]), float(interval[1]))

	func score(_perception: Dictionary, _s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		return float(cfg.get("actions", {}).get("idle", {}).get("weight", 1.0))

	func act(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var companion_pos: Vector2 = perception["companion_pos"]
		var player_pos: Vector2 = perception["player_pos"]
		var reactions: Array = []

		_look_timer -= delta
		if _look_timer <= 0.0:
			_look_timer = _roll_interval(cfg, rng)
			if rng.randf() < CompanionTraits.value(s, cfg, "clinginess"):
				_look_at = player_pos
			else:
				_look_at = companion_pos + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * 48.0
			# Social referencing: the glance sometimes lands on whatever the PLAYER is
			# attending to instead. A low BOND FLOOR means even a fresh companion flicks its
			# eyes there now and then (curiosity-driven), looking more as you bond. Uses the
			# pre-rolled referencing die, so the action RNG stream above is untouched.
			if bool(perception.get("has_attended", false)):
				var ac: Dictionary = cfg.get("attention", {})
				var strength := float(perception.get("attention_strength", 0.0))
				var glance_chance := strength * lerpf(float(ac.get("glance_floor", 0.35)), 1.0, s.bond) * CompanionTraits.value(s, cfg, "curiosity") * float(ac.get("glance_gain", 1.0))
				if float(perception.get("glance_roll", 1.0)) < glance_chance:
					_look_at = perception["attended_object"]
			_has_look = true
			reactions.append("look")
			if rng.randf() < CompanionTraits.value(s, cfg, "energy") * 0.5:
				reactions.append("hop")

		return {
			"behavior": behavior,
			"move_target": companion_pos,
			"desired_speed": 0.0,
			"look_at": _look_at if _has_look else player_pos,
			"reactions": reactions,
		}


## The player's CALL / whistle — the implementation of the reserved `command` band. A whistle
## is a BID for attention, not a guaranteed summon, and it leans on the same two axes the whole
## game is built around: distance and bond. First DISTANCE gates it — beyond hear_radius the
## companion simply can't hear you, so the call no-ops (it never reaches across the whole map;
## if it has wandered off you may have to go to it). When it does hear, it ACKNOWLEDGES — stands,
## looks over and perks for a beat, with a small mood lift from being noticed — and only THEN,
## by BOND, decides whether to come: a fresh companion usually just acknowledges and carries on,
## a bonded one reliably comes running. So the call's power grows with the relationship, the same
## arc as the follow-distance tightening. On the command band, so the acknowledgment preempts any
## autonomous beat; calling never grows bond (a whistle isn't earned discovery). Once it arrives
## it doesn't park at the call spot and bolt — it ESCORTS you, sticking close and following while
## you move, drifting back to its own life only a beat after you settle (so you can whistle it
## along on the way somewhere).
class ComeAction extends CompanionAction:
	enum { ACK, COME, ESCORT }
	var _active := false
	var _phase := ACK
	var _ack_timer := 0.0
	var _will_come := false
	var _just_triggered := false
	var _escort_timer := 0.0
	var _flourish: WayRunner = null   # L-12: what it always does when it has come

	func _init(band_value: int) -> void:
		id = "come"
		band = band_value
		behavior = "come"

	func commitment(cfg: Dictionary) -> float:
		# A call in progress (acknowledging, or on its way over) is a committed beat, so it
		# follows through rather than being yanked by an autonomous urge mid-acknowledgment.
		if _active:
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		if String(perception.get("command", "")) != "":
			_flourish = null
		if String(perception.get("command", "")) == "come" and not _active:
			var come: Dictionary = cfg.get("come", {})
			# Out of earshot: it can't hear you, so the whistle does nothing at all.
			if float(perception["dist_to_player"]) > float(come.get("hear_radius", 900.0)):
				return 0.0
			# Heard: latch and acknowledge first; the mood lifts at being called whether or not
			# it then comes. Decide the come/stay outcome now (bond-gated, mood-nudged).
			_active = true
			_phase = ACK
			_ack_timer = float(come.get("ack_pause", 0.5))
			_just_triggered = true
			_will_come = float(perception.get("command_roll", 1.0)) < _come_chance(s, come)
			s.apply_command_ack(cfg)
		return 1.0 if _active else 0.0

	# Odds it actually comes once it has heard you: bond is the axis, with a small mood nudge so a
	# bright/energized companion is a touch readier. Clamped to a probability.
	func _come_chance(s: CompanionSelf, come: Dictionary) -> float:
		var chance := lerpf(float(come.get("chance_low", 0.1)), float(come.get("chance_high", 1.0)), s.bond)
		chance += s.mood_valence * float(come.get("valence_weight", 0.0))
		chance += s.mood_arousal * float(come.get("arousal_weight", 0.0))
		return clampf(chance, 0.0, 1.0)

	func act(perception: Dictionary, _s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var come: Dictionary = cfg.get("come", {})
		var companion_pos: Vector2 = perception["companion_pos"]
		var player_pos: Vector2 = perception["player_pos"]
		var move_target := companion_pos
		var speed := 0.0
		var reactions: Array = []
		if _just_triggered:
			# The instant "I heard you" beat: perk and turn toward the player.
			reactions.append("perk")
			reactions.append("look")
			_just_triggered = false
		var stop_distance := float(come.get("stop_distance", 48.0))
		if _phase == ACK:
			# Hold a beat to acknowledge, standing and looking at the player.
			_ack_timer -= delta
			if _ack_timer <= 0.0:
				if _will_come:
					_phase = COME
				else:
					_active = false  # acknowledged, but chose to stay its own course
		elif _phase == COME:
			# Coming over: run to the player, then a happy arrival hop, and fall in beside you.
			if companion_pos.distance_to(player_pos) > stop_distance:
				move_target = player_pos
				speed = float(cfg["run_speed"])
			else:
				reactions.append("hop")
				reactions.append("look")
				_escort_timer = float(come.get("stay", 3.0))
				_phase = ESCORT
				# L-12: it has come; and if it has a habit of its own about coming, now is when.
				var ways: Dictionary = perception.get("way_facts", {})
				if not ways.is_empty():
					if not bool(perception.get("player_busy", false)):   # (sitting down calls it over too)
						_s.ways.note("call", 1.5)
					_flourish = _s.ways.flourish(ways)
		elif _flourish != null:
			var out := _s.ways.play(_flourish, delta, perception["way_facts"])
			if not out.is_empty() and companion_pos.distance_to(player_pos) <= float(cfg.get("run_distance", 160.0)):
				if String(out["behavior"]) == "way":
					out["behavior"] = behavior
				return out
			_flourish = null
		else:
			# ESCORT: stick close and travel with you. Stay near (run if you've pulled ahead,
			# walk if just trailing), keep facing you. The window refreshes while you're moving,
			# so it accompanies you the whole way; once you settle it counts down and only then
			# drifts back to its own life — it doesn't bolt the instant it arrives.
			var dist := companion_pos.distance_to(player_pos)
			if dist > stop_distance:
				move_target = player_pos
				speed = float(cfg["run_speed"]) if dist > float(cfg.get("run_distance", 160.0)) else float(cfg["walk_speed"])
			if bool(perception.get("player_moving", false)):
				_escort_timer = float(come.get("stay", 3.0))
			else:
				_escort_timer -= delta
			if _escort_timer <= 0.0 or bool(perception.get("lie_down", false)):   # (L-12: you've sat down: it's to lie down)
				_active = false
		return {
			"behavior": behavior,
			"move_target": move_target,
			"desired_speed": speed,
			"look_at": player_pos,
			"reactions": reactions,
		}


## A deliberate PET when you're right beside it — also on the command band, sharing the
## issue_command channel ("pet"), self-gated on distance. What it does is BOND-dependent: a
## bonded companion leans in (a step toward you, a heart, a warm mood lift and a small,
## un-grindable bond gain); a fresh, wary one often SHIES a little away instead (a startle step
## back, a tiny mood dip, no bond) — it doesn't trust you yet. So petting a stranger is a gamble
## and petting a friend is reliably sweet: the relationship is the mechanic. The accept/shy
## outcome rides the pre-rolled pet_roll on the dedicated command stream (no action-RNG draw).
class PetAction extends CompanionAction:
	var _active := false
	var _accept := false
	var _timer := 0.0
	var _just_triggered := false
	var _step_target := Vector2.ZERO
	var _running_up := 0.0   # L-14: seconds it has left to come in close for it, when you caught it at play

	func _init(band_value: int) -> void:
		id = "pet"
		band = band_value
		behavior = "pet"

	func commitment(cfg: Dictionary) -> float:
		if _active:
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		if String(perception.get("command", "")) == "pet" and not _active:
			var pet: Dictionary = cfg.get("pet", {})
			var dist := float(perception["dist_to_player"])
			# L-14: while it's playing with you it dodges about, so it needn't be right at your hand: it comes in for it.
			var playing := bool(perception.get("playing", false))
			# Only a pet you can actually reach lands; out of range the order silently no-ops.
			if dist > (float(cfg.get("tries", {}).get("pet_reach", 210.0)) if playing else float(pet.get("range", 56.0))):
				return 0.0
			_running_up = 2.5 if playing and dist > 36.0 else 0.0
			_active = true
			_timer = float(pet.get("duration", 1.0))
			_just_triggered = true
			# Welcome it, or shy away? Bond is the axis, via the pre-rolled die.
			var accept_chance := lerpf(float(pet.get("accept_low", 0.25)), float(pet.get("accept_high", 1.0)), s.bond)
			_accept = playing or float(perception.get("pet_roll", 1.0)) < accept_chance
			# Where it ends up: a small step TOWARD you if welcomed, a startle step BACK if not.
			var companion_pos: Vector2 = perception["companion_pos"]
			var player_pos: Vector2 = perception["player_pos"]
			var toward := player_pos - companion_pos
			if toward.length() < 1.0:
				toward = Vector2.RIGHT
			toward = toward.normalized()
			var step := float(pet.get("step", 14.0))
			_step_target = companion_pos + (toward * step if _accept else -toward * step)
			if _accept:
				s.pet(cfg)
				s.ways.note("pet", 1.5)   # L-12: and once it has been petted, whatever it always does then
				s.ways.tell("pet")
			else:
				s.pet_rebuff(cfg)
		return 1.0 if _active else 0.0

	func act(perception: Dictionary, _s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var companion_pos: Vector2 = perception["companion_pos"]
		var player_pos: Vector2 = perception["player_pos"]
		var reactions: Array = []
		if _running_up > 0.0:
			_running_up = _running_up - delta if companion_pos.distance_to(player_pos) > 34.0 else 0.0
			_step_target = companion_pos
			return { "behavior": behavior, "move_target": player_pos, "desired_speed": float(cfg["run_speed"]), "look_at": player_pos, "reactions": reactions }
		if _just_triggered:
			reactions.append("love" if _accept else "perk")
			_just_triggered = false
		var move_target := companion_pos
		var speed := 0.0
		# Ease the little lean-in / shy-away over the beat, then settle and release.
		if companion_pos.distance_to(_step_target) > 2.0:
			move_target = _step_target
			speed = float(cfg["walk_speed"])
		_timer -= delta
		if _timer <= 0.0:
			_active = false
		return {
			"behavior": behavior,
			"move_target": move_target,
			"desired_speed": speed,
			"look_at": player_pos,
			"reactions": reactions,
		}


## Companion-LED discovery — the companion's OWN initiative to take YOU somewhere. The deepest
## partnership beat: it stops reacting to you and instead picks an appealing, still-novel prop,
## beckons, and leads you to it, glancing back to check you're following, then presents the find
## with a delight and a shared-discovery bond/mood bump. Reserved for a FULLY bonded companion
## (leading you to share something is what a partner who completely trusts you does). On the
## social band with a CheckIn-like spacing — but DETERMINISTIC throughout (deterministic interval,
## nearest qualifying prop, no dice), so it draws no action RNG and leaves the seeded suite
## byte-identical. Gives up gracefully if you don't follow. A large commitment while underway so
## the trek reads as deliberate; a player look or command (higher band) still breaks in.
class LeadAction extends CompanionAction:
	enum { BECKON, TRAVEL, ARRIVE }
	var _cooldown := 0.0
	var _active := false
	var _phase := BECKON
	var _target := Vector2.ZERO
	var _target_id := ""
	var _target_appeal := 0.5
	var _just_triggered := false
	var _beckon_timer := 0.0
	var _glance_timer := 0.0
	var _glancing := false
	var _glance_left := 0.0
	var _patience := 0.0
	var _linger := 0.0
	var _presented := false

	func _init(cfg: Dictionary, band_value: int) -> void:
		id = "lead"
		band = band_value
		behavior = "lead"
		# An initial delay so it never leads on spawn. Deterministic (no rng) by design.
		_cooldown = float(cfg.get("lead", {}).get("interval", 40.0))

	func tick(delta: float) -> void:
		if not _active:
			_cooldown = maxf(0.0, _cooldown - delta)

	func liking_key() -> String:
		return "lead" if _active else ""

	func commitment(cfg: Dictionary) -> float:
		if _active:
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		if _active:
			return 1.0
		if _cooldown > 0.0 or s.tries.running():
			return 0.0
		var lead: Dictionary = cfg.get("lead", {})
		# Window elapsed: re-arm the spacing regardless (deterministic), then maybe set off.
		_cooldown = float(lead.get("interval", 40.0))
		# Only a FULLY bonded companion leads; only to a prop it likes and that's still novel.
		if s.bond < float(lead.get("min_bond", 1.0)):
			return 0.0
		if not bool(perception.get("has_poi", false)):
			return 0.0
		# M-3: if you tend to follow it has to like the thing a little less to lead you there; if you
		# tend not to, a little more.
		if float(perception.get("nearest_poi_appeal", 0.0)) * s.you.liking("lead") < float(lead.get("min_appeal", 0.6)):
			return 0.0
		if float(perception.get("nearest_poi_novelty", 0.0)) < float(lead.get("min_novelty", 0.5)):
			return 0.0
		# Set off: beckon first.
		_active = true
		_phase = BECKON
		_target = perception["nearest_poi"]
		_target_id = String(perception.get("nearest_poi_id", ""))
		_target_appeal = float(perception.get("nearest_poi_appeal", 0.5))
		_beckon_timer = float(lead.get("beckon_time", 0.8))
		_glance_timer = 0.0
		_glancing = false
		_patience = 0.0
		_presented = false
		_just_triggered = true
		return 1.0

	func act(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var lead: Dictionary = cfg.get("lead", {})
		var companion_pos: Vector2 = perception["companion_pos"]
		var player_pos: Vector2 = perception["player_pos"]
		var move_target := companion_pos
		var speed := 0.0
		var look_at := _target
		var reactions: Array = []
		if _just_triggered:
			reactions.append("perk")
			reactions.append("look")
			_just_triggered = false
		match _phase:
			BECKON:
				# Stand and call you over before setting off.
				look_at = player_pos
				_beckon_timer -= delta
				if _beckon_timer <= 0.0:
					_phase = TRAVEL
			TRAVEL:
				# Give up gracefully if you don't keep up for a while.
				if player_pos.distance_to(companion_pos) > float(lead.get("follow_check_distance", 320.0)):
					_patience += delta
				else:
					_patience = 0.0
				if _patience >= float(lead.get("patience", 4.0)):
					_active = false
					s.expects.note("come:lead", 0.0)   # M-2: you didn't follow
				elif _glancing:
					# Paused to look back and check you're coming.
					look_at = player_pos
					_glance_left -= delta
					if _glance_left <= 0.0:
						_glancing = false
						_glance_timer = 0.0
				elif companion_pos.distance_to(_target) <= float(lead.get("stop_distance", 40.0)):
					_phase = ARRIVE
					_linger = float(lead.get("present_linger", 2.0))
				else:
					# Walk toward the find; periodically stop to glance back.
					move_target = _target
					speed = float(cfg["walk_speed"])
					_glance_timer += delta
					if _glance_timer >= float(lead.get("glance_interval", 1.5)):
						_glancing = true
						_glance_left = float(lead.get("glance_pause", 0.5))
			ARRIVE:
				look_at = _target
				if not _presented:
					reactions.append("delight")
					s.record_led_discovery(_target_id, _target_appeal, cfg)
					s.came_along("lead")   # M-3: you came
					s.expects.note("come:lead", 1.0)
					_presented = true
				_linger -= delta
				if _linger <= 0.0:
					_active = false
		return {
			"behavior": behavior,
			"move_target": move_target,
			"desired_speed": speed,
			"look_at": look_at,
			"reactions": reactions,
		}


## The player's "GO LOOK" — sending the companion off to SEARCH on its own. The spine of the Ruin:
## you don't steer it to a spot, you DELEGATE, and it ranges out under its own agency, truth-blind
## (it never learns where the hidden plate is — the world tells it nothing). The controller is the
## referee that watches the sweep and, when it brings the companion near a buried plate, uncovers
## the plate and re-commands "settle" with the now-revealed point. So Seek has two faces caught off
## the same command channel: "seek" starts the sweep; "settle" (carrying a command_point) turns the
## sweep into a walk-over-and-stand. On the command band so it preempts autonomous living; a large
## commitment while underway so a stray urge can't yank it off the search. The sweep is bond-
## flavoured — a bonded companion ranges wider and with intent, a fresh one mills in tight, fidgety
## hops — so how well the search goes IS the relationship, the same arc as the salamander tell. It
## searches OUTWARD FROM THE PLAYER, so where you stand softly biases where it looks (accompaniment,
## never a leash). Releasing after the settle-hold lets Follow resume; a latched slab stays open.
## A fruitless sweep isn't a trap: the SEARCH times out (seek.search_seconds) and gives up on its own,
## and a whistle ("come") or a pet breaks it off early — so a "go look" that finds nothing always ends.
class SeekAction extends CompanionAction:
	enum { SEARCH, GO, HOLD }
	var _active := false
	var _phase := SEARCH
	var _target := Vector2.ZERO   # current sweep waypoint (SEARCH) or the settle point (GO/HOLD)
	var _dwell := 0.0             # sniff pause at a reached sweep waypoint
	var _hold_left := 0.0
	var _settle_stop := -1.0   # a settle's own arrival distance (command_meta.stop), or -1 for the usual
	var _settle_speed := 0.0   # a settle's own pace (command_meta.speed), or 0 for the walk speed
	var _just_triggered := false
	var _arrived := false
	# How long the current SEARCH sweep has left before it gives up. A search that never noses
	# near a plate would otherwise range forever (the controller only ever interrupts it with a
	# "settle" once the nose finds something); this backstop lets it quit and return to its own
	# life instead of getting stuck out there. Counted down in act() during SEARCH only.
	var _search_left := 0.0
	# Per-WAYPOINT patience: the closest we've come to the current sweep target, and how long we've
	# gone without improving on it. In a maze a swept point can sit behind a wall the geometry-blind
	# brain can't see — the NavAgent then only ever routes a partial path and the body grinds back and
	# forth against that wall until the whole search times out. When progress stalls, we abandon this
	# spot and sweep somewhere else instead of fixating on the wall.
	var _wp_best := INF
	var _wp_time := 0.0

	func _init(band_value: int) -> void:
		id = "seek"
		band = band_value
		behavior = "seek"

	func commitment(cfg: Dictionary) -> float:
		if _active:
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, rng: RandomNumberGenerator) -> float:
		var command := String(perception.get("command", ""))
		if command == "seek":
			# Start (or restart) the sweep — head off to nose around.
			_active = true
			_phase = SEARCH
			_dwell = 0.0
			_arrived = false
			_just_triggered = true
			_settle_stop = -1.0
			_settle_speed = 0.0
			_search_left = float(cfg.get("seek", {}).get("search_seconds", 14.0))
			_wp_best = INF
			_wp_time = 0.0
			_target = _pick_sweep(perception, s, cfg, rng)
		elif command == "settle":
			# Go to (and stand on) a specific point: the controller pointing us at a revealed plate after
			# a search, OR a directed step in the Cistern carry (fetch the light, then bring it to the
			# brazier). Latches on its own — no prior "seek" needed — so the carry can drive it standalone.
			var pt: Variant = perception.get("command_point")
			if pt is Vector2:
				_active = true
				_phase = GO
				_target = pt
				_arrived = false
				# How close counts as there: command_meta.stop (the Paired Hall asks for ON the plate), else
				# the usual curiosity stop, which keeps it from shoving into a solid thing like the brazier.
				var smeta: Variant = perception.get("command_meta", {})
				_settle_stop = float((smeta as Dictionary).get("stop", -1.0)) if smeta is Dictionary else -1.0
				_settle_speed = float((smeta as Dictionary).get("speed", 0.0)) if smeta is Dictionary else 0.0
		elif _active and _phase == SEARCH and (command == "come" or command == "pet"):
			# Called off mid-search: yield the command band so the whistle (or a pet) can take over.
			# Without this the search's large commitment out-bids a same-band Come in the arbiter, so a
			# fruitless "go look" would ignore your whistle and stay stuck — this is the "Call rescues it"
			# path. Only while SEARCHING: a "settle" (found it, or a Cistern/Hall carry-hold) isn't a
			# search and shouldn't be interruptible this way.
			_active = false
		return 1.0 if _active else 0.0

	func act(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var seek: Dictionary = cfg.get("seek", {})
		var companion_pos: Vector2 = perception["companion_pos"]
		var move_target := companion_pos
		var speed := 0.0
		var reactions: Array = []
		if _just_triggered:
			reactions.append("perk")
			reactions.append("look")
			_just_triggered = false
		var stop := float(cfg.get("curiosity_stop_distance", 30.0))
		match _phase:
			SEARCH:
				# Sweep: walk to a waypoint, pause to sniff, pick the next. The controller will
				# interrupt with "settle" the moment the sweep noses near the hidden plate.
				_search_left -= delta
				if _search_left <= 0.0:
					# Searched long enough with nothing turning up — give up and let its own life
					# (Follow) resume, rather than ranging out here forever. The controller notices
					# the search ended and tells the player.
					_active = false
					reactions.append("look")
				elif companion_pos.distance_to(_target) > stop:
					move_target = _target
					speed = float(cfg["walk_speed"])
					# Watch progress toward this waypoint. While we keep getting closer, keep going;
					# once a wall stalls us (no gain for waypoint_patience seconds), give up on this
					# spot and sweep elsewhere — pure self-observation, no knowledge of the wall.
					var d := companion_pos.distance_to(_target)
					if d < _wp_best - float(seek.get("progress_eps", 4.0)):
						_wp_best = d
						_wp_time = 0.0
					else:
						_wp_time += delta
						if _wp_time >= float(seek.get("waypoint_patience", 2.0)):
							_target = _pick_sweep(perception, s, cfg, rng)
							_wp_best = INF
							_wp_time = 0.0
							reactions.append("look")
				else:
					_dwell += delta
					if _dwell >= float(seek.get("sniff_pause", 0.7)):
						_dwell = 0.0
						_target = _pick_sweep(perception, s, cfg, rng)
						_wp_best = INF
						_wp_time = 0.0
						reactions.append("look")
			GO:
				# Amble the last bit onto the revealed plate.
				if _settle_stop >= 0.0:
					stop = _settle_stop
				if companion_pos.distance_to(_target) > stop:
					move_target = _target
					speed = _settle_speed if _settle_speed > 0.0 else float(cfg["walk_speed"])
				else:
					_phase = HOLD
					_hold_left = float(seek.get("hold_seconds", 3.0))
					if not _arrived:
						reactions.append("love")  # found it!
						_arrived = true
			HOLD:
				# Settle ON the plate so the referee registers the weight; just stand and breathe,
				# then release back to its own life (the latched slab stays raised).
				move_target = _target
				_hold_left -= delta
				if _hold_left <= 0.0:
					_active = false
		return {
			"behavior": behavior,
			"move_target": move_target,
			"desired_speed": speed,
			"look_at": _target,
			"reactions": reactions,
		}

	# A fresh sweep waypoint: a point out around the PLAYER (so where you stand biases the search),
	# at a reach that grows with bond — a bonded companion searches wider and with purpose, a fresh
	# one keeps it tight and fidgety. Pure geometry; it never consults where the plate actually is.
	func _pick_sweep(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, rng: RandomNumberGenerator) -> Vector2:
		var seek: Dictionary = cfg.get("seek", {})
		var player_pos: Vector2 = perception["player_pos"]
		var near := float(seek.get("reach_near", 90.0))
		var far := lerpf(float(seek.get("reach_low", 180.0)), float(seek.get("reach_high", 300.0)), s.bond)
		var angle := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(near, maxf(near + 1.0, far))
		return player_pos + Vector2(cos(angle), sin(angle)) * dist


## GUIDE — the companion LEADS the way along a trail the world authored (Drifthallow's snow-hare
## tracks), one waypoint at a time. Like the Ruin's "settle", it is a controller-driven command: the
## world's referee (TracksDirector, over the pure TrailGuide) decides WHERE the next stop is and WHETHER
## the player has fallen behind, and re-issues "guide" with that point every fraction of a second; the
## brain stays world-blind. command_meta carries { hold: bool, speed: float (optional pace) }: false = walk to the point (glancing back
## now and then, as Lead does), true = stand and wait, facing you. It is a leash on nothing: the order
## LAPSES on its own when the referee stops refreshing it (guide.ttl), and a whistle ("come") or a pet
## cancels it at once, so calling your companion back always works. Rides the command band so it
## preempts autonomous life while active and yields the instant it releases. Deterministic (no rng).
class GuideAction extends CompanionAction:
	var _active := false
	var _target := Vector2.ZERO
	var _hold := false
	var _speed := 0.0          # a pace the referee asked for in command_meta.speed (0: the config's)
	var _ttl := 0.0
	var _just_triggered := false
	var _glance_timer := 0.0
	var _glancing := false
	var _glance_left := 0.0

	func _init(band_value: int) -> void:
		id = "guide"
		band = band_value
		behavior = "guide"

	func commitment(cfg: Dictionary) -> float:
		if _active:
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func tick(delta: float) -> void:
		if _active:
			_ttl -= delta
			if _ttl <= 0.0:
				_active = false   # the referee stopped refreshing us: let go of the lead

	func score(perception: Dictionary, _s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		var command := String(perception.get("command", ""))
		if command == "guide":
			var pt: Variant = perception.get("command_point")
			if pt is Vector2:
				if not _active:
					_just_triggered = true
					_glance_timer = 0.0
					_glancing = false
				_active = true
				_target = pt
				var meta: Variant = perception.get("command_meta", {})
				_hold = bool((meta as Dictionary).get("hold", false)) if meta is Dictionary else false
				_speed = float((meta as Dictionary).get("speed", 0.0)) if meta is Dictionary else 0.0
				_ttl = float(cfg.get("guide", {}).get("ttl", 0.8))
		elif _active and (command == "come" or command == "pet"):
			_active = false   # called back (or petted): yield the command band, don't resume the lead
		return 1.0 if _active else 0.0

	func act(perception: Dictionary, _s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var guide: Dictionary = cfg.get("guide", {})
		var companion_pos: Vector2 = perception["companion_pos"]
		var player_pos: Vector2 = perception["player_pos"]
		var move_target := companion_pos
		var speed := 0.0
		var look_at := _target
		var reactions: Array = []
		if _just_triggered:
			reactions.append("perk")
			_just_triggered = false
		if _hold:
			# Waiting for you: stand, face you, and let the trail go cold for a moment.
			look_at = player_pos
		elif _glancing:
			look_at = player_pos
			_glance_left -= delta
			if _glance_left <= 0.0:
				_glancing = false
				_glance_timer = 0.0
		elif companion_pos.distance_to(_target) > float(guide.get("arrive_distance", 6.0)):
			move_target = _target
			speed = _speed if _speed > 0.0 else float(guide.get("speed", cfg.get("walk_speed", 64.0)))
			_glance_timer += delta
			if _glance_timer >= float(guide.get("glance_interval", 2.5)):
				_glancing = true
				_glance_left = float(guide.get("glance_pause", 0.5))
		return {
			"behavior": behavior,
			"move_target": move_target,
			"desired_speed": speed,
			"look_at": look_at,
			"reactions": reactions,
		}


## VISIT — a DIRECTED order (I-1), now the single generalized GO-AND-PERFORM action (F-2). The player
## tapped an interactable, so the companion goes to that specific point, and on arrival either just
## "checks it out" (a bare visit — no verb) or PERFORMS the form-resolved VERB the order carries
## (e.g. a fox told to "unearth" a mound). The verb is data — it rides on command_meta.verb — so one
## command-band action covers every form's verb with no arbiter change; the WORLD EFFECT of the verb
## is applied controller-side (Ruin-referee style), keeping the brain world-effect-blind. The
## point-directed counterpart to Seek's delegated sweep: deterministic (an order always goes, no
## bond/mood gate), routed there around walls by the body's NavAgent. A whistle ("come") or a pet
## cancels it, so calling your companion back always works; a fresh "visit" retargets. It rides the
## command band, so it preempts autonomous life while active and yields the instant it releases.
class VisitAction extends CompanionAction:
	enum { GO, ARRIVE }
	var _active := false
	var _phase := GO
	var _target := Vector2.ZERO
	var _dwell_left := 0.0
	var _arrived := false
	# The verb this order performs on arrival ("" = a plain visit / acknowledge). Only shapes the
	# ARRIVE performance here — a verb reads as a little celebratory "did the thing" beat rather than
	# a bare perk. The verb's actual world change is the controller's job, not the brain's.
	var _verb := ""
	var _meta: Dictionary = {}    # "arrive" (px) and "dwell" (s), when an order wants it closer or longer (a treat)

	func _init(band_value: int) -> void:
		id = "visit"
		band = band_value
		behavior = "visit"

	func commitment(cfg: Dictionary) -> float:
		if _active:
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, rng: RandomNumberGenerator) -> float:
		var command := String(perception.get("command", ""))
		if command == "visit":
			var pt: Variant = perception.get("command_point")
			if pt is Vector2:
				_active = true
				_phase = GO
				_target = pt
				_arrived = false
				# The verb (if any) rides in command_meta; a bare visit leaves it "".
				var meta: Variant = perception.get("command_meta", {})
				_verb = String((meta as Dictionary).get("verb", "")) if meta is Dictionary else ""
				_meta = meta if meta is Dictionary else {}
		elif _active and (command == "come" or command == "pet"):
			# Called back (or petted): cancel the visit and yield the command band so Come/Pet take over
			# cleanly — otherwise the still-active visit would resume the moment they finished.
			_active = false
		return 1.0 if _active else 0.0

	func act(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var visit: Dictionary = cfg.get("visit", {})
		var companion_pos: Vector2 = perception["companion_pos"]
		var move_target := companion_pos
		var speed := 0.0
		var reactions: Array = []
		var arrive := float(_meta.get("arrive", visit.get("arrive_distance", 34.0)))
		match _phase:
			GO:
				if companion_pos.distance_to(_target) > arrive:
					move_target = _target
					speed = float(visit.get("speed", cfg.get("walk_speed", 64.0)))
				else:
					_phase = ARRIVE
					_dwell_left = float(_meta.get("dwell", visit.get("dwell_seconds", 1.4)))
					if not _arrived:
						reactions.append("perk")   # "here it is" — the acknowledge beat
						reactions.append("look")
						# Performing a verb reads as a happy "did the thing"; a bare visit just perks.
						# The verb name is also emitted so a future form-specific animation can hook it
						# (unknown reactions are ignored by the view, so this is safe today).
						if _verb != "":
							reactions.append("delight")
							reactions.append(_verb)
						_arrived = true
			ARRIVE:
				# Stand by the object, face it, breathe a beat, then let its own life resume.
				move_target = _target
				_dwell_left -= delta
				if _dwell_left <= 0.0:
					_active = false
		return {
			"behavior": behavior,
			"move_target": move_target,
			"desired_speed": speed,
			"look_at": _target,
			"reactions": reactions,
		}


## ANTICIPATION (L-2/L-3): it has a guess where you're going (perception["player_goal"], from your
## habits and your path) and shows it. Two beats, chosen once per guess on a pre-rolled die:
##   GLANCE  it keeps pace with you and looks at the thing you're heading for. Even a fresh
##           companion does this sometimes; a bonded one, nearly always.
##   GO      it trots AHEAD to the place, stops on your side of it and waits, looking back at you.
##           When you arrive it gives a pleased hop. The chance grows from nothing with bond.
## A guess from habit alone (you haven't moved yet) is acted on more with bond too. It never steers
## you: if you go somewhere else, or it has waited long enough, it simply lets the idea go and comes
## along. Any order ends it at once. On the social band, like a check-in: a chosen beat that wins
## over its own wandering and yields to a look or an order. Tuned by `anticipate` in companion.json.
class AnticipateAction extends CompanionAction:
	var _mode := ""              # "" | "glance" | "go" | "wait"
	var _goal_id := ""
	var _goal_pos := Vector2.ZERO
	var _handled_id := ""        # the guess already decided on (acted on or let pass)
	var _timer := 0.0
	var _lost := 0.0             # seconds the guess has no longer been this place
	var _empty := 0.0            # seconds with no guess at all
	var _decide_cd := 0.0
	var _go_cd := 0.0
	var _glance_cd := 0.0
	var _started := false
	var _greet := false

	func _init(band_value: int) -> void:
		id = "anticipate"
		band = band_value
		behavior = "anticipate"

	func tick(delta: float) -> void:
		_decide_cd = maxf(0.0, _decide_cd - delta)
		_go_cd = maxf(0.0, _go_cd - delta)
		_glance_cd = maxf(0.0, _glance_cd - delta)

	func liking_key() -> String:
		return "ahead" if _mode == "go" or _mode == "wait" else ""

	func commitment(cfg: Dictionary) -> float:
		if _mode == "go" or _mode == "wait":
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		var ac: Dictionary = cfg.get("anticipate", {})
		if not bool(ac.get("enabled", false)):
			return 0.0
		# An order is an order: whatever it was up to, it drops it.
		if String(perception.get("command", "")) != "":
			_end(ac, false)
			return 0.0
		var goal: Dictionary = perception.get("player_goal", {})
		var delta := float(perception.get("delta", 0.0))
		if _mode != "":
			return 1.0
		if s.tries.running():
			return 0.0   # it's busy with you
		if goal.is_empty():
			# A guess that has been gone a while may be made (and decided on) afresh.
			_empty += delta
			if _empty >= float(ac.get("forget_after", 4.0)):
				_handled_id = ""
			return 0.0
		_empty = 0.0
		var gid := String(goal["id"])
		if gid == _handled_id or _decide_cd > 0.0:
			return 0.0
		_handled_id = gid
		_decide_cd = float(ac.get("decide_cooldown", 1.5))
		var bond := clampf(s.bond, 0.0, 1.0)
		var conf := clampf(float(goal.get("confidence", 0.0)), 0.0, 1.0)
		# A guess from habit alone is trusted more as the bond deepens.
		var trust := 1.0
		if String(goal.get("source", "path")) == "habit":
			trust = lerpf(float(ac.get("habit_trust_low", 0.0)), float(ac.get("habit_trust_high", 1.0)), bond)
		var player_pos: Vector2 = perception["player_pos"]
		var companion_pos: Vector2 = perception["companion_pos"]
		var gpos: Vector2 = goal["pos"]
		var p_dist := player_pos.distance_to(gpos)
		var go_p := 0.0
		# Going ahead only makes sense if there is somewhere ahead to go, and it isn't too far.
		if _go_cd <= 0.0 and p_dist >= float(ac.get("go_min_lead", 90.0)) and p_dist <= float(ac.get("go_range", 520.0)) \
				and companion_pos.distance_to(gpos) <= float(ac.get("go_range", 520.0)) * 1.5:
			go_p = lerpf(float(ac.get("go_low", 0.0)), float(ac.get("go_high", 0.7)), bond) * conf * trust * s.you.liking("ahead")
			# Some places you pass all the time without meaning to go (the way out, right where you
			# arrived): it only goes ahead to those when habit says so, never on your path alone.
			if String(goal.get("source", "path")) == "path" and (ac.get("go_needs_habit", []) as Array).has(String(goal.get("kind", ""))):
				go_p = 0.0
		var glance_p := 0.0
		if _glance_cd <= 0.0:
			glance_p = lerpf(float(ac.get("glance_low", 0.35)), float(ac.get("glance_high", 0.9)), bond) * trust
		var roll := float(perception.get("anticipate_roll", 1.0))
		if roll < go_p:
			_mode = "go"
			_timer = float(ac.get("go_max_time", 12.0))
		elif roll < go_p + (1.0 - go_p) * glance_p:
			_mode = "glance"
			_timer = float(ac.get("glance_time", 1.4))
		else:
			return 0.0
		_goal_id = gid
		_goal_pos = gpos
		_lost = 0.0
		_started = true
		_greet = false
		return 1.0

	func act(perception: Dictionary, _s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var ac: Dictionary = cfg.get("anticipate", {})
		var reactions: Array = []
		if _started:
			reactions.append("perk" if _mode == "go" else "look")
			_started = false
		var companion_pos: Vector2 = perception["companion_pos"]
		var player_pos: Vector2 = perception["player_pos"]
		var move_target := companion_pos
		var speed := 0.0
		var look_at := _goal_pos
		_timer -= delta
		# Is the guess still this place? If it has moved on for a while, so does the companion.
		var goal: Dictionary = perception.get("player_goal", {})
		if goal.is_empty() or String(goal["id"]) != _goal_id:
			_lost += delta
		else:
			_lost = 0.0
		match _mode:
			"glance":
				# Keep pace at your side exactly as Follow would; only the eyes go to the place.
				var dist: float = perception["dist_to_player"]
				if dist > float(perception["follow_near"]):
					move_target = perception["follow_point"]
					speed = CompanionActions.follow_speed(cfg, perception, _s.bond)
				if _timer <= 0.0:
					_glance_cd = float(ac.get("glance_cooldown", 6.0))
					_mode = ""
			"go":
				# Stop a little short, on the player's side of the place, so it's there to be met.
				var toward := player_pos - _goal_pos
				var stand := _goal_pos
				if toward.length() > 1.0:
					stand = _goal_pos + toward.normalized() * float(ac.get("stand_off", 30.0))
				if companion_pos.distance_to(stand) > float(ac.get("arrive_distance", 14.0)):
					move_target = stand
					speed = float(ac.get("go_speed", 165.0))
				else:
					_mode = "wait"
					_timer = float(ac.get("wait_max", 8.0))
				if _lost > float(ac.get("patience", 2.5)) or _timer <= 0.0:
					_end(ac, false)
			"wait":
				look_at = player_pos
				if player_pos.distance_to(_goal_pos) <= float(ac.get("greet_distance", 70.0)):
					reactions.append("hop")   # you came: it knew
					_s.feelings.feel("guess_right", { "cause": "it knew", "pos": _goal_pos })
					_s.came_along("ahead", 0.5)   # M-3: you came to where it waited
					_end(ac, true)
				elif _lost > float(ac.get("patience", 2.5)) or _timer <= 0.0:
					_s.feelings.feel("guess_wrong", { "cause": "you went elsewhere", "pos": player_pos })
					_end(ac, false)
		return {
			"behavior": behavior,
			"move_target": move_target,
			"desired_speed": speed,
			"look_at": look_at,
			"reactions": reactions,
		}

	# Let the beat go. After going ahead (met or not) it doesn't do so again for a while, so it
	# reads as a moment between you, not a habit of always being in front.
	func _end(ac: Dictionary, met: bool) -> void:
		if _mode == "go" or _mode == "wait":
			_go_cd = float(ac.get("go_cooldown_met", 18.0)) if met else float(ac.get("go_cooldown", 30.0))
		_mode = ""


## L-7, MEMORY SHOWN: three small beats that come from what it remembers (CompanionMemory), each
## decided once on a pre-rolled die, on the social band like a check-in.
##   FAVOURITE  when you've stopped a while and its favourite place is near, it sometimes goes
##              there, settles and looks back at you (more often with bond). It never pulls you:
##              walk off and it comes along.
##   WARY       stepping into a spot that went sour (a pet it shied from, being left behind), it
##              sometimes stops short and looks at it for a moment, then carries on. Never a refusal.
##   MEETING    another pair's companion comes near: one it has met often, it trots over to and
##              hops; a stranger's, it tucks in on your far side and watches. In between, nothing.
## Any order ends it at once. Tuned by `memory` in companion.json.
class RecallAction extends CompanionAction:
	var _mode := ""              # "" | "fav_go" | "fav_stay" | "wary" | "greet" | "shy"
	var _pos := Vector2.ZERO
	var _other := ""
	var _timer := 0.0
	var _still := 0.0            # seconds the player has been standing still
	var _in_sour := false
	var _fav_cd := 0.0
	var _wary_cd := 0.0
	var _meet_cd := 0.0
	var _started := false
	var _arrived := false
	var _consider := 0.0         # A-4: a moment's look at the place, then at you, before it goes
	var _settle: WayRunner = null   # L-12: what it always does before it lies down
	var _lay := false

	func _init(band_value: int) -> void:
		id = "recall"
		band = band_value
		behavior = "recall"

	func tick(delta: float) -> void:
		_fav_cd = maxf(0.0, _fav_cd - delta)
		_wary_cd = maxf(0.0, _wary_cd - delta)
		_meet_cd = maxf(0.0, _meet_cd - delta)

	func commitment(cfg: Dictionary) -> float:
		if _mode != "":
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		var mc: Dictionary = cfg.get("memory", {})
		if not bool(mc.get("enabled", false)):
			return 0.0
		if String(perception.get("command", "")) != "":
			_end(mc)
			return 0.0
		var delta := float(perception.get("delta", 0.0))
		var player_pos: Vector2 = perception["player_pos"]
		var companion_pos: Vector2 = perception["companion_pos"]
		if (perception["player_velocity"] as Vector2).length() <= float(mc.get("still_speed", 12.0)):
			_still += delta
		else:
			_still = 0.0
		var sour: Dictionary = perception.get("memory_sour", {})
		var entered := not sour.is_empty() and not _in_sour
		_in_sour = not sour.is_empty()
		if _mode != "":
			# Its favourite place is only for while you're about: go, and it comes along.
			if (_mode == "fav_go" or _mode == "fav_stay") and player_pos.distance_to(_pos) > float(mc.get("favourite_leave", 380.0)):
				_end(mc)
				return 0.0
			return 1.0
		if s.tries.running():
			return 0.0
		var roll := float(perception.get("memory_roll", 1.0))
		var bond := clampf(s.bond, 0.0, 1.0)

		var meet: Dictionary = perception.get("memory_meet", {})
		if not meet.is_empty() and _meet_cd <= 0.0:
			(perception["memory_greeted"] as Dictionary)[String(meet["id"])] = true
			_meet_cd = float(mc.get("meet_cooldown", 12.0))
			var fam := clampf(float(meet.get("familiarity", 0.0)), 0.0, 1.0)
			if roll < fam * float(mc.get("greet_chance", 0.85)):
				_begin("greet", meet["pos"], float(mc.get("greet_max_time", 8.0)))
				_other = String(meet["id"])
			elif roll > 1.0 - (1.0 - fam) * float(mc.get("shy_chance", 0.6)) and fam < 0.5:
				_begin("shy", meet["pos"], float(mc.get("shy_time", 3.5)))
				_other = String(meet["id"])
		elif entered and _wary_cd <= 0.0:
			_wary_cd = float(mc.get("wary_cooldown", 40.0))
			if roll < float(sour["strength"]) * float(mc.get("wary_chance", 1.0)):
				_begin("wary", sour["pos"], float(mc.get("wary_time", 1.6)))
		else:
			var fav: Dictionary = perception.get("memory_favourite", {})
			if not fav.is_empty() and _fav_cd <= 0.0 and _still >= float(mc.get("favourite_still", 4.0)):
				_fav_cd = float(mc.get("favourite_consider", 30.0))
				var fpos: Vector2 = fav["pos"]
				if player_pos.distance_to(fpos) <= float(mc.get("favourite_reach", 320.0)) \
						and companion_pos.distance_to(fpos) >= float(mc.get("favourite_min_away", 50.0)) \
						and roll < lerpf(float(mc.get("favourite_low", 0.15)), float(mc.get("favourite_high", 0.7)), bond):
					_begin("fav_go", fpos, float(mc.get("favourite_go_max", 12.0)))
		return 1.0 if _mode != "" else 0.0

	func act(perception: Dictionary, _s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var mc: Dictionary = cfg.get("memory", {})
		var reactions: Array = []
		var companion_pos: Vector2 = perception["companion_pos"]
		var player_pos: Vector2 = perception["player_pos"]
		var move_target := companion_pos
		var speed := 0.0
		var look_at := _pos
		var out_behavior := behavior
		var arrive := float(mc.get("arrive_distance", 14.0))
		if _started:
			reactions.append("perk" if _mode == "greet" or _mode == "fav_go" else "look")
			_started = false
			# M-1: what it remembers is felt as it comes up.
			match _mode:
				"greet": _s.feelings.feel("friend", { "cause": "a companion it knows", "pos": _pos })
				"shy": _s.feelings.feel("stranger", { "cause": "a stranger", "pos": _pos })
				"wary": _s.feelings.feel("sour_place", { "cause": "a sour spot", "pos": _pos })
		_timer -= delta
		# A-4: before it sets off somewhere on purpose, it looks there, then at you.
		if _consider < 0.0:
			_consider = CompanionActions.look_first(cfg) if _mode == "fav_go" or _mode == "greet" else 0.0
		if _consider > 0.0:
			var first := CompanionActions.look_first_at(cfg, _consider, _pos, player_pos)
			_consider = maxf(0.0, _consider - delta)
			return { "behavior": behavior, "move_target": companion_pos, "desired_speed": 0.0, "look_at": first, "reactions": reactions }
		match _mode:
			"fav_go":
				if companion_pos.distance_to(_pos) > arrive:
					move_target = _pos
					speed = float(cfg["walk_speed"])
					if _timer <= 0.0:
						_end(mc)
				else:
					_mode = "fav_stay"
					_timer = float(mc.get("favourite_stay", 25.0))
					if not (perception.get("way_facts", {}) as Dictionary).is_empty():
						_settle = _s.ways.settle(float(perception["way_facts"]["roll"]))
					_s.feelings.feel("favourite", { "cause": "its favourite place" })
			"fav_stay":
				if _settle != null:
					var first := _s.ways.play(_settle, delta, perception["way_facts"])
					if not first.is_empty():
						first["reactions"] = reactions + (first["reactions"] as Array)
						return first
					_settle = null
				_s.ways.lying(not _lay)
				_lay = true
				out_behavior = "at_favourite"   # the body settles down here
				look_at = player_pos
				if _timer <= 0.0:
					_end(mc)
			"wary":
				if _timer <= 0.0:
					_end(mc)
			"greet":
				# Follow the other companion as it moves, and stop a little short of it.
				for o in perception.get("others", []):
					if String(o["id"]) == _other:
						_pos = o["pos"]
				var toward := companion_pos - _pos
				var stand := _pos
				if toward.length() > 1.0:
					stand = _pos + toward.normalized() * float(mc.get("greet_stand_off", 30.0))
				if not _arrived and companion_pos.distance_to(stand) > arrive:
					move_target = stand
					speed = float(mc.get("greet_speed", 150.0))
				elif not _arrived:
					_arrived = true
					reactions.append("hop")
					_timer = float(mc.get("greet_time", 2.0))
				if _timer <= 0.0 or _pos.distance_to(player_pos) > float(mc.get("greet_leash", 320.0)):
					_end(mc)
			"shy":
				# Tuck in on your far side from the stranger, and watch it.
				var away := player_pos - _pos
				if away.length() < 1.0:
					away = Vector2.RIGHT
				var spot := player_pos + away.normalized() * float(mc.get("shy_offset", 34.0))
				if companion_pos.distance_to(spot) > arrive:
					move_target = spot
					speed = float(cfg["walk_speed"])
				if _timer <= 0.0:
					_end(mc)
		return {
			"behavior": out_behavior,
			"move_target": move_target,
			"desired_speed": speed,
			"look_at": look_at,
			"reactions": reactions,
		}

	func _begin(mode: String, pos: Vector2, time: float) -> void:
		_mode = mode
		_pos = pos
		_timer = time
		_started = true
		_arrived = false
		_consider = -1.0   # set on the first act(), which has the config

	func _end(mc: Dictionary) -> void:
		if _mode == "fav_go" or _mode == "fav_stay":
			_fav_cd = float(mc.get("favourite_cooldown", 150.0))
		_mode = ""
		_other = ""
		_settle = null
		_lay = false


## A-1, LYING DOWN: when you've stood still long enough it comes and lies down by you. How long is
## "long enough" is its energy: a tired companion flops within seconds, a fresh one only after a
## good while. Lying there it gets its energy back, and it is up again the moment you move. On the
## autonomous band: any look, greeting or order comes first. Where it lies, which way it faces and what it does first
## are its own (L-12): one always turns round twice, another lies down against your side.
class RestAction extends CompanionAction:
	var _still := 0.0
	var _down := false
	var _time := 0.0
	var _place: Variant = null      # where it lies, its own ({}: anywhere near you), once worked out
	var _going := 0.0               # seconds it has been walking there
	var _settle: WayRunner = null   # what it does before it lies down, while it's at it
	var _settled := false
	var _acted := false
	var _away := 0.0                # seconds something else has had it since

	func _init(band_value: int) -> void:
		id = "rest"
		band = band_value
		behavior = "rest"

	func commitment(cfg: Dictionary) -> float:
		if _down or _settle != null:
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func _up() -> void:
		_still = 0.0
		_afresh()

	func _afresh() -> void:
		_down = false
		_place = null
		_going = 0.0
		_settle = null
		_settled = false

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		var al: Dictionary = cfg.get("alive", {})
		if not bool(al.get("enabled", false)):
			return 0.0
		if String(perception.get("command", "")) != "" \
				or (perception["player_velocity"] as Vector2).length() > float(al.get("still_speed", 12.0)):
			_up()
			return 0.0
		_still += float(perception.get("delta", 0.0))
		# L-12: something else had it up for a while, so it goes back to its place and lies down again.
		_away = 0.0 if _acted else _away + float(perception.get("delta", 0.0))
		_acted = false
		if _away > 1.0 and s.ways.enabled():
			_afresh()
		# M-2: where you usually stay a long while it settles in at once; where you never stay, it waits. (You've sat down
		# and it is beside you: now, L-12.)
		if _still < s.needs.rest_wait() * s.feelings.carry("rest") * s.you.manner("rest") * float(perception.get("expect_rest", 1.0)) \
				and not bool(perception.get("lie_down", false)):
			return 0.0
		if not _down and float(perception["dist_to_player"]) > float(al.get("rest_come_reach", 500.0)):
			return 0.0
		# Rested: it gets up by itself, and you'd have to stand still a good while again.
		if _down and _time >= float(al.get("rest_min", 12.0)) and s.needs.energy >= float(al.get("rest_until", 0.97)):
			_up()
			return 0.0
		return float(al.get("rest_score", 8.0))

	func act(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var al: Dictionary = cfg.get("alive", {})
		var companion_pos: Vector2 = perception["companion_pos"]
		var player_pos: Vector2 = perception["player_pos"]
		var move_target := companion_pos
		var speed := 0.0
		var out := behavior
		var ways: Dictionary = perception.get("way_facts", {})
		_acted = true
		if _place == null:
			_place = s.ways.lie_spot(ways) if not ways.is_empty() else {}
		var place: Dictionary = _place
		if not _down:
			var there := true
			if not place.is_empty():
				_going += delta
				if companion_pos.distance_to(place["pos"]) > 5.0 and _going < 6.0 and not _settled:
					there = false
					move_target = place["pos"]
			elif companion_pos.distance_to(player_pos) > float(al.get("rest_near", 70.0)) and not _settled:
				there = false
				move_target = player_pos + (companion_pos - player_pos).normalized() * float(al.get("rest_spot", 46.0))
			if not there:
				speed = float(cfg["walk_speed"])
			else:
				if not _settled:
					_settled = true
					_settle = s.ways.settle(float(ways["roll"])) if not ways.is_empty() else null
				if _settle != null:
					var first := s.ways.play(_settle, delta, ways)
					if not first.is_empty():
						return first
					_settle = null
				_down = true
				_time = 0.0
				s.ways.lying(true)
		var look_at := player_pos
		if _down:
			_time += delta
			out = "at_rest"
			s.ways.lying(false)
			if s.ways.lies_facing() == "away" and companion_pos.distance_to(player_pos) > 1.0:
				look_at = companion_pos + (companion_pos - player_pos).normalized() * 120.0
		return {
			"behavior": out,
			"move_target": move_target,
			"desired_speed": speed,
			"look_at": look_at,
			"reactions": [],
		}


## A-1, A FRISK: when the wish to play has built up and it has the energy, it tears round you in a
## loop, a hop at each end, and is itself again. The only outlet for play so far. Autonomous band.
class FriskAction extends CompanionAction:
	var _on := false
	var _angle := 0.0
	var _dir := 1.0
	var _swept := 0.0
	var _radius := 80.0
	var _timer := 0.0
	var _threshold := 0.8
	var _cd := 0.0
	var _started := false
	var _done := false
	var _round: Variant = null    # where it circles, when that isn't you (playing with another companion: food's good company)
	const STEP := 0.7

	func _init(band_value: int) -> void:
		id = "frisk"
		band = band_value
		behavior = "frisk"

	func tick(delta: float) -> void:
		_cd = maxf(0.0, _cd - delta)

	func liking_key() -> String:
		return "frisk" if _on else ""

	func commitment(cfg: Dictionary) -> float:
		if _on:
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		var al: Dictionary = cfg.get("alive", {})
		if not bool(al.get("enabled", false)):
			return 0.0
		if String(perception.get("command", "")) != "":
			_on = false
			return 0.0
		if _on:
			return float(al.get("frisk_score", 9.0))
		var play: Variant = perception.get("play")   # [centre, which way round]: somebody to play with
		if play is Array and not s.tries.running() and float(perception["dist_to_player"]) <= float(al.get("frisk_reach", 500.0)):
			var centre: Vector2 = play[0]
			var out: Vector2 = perception["companion_pos"] - centre
			_on = true
			_started = true
			_done = false
			_round = centre
			_angle = out.angle()
			_dir = float(play[1])
			_swept = 0.0
			_radius = clampf(out.length(), float(al.get("frisk_radius_min", 50.0)) * 0.6, float(al.get("frisk_radius_max", 110.0)) * 0.6)
			_timer = float(al.get("frisk_max_time", 7.0))
			return float(al.get("frisk_score", 9.0))
		# M-1: it also runs one off when it is simply glad enough (a feeling with a cause, not a timer).
		if _cd > 0.0 or s.tries.running() or (s.needs.play * s.you.liking("frisk") < _threshold and not s.feelings.wants_frisk()) or s.needs.energy < float(al.get("frisk_min_energy", 0.4)) \
				or float(perception["dist_to_player"]) > float(al.get("frisk_reach", 500.0)):
			return 0.0
		var roll := float(perception.get("needs_roll", 0.5))
		var rel: Vector2 = perception["companion_pos"] - perception["player_pos"]
		s.feelings.take_frisk()
		_on = true
		_started = true
		_done = false
		_round = null
		_angle = rel.angle()
		_dir = 1.0 if roll < 0.5 else -1.0
		_swept = 0.0
		_radius = clampf(rel.length(), float(al.get("frisk_radius_min", 50.0)), float(al.get("frisk_radius_max", 110.0)))
		_timer = float(al.get("frisk_max_time", 7.0))
		# The next one comes at a slightly different fullness, so it isn't clockwork.
		_threshold = lerpf(float(al.get("frisk_at_low", 0.7)), float(al.get("frisk_at_high", 0.95)), roll)
		return float(al.get("frisk_score", 9.0))

	func act(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var al: Dictionary = cfg.get("alive", {})
		var reactions: Array = []
		if _started:
			reactions.append("perk")
			reactions.append("hop")
			_started = false
		var companion_pos: Vector2 = perception["companion_pos"]
		var player_pos: Vector2 = perception["player_pos"] if _round == null else _round
		var target := player_pos + Vector2.from_angle(_angle + _dir * STEP) * _radius
		if companion_pos.distance_to(target) <= float(al.get("frisk_reach_point", 26.0)):
			_angle += _dir * STEP
			_swept += STEP
			target = player_pos + Vector2.from_angle(_angle + _dir * STEP) * _radius
		_timer -= delta
		if _swept >= float(al.get("frisk_turns", 1.25)) * TAU or _timer <= 0.0:
			_on = false
			_cd = float(al.get("frisk_cooldown", 20.0))
			s.needs.spend_play()
			reactions.append("hop")
		return {
			"behavior": behavior,
			"move_target": target,
			"desired_speed": float(cfg["run_speed"]) * float(al.get("frisk_speed", 1.1)),
			"look_at": target,
			"reactions": reactions,
		}


## L-6, A WANT OF ITS OWN: the body of CompanionWants (which holds every rule). When a need has
## built it asks you for something, by tugging toward a place or by stopping when it is tired,
## and does it with you if you come. Social band: a look at what you did, a pet or an order
## comes first, and the want is picked back up afterwards if that was brief.
class WantAction extends CompanionAction:
	var _was_active := false
	var _key := ""   # M-3: "show" or "rest", whichever want is open
	var _acted := false

	func _init(band_value: int) -> void:
		id = "want"
		band = band_value
		behavior = "want"

	func liking_key() -> String:
		return _key if _was_active else ""

	func commitment(cfg: Dictionary) -> float:
		if _was_active:
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		var wc: Dictionary = cfg.get("wants", {})
		if not bool(wc.get("enabled", false)) or not bool(cfg.get("alive", {}).get("enabled", false)):
			return 0.0
		var w := s.wants
		var delta := float(perception.get("delta", 0.0))
		var command := String(perception.get("command", ""))
		if command != "":
			if command == "come" and w.active():
				s.you.answer(w.kind, -1.0)   # M-3: a Call while it asks is a no
				s.expects.note("come:" + w.kind, 0.0)
			w.ordered(command)
		if w.active():
			# Something else had it last frame (a look, a pet): the want waits, for a while.
			if _was_active and not _acted:
				w.held(delta)
		elif not bool(perception.get("player_busy", false)) and not s.tries.running():
			var habits := s.habits
			var world := String(perception.get("world_id", ""))
			w.consider({
				"delta": delta,
				"player_pos": perception["player_pos"],
				"player_speed": (perception["player_velocity"] as Vector2).length(),
				"companion_pos": perception["companion_pos"],
				"bond": s.bond,
				"energy": s.needs.energy,
				"curiosity": s.needs.curiosity,
				"roll": perception.get("want_roll", 1.0),
				"roll_b": perception.get("want_roll_b", 0.0),
				"things": perception.get("places", []),
				"known": func(key: String) -> bool: return habits.knows(world, key),
				"warm": s.memory.places(),
				# M-3: what it knows of you. Something you walked past is worth showing, the kind of
				# thing you go to more so; it asks less for what you never take up, and not at all
				# while you seem to be going somewhere.
				"regard": s.you.regard,
				"taste": s.you.taste,
				"like_show": s.you.liking("show"),
				"like_rest": s.you.liking("rest"),
				# M-2: nor when you are usually off about now.
				"ask": s.you.manner("ask") * float(perception.get("expect_ask", 1.0)),
			})
		_was_active = w.active()
		if _was_active:
			_key = w.kind
		_acted = false
		return 1.0 if _was_active else 0.0

	func act(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var wc: Dictionary = cfg.get("wants", {})
		_acted = true
		var out: Dictionary = s.wants.act({
			"delta": delta,
			"player_pos": perception["player_pos"],
			"player_velocity": perception["player_velocity"],
			"companion_pos": perception["companion_pos"],
			"bond": s.bond,
			"walk_speed": float(cfg["walk_speed"]),
			"run_speed": float(cfg["run_speed"]),
		})
		var reactions: Array = (out["reactions"] as Array).duplicate()
		if out.has("arrived"):
			# It showed you something: a warm place from now on, a little bond, and the itch is scratched.
			var a: Dictionary = out["arrived"]
			s.record_led_discovery("want:" + String(a["id"]), float(wc.get("show_appeal", 0.6)), cfg)
			s.needs.curiosity = maxf(0.0, s.needs.curiosity - float(wc.get("show_spend", 0.6)))
			s.came_along("show")   # M-3: you came along
			# M-2: the less it expected you to come, the more it is felt that you did.
			s.feelings.feel("came", { "expected": s.expects.chance("come:show", 0.5), "cause": "you came", "pos": perception["player_pos"] })
			s.expects.note("come:show", 1.0)
		if bool(out.get("sigh", false)):
			reactions.append("sigh")
			s.needs.curiosity = maxf(0.0, s.needs.curiosity - float(wc.get("decline_spend", 0.2)))
			# M-1: the more often you have said no, the more it expected it, and the less it stings.
			var nos := int(s.wants.snapshot().get("declines", 1))
			# M-2: and the less it expected you to come at all (from every time it has asked).
			var no_p := 1.0 - s.expects.chance("come:" + _key, 0.5)
			s.feelings.feel("declined", { "expected": clampf(maxf(0.25 * float(nos), no_p), 0.25, 0.9), "cause": "you didn't come" })
			s.you.answer(_key, -1.0)   # M-3: and it learns you'd rather not
			s.expects.note("come:" + _key, 0.0)
		elif String(out.get("done", "")) == "rested":
			s.came_along("rest")
			s.expects.note("come:rest", 1.0)
		return {
			"behavior": String(out["behavior"]),
			"move_target": out["move_target"],
			"desired_speed": float(out["speed"]),
			"look_at": out["look_at"],
			"reactions": reactions,
		}


## M-4, COMPOSED BEHAVIOUR: in its own time it chains a few small pieces (walk to a thing, sniff it,
## call you over, show you; or come to you, circle, lie down) toward whatever need is pressing,
## coloured by its mood. The chains are searched for, not written (see CompanionComposer). Social
## band. Any order drops it at once, as does you walking on; it never starts while you seem to be
## going somewhere or while it is asking you along to something.
class ComposeAction extends CompanionAction:
	var _still := 0.0
	var _moving := 0.0
	var _came_seen := 0

	func _init(band_value: int) -> void:
		id = "compose"
		band = band_value
		behavior = "compose"

	func liking_key() -> String:
		return "compose"

	func commitment(cfg: Dictionary) -> float:
		return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		var cc: Dictionary = cfg.get("compose", {})
		var c := s.composer
		if not bool(cc.get("enabled", false)) or not c.enabled():
			return 0.0
		var delta := float(perception.get("delta", 0.0))
		c.tick(delta)
		if (perception["player_velocity"] as Vector2).length() > float(cc.get("still_speed", 12.0)):
			_moving += delta
			_still = 0.0
		else:
			_still += delta
			_moving = 0.0
		if String(perception.get("command", "")) != "":
			c.drop("ordered")
			return 0.0
		if c.active():
			# You have walked on, or it has got too far from you: it lets go and comes along.
			if _moving >= float(cc.get("walk_off", 1.5)) or float(perception["dist_to_player"]) > float(cc.get("leash", 340.0)):
				c.drop("you walked on")
				return 0.0
			return 1.0
		if not s.met or s.wants.active() or s.tries.running() or s.bond < float(cc.get("min_bond", 0.1)) \
				or _still < float(cc.get("still_min", 2.0)) or s.you.manner("ask") < 0.5 \
				or float(perception["dist_to_player"]) > float(cc.get("start_reach", 240.0)):
			return 0.0
		var cp: Vector2 = perception["companion_pos"]
		c.consider({
			"pos": cp,
			"with_you": float(perception["dist_to_player"]) <= float(cc.get("with_you", 110.0)),
			"needs": { "curiosity": s.needs.curiosity, "closeness": s.needs.closeness, "play": s.needs.play, "energy": s.needs.energy },
			"targets": perception.get("compose_targets", []),
			"walk": float(cfg["walk_speed"]),
			"come": s.expects.chance("come:compose", 0.5),
			"lift": s.feelings.shown(),
			"roll": perception.get("compose_roll", 1.0),
			"roll_b": perception.get("compose_roll_b", 0.0),
			"chance": float(cc.get("chance", 0.6)) * s.you.liking("compose"),
		})
		_came_seen = 0
		return 1.0 if c.active() else 0.0

	func act(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		var c := s.composer
		var out: Dictionary = c.act({
			"delta": delta,
			"companion_pos": perception["companion_pos"],
			"player_pos": perception["player_pos"],
			"walk_speed": float(cfg["walk_speed"]) * s.feelings.carry("pace"),
			"run_speed": float(cfg["run_speed"]),
			"where": perception.get("compose_where", {}),
		})
		# What a finished piece eased is really spent, so the next chain is about something else.
		var pieces: Dictionary = cfg.get("compose", {}).get("pieces", {})
		for d in c.take_done():
			var eases: Dictionary = (pieces.get(String(d["piece"]), {}) as Dictionary).get("eases", {})
			if eases.has("curiosity"):
				s.needs.curiosity = maxf(0.0, s.needs.curiosity - float(eases["curiosity"]))
			if eases.has("play"):
				s.needs.play = maxf(0.0, s.needs.play - float(eases["play"]))
			if eases.has("closeness") and float(perception["dist_to_player"]) <= float(cfg.get("compose", {}).get("with_you", 110.0)):
				s.needs.closeness = maxf(0.0, s.needs.closeness - float(eases["closeness"]))
		# It called you over: whether you came is learned (M-2, M-3), and felt (M-1).
		if c.came != _came_seen:
			_came_seen = c.came
			if c.came > 0:
				s.feelings.feel("came", { "expected": s.expects.chance("come:compose", 0.5), "cause": "you came to see", "pos": perception["player_pos"] })
				s.expects.note("come:compose", 1.0)
				s.came_along("compose")
			elif c.came < 0:
				s.expects.note("come:compose", 0.0)
				s.you.answer("compose", -0.4)
		return {
			"behavior": String(out["behavior"]),
			"move_target": out["move_target"],
			"desired_speed": float(out["speed"]),
			"look_at": out["look_at"],
			"reactions": out["reactions"],
		}


## L-12, A WAY OF ITS OWN: the body of CompanionWays (which holds every rule): one of its small habits, begun because
## its moment has come round or because it is passing something it can't pass. Social band, so it comes before pottering
## and following; it never starts while anything else is going on, and any order ends it.
class WayAction extends CompanionAction:
	var _acted := false
	var _key := ""

	func _init(band_value: int) -> void:
		id = "way"
		band = band_value
		behavior = "way"

	func liking_key() -> String:
		return _key

	func commitment(cfg: Dictionary) -> float:
		if _key != "":
			return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))
		return super.commitment(cfg)

	func score(perception: Dictionary, s: CompanionSelf, _cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		var ways: Dictionary = perception.get("way_facts", {})
		var w := s.ways
		var heard := _acted
		_acted = false
		if ways.is_empty() or String(perception.get("command", "")) != "":
			w.stop()
			_key = ""
			return 0.0
		var delta := float(perception.get("delta", 0.0))
		var on := w.holds(delta, ways, heard) if w.running() else w.consider(delta, ways, s.you.liking)
		_key = "way:" + w.now() if on else ""
		return 1.0 if on else 0.0

	func act(perception: Dictionary, s: CompanionSelf, _cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		_acted = true
		var out := s.ways.act(delta, perception["way_facts"])
		if out.is_empty():
			return { "behavior": behavior, "move_target": perception["companion_pos"], "desired_speed": 0.0,
				"look_at": perception["player_pos"], "reactions": [] }
		return out


## L-14, SOMETHING IT TRIES ON YOU: the body of CompanionTries (which holds every rule): a small cheeky thing it does to
## see what you'll do. Social band, like its habits, and like them it never starts while anything else is going on, and
## any order ends it; being petted or called is an answer first.
class TryAction extends CompanionAction:
	var _acted := false

	func _init(band_value: int) -> void:
		id = "try"
		band = band_value
		behavior = "try"

	func commitment(cfg: Dictionary) -> float:
		return super.commitment(cfg) + float(cfg.get("arbiter", {}).get("committed_inertia", 0.0))

	func score(perception: Dictionary, s: CompanionSelf, cfg: Dictionary, _rng: RandomNumberGenerator) -> float:
		var f: Dictionary = perception.get("try_facts", {})
		var t := s.tries
		var heard := _acted
		_acted = false
		var command := String(perception.get("command", ""))
		if f.is_empty() or command != "":
			t.answered(command)
			t.stop()
			return 0.0
		var delta := float(perception.get("delta", 0.0))
		if t.running():
			return 1.0 if t.holds(delta, f, heard) else 0.0
		if s.ways.running() or not t.consider(delta, f):
			return 0.0
		_acted = true
		var tc: Dictionary = cfg.get("tries", {})
		s.needs.play = maxf(0.0, s.needs.play - float(tc.get("spend", 0.25)))
		return 1.0

	func act(perception: Dictionary, s: CompanionSelf, _cfg: Dictionary, _rng: RandomNumberGenerator, delta: float) -> Dictionary:
		_acted = true
		var out := s.tries.act(delta, perception["try_facts"])
		if out.is_empty():
			return { "behavior": behavior, "move_target": perception["companion_pos"], "desired_speed": 0.0,
				"look_at": perception["player_pos"], "reactions": [] }
		return out
