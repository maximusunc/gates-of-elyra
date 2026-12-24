class_name RuinController
extends Node
## THE RUIN — the companion-as-actor puzzle, SHARED — lifted out of world_controller. The authoritative
## ward state lives on the SERVER (Server.RuinMechanisms, per world), so everyone present converges on one
## truth. This client only: DETECTS what its OWN companion does (search nosing near a plate; weight
## stepping on/off) and reports abstract intents to the server, then RENDERS whatever ward state the
## server echoes back (reveal the plate, raise the slab). The companion's brain stays truth-blind
## throughout — it never learns where a plate is; the local detection feeds only the intent stream and the
## body, never the mind. Also owns the descent gloom (the Cistern's puzzle dark + per-region dimming).
##
## Talks back to the host (the World) through its small public seam: show_hint, peer_count (the paired
## hall's waking tier), rebuild_solids_dropping (drop a raised slab's collider), is_daycycle_enabled
## (gloom yields to a world that animates its own day tint). No-op in worlds without a "ruin" block.

const CARRY_REACH := 38.0  # how near the companion must get to "arrive" at the source / the brazier
const HALL_REFRESH := 1.0   # seconds between re-issuing a Paired-Hall plate hold (before its hold lapses)
const HALL_HOLD := 0.5      # a Paired-Hall plate bears weight only once something has stood on it this long
const HALL_ON_R := 12.0     # how near the plate's middle our companion must stand for its weight to count
const HALL_STOP := 3.0      # a hall plate order walks the companion this near the middle (ON it, not beside it)
const HALL_NEAR := 80.0     # how far outside its walls still counts as being at the hall (its doorways)
const WEDGE_LEAD := 18.0    # how far behind the companion's feet the wedge trails while it's dragged
const WEDGE_PUSH_MAX := 9.0 # if a push stalls this long, the wedge finishes sliding onto its plate by itself
const WEDGE_SLIDE := 60.0   # px/s the wedge slides home by itself after a stalled push
const WEDGE_PACE := 38.0    # px/s the companion backs up at while it drags (slower than its walk: it's heavy)
const WEDGE_TUG := 1.4      # seconds a shape too small for the wedge tugs at it before giving up
# Ambient gloom: the screen eases toward GLOOM_DARK by the player's current region's "gloom" (0 = the
# bright Wood, rising as you descend into the ruin). CISTERN_UNLIT is the extra dark its light-ward
# chamber holds until the brazier is relit. See docs/the-ruin-narrative-and-world.md.
const GLOOM_DARK := Color(0.24, 0.28, 0.28)
const CISTERN_UNLIT := 0.88

var _host: Node
var _companion: CompanionView
var _player: PlayerView
var _world_art: WorldArt
var _day_tint: CanvasModulate
var _interactables: Array = []  # the controller's master list (shared ref), for render-index resolution

# Ward state: SERVER-AUTHORITATIVE (shared across everyone in the world). Each ward dict carries the
# per-ward geometry for our own detection plus local flags mirroring the server (found/open) and which
# intents we've already sent. Empty in worlds without a "ruin" spec block.
var _wards: Array = []
## How a friend's companion is found as drawn here (by player id): the host's presence, unless a test stands one in.
var peer_lookup: Callable = Callable()
var _seeking := false   # true while a "go look" search is out, so only a delegated sweep uncovers a plate
var _seek_armed := false  # true once we've actually seen the companion take up the search (behavior "seek")
var _gloom := 0.0
var _gloom_rect := Rect2()
var _gloom_ward: Dictionary = {}
var _region_glooms: Array = []  # [ { rect: Rect2, gloom: float } ] — per-region ambient darkness
var _region_ease := {}          # region id -> how much its gloom is eased (lit sconces; set_region_ease)
var _base_day_tint := Color.WHITE
# The Cistern's light (EmberGlow): the woken ember's glow in its bowl, and the mote your companion carries to the
# brazier. Made on the kindle; both ignore the chamber's dark. _mote_pos eases after where the mote should be.
var _ember_bowl: EmberGlow
var _ember_mote: EmberGlow
var _mote_pos := Vector2.ZERO
var _mote_fade := 0.0
var _peer_carry_t := 0.0     # seconds to the next look at whether a friend's companion has the ember
var _peer_has_ember := false


## Wire up the host seam + scene refs, and listen for the server's authoritative ward state. The Net
## connection is auto-dropped when this node is freed on a world hop, so it never duplicates.
func setup(host: Node, companion: CompanionView, player: PlayerView, world_art: WorldArt, day_tint: CanvasModulate) -> void:
	_host = host
	_companion = companion
	_player = player
	_world_art = world_art
	_day_tint = day_tint
	Net.ward_state_received.connect(_on_ward_state)


## Build the Ruin from the spec's "ruin" block, resolving render indices from the (already laid-out)
## interactables. A no-op in worlds without a "ruin" block, so every other world is untouched.
func configure(data: Dictionary, interactables: Array) -> void:
	_interactables = interactables
	_setup_ruin(data)


## Whether this world is a Ruin (drives the opening hint).
func has_wards() -> bool:
	return not _wards.is_empty()


## Whether any ward is still shut (gates the "Go look" affordance).
func has_unopened_ward() -> bool:
	return _any_ward_unopened()


## Run every frame: detect our companion's ward actions + report intents, then ease the descent gloom.
func update(delta: float) -> void:
	_update_ruin(delta)
	_update_gloom(delta)


## Build the Ruin's wards from the spec's "ruin" block: the per-ward geometry this client needs to
## DETECT its companion's actions (where the plate hides, how near to uncover/weight it, which slab it
## raises), plus local flags mirroring the server's authoritative found/open. Resolves each slab's
## render index from the interactables laid out in _setup_contents. No-op in worlds without a "ruin" block.
func _setup_ruin(data: Dictionary) -> void:
	_wards.clear()
	_seeking = false
	_seek_armed = false
	_gloom_rect = Rect2()
	_gloom_ward = {}
	_base_day_tint = _day_tint.color
	# Per-region ambient gloom (the descent dimmer): cache each region's rect + declared darkness.
	_region_glooms.clear()
	_region_ease.clear()
	for r in data.get("regions", []):
		if r.has("gloom"):
			var mn := WorldData.to_vec2(r["min"])
			_region_glooms.append({ "id": String(r.get("id", "")), "rect": Rect2(mn, WorldData.to_vec2(r["max"]) - mn), "gloom": float(r["gloom"]) })
	for wd in data.get("ruin", {}).get("wards", []):
		var slab_id := String(wd.get("slab_id", ""))
		# Decoy points (Warren-style wards): identical-looking gaps where the companion's nose says
		# "not here". Drive the which-one tell off these vs. the true plate. Empty for a plain ward.
		var decoys: Array = []
		for d in wd.get("decoys", []):
			decoys.append(WorldData.to_vec2(d))
		# Light-ward (Cistern): has a 'source' (the ember the player kindles) + a brazier + murals. The
		# carry is a directed fetch (source → plate), not a search; kindling stands in for 'uncover'.
		var is_light: bool = wd.has("source")
		var mural_idx: Array = []
		for mid in wd.get("murals", []):
			mural_idx.append(_render_index_for_id(String(mid)))
		# Paired ward (the Paired Hall): two plates that must bear weight AT ONCE. Build the plate list
		# (key → world pos + render index) for the hold logic and the per-plate glow feedback.
		var is_paired: bool = wd.has("plates")
		var plates: Array = []
		var occ_sent := {}
		for pkey in wd.get("plates", []):
			var k := String(pkey)
			plates.append({
				"key": k,
				"pos": WorldData.to_vec2(wd.get("plate_" + k, [0, 0])),
				"render": _render_index_for_id(String(wd.get("plate_" + k + "_id", ""))),
			})
			occ_sent[k] = false
		var ward := {
			"id": String(wd.get("id", "ward")),
			"plate": WorldData.to_vec2(wd.get("plate", [0, 0])),
			"uncover_r": float(wd.get("uncover_radius", 120.0)),
			"occupy_r": float(wd.get("occupy_radius", 34.0)),
			"slab_id": slab_id,
			"slab_render_index": _render_index_for_id(slab_id),
			"plate_render_index": -1,
			"hint": String(wd.get("hint", "")),
			"decoys": decoys,
			"is_light": is_light,
			"source": WorldData.to_vec2(wd.get("source", [0, 0])),
			"source_id": String(wd.get("source_id", "")),
			"ember_render_index": _render_index_for_id(String(wd.get("source_id", ""))),
			"brazier_render_index": _render_index_for_id(String(wd.get("brazier_id", ""))),
			"mural_render_indices": mural_idx,
			"region_rect": _region_rect(data, String(wd.get("region", ""))),
			"kindled": false,
			"carry_phase": "idle",
			# Paired Hall: the two plates, which plate our companion is assigned to hold, which (if any)
			# we've wedged, the occupy we've reported per plate, and the hold-refresh timer.
			"is_paired": is_paired,
			"plates": plates,
			"wedge_id": String(wd.get("wedge_id", "")),
			"wedge_forms": wd.get("wedge_forms", []) as Array,  # the shapes strong enough to drag it ([] = any)
			"assigned": "",
			"wedged": "",
			"drag": {},
			"wedge_srv": null,        # the server's wedge as last heard: null (lying free) or { plate, by, set }
			"wedge_set_t": -1.0,
			"wedge_set_sent": false,      # ours just came to rest: seconds it has lain there (we tell the server at HALL_HOLD)
			"wedge_home": Vector2.ZERO,
			"on_t": occ_sent.duplicate(),
			"occ_sent": occ_sent,
			"refresh": 0.0,
			# Local mirror of the server's authoritative state + which intents we've already sent.
			"found": false,
			"revealed": false,
			"open": false,
			"uncover_sent": false,
			"occupied_sent": false,
		}
		if is_paired:
			var we := _wedge_entry(ward)
			if not we.is_empty():
				ward["wedge_home"] = we["pos"]
		_wards.append(ward)
		# The dark chamber whose gloom we lift on lighting (the light-ward with a region).
		if is_light and (ward["region_rect"] as Rect2).get_area() > 0.0:
			_gloom_rect = ward["region_rect"]
			_gloom_ward = ward


## "Go look": send the companion off to search. _seeking gates the referee so ONLY a delegated
## sweep uncovers a plate — the companion merely trailing you past it does nothing (the search is
## the point). The brain (and bond) decide how the sweep actually goes; here we just issue it.
func try_seek() -> void:
	if _wards.is_empty() or not _any_ward_unopened():
		return
	# In the Cistern (a dark light-ward chamber), "Go look" is a CARRY, not a search: it can't do anything
	# until you've named the need and woken the ember. Gated to the chamber so it never hijacks the
	# Threshold/Warren search elsewhere.
	var lw := _active_light_ward()
	if not lw.is_empty():
		if not bool(lw["kindled"]):
			_host.show_hint("Pitch dark — your companion casts about but finds nothing to work. Something here must be lit first.")
		elif String(lw["carry_phase"]) == "idle":
			_begin_carry(lw)
		return
	# In the Paired Hall, "Go look" sends the companion to STAND a plate (and hold it): the nearest one
	# not already wedged, so after jamming the wedge on one you naturally send it to the other.
	var hw := _active_paired_ward()
	if not hw.is_empty():
		if not (hw["drag"] as Dictionary).is_empty():
			_host.show_hint("Your companion's busy with the wedge. Let it finish first.")
			return
		var key := _nearest_plate_key(hw, _player.position, true)
		if key == "":
			_host.show_hint("Both plates are spoken for — the door should be giving way.")
		else:
			hw["assigned"] = key
			hw["refresh"] = 0.0
			_companion.issue_command("settle", _plate_pos(hw, key), { "stop": HALL_STOP })
			_host.show_hint("Your companion crosses to a plate and sets its weight on it. Now the other must be held too.")
		return
	_seeking = true
	_seek_armed = false
	_companion.issue_command("seek")
	_host.show_hint("You send your companion off to search.")


## A prop was examined: if it's a Ruin fixture, handle it and return true (the caller then skips the
## generic examine beat). Covers kindling the Cistern ember, jamming the Paired-Hall wedge, and the
## nudge that examining an unsolved slab gives. Returns false for any non-Ruin prop.
func try_examine(entry: Dictionary) -> bool:
	var id := String(entry["id"])
	# KINDLE the Cistern ember: examining the dead ember is the deduction — naming that this place needs
	# light. It wakes the ember (its art) and stands in for the light-ward's 'uncover' (found) on the
	# server, arming the carry. Idempotent (only the first kindle of an unlit ward does anything).
	var lw := _light_ward_for_source(id)
	if not lw.is_empty() and not bool(lw["open"]) and not bool(lw["kindled"]):
		lw["kindled"] = true
		var eri := int(lw["ember_render_index"])
		if eri >= 0:
			_world_art.open_slab(eri)
		Net.send_ward_uncover(String(lw["id"]))
		_host.show_hint("You breathe on the old ember — it wakes, and a mote of light lifts free. Now send your companion to carry it.")
		return true
	# Jam the WEDGE onto a plate (the lonely Paired-Hall workaround): examining the wedge holds the plate
	# nearest it, so your one companion is free to stand the other. _update_hall keeps the wedge's weight
	# reported even after the companion leaves.
	var hw := _paired_ward_for_wedge(id)
	if not hw.is_empty() and not bool(hw["open"]):
		var srv: Variant = hw["wedge_srv"]
		if String(hw["wedged"]) != "":
			_host.show_hint("The wedge sits square on the plate, holding it down.")
		elif bool((hw["drag"] as Dictionary).get("remote", false)) or (srv is Dictionary and String(srv.get("by", "")) != Net.local_id()):
			_host.show_hint("Someone else's companion has hold of the wedge.")
		elif bool((hw["drag"] as Dictionary).get("try", false)):
			_host.show_hint("Your companion's still tugging at it.")
		elif not (hw["drag"] as Dictionary).is_empty():
			_host.show_hint("Your companion's already at it, nosing the wedge along.")
		else:
			var key := _nearest_plate_key(hw, entry["pos"])
			if key != "":
				if _can_drag_wedge(hw):
					_begin_wedge_push(hw, key, entry)
				else:
					_begin_wedge_try(hw, key, entry)
		return true
	# Examining an unsolved Ruin slab nudges you toward the real move — sending your companion.
	var ward := _ward_for_slab(id)
	if not ward.is_empty() and not bool(ward["open"]):
		_host.show_hint(String(ward.get("hint", "The slab won't budge. Maybe your companion can find what works it.")))
		return true
	return false


## Run every frame: DETECT what OUR companion is doing and report abstract intents to the server (which
## holds the authoritative shared ward state). Opening is NOT decided here — it arrives via the server's
## echo (_on_ward_state), so every player sees the same gate open. For each not-yet-open ward:
##   • UNCOVER — while a search is out, once our companion's sweep noses within uncover range, predict
##     the reveal locally (so the find feels instant), send our companion to settle, and tell the server.
##   • OCCUPY — once the plate is revealed, report (edge-triggered) our companion stepping on / off it.
func _update_ruin(delta: float) -> void:
	if _wards.is_empty():
		return
	_update_seek_watch()
	var cpos: Vector2 = _companion.position
	for w in _wards:
		if bool(w["is_light"]) and bool(w["kindled"]):
			_update_ember_glow(w, delta)
		if bool(w["open"]):
			continue
		# Paired ward (Paired Hall): keep our companion on its plate and report our weight per plate.
		if bool(w["is_paired"]):
			_update_hall(w, cpos, delta)
			continue
		# Light-ward (Cistern): advance the carry instead of the search-uncover detection.
		if bool(w["is_light"]):
			_update_carry(w, cpos)
			continue
		# Warren-style ward (has decoys): drive the which-gap TELL — the companion perks and turns toward
		# the TRUE gap as it nears it, so the player can read it and trust it over their own eyes.
		if not w["decoys"].is_empty():
			_drive_nook_tell(w, cpos)
		var near := cpos.distance_to(w["plate"])
		if not bool(w["uncover_sent"]) and _seeking and near <= float(w["uncover_r"]):
			w["uncover_sent"] = true
			_reveal_plate(w, true)                       # local prediction; server echo confirms
			_companion.issue_command("settle", w["plate"])
			Net.send_ward_uncover(String(w["id"]))
		if bool(w["revealed"]):
			var on := near <= float(w["occupy_r"])
			if on != bool(w["occupied_sent"]):
				w["occupied_sent"] = on
				Net.send_ward_occupy(String(w["id"]), on)


## Watch a delegated "go look" search's lifecycle so a fruitless one ends CLEANLY. Once we've seen the
## companion actually take up the search (behavior "seek"), if it later drops OUT of seek while we still
## think a search is out — it timed out on its own, or you whistled it off — with no ward opened. Disarm
## the referee (else _seeking would stay stuck on, and a later trailing pass-by would wrongly uncover a
## plate), and if it gave up unaided (not called away by you) let the player know the search is over.
## A successful find clears _seeking via _open_ward first, so this never fires on a win.
func _update_seek_watch() -> void:
	if not _seeking:
		_seek_armed = false
		return
	var behavior := _companion.behavior()
	if behavior == "seek":
		_seek_armed = true
		return
	if not _seek_armed:
		return  # the search was issued but the brain hasn't picked it up yet
	# A find in flight (uncovered, just awaiting the server's open echo) isn't a fruitless end.
	for w in _wards:
		if bool(w["uncover_sent"]) and not bool(w["open"]):
			return
	_seeking = false
	_seek_armed = false
	# Called away by you (a whistle or a pet) — you know why; stay quiet. Only a self-directed give-up
	# (it slipped back to an autonomous beat) gets the "nothing turned up" note.
	if behavior != "come" and behavior != "pet":
		_host.show_hint("Your companion casts about for a while but turns up nothing this time — try sending it off from somewhere new.")


## The server's authoritative ward state arrived (on join, or whenever anyone's companion acts): adopt
## it. A ward newly FOUND reveals its plate (so you see one a friend's companion uncovered); a ward newly
## OPEN raises the slab for everyone. Idempotent — our own predicted reveal is already in, so this won't
## double it.
func _on_ward_state(wards: Array) -> void:
	for entry in wards:
		if not (entry is Dictionary):
			continue
		var w := _ward_by_id(String(entry.get("id", "")))
		if w.is_empty():
			continue
		# Paired ward (Paired Hall): light each plate that's bearing weight (the glow everyone sees), and
		# open the door once the server says both hold. No buried plate to reveal.
		if bool(w["is_paired"]):
			var plates_state: Variant = entry.get("plates", {})
			if plates_state is Dictionary:
				for p in w["plates"]:
					_world_art.set_lit(int(p["render"]), bool((plates_state as Dictionary).get(String(p["key"]), false)))
			_adopt_wedge(w, entry.get("wedge"))
			if bool(entry.get("open", false)) and not bool(w["open"]):
				_open_ward(w)
			continue
		if bool(entry.get("found", false)) and bool(w["is_light"]) and not bool(w["kindled"]) and not bool(entry.get("open", false)):
			_kindle_from_server(w)
		if bool(entry.get("found", false)) and not bool(w["found"]):
			_reveal_plate(w, false)
		if bool(entry.get("open", false)) and not bool(w["open"]):
			_open_ward(w)


## The Warren's "which gap?" TELL — presentation only. While a search is out, when the companion comes
## within (bond-scaled) sense range of the TRUE gap it perks and turns toward it (glance_toward) — a read
## the player can trust over their own eyes. Crucially this uses glance_toward, NOT the salamander point_at:
## point_at FREEZES the body (it's "stop and point out the rock"), which would strand the companion at
## sense range and never let it nose in; a glance only redirects the gaze + perks, so it keeps moving in to
## clear the gap. The decoys get no tell on purpose — its confidence landing on one of several alike gaps
## IS the moment. Scaled by bond, like every tell. The brain never learns the truth: this feeds only the body.
func _drive_nook_tell(w: Dictionary, cpos: Vector2) -> void:
	if not _seeking or bool(w["found"]):
		return
	if cpos.distance_to(w["plate"]) <= lerpf(80.0, 150.0, _companion.bond_value()):
		_companion.glance_toward(w["plate"])


## The active light-ward (Cistern) if you're standing in its dark chamber, else {}. Region-gated so
## "Go look" only means CARRY when you're actually in the Cistern — elsewhere it stays a search.
func _active_light_ward() -> Dictionary:
	for w in _wards:
		if bool(w["open"]) or not bool(w["is_light"]):
			continue
		var rect: Rect2 = w["region_rect"]
		if rect.get_area() > 0.0 and not rect.has_point(_player.position):
			continue
		return w
	return {}


## The light-ward whose ember (source) has this interactable id, or {} — for the kindle.
func _light_ward_for_source(id: String) -> Dictionary:
	for w in _wards:
		if bool(w["is_light"]) and String(w["source_id"]) == id:
			return w
	return {}


## Start the carry: send the companion to FETCH the woken light from the source. _update_carry takes
## it from there (source → brazier → deliver). One leg at a time via the Seek action's "settle".
func _begin_carry(w: Dictionary) -> void:
	w["carry_phase"] = "to_source"
	_companion.issue_command("settle", w["source"])
	_host.show_hint("Your companion pads off to fetch the light.")


## Someone else woke the ember (the server says the light-ward is found): it glows here too, and any companion may
## now carry it. Quiet: they were the one who breathed on it.
func _kindle_from_server(w: Dictionary) -> void:
	w["kindled"] = true
	var eri := int(w["ember_render_index"])
	if eri >= 0:
		_world_art.open_slab(eri)


## Tell friends our companion has a light (or no longer has): it rides our identity (PresenceDirector.set_carry).
func _set_carry(kind: String) -> void:
	var presence: Variant = _host.get("_presence_dir") if _host != null else null
	if presence != null:
		(presence as PresenceDirector).set_carry(kind)


## Advance the Cistern carry each frame: once the companion reaches the source it takes up the mote and
## bears it to the brazier; arriving there is the DELIVERY — reported to the server as the ward's
## 'occupy', which (with the kindle's 'uncover') opens it for everyone. The brazier lighting, the murals
## and the dark lifting all follow from the server's open echo (_open_ward → _light_cistern).
func _update_carry(w: Dictionary, cpos: Vector2) -> void:
	match String(w["carry_phase"]):
		"to_source":
			if cpos.distance_to(w["source"]) <= CARRY_REACH:
				w["carry_phase"] = "to_brazier"
				_set_carry("ember")
				_companion.issue_command("settle", w["plate"])
				_host.show_hint("It takes up the mote of light and carries it to the brazier.")
		"to_brazier":
			if cpos.distance_to(w["plate"]) <= float(w["occupy_r"]):
				w["carry_phase"] = "delivered"
				_set_carry("")
				Net.send_ward_occupy(String(w["id"]), true)


## The Cistern's light, each frame once the ember is woken: a glow in the bowl, and the mote over it, which your
## companion takes up and carries in its mouth to the brazier, lighting itself and the floor round it as it goes
## (EmberGlow). Delivered, the mote eases into the brazier and goes out as the brazier catches.
func _update_ember_glow(w: Dictionary, delta: float) -> void:
	var ember_at: Vector2 = w["source"]     # the ember stands at the ward's source, the brazier at its plate
	var brazier_at: Vector2 = w["plate"]
	if _ember_bowl == null:
		var parent := _companion.get_parent()
		_ember_bowl = EmberGlow.new()
		_ember_bowl.name = "EmberBowlGlow"
		parent.add_child(_ember_bowl)
		_ember_bowl.shape(18.0, 60.0, 0.0)
		_ember_bowl.position = ember_at + Vector2(0, -2)
		_ember_mote = EmberGlow.new()
		_ember_mote.name = "EmberMote"
		parent.add_child(_ember_mote)
		_ember_mote.shape(32.0, 104.0, 0.6)
		_mote_pos = ember_at + Vector2(0, -16)
		_mote_fade = 0.0
	var phase := String(w["carry_phase"])
	var target := ember_at + Vector2(0, -16)
	var want := 1.0
	# A friend's companion has taken the mote up (their identity says so): it isn't over the bowl any more here either.
	_peer_carry_t -= delta
	if _peer_carry_t <= 0.0:
		_peer_carry_t = 0.25
		var presence: Variant = _host.get("_presence_dir") if _host != null else null
		_peer_has_ember = presence != null and (presence as PresenceDirector).peers_carrying("ember") > 0
	if _peer_has_ember and phase != "to_brazier":
		want = 0.0
	var rate := 4.0
	if bool(w["open"]) or phase == "delivered":
		target = brazier_at + Vector2(0, -20)
		want = 0.0
		rate = 3.0
	elif phase == "to_brazier":
		# held in its mouth: a little ahead of it, at its head's height
		target = _companion.position + _companion.look_dir() * 6.0 + CharacterAnchors.of(_companion, "top") + EmberGlow.MOUTH
		rate = 14.0
	_mote_pos = _mote_pos.lerp(target, 1.0 - exp(-rate * delta))
	_mote_fade = move_toward(_mote_fade, want, delta * (1.5 if want > 0.0 else 0.8))
	_ember_mote.position = _mote_pos
	_ember_mote.set_fade(_mote_fade)
	if _ember_mote.visible:
		_ember_mote.breathe(delta)
	_ember_bowl.set_fade(1.0)
	_ember_bowl.breathe(delta)


# ── The Paired Hall: a door that yields only while BOTH plates bear weight at once. Each client holds
# its OWN companion on a plate (or jams a wedge) and reports its weight PER PLATE; the server combines
# everyone's and opens when all plates hold (see Server.RuinMechanisms paired wards). Two pairs → a
# companion to each; alone → a wedge on one plate, your companion on the other. ──

## Run every frame for the hall: keep our assigned companion standing on its plate (refresh the settle
## before its hold lapses, so a brief lapse can't drop the door), and report our weight on each plate —
## our companion standing on it, OR a wedge we've jammed (which holds even when the companion leaves).
func _update_hall(w: Dictionary, cpos: Vector2, delta: float) -> void:
	_update_wedge_push(w, cpos, delta)
	if String(w["assigned"]) != "":
		w["refresh"] = float(w["refresh"]) - delta
		if float(w["refresh"]) <= 0.0:
			w["refresh"] = HALL_REFRESH
			_companion.issue_command("settle", _plate_pos(w, String(w["assigned"])), { "stop": HALL_STOP })
	for p in w["plates"]:
		var key := String(p["key"])
		# Our companion's weight counts once it has stood in the plate's middle for HALL_HOLD; stepping off lets
		# go at once. (The wedge's weight is the server's to count, once we've told it the wedge is down.)
		var bearing := cpos.distance_to(p["pos"]) <= HALL_ON_R
		w["on_t"][key] = (float(w["on_t"][key]) + delta) if bearing else 0.0
		var on := float(w["on_t"][key]) >= HALL_HOLD
		if on != bool(w["occ_sent"][key]):
			w["occ_sent"][key] = on
			Net.send_ward_occupy(String(w["id"]), on, key)


## Examining the loose wedge sets your companion to DRAG it onto the plate nearest it: it trots to the wedge's far
## side, takes hold in its mouth, and backs up past the plate, facing the wedge, with the wedge scraping along in
## front of it (_update_wedge_push; CompanionView.set_backing turns it round and plays its steps in reverse). Only once it's sitting on the plate does it
## count as weight (and then after HALL_HOLD, like anything else).
func _begin_wedge_push(w: Dictionary, key: String, entry: Dictionary) -> void:
	var from: Vector2 = entry["pos"]
	var to := _plate_pos(w, key) + Vector2(0, 2)
	var dir := (to - from).normalized() if to.distance_to(from) > 1.0 else Vector2.UP
	w["drag"] = { "key": key, "entry": entry, "from": from, "to": to, "dir": dir, "t": 0.0,
		"along": 0.0, "phase": "fetch", "clock": 0.0 }
	Net.send_ward_wedge(String(w["id"]), "drag", key)
	_companion.issue_command("settle", from + dir * WEDGE_LEAD, { "stop": 5.0 })
	_host.show_hint("Your companion trots over to the wedge and takes hold of it.")


## Whether the shape our companion wears now is strong enough to drag the wedge (the ward's `wedge_forms`; only
## the wolf in the Ruin). No worn shape (the procedural fallback) or no list means anything can.
func _can_drag_wedge(w: Dictionary) -> bool:
	var forms: Array = w["wedge_forms"]
	var species := _companion.current_form_species()
	return forms.is_empty() or species == "" or forms.has(species)


## A shape too small for the wedge still TRIES: it trots to the far side, tugs (the wedge rocks a little but
## doesn't move), then gives up and looks back at you. Nothing is sent: the wedge never leaves its place.
func _begin_wedge_try(w: Dictionary, key: String, entry: Dictionary) -> void:
	var from: Vector2 = entry["pos"]
	var to := _plate_pos(w, key) + Vector2(0, 2)
	var dir := (to - from).normalized() if to.distance_to(from) > 1.0 else Vector2.UP
	w["drag"] = { "key": "", "entry": entry, "from": from, "to": from, "dir": dir, "along": 0.0,
		"phase": "try", "clock": 0.0, "try": true, "species": _companion.current_form_species() }
	_companion.issue_command("settle", from + dir * WEDGE_LEAD, { "stop": 5.0 })


## Advance a wedge drag each frame: once the companion has hold of the wedge it heads on past the plate, and the
## wedge trails behind it along the line between them (it only ever moves forward, so a sidestep doesn't pull it
## back). Set down on the plate, the wedge holds it. A drag that stalls finishes by itself.
func _update_wedge_push(w: Dictionary, cpos: Vector2, delta: float) -> void:
	# Ours has come to rest: once it has lain there HALL_HOLD, tell the server it's down (it then holds the plate).
	if float(w["wedge_set_t"]) >= 0.0:
		w["wedge_set_t"] = float(w["wedge_set_t"]) + delta
		if float(w["wedge_set_t"]) >= HALL_HOLD:
			w["wedge_set_t"] = -1.0
			w["wedge_set_sent"] = true
			Net.send_ward_wedge(String(w["id"]), "set")
	var d: Dictionary = w["drag"]
	if d.is_empty():
		return
	if bool(d.get("remote", false)):
		# A friend's companion is dragging it: trail it behind that companion as it's drawn here. Where it comes to
		# rest is the server's word (its "set"), so this never finishes by itself.
		var rc: Node2D = null
		if peer_lookup.is_valid():
			rc = peer_lookup.call(String(d["by"]))
		elif _host.has_method("peer_companion"):
			rc = _host.peer_companion(String(d["by"]))
		if rc != null:
			d["rc"] = rc
			var rlen := (d["from"] as Vector2).distance_to(d["to"])
			var ra := clampf(maxf(float(d["along"]), (rc.position - (d["from"] as Vector2)).dot(d["dir"]) - WEDGE_LEAD), 0.0, rlen)
			if ra != float(d["along"]):
				d["along"] = ra
				_set_wedge_pos(w, d, (d["from"] as Vector2) + (d["dir"] as Vector2) * ra)
			if rc.has_method("set_backing"):
				rc.set_backing((d["from"] as Vector2) + (d["dir"] as Vector2) * float(d["along"]))
		return
	d["clock"] = float(d["clock"]) + delta
	var from: Vector2 = d["from"]
	var to: Vector2 = d["to"]
	var dir: Vector2 = d["dir"]
	var length := from.distance_to(to)
	if bool(d.get("try", false)):
		_update_wedge_try(w, d, cpos)
		return
	# Hold the shape it took hold in while it drags; if you ask it for a shape too small, it has to let go.
	_companion.postpone_form_drift(2.0)
	if not _can_drag_wedge(w):
		_let_go_of_wedge(w, d)
		return
	match String(d["phase"]):
		"fetch":
			if cpos.distance_to(from + dir * WEDGE_LEAD) <= 10.0 or float(d["clock"]) > WEDGE_PUSH_MAX:
				d["phase"] = "push"
				d["clock"] = 0.0
				_companion.issue_command("settle", to + dir * WEDGE_LEAD, { "stop": HALL_STOP, "speed": WEDGE_PACE })
				_companion.set_backing(from)
		"push":
			var along := float(d["along"])
			if float(d["clock"]) > WEDGE_PUSH_MAX:
				along += WEDGE_SLIDE * delta
			else:
				along = maxf(along, (cpos - from).dot(dir) - WEDGE_LEAD)
			along = clampf(along, 0.0, length)
			if along != float(d["along"]):
				d["along"] = along
				_set_wedge_pos(w, d, from + dir * along)
			_companion.set_backing(from + dir * along)
			if along >= length - 0.5:
				_companion.set_backing(null)
				_set_wedge_pos(w, d, to)
				w["wedged"] = String(d["key"])
				w["drag"] = {}
				w["wedge_set_t"] = 0.0
				_host.show_hint("The wedge grinds onto the plate and settles; the stone holds it down. Now send your companion to stand the other.")


## A too-small shape's try: get to the far side, tug a moment (the wedge rocks along the pull), give up.
func _update_wedge_try(w: Dictionary, d: Dictionary, cpos: Vector2) -> void:
	var from: Vector2 = d["from"]
	var dir: Vector2 = d["dir"]
	if String(d["phase"]) == "try":
		if cpos.distance_to(from + dir * WEDGE_LEAD) <= 10.0 or float(d["clock"]) > WEDGE_PUSH_MAX:
			d["phase"] = "tug"
			d["clock"] = 0.0
			_companion.set_backing(from)
		return
	var t := float(d["clock"])
	if t < WEDGE_TUG:
		# Rocks toward the pull and back, a couple of pixels, never further.
		_set_wedge_pos(w, d, from + dir * (absf(sin(t * 14.0)) * 2.0))
		return
	_set_wedge_pos(w, d, from)
	_companion.set_backing(null)
	_companion.glance_toward(_player.position)
	w["drag"] = {}
	_host.show_hint("Your companion tugs at the wedge, but it won't budge for a %s. It's too heavy for that shape; a bigger one might manage." % String(d["species"]))


## Our companion took a shape too small for the wedge mid-drag: it lets go, the wedge slides back where it lay,
## and the server forgets the drag (so a friend could take it up).
func _let_go_of_wedge(w: Dictionary, d: Dictionary) -> void:
	_companion.set_backing(null)
	w["drag"] = {}
	_set_wedge_pos(w, d, w["wedge_home"])
	Net.send_ward_wedge(String(w["id"]), "drop")
	_host.show_hint("Your companion lets go of the wedge. It's too heavy for a %s." % _companion.current_form_species())


func _set_wedge_pos(w: Dictionary, d: Dictionary, pos: Vector2) -> void:
	var entry: Dictionary = d["entry"]
	entry["pos"] = pos
	_world_art.move_interactable(_render_index_for_id(String(w["wedge_id"])), pos)


## The server's wedge for this hall arrived: draw what it says. Set down: on its plate, for everyone. Being dragged
## by a friend: trail it behind their companion (_update_wedge_push). Back to lying free after it wasn't (the room
## emptied, or its dragger left before setting it down): home again. Our own drag is ours to animate meanwhile.
func _adopt_wedge(w: Dictionary, srv: Variant) -> void:
	var before: Variant = w["wedge_srv"]
	var ending: Dictionary = w["drag"]
	if bool(ending.get("try", false)):
		if not (srv is Dictionary):
			w["wedge_srv"] = null
			return    # our small shape's tug: nothing the server knows of, nothing it changes
		_companion.set_backing(null)    # someone else has taken it up: our tug is over
		w["drag"] = {}
		ending = {}
	if not ending.is_empty() and (not (srv is Dictionary) or bool(srv.get("set", false))):
		_stop_backing(ending)
	w["wedge_srv"] = srv if srv is Dictionary else null
	var entry := _wedge_entry(w)
	if entry.is_empty():
		return
	if not (srv is Dictionary):
		if before is Dictionary:
			w["drag"] = {}
			w["wedged"] = ""
			w["wedge_set_t"] = -1.0
			_set_wedge_pos(w, { "entry": entry }, w["wedge_home"])
		return
	var plate := String(srv.get("plate", ""))
	var to := _plate_pos(w, plate) + Vector2(0, 2)
	if bool(srv.get("set", false)):
		w["drag"] = {}
		w["wedged"] = plate
		_set_wedge_pos(w, { "entry": entry }, to)
		return
	var by := String(srv.get("by", ""))
	if by == Net.local_id() or bool((w["drag"] as Dictionary).get("remote", false)):
		return
	var from: Vector2 = entry["pos"]
	var dir := (to - from).normalized() if to.distance_to(from) > 1.0 else Vector2.UP
	w["drag"] = { "key": plate, "entry": entry, "from": from, "to": to, "dir": dir, "along": 0.0,
		"phase": "push", "clock": 0.0, "remote": true, "by": by }


## A drag is over (set down, or the wedge freed): whoever was backing up with it walks normally again.
func _stop_backing(d: Dictionary) -> void:
	if not bool(d.get("remote", false)):
		_companion.set_backing(null)
		return
	var rc: Variant = d.get("rc")
	if rc != null and is_instance_valid(rc) and (rc as Object).has_method("set_backing"):
		rc.set_backing(null)


## The controller's own entry for a paired ward's wedge (its examine bubble follows it as it moves), or {}.
func _wedge_entry(w: Dictionary) -> Dictionary:
	for e in _interactables:
		if String(e.get("id", "")) == String(w["wedge_id"]):
			return e
	return {}


## The unopened paired ward whose chamber you're standing in, else {} (region-gated like the Cistern,
## so "Go look" only means "stand a plate" inside the Paired Hall).
func _active_paired_ward() -> Dictionary:
	for w in _wards:
		if bool(w["open"]) or not bool(w["is_paired"]):
			continue
		var rect: Rect2 = w["region_rect"]
		if rect.get_area() > 0.0 and not rect.has_point(_player.position):
			continue
		return w
	return {}


## The paired ward whose wedge has this interactable id, or {} — for the wedge examine.
func _paired_ward_for_wedge(id: String) -> Dictionary:
	for w in _wards:
		if bool(w["is_paired"]) and String(w["wedge_id"]) == id:
			return w
	return {}


## The world pos / render index of a paired ward's plate by key.
func _plate_pos(w: Dictionary, key: String) -> Vector2:
	for p in w["plates"]:
		if String(p["key"]) == key:
			return p["pos"]
	return Vector2.ZERO


## The key of the plate nearest the player (any), or the nearest one NOT already wedged, or "" if none.
func _nearest_plate_key(w: Dictionary, from: Vector2, skip_wedged := false) -> String:
	var best := ""
	var best_d := INF
	for p in w["plates"]:
		if skip_wedged and (String(w["wedged"]) == String(p["key"]) or String((w["drag"] as Dictionary).get("key", "")) == String(p["key"])):
			continue
		var d := from.distance_to(p["pos"])
		if d < best_d:
			best_d = d
			best = String(p["key"])
	return best


## The light-flooding payoff when the great door opens — TIERED by who's present. Solo (you wedged one
## plate, your companion held the other): a muted waking, real but a little lonely. With a second pair
## (≥2 players here): the full waking — the old two glimpsed for a moment. The hint carries it; the door
## itself is opened by _open_ward.
func _wake_paired_hall(w: Dictionary) -> void:
	var present: int = 1 + _host.peer_count()
	if present >= 2:
		_host.show_hint("Light runs the whole length of the hall — and for a breath, two figures and their companions stand where you do, long ago. The great door swings wide.")
	else:
		_host.show_hint("With a grind the great door opens — just enough. A single lamp gutters alight in the dark. You did it alone, the patient way.")
	# The Waking: light floods back. Permanently lift the depths' gloom (paired_hall + the sanctum beyond),
	# so stepping through into the reward is the brightest beat since the forest — and, if you're here to
	# witness it, a one-shot warm bloom sweeps the screen (fuller/longer with a second pair present).
	_lift_gloom("paired_hall", 0.12)
	_lift_gloom("sanctum", 0.04)
	# Flash only for someone actually AT the hall to witness it, not across the map when a friend's pair opens it.
	if _at_hall(w):
		_play_waking_flash(present >= 2)


## Is the player in the paired ward's room, or in a doorway of it (HALL_NEAR)?
func _at_hall(w: Dictionary) -> bool:
	return (w["region_rect"] as Rect2).grow(HALL_NEAR).has_point(_player.position)


## Set the ambient gloom of a named region (used by the Waking to lift the depths once the great door
## opens). No-op if the region declares no gloom. The change is permanent for this visit, so the lit
## sanctum stays bright as you move through it.
func _lift_gloom(region_id: String, value: float) -> void:
	for rg in _region_glooms:
		if String(rg.get("id", "")) == region_id:
			rg["gloom"] = value
			rg["lifted"] = true


## KEEPING THE SANCTUARY (mechanics/worlds/the-ruin.gd): ease a region's ambient gloom by `amount` (the sconces kept lit
## in it). Never below 0; a region the Waking has lifted keeps the Waking's value, and the Cistern's dark-until-kindled
## still wins (it is applied on top, in _update_gloom). With nothing set, the gloom is exactly as before.
func set_region_ease(region_id: String, amount: float) -> void:
	_region_ease[region_id] = maxf(0.0, amount)


## The Waking bloom: a warm, full-screen wash that swells then fades — light flooding back the moment the
## great door opens. Built in code on its own CanvasLayer (above the world, below nothing it needs to read),
## torn down when the tween finishes. `full` (a second pair present) makes it brighter and a touch longer.
func _play_waking_flash(full: bool) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 80
	var rect := ColorRect.new()
	rect.color = Color(1.0, 0.95, 0.82, 0.0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	add_child(layer)
	var peak := 0.62 if full else 0.42
	var tw := create_tween()
	tw.tween_property(rect, "color:a", peak, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(rect, "color:a", 0.0, 1.9 if full else 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(layer.queue_free)


## The Cistern lit (server-confirmed open): light the brazier and wake the murals (their clues for the
## Paired Hall). The sealed door and the dark are handled by _open_ward / the gloom, which key off
## the ward being open.
func _light_cistern(w: Dictionary) -> void:
	var bri := int(w["brazier_render_index"])
	if bri >= 0:
		_world_art.open_slab(bri)
	for mi in w["mural_render_indices"]:
		if int(mi) >= 0:
			_world_art.open_slab(int(mi))


## Cistern gloom: while you stand in the dark chamber with its light-ward still unlit, darken the whole
## scene (the CanvasModulate day tint) — the cue that makes you NAME the need. Eases in/out, and lifts
## the moment the brazier catches (the ward opens). No-op in worlds without a Cistern, and skipped if a
## daycycle owns the tint.
func _update_gloom(delta: float) -> void:
	if _host.is_daycycle_enabled():
		return
	if _region_glooms.is_empty() and _gloom_ward.is_empty():
		return
	# Ambient darkness of the region you're standing in (the Wood is 0, the depths darker)...
	var target := _region_gloom_at(_player.position)
	# ...and the Cistern's puzzle dark on top: near-black in its chamber until the brazier is lit.
	if not _gloom_ward.is_empty() and not bool(_gloom_ward["open"]) and _gloom_rect.get_area() > 0.0 and _gloom_rect.has_point(_player.position):
		target = maxf(target, CISTERN_UNLIT)
	_gloom = lerpf(_gloom, target, 1.0 - exp(-2.5 * delta))
	var veil := _host.get_node_or_null("MistVeil") as MistVeil
	if veil != null and veil.cuts_lines():   # an engraved Ruin: its dark is lines, not a tint
		veil.set_gloom(_gloom)
		return
	_day_tint.color = _base_day_tint.lerp(GLOOM_DARK, _gloom)


## The ambient gloom of the region containing `pos` (first match), or 0 (bright) if none declares one.
func _region_gloom_at(pos: Vector2) -> float:
	for rg in _region_glooms:
		if (rg["rect"] as Rect2).has_point(pos):
			if bool(rg.get("lifted", false)):
				return float(rg["gloom"])
			return maxf(0.0, float(rg["gloom"]) - float(_region_ease.get(String(rg["id"]), 0.0)))
	return 0.0


## Reveal a ward's plate: mark it found, draw the uncovered stone (once), and narrate. `mine` tells the
## finder's snappy "your companion noses it out" beat from the calmer "a plate lies uncovered" a friend's
## search produced. Idempotent on the draw, so the predicted reveal and the server echo never double up.
func _reveal_plate(w: Dictionary, mine: bool) -> void:
	w["found"] = true
	if bool(w["revealed"]):
		return
	w["revealed"] = true
	if bool(w["is_light"]):
		# A light-ward (Cistern): 'found' comes from kindling the ember (already narrated), and the brazier
		# is already drawn — there's no buried plate to reveal here.
		return
	if w["decoys"].is_empty():
		# A buried plate (Threshold-style): spawn its uncovered stone where the search found it.
		w["plate_render_index"] = _world_art.add_interactable(w["plate"], Color(0.62, 0.66, 0.60), "plate")
		_host.show_hint("Your companion noses through the moss and uncovers a worn stone plate." if mine
			else "A worn stone plate lies uncovered nearby.")
	else:
		# A Warren nook: the gap is already drawn; the clear (open state) is the reveal, so just narrate.
		_host.show_hint("Your companion noses past the look-alike gaps to the one that truly goes through." if mine
			else "A companion noses out the gap that goes through.")


## A ward opened (server-confirmed): mark it, hoist the slab into a lintel (visual), and DROP its
## collider (the host rebuilds the solids without it and re-hands them to both bodies) so the doorway is
## truly walkable — for everyone present, whoever's companion opened it.
func _open_ward(ward: Dictionary) -> void:
	ward["open"] = true
	_seeking = false
	_seek_armed = false
	var sri := int(ward.get("slab_render_index", -1))
	if sri >= 0:
		_world_art.open_slab(sri)
	_host.rebuild_solids_dropping(String(ward.get("slab_id", "")))
	if bool(ward.get("is_paired", false)):
		# The Paired Hall: both plates held — the great door yields. A tiered waking (full with a second
		# pair present, muted alone). Stop holding (the open gate already skips _update_hall).
		ward["assigned"] = ""
		_wake_paired_hall(ward)
	elif bool(ward.get("is_light", false)):
		# The Cistern: the carried light catches — the brazier flares, the murals wake, and the dark lifts
		# (the gloom keys off this ward being open), as the sealed door grinds aside.
		_light_cistern(ward)
		_host.show_hint("The brazier catches — warm light floods the chamber, the old carvings wake, and the sealed door grinds open.")
	else:
		_host.show_hint("Stone grinds on stone — the slab rises, and the way lies open.")


## The render index (in world_art's draw list) of the interactable with this id, or -1. Props keep
## their original index there, so this resolves a ward's slab to the thing world_art draws.
func _render_index_for_id(id: String) -> int:
	for e in _interactables:
		if String(e.get("id", "")) == id:
			return int(e.get("render_index", -1))
	return -1


## The world-space rect of the named region (for the Cistern gloom), or an empty Rect2 if none.
func _region_rect(data: Dictionary, name: String) -> Rect2:
	if name == "":
		return Rect2()
	for r in data.get("regions", []):
		if String(r.get("id", "")) == name:
			var mn := WorldData.to_vec2(r["min"])
			return Rect2(mn, WorldData.to_vec2(r["max"]) - mn)
	return Rect2()


## True if any ward is still shut (per our mirror of the server state) — gates the "Go look" affordance.
func _any_ward_unopened() -> bool:
	for w in _wards:
		if not bool(w["open"]):
			return true
	return false


## The ward whose slab has this id (empty dict if none) — for the examine-the-slab nudge.
func _ward_for_slab(slab_id: String) -> Dictionary:
	for w in _wards:
		if String(w["slab_id"]) == slab_id:
			return w
	return {}


## Whether the ward with this id is open (the Ruin's lantern can only be lit once the great door is).
func is_ward_open(id: String) -> bool:
	var w := _ward_by_id(id)
	return not w.is_empty() and bool(w["open"])


## The ward with this id (empty dict if none) — for applying server ward-state echoes.
func _ward_by_id(id: String) -> Dictionary:
	for w in _wards:
		if String(w["id"]) == id:
			return w
	return {}
