class_name GfWriter
extends RefCounted
## GLYPHFALL's living rules (docs/worlds/glyphfall.md), pure: state in, state out, no nodes. The valley is a
## description that is still being written, and everything here is a rule about that writing:
##
##   * THE WRITER AT WORK: the writer's caret wanders the page on a clock everyone shares. Every `period` it goes to
##     one thing (a tree, some flowers, a bench, from the spec's list) and draws a line through it, with a query in the
##     margin ("a pine?"). Until the line is settled any reader standing by may say STET (let it stand); otherwise the
##     writer's second thought takes its place for a while, then the first comes back. Which thing, where the caret
##     is and what each revision looks like now are pure functions of the shared clock (`target`, `phase`,
##     `caret_at`). The target is DayClock.mix, so the server's twin (Server.Worlds.Glyphfall) needs no copy of
##     anything but this one rule (`target`), held to the same vectors.
##   * WRITTEN IN: stand still a while and the page writes a sentence about you (`describe`, `wrap`); it is made
##     only of what every screen already knows (names, companions' animals, where you stand), so friends read the
##     same words. When you walk on it turns to the past tense and fades.
##   * WORDS INTO THINGS: a loose word written into the Unwritten is typed in, then becomes the thing it names, and
##     a long while later goes back to being a word, and fades (`writ_look`).
##   * TODAY'S LINE: the writer adds one new sentence to the Long Sentence each UTC day (`todays_line`).

const PHASE_NONE := 0      # not begun (or long settled)
const PHASE_COMING := 1    # the caret is on its way
const PHASE_STRUCK := 2    # crossed out, a query in the margin: a reader may say stet
const PHASE_REVISED := 3   # nobody did: the second thought stands in its place for a while
const PHASE_KEPT := 4      # somebody said stet: the line is lifted, marked with stet's dots


## The revision cycle a moment falls in.
static func cycle_of(unix_ms: int, period_ms: int) -> int:
	period_ms = maxi(period_ms, 1000)
	return floori(float(unix_ms) / float(period_ms)) if unix_ms < 0 else unix_ms / period_ms


## Which of `n` things the writer revises in `cycle`. Even cycles pick among the even-numbered things and odd cycles
## among the odd ones, so it is never the same one twice running. Twin: Server.Worlds.Glyphfall.target.
static func target(cycle: int, n: int, salt: int) -> int:
	if n <= 0:
		return -1
	var p := posmod(cycle, 2)
	var count := (n + 1 - p) / 2
	if count <= 0:
		return 0
	return p + 2 * (DayClock.mix(cycle, salt) % count)


## The state of `cycle`'s revision at `unix_ms`. cfg: { period_s, travel_s, live_cycles, hold_cycles }. kept: a reader
## said stet. Returns { phase, t } where t is 0..1 through that phase.
static func phase(unix_ms: int, cycle: int, cfg: Dictionary, kept: bool) -> Dictionary:
	var p := int(float(cfg.get("period_s", 360)) * 1000.0)
	var travel := int(float(cfg.get("travel_s", 70)) * 1000.0)
	var live := maxi(1, int(cfg.get("live_cycles", 2)))
	var hold := maxi(0, int(cfg.get("hold_cycles", 5)))
	var start := cycle * p
	var ms := unix_ms - start
	if ms < 0:
		return { "phase": PHASE_NONE, "t": 0.0 }
	if ms < travel:
		return { "phase": PHASE_COMING, "t": float(ms) / float(maxi(travel, 1)) }
	var settle := live * p
	if ms < settle:
		return { "phase": PHASE_KEPT if kept else PHASE_STRUCK, "t": float(ms - travel) / float(maxi(settle - travel, 1)) }
	if kept:
		return { "phase": PHASE_NONE, "t": 0.0 }
	if ms < settle + hold * p:
		return { "phase": PHASE_REVISED, "t": float(ms - settle) / float(maxi(hold * p, 1)) }
	return { "phase": PHASE_NONE, "t": 0.0 }


## The cycles whose revisions can show at `unix_ms`, oldest first.
static func active_cycles(unix_ms: int, cfg: Dictionary) -> Array:
	var p := int(float(cfg.get("period_s", 360)) * 1000.0)
	var span := maxi(1, int(cfg.get("live_cycles", 2))) + maxi(0, int(cfg.get("hold_cycles", 5)))
	var cur := cycle_of(unix_ms, p)
	var out: Array = []
	for c in range(cur - span + 1, cur + 1):
		out.append(c)
	return out


## Whether a stet for `cycle` may be said at `unix_ms`: the thing is crossed out and not yet settled. Twin on the server.
static func can_stet(unix_ms: int, cycle: int, cfg: Dictionary) -> bool:
	return int(phase(unix_ms, cycle, cfg, false)["phase"]) == PHASE_STRUCK


## Where the caret is at `unix_ms`, in world px: on its way from the last thing to this cycle's along the page's
## lines (across first, then down, like a cursor), then waiting beside it. from/to: the two things' places.
## `beside`: where it sits relative to a thing.
static func caret_at(unix_ms: int, cfg: Dictionary, from: Vector2, to: Vector2, beside := Vector2(28, -30)) -> Vector2:
	var p := int(float(cfg.get("period_s", 360)) * 1000.0)
	var travel := maxi(1, int(float(cfg.get("travel_s", 70)) * 1000.0))
	var ms := posmod(unix_ms, p)
	var a := from + beside
	var b := to + beside
	if ms >= travel:
		return b
	var f := float(ms) / float(travel)
	var dx := absf(b.x - a.x)
	var dy := absf(b.y - a.y)
	var tot := maxf(dx + dy, 0.001)
	var along := f * tot
	if along <= dx:
		return Vector2(a.x + signf(b.x - a.x) * along, a.y)
	return Vector2(b.x, a.y + signf(b.y - a.y) * (along - dx))


## A sentence about the people lingering together, in the writer's lower case (names keep their capitals).
## people: [{ name, form, seated }] (form: the companion's animal, or ""). place: where ("by the water").
## seed: picks the phrasing (every screen uses the same one). past: once they've walked on.
static func describe(people: Array, place: String, past: bool, seed: int) -> String:
	if people.is_empty():
		return ""
	var names: Array = []
	var forms: Array = []
	var seated := 0
	for p in people:
		names.append(_clean_name(String((p as Dictionary).get("name", ""))))
		forms.append(String((p as Dictionary).get("form", "")))
		if bool((p as Dictionary).get("seated", false)):
			seated += 1
	var h := absi(seed)
	if people.size() == 1:
		var who: String = names[0]
		var verb := ("sat" if past else "sits") if seated > 0 else ("stood" if past else "stands")
		var pet := "a " + String(forms[0]) if String(forms[0]) != "" else "their companion"
		var tail := ""
		match h % 4:
			0: tail = ", and %s %s at their feet." % [pet, "waited" if past else "waits"]
			1: tail = ". %s %s them company." % [pet, "kept" if past else "keeps"]
			2: tail = ", with %s close by, and neither of them %s in any hurry." % [pet, "was" if past else "is"]
			_: tail = ". beside them %s %s at whatever they %s at." % [pet, "looked" if past else "looks", "looked" if past else "look"]
		return "%s %s %s%s" % [who, verb, place, tail]
	var who := ""
	if names.size() == 2:
		who = "%s and %s" % [names[0], names[1]]
	elif names.size() == 3:
		who = "%s, %s and %s" % [names[0], names[1], names[2]]
	else:
		who = "%s, %s and %d others" % [names[0], names[1], names.size() - 2]
	var verb := ("sat" if past else "sit") if seated * 2 >= people.size() else ("stood" if past else "stand")
	var animals: Array = []
	for f in forms:
		if String(f) != "" and animals.size() < 3:
			animals.append("a " + String(f))
	var pets := ""
	if animals.size() == 1 and people.size() == 2:
		pets = ", %s and another," % animals[0]
	elif animals.size() == 2:
		pets = ", %s and %s," % [animals[0], animals[1]]
	elif animals.size() == 3:
		pets = ", %s, %s and %s," % [animals[0], animals[1], animals[2]]
	var tail := ""
	match h % 3:
		0: tail = ". their companions%s %s found each other." % [pets, "had" if past else "have"]
		1: tail = ", and nobody %s anything. it %s enough." % ["said" if past else "says", "was" if past else "is"]
		_: tail = ". their companions%s %s a little apart, the way old friends do." % [pets, "lay" if past else "lie"]
	return "%s %s %s together%s" % [who, verb, place, tail]


## Names as the page can write them: letters, spaces, an apostrophe or a hyphen; "someone" if nothing is left.
static func _clean_name(n: String) -> String:
	var out := ""
	for i in n.length():
		var ch := n[i]
		if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or ch == " " or ch == "'" or ch == "-":
			out += ch
	out = out.strip_edges()
	return out if out != "" else "someone"


## Wrap `text` to lines of at most `width` characters, at spaces (a longer word is cut).
static func wrap(text: String, width: int) -> Array:
	width = maxi(width, 4)
	var out: Array = []
	var line := ""
	for w in text.split(" ", false):
		var word := String(w)
		while word.length() > width:
			if line != "":
				out.append(line)
				line = ""
			out.append(word.substr(0, width))
			word = word.substr(width)
		if line == "":
			line = word
		elif line.length() + 1 + word.length() <= width:
			line += " " + word
		else:
			out.append(line)
			line = word
	if line != "":
		out.append(line)
	return out


## A stable small hash of a string (the same on every screen): which phrasing a group's sentence takes.
static func seed_of(text: String) -> int:
	var h := 2166136261
	for i in text.length():
		h = ((h ^ text.unicode_at(i)) * 16777619) & 0xFFFFFFFF
	return h


## How a word written into the Unwritten looks `age` seconds after it was written, of `life` seconds:
## { word, thing } each 0..1. It is typed in (the word), becomes the thing it names, stands, and near the end goes
## back to being a word, which fades. cfg: { type_s, become_s, fade_s }.
static func writ_look(age: float, life: float, cfg: Dictionary) -> Dictionary:
	var type_s := float(cfg.get("type_s", 1.2))
	var become := float(cfg.get("become_s", 2.4))
	var fade := float(cfg.get("fade_s", 60.0))
	var blend := 0.8
	if age < 0.0 or age >= life:
		return { "word": 0.0, "thing": 0.0, "typed": 0.0 }
	var typed := clampf(age / maxf(type_s, 0.01), 0.0, 1.0)
	var end_word := life - fade
	if age < become:
		return { "word": 1.0, "thing": 0.0, "typed": typed }
	if age < become + blend:
		var f := (age - become) / blend
		return { "word": 1.0 - f, "thing": f, "typed": 1.0 }
	if age < end_word - blend:
		return { "word": 0.0, "thing": 1.0, "typed": 1.0 }
	if age < end_word:
		var g := (age - (end_word - blend)) / blend
		return { "word": g, "thing": 1.0 - g, "typed": 1.0 }
	return { "word": clampf((life - age) / maxf(fade, 0.01), 0.0, 1.0), "thing": 0.0, "typed": 1.0 }


## Today's new sentence: one of `lines`, in turn, a new one each UTC day.
static func todays_line(day: int, lines: Array) -> String:
	if lines.is_empty():
		return ""
	return String(lines[posmod(day, lines.size())])


## Whether a word may be written at `at`: inside `rect` (Rect2), clear of every `keep` ([Vector2 centre, radius]) and
## at least `spacing` from every other written word's place (`others`, Vector2s). Twin on the server.
static func may_write(at: Vector2, rect: Rect2, keep: Array, others: Array, spacing: float) -> String:
	if not rect.has_point(at):
		return "outside"
	for k in keep:
		if at.distance_to(k[0]) < float(k[1]):
			return "kept"
	for o in others:
		if at.distance_to(o) < spacing:
			return "crowded"
	return ""
