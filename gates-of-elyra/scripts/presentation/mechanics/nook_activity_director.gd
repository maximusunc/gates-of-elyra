class_name NookActivityDirector
extends Node
## YOUR NOOK's ACTIVITIES (Dozewood, docs/dozewood-replay-design.md, "Nook activities, as built"): things to do, sitting
## in your OWN nook (on its cushion, its bench, or lying in its hammock where that makes sense).
##
##   * SETTLE IN: tapping your own chair or hammock (its bubble says "Settle in"; NookDirector) sits you down and opens
##     NookActivityPanel at once (`settle_in`): the activities this seat allows (the spec's `hangout.nooks.activities`).
##     Sat there with nothing going on, Use says "Settle in" too, to open it again.
##   * READ: the little shelf of storybooks (data/nook_books.json, NookBooks): choose one and it opens in
##     NookReadingPanel at the page you left it (bookmarks are kept on this device, user://settings.json). A little open
##     book is in your hands while you read (NookActivityFx); closing the book ends it, and you stay sitting.
##   * KNIT: choose a piece (scarf, beanie, mittens, a little throw) and a yarn; the needles click and it grows in your
##     lap. It takes a few minutes of sitting (the spec's `knit.seconds`): the SERVER counts the time (`nook_work`:
##     start, stop, finish; Server.NookActivities) and gives you the piece when it's in. Stop (Use says "Stop") or stand
##     up and it keeps, half-made, for next time. What you've made can be put on show in your nook (the arrange sheet's
##     "On show", NookDirector), for everyone to see.
##   * WHITTLE: the same, with a knife: a little figure of your companion's animal as it is right now, or an owl, a
##     toadstool or the Sleepwalker; shavings curl off into your lap.
##   * WATCH THE NIGHT (lying in your hammock): your view (only yours: nothing is sent but the activity) goes FIRST
##     PERSON: your eyes close on the wood and open, slowly, with a first sleepy blink, already looking up (NookWatch,
##     NightWatchView): a starry sky, the moon, a milky band, slow clouds, fireflies, a few trees' dark crowns framing the
##     edges, now and then a shooting star. On an odd night a word says what's out there, and the lantern-whale swims
##     over, or the Sleepwalker passes over the treetops. Stop, or a touch of the stick: the eyes close, and open on the
##     wood again. Friends just see you lying there.
##   * Standing up (the stick) ends whatever you're doing; it is never a failure.
##   * FRIENDS see it: what you're doing rides your identity as one short string (`activity`, PresenceDirector), so
##     their screen draws the book in your hands and lays your companion down beside you.
##   * Your companion is already resting beside you while you sit (SeatDirector); starting something calls it close.
##
## Cost: nothing per frame but a timer; every STEP s a look at whether you're still sat in your nook (a few compares).

const STEP := 0.25
## Where your companion curls up while you're at something, from where you sit, by the seat (beside you on a cushion,
## at your feet in front of the bench, under the hammock); mirrored to the side you face.
const SNUGGLE := { "cushion": Vector2(15, -2), "bench": Vector2(12, 9), "hammock": Vector2(4, 13) }
const SNUGGLE_NEAR := 60.0     # it only creeps in this last bit (it came to you on its own first)
const SETTINGS_PATH := "user://settings.json"
## The server stops counting when our connection drops (a phone's screen dims while we sit here): how often, and how many
## times in a row, we pick the piece up again before letting it be.
const RESUME_EVERY := 1.5
const RESUME_TRIES := 6
const MARKS_KEY := "nook_bookmarks"

var _host: Node
var _player: PlayerView
var _companion: CompanionView
var _presence: PresenceDirector
var _nooks: NookDirector

## How the bookmarks are kept (this device; a test swaps in its own).
var load_marks: Callable = func() -> Dictionary:
	return (SaveStore.load_json(SETTINGS_PATH).get(MARKS_KEY, {}) as Dictionary)
var save_marks: Callable = func(marks: Dictionary) -> void:
	var s := SaveStore.load_json(SETTINGS_PATH)
	s[MARKS_KEY] = marks
	SaveStore.save_json(SETTINGS_PATH, s)

var _acts: NookActivities = null
var _books: NookBooks = null
var _marks: Dictionary = {}
var _activity := ""            # what we're doing ("" nothing; else NookActivities.encode)
var _settled := ""             # the kind of our nook's seat we sit on ("" when we don't)
var _acc := 0.0
var _hinted := false
var _sheet: CozySheet = null   # the open choice sheet or reading panel
var _reading: NookReadingPanel = null
var _snuggled := false         # our companion has crept in against us for this activity
# MAKING (knitting): the piece we're at (its key, "" none), how much of it the server last said was done (ms), how long
# it takes, how long we've been at it since (s), whether we've asked to finish it (and when to ask again).
var _making := ""
var _progress: NookProgressView = null   # the bar over the item bar while we make something (made the first time)
var _done_ms := 0.0
var _need_ms := 0.0
var _run_s := 0.0
var _finish_wait := 0.0
var _resumes := 0              # how many times in a row we've asked to carry on after the server lost count
var _resume_wait := -1.0       # s until we ask again, or -1

## WATCHING THE NIGHT: the eyes and the sky (NookWatch), the sky drawn (NightWatchView, made the first time), and what's
## out tonight (OddNightDirector, via the world; a test swaps in its own).
var _watch: NookWatch = null
var _watch_glance := 0.0
var _sky: NightWatchView = null
var _sky_cfg: Dictionary = {}
var _sky_trees: Array = []     # the few trees framing the view, as the look-up camera draws them (NookWatch.frame_trees)
var _sky_at := Vector2.ZERO    # where we lie
var _sky_yaw := 0.0
var _star_said := false        # the first shooting star has had its word (once a visit)
var _world_hidden := false     # the world under the sky isn't drawn while the sky covers it all
var odd_kind: Callable = func() -> String: return ""
var whale_out: Callable = func() -> bool: return false
## The Sleepwalker, while it walks tonight ({ pos, ... } of SleepwalkerPath, or {}), and its view (for its sheet).
var walker_state: Callable = func() -> Dictionary: return {}
var walker_view: Callable = func() -> Node: return null
## The lantern-whale swimming over the wood, or null.
var whale_view: Callable = func() -> Node: return null

## How work at a piece is sent (Net; a test swaps in its own).
var send_work: Callable = func(act: String, key: String) -> void: Net.send_nook_work(act, key)


func setup(host: Node, player: PlayerView, companion: CompanionView, presence: PresenceDirector, nooks: NookDirector) -> void:
	_host = host
	_player = player
	_companion = companion
	_presence = presence
	_nooks = nooks
	_player.stood_up.connect(_on_stood_up)
	Net.nook_work_received.connect(_on_work)
	Net.nook_work_refused.connect(_on_work_refused)


## Read this world's `hangout.nooks.activities`. After NookDirector.configure.
func configure(data: Dictionary) -> void:
	_release_view()
	_acts = null
	_settled = ""
	_hinted = false
	_star_said = false
	_making = ""
	_refresh_progress()
	var cfg: Dictionary = ((data.get("hangout", {}) as Dictionary).get("nooks", {}) as Dictionary).get("activities", {})
	if cfg.is_empty() or _nooks == null or not _nooks.active():
		return
	var a := NookActivities.from_spec(cfg)
	if a.size() == 0:
		return
	_acts = a
	NookActivityFx.acts = a
	var wcfg: Dictionary = cfg.get("watch", {}) if cfg.get("watch") is Dictionary else {}
	_watch = NookWatch.from_spec(wcfg) if a.has("watch") else null
	_sky_cfg = wcfg.get("sky", {}) if wcfg.get("sky") is Dictionary else {}
	_books = NookBooks.load_default()
	var m: Variant = load_marks.call()
	_marks = _books.mark(m if m is Dictionary else {}, "", 0)


func active() -> bool:
	return _acts != null


func activities() -> NookActivities:
	return _acts


func books() -> NookBooks:
	return _books


## What we're doing ("" nothing).
func activity() -> String:
	return _activity


func bookmarks() -> Dictionary:
	return _marks


## The kind of our own nook's seat we sit on ("" when we don't).
func settled() -> String:
	return _settled


func update(delta: float) -> void:
	if _acts == null:
		return
	if _making != "":
		_run_s += delta
		_finish_wait = maxf(0.0, _finish_wait - delta)
		if _resume_wait >= 0.0:
			_resume_wait -= delta
			if _resume_wait < 0.0:
				send_work.call("start", _making)
	if _watch != null and (_activity == "watch" or _watch.active()):
		_watch_step(delta)
	_acc += delta
	if _acc < STEP:
		return
	_acc = 0.0
	_look()
	_snuggle()
	_work_step()
	_refresh_progress()


## The piece we're at ("" none), and how far through it is (0..1).
func making() -> String:
	return _making


func making_fraction() -> float:
	return NookActivities.fraction(_done_ms, _need_ms, _run_s) if _making != "" else 0.0


# ── the use button ──

## PLACE ACTION (FishingDirector.places): "Settle in" sat in our own nook (beats "Stand up"); "Stop" while we're at
## something with no sheet of its own (knitting).
func place_action() -> Dictionary:
	if _acts == null or _settled == "" or _sheet_open():
		return {}
	if _activity != "":
		return { "verb": "Stop", "icon": "nook", "rank": 4 } if _making != "" or _activity == "watch" else {}
	return { "verb": "Settle in", "icon": "nook", "rank": 4 }


func place_use() -> void:
	_look()
	if _making != "" or _activity == "watch":
		stop()
	elif _settled != "" and _activity == "":
		open_choices()


## SETTLE IN from a seat's own bubble (NookDirector: a tap on our own chair or hammock has just sat us down there): the
## sheet of what this seat allows, at once (so the "settle in" hint isn't needed this visit).
func settle_in() -> void:
	_look()
	if _settled == "":
		return
	_hinted = true
	if _activity == "":
		open_choices()


## The "Settle in" sheet: the activities this seat allows.
func open_choices(on_shelf := false) -> void:
	if _acts == null or _settled == "" or _sheet_open():
		return
	var p := NookActivityPanel.new()
	p.offered = _acts.offered(_settled)
	p.books = _books
	p.marks = _marks
	p.start_on_shelf = on_shelf
	p.on_choose = func(key: String) -> void: start(key)
	p.on_book = func(key: String) -> void: open_book(key)
	p.acts = _acts
	p.wip = Net.nook_wip()
	p.species = _companion.current_form_species() if _companion.is_met() else ""
	p.on_make = func(key: String) -> void: make(key)
	_open(p)


## Start activity `key` (not reading: that is open_book; not knitting or whittling: that is make).
func start(key: String) -> void:
	if _acts == null or _settled == "" or not _acts.has(key):
		return
	_set_activity(NookActivities.encode(key))
	if key == "watch":
		_watch_glance = 2.0
		var line := _acts.line("watch")
		var extra := _tonight_line()
		_host.show_hint(line + ((" " + extra) if extra != "" else ""))


## Open book `key` at its bookmark and start reading.
func open_book(key: String) -> void:
	if _acts == null or _settled == "" or not _books.has(key) or not _acts.has("read"):
		return
	var again := _marks.has(key)
	var p := NookReadingPanel.new()
	p.books = _books
	p.book_key = key
	p.page = _books.resume_page(_marks, key)
	p.on_page = func(i: int) -> void: _bookmark(key, i)
	p.on_close = func(i: int, last: bool) -> void: _closed_book(key, i, last)
	_reading = p
	_set_activity(NookActivities.encode("read", [key]))
	_bookmark(key, p.page)
	var line := _acts.line("read_again" if again else "read")
	if line.contains("%s"):
		line = line % String(_books.book(key)["title"])
	_host.show_hint(line)
	# (the sheet that chose the book is closing; open the book once it has gone)
	_open.call_deferred(p)


## Start (or carry on with) piece `key` ("knit:<piece>:<colour>"): the needles come out at once, and the server starts
## counting.
func make(key: String) -> void:
	if _acts == null or _settled == "" or not _acts.makes(key):
		return
	var again := Net.nook_wip().has(key)
	_making = key
	_done_ms = float(Net.nook_wip().get(key, 0.0))
	_need_ms = _acts.seconds(NookActivities.decode(key)["kind"]) * 1000.0
	_run_s = 0.0
	_finish_wait = 0.0
	_resumes = 0
	_resume_wait = -1.0
	_set_activity(key)
	send_work.call("start", key)
	_refresh_progress()
	var kind := String(NookActivities.decode(key)["kind"])
	var line := _acts.line(kind + "_again" if again else kind)
	if line.contains("%s"):
		line = line % _acts.label(key)
	_host.show_hint(line)


## Stop whatever we're doing (standing up, Stop, the book closed, the nook no longer ours). We stay sitting; a piece
## we were making keeps, half-made.
func stop() -> void:
	if _activity == "":
		return
	if _making != "":
		var kind := String(NookActivities.decode(_making).get("kind", "knit"))
		_making = ""
		send_work.call("stop", "")
		_refresh_progress()
		_host.show_hint(_acts.line(kind + "_stop"))
	elif _activity == "watch":
		_host.show_hint(_acts.line("watch_stop"))
	_set_activity("")
	if _reading != null and is_instance_valid(_reading):
		var r := _reading
		_reading = null
		r.close()


# ── inside ──

func _set_activity(s: String) -> void:
	if s == _activity:
		return
	_activity = s
	if _snuggled:
		_companion.set_asleep(false)
	_snuggled = false
	NookActivityFx.show_on(_player, s)
	if _presence != null:
		_presence.set_nook_activity(s)
	if s != "" and not _companion.is_resting():
		_companion.issue_command("come")


func _bookmark(key: String, i: int) -> void:
	_marks = _books.mark(_marks, key, i)
	save_marks.call(_marks)


func _closed_book(key: String, i: int, last: bool) -> void:
	_bookmark(key, i)
	if _reading != null:
		_reading = null
	if _activity.begins_with("read"):
		_set_activity("")
		_host.show_hint(_acts.line("read_end" if last else "read_close"))


func _open(sheet: CozySheet) -> void:
	_sheet = sheet
	_host.open_sheet(sheet)


func _sheet_open() -> bool:
	return _sheet != null and is_instance_valid(_sheet) and not _sheet._closed


func _on_stood_up() -> void:
	_look()


# ── watching the night ──

## Every frame while watching (or while the eyes are closing or opening): the lids over the view, the first-person sky
## once they have shut over the wood (and the wood back once they have shut over the sky), a shooting star now and then;
## now and then our companion looks up too.
func _watch_step(delta: float) -> void:
	var watching := _activity == "watch"
	if watching and not _watch.active():
		_begin_sky()
	var was_sky := _watch.sky_on()
	var stars := _watch.stars_seen()
	_watch.step(watching, delta)
	if _sky != null:
		var proj := _watch.camera(_sky_at, _sky_yaw)
		if _watch.sky_on() and not was_sky:
			_sky_trees = _watch.frame_trees(proj, _watch.pick_trees(_sky_at, _sky_tree_list()), _sky.half_size())
			_sky.set_trees(_sky_trees)
		_sky.show_view(_watch.sky_on(), _watch.lid(), _watch.blur(), _watch.star())
		_sky.tick(delta)
		if _watch.sky_on():
			_sky_walker(proj)
	_hide_world(_watch.sky_on())
	if _watch.stars_seen() > stars:
		_on_star()
	if watching and _companion.is_met():
		_watch_glance -= delta
		if _watch_glance <= 0.0:
			_watch_glance = _watch.glance_every
			_companion.glance_toward(_player.position + Vector2(randf_range(-80.0, 80.0), -220.0))
	if not _watch.active():
		_end_sky()


## A shooting star: the first one a visit gets a quiet word, and our companion's eyes follow it up.
func _on_star() -> void:
	if _companion.is_met():
		_companion.glance_toward(_player.position + Vector2(randf_range(-60.0, 60.0), -240.0))
		_watch_glance = _watch.glance_every
	if not _star_said:
		_star_said = true
		var line := _acts.line("watch_star")
		if line != "":
			_host.show_hint(line)


## Starting to watch: where we lie and which way our head is, the sky (made the first time), and the lantern-whale if
## it's swimming. (The trees framing the view are worked out when the sky comes in, under the shut lids.)
func _begin_sky() -> void:
	_sky_at = _player.position
	var seat := _player.seat_index()
	var head := Vector2.LEFT
	if seat >= 0 and PlayerView.seats != null and seat < PlayerView.seats.size():
		head = PlayerView.seats.seat(seat)["face"]
	# (looking up with your head that way, what's past your head is at the top of the view)
	_sky_yaw = Vector2(0, -1).angle_to(-head)
	_watch.seed_stars(Time.get_ticks_usec())
	if _sky == null:
		_sky = NightWatchView.new()
		_sky.setup(_sky_cfg)
		var ui := _host.get_node_or_null("UI") if _host != null else null
		_host.add_child(_sky)
		if ui != null:
			_host.move_child(_sky, ui.get_index())
	var hs := _sky.half_size()
	if hs.y > 0.0:
		_watch.aspect = hs.x / hs.y   # (a shooting star crosses the whole view, whatever its shape)
	var w: Variant = whale_view.call()
	if w is LanternWhaleView and (w as LanternWhaleView).is_swimming():
		var span: Array = (w as LanternWhaleView).span()
		_sky.show_whale(int(span[0]), int(span[1]), (w as LanternWhaleView).cross)
	else:
		_sky.show_whale(0, 0, 0.0)


## The trees the sky can lean in round its edges, in world units: the wood's own (by kind), its great trees, and the
## cottages' great crowns. Seen from below they stand taller than their pictures on the moss do (a person is a third
## of a tree here, not half), so the ones round about lean in over the edges of the view.
func _sky_tree_list() -> Array:
	var data: Dictionary = _host.get("_world_data") if _host != null and _host.get("_world_data") is Dictionary else {}
	var sizes := { "round": [118.0, 34.0, 9.0], "oak": [130.0, 40.0, 11.0], "willow": [122.0, 40.0, 9.0] }
	var out: Array = []
	for t in data.get("trees", []):
		if t is Array and (t as Array).size() >= 2:
			var sz: Array = sizes.get(String(t[2]) if (t as Array).size() > 2 else "round", sizes["round"])
			out.append({ "at": Vector2(float(t[0]), float(t[1])), "h": sz[0], "r": sz[1], "w": sz[2] })
	for t in data.get("border_trees", []):
		if t is Array and (t as Array).size() >= 2:
			out.append({ "at": Vector2(float(t[0]), float(t[1])), "h": 118.0, "r": 34.0, "w": 9.0 })
	for lm in data.get("landmarks", []):
		if lm is Dictionary and lm.has("position"):
			out.append({ "at": WorldData.to_vec2(lm["position"]), "h": 190.0, "r": 70.0, "w": 24.0 })
	if _nooks != null and _nooks.active():
		var r: NookRules = _nooks.rules()
		for i in r.size():
			out.append({ "at": r.position_of(i), "h": 150.0, "r": 66.0, "w": 52.0 })
	return out


## The Sleepwalker, if it walks tonight and is near: its vast dark shape over the treetops.
func _sky_walker(proj: ViewProjection) -> void:
	var st: Dictionary = walker_state.call()
	var v: Variant = walker_view.call()
	if st.is_empty() or not (v is SleepwalkerView) or (st["pos"] as Vector2).distance_to(_sky_at) > _watch.reach * 1.6:
		_sky.show_walker(proj, null, 0.0, null, Rect2())
		return
	var sv := v as SleepwalkerView
	_sky.show_walker(proj, st["pos"], 150.0, sv.sheet(), sv.region())


## The world under the sky isn't drawn while the sky covers it all (it's back the moment the sky starts to go).
func _hide_world(hide: bool) -> void:
	if hide == _world_hidden or _host == null:
		return
	_world_hidden = hide
	for n in ["_world_art", "_scenery"]:
		var node: Variant = _host.get(n)
		if node is CanvasItem:
			(node as CanvasItem).visible = not hide


## Back to the ordinary view: the sky put away.
func _end_sky() -> void:
	_hide_world(false)
	if _sky != null:
		_sky.visible = false
		_sky.show_whale(0, 0, 0.0)


## A word about what's out tonight, if it's an odd night (or the lantern-whale is swimming), or "".
func _tonight_line() -> String:
	if bool(whale_out.call()):
		return _acts.line("watch_whale")
	var k := String(odd_kind.call())
	return _acts.line("watch_" + k) if k != "" else ""


## The eyes and the sky (tests), or null where there's no watching the night.
func watch() -> NookWatch:
	return _watch


## The first-person sky (tests), or null before the first watch.
func night_view() -> NightWatchView:
	return _sky


## Straight back to the ordinary view (the world is being rebuilt or left).
func _release_view() -> void:
	if _watch != null:
		_watch.reset()
	if _host != null and is_instance_valid(_host):
		_end_sky()


func _exit_tree() -> void:
	_release_view()


# ── making, with the server ──

## Every STEP while making: the piece in our lap grows; once its time is in, we ask the server to finish it.
func _work_step() -> void:
	if _making == "":
		return
	var f := making_fraction()
	var fx := _player.get_node_or_null("NookActivity") as NookActivityFx
	if fx != null:
		fx.progress = f
	if f >= 1.0 and _finish_wait <= 0.0 and _resume_wait < 0.0:
		_finish_wait = 4.0     # (asked again if no answer comes)
		send_work.call("finish", _making)


## The bar over the item bar while we make something: what it is, roughly how long is left, and how far through, from
## the time the server counts (`_done_ms` as it last said, plus our own count since); hidden otherwise. Called every STEP
## and whenever making starts or ends; the bar itself redraws only when its words or fill change.
func _refresh_progress() -> void:
	if _making == "" or _acts == null:
		if _progress != null and is_instance_valid(_progress) and _progress.visible:
			_progress.hide_progress()
			_lift_hint()
		return
	if _progress == null or not is_instance_valid(_progress):
		var ui := _host.get_node_or_null("UI") if _host != null else null
		if ui == null:
			return
		_progress = NookProgressView.new()
		ui.add_child(_progress)
	var was := _progress.visible
	var f := making_fraction()
	_progress.show_progress(_acts.progress_words(_making, f, _need_ms), f, _acts.progress_widest(_making))
	if not was:
		_lift_hint()


## The hint pill sits above the progress bar while it shows.
func _lift_hint() -> void:
	if _host != null and _host.has_method("set_hint_lift"):
		_host.set_hint_lift(_progress.lift() if _progress != null and is_instance_valid(_progress) else 0.0)


## The progress bar (tests), or null before we first made something.
func progress_view() -> NookProgressView:
	return _progress


## The server's word on what we've made and what we're at (on joining, and after each `nook_work`).
func _on_work(w: Dictionary) -> void:
	if _acts == null:
		return
	var made_key := _word(w, "made_key")
	if made_key != "" and made_key == _making:
		_making = ""
		_refresh_progress()
		_set_activity("")
		var line := _acts.line(String(NookActivities.decode(made_key).get("kind", "knit")) + "_done")
		if _word(w, "put_out") == made_key and _acts.line("made_out") != "":
			line = _acts.line("made_out")
		if line.contains("%s"):
			line = line % _acts.label(made_key)
		_host.show_hint(line)
		_companion.delight_at(_player.position)
		return
	if _making != "" and _word(w, "on") == _making:
		_done_ms = float(w.get("done_ms", _done_ms))
		_need_ms = maxf(1.0, float(w.get("need_ms", _need_ms)))
		_run_s = 0.0
		_resumes = 0
		_resume_wait = -1.0
		_refresh_progress()
	elif _making != "":
		_resume()


## A piece's key in the server's word on our work, or "" (it says null for none).
static func _word(w: Dictionary, field: String) -> String:
	var v: Variant = w.get(field)
	return v if v is String else ""


## The server isn't counting our piece (we lost touch and came back, or it restarted): pick it up again from what it kept,
## in a moment (it needs to hear where we are first). Whether we'll try.
func _resume() -> bool:
	if _settled == "" or _resumes >= RESUME_TRIES:
		return false
	if _resume_wait < 0.0:
		_resumes += 1
		_resume_wait = RESUME_EVERY
	return true


func _on_work_refused(reason: String, left_ms: int) -> void:
	if _making == "":
		return
	if reason == "too_soon":
		# (asked a moment too quickly after the last: ask again shortly)
		var key := _making
		get_tree().create_timer(0.4).timeout.connect(func() -> void:
			if _making == key:
				send_work.call("finish" if making_fraction() >= 1.0 else "start", key))
		return
	if reason == "not_yet":
		# (our count ran ahead of the server's: carry on for the time it says is left)
		_done_ms = maxf(0.0, _need_ms - float(left_ms))
		_run_s = 0.0
		_finish_wait = 0.0
		return
	if reason in ["not_working", "away"] and _resume():
		return
	_making = ""
	_refresh_progress()
	_set_activity("")
	_host.show_hint(_acts.line("made_away"))


## While we're at something, once our companion has come and lain down near us, it creeps in the last little way and
## curls up against our side (a short slide of the resting body; it gets up on its own as ever when we do).
func _snuggle() -> void:
	if _activity == "" or _snuggled or _settled == "" or not _companion.is_resting() or not _companion.is_met():
		return
	var off: Vector2 = SNUGGLE.get(_settled, Vector2(15, -2))
	if _player.facing().x < -0.2:
		off.x = -off.x
	var to := _player.position + off
	if _companion.position.distance_to(to) > SNUGGLE_NEAR:
		return
	_snuggled = true
	_companion.velocity = Vector2.ZERO
	var tw := _companion.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_companion, "position", to, 0.9)
	_companion.glance_toward(_player.position)
	_companion.set_asleep(true)


## Whether we sit on one of our own nook's seats; what we're doing ends when we don't.
func _look() -> void:
	var was := _settled
	_settled = ""
	var mine := _nooks.mine() if _nooks != null else -1
	if mine >= 0 and _player.is_sitting():
		var ours := {}
		for kind in NookRules.SEAT_KINDS:
			var ix := _nooks.seat_index(mine, kind)
			if ix >= 0:
				ours[kind] = ix
		_settled = NookActivities.settled_on(ours, _player.seat_index())
	if _settled == "" and _activity != "":
		stop()
	if _settled != "" and was == "" and not _hinted:
		_hinted = true
		_host.show_hint(_acts.line("settle_hint"))
