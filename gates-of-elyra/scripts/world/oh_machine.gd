class_name OhMachine
extends RefCounted
## OHMSTEAD's living rules (docs/worlds/ohmstead.md): living inside the machine, where the light on the grid's lines
## is the only material there is. Pure functions, numbers in and numbers out, no nodes; the world director
## (mechanics/worlds/ohmstead.gd) draws and sends, the server hook (Server.Worlds.Ohmstead) judges and pays.
##
##   * IN CIRCUIT: everyone standing on the same bright line is in circuit with whoever is next to them along it, and
##     four standing on the corners of one rectangle of bright lines close a loop (`links`, `loops`, `join_point`).
##   * THE LINES OUT: one line per world in the catalog; a packet runs out along each for every person there now
##     (`packets`), and a spark sent down one keeps it bright (`brightness`); which plug you stand at (`nearest_slot`).
##   * THE DRAFT: a patch of floor whose cells keep your light; the pen (`pen_next`), the cell underfoot (`cell_of`),
##     today's picture (`picture_index`, the twin of the server's) and finding it on the floor (`find_picture`, the
##     twin of `Server.Worlds.Ohmstead.find_picture/4`).
##   * THE CLOCK BREATHES: a ring of light from the clock every few minutes, a pure function of the shared clock
##     (`breath_age`, `breath_number`, `breath_radius`).
##   * RUNNING WITH THE RUNNERS: which passing runner your companion falls in beside (`runner_to_join`).

const NONE := -1073741824


# ── IN CIRCUIT ──────────────────────────────────────────────────────────────────────────────────────────

## Which bright lines a foot point stands on: x is the column index of the vertical line it is on (NONE if none), y
## the row index of the horizontal line (NONE if none). A point on a crossing is on both.
static func line_of(p: Vector2, major: float, tol: float) -> Vector2i:
	var out := Vector2i(NONE, NONE)
	if major <= 0.0:
		return out
	var cx := roundi(p.x / major)
	if absf(p.x - float(cx) * major) <= tol:
		out.x = cx
	var cy := roundi(p.y / major)
	if absf(p.y - float(cy) * major) <= tol:
		out.y = cy
	return out


## The links of current between `points` (foot positions): along every bright line, each point is in circuit with
## the next one along it, if they are no more than `max_len` apart. Returns [{ a, b, horizontal, at, from, to }]:
## the two points' indices (a nearer the line's start), which way the line runs, the line's own coordinate (its y
## if horizontal) and the stretch it covers along it. Points nearer than 4 units are one point (no link).
static func links(points: Array, major: float, tol: float, max_len: float) -> Array:
	var rows := {}
	var cols := {}
	for i in points.size():
		var l := line_of(points[i], major, tol)
		if l.y != NONE:
			if not rows.has(l.y):
				rows[l.y] = []
			rows[l.y].append(i)
		if l.x != NONE:
			if not cols.has(l.x):
				cols[l.x] = []
			cols[l.x].append(i)
	var out: Array = []
	for r in _sorted_keys(rows):
		_link_along(out, points, rows[r], true, float(r) * major, max_len)
	for c in _sorted_keys(cols):
		_link_along(out, points, cols[c], false, float(c) * major, max_len)
	return out


static func _sorted_keys(d: Dictionary) -> Array:
	var k := d.keys()
	k.sort()
	return k


static func _link_along(out: Array, points: Array, idx: Array, horizontal: bool, at: float, max_len: float) -> void:
	if idx.size() < 2:
		return
	var axis := 0 if horizontal else 1
	idx.sort_custom(func(i, j) -> bool:
		var vi: float = (points[i] as Vector2)[axis]
		var vj: float = (points[j] as Vector2)[axis]
		return vi < vj or (vi == vj and i < j))
	for k in range(idx.size() - 1):
		var a: int = idx[k]
		var b: int = idx[k + 1]
		var pa: float = (points[a] as Vector2)[axis]
		var pb: float = (points[b] as Vector2)[axis]
		var gap := pb - pa
		if gap < 4.0 or gap > max_len:
			continue
		out.append({ "a": a, "b": b, "horizontal": horizontal, "at": at, "from": pa, "to": pb })


## The loops closed by points standing on the corners of one rectangle of bright lines (all four corners taken, by
## four different points), no side longer than `max_span`. Returns [Rect2] in world units, smallest first.
static func loops(points: Array, major: float, tol: float, max_span: float) -> Array:
	var taken := {}
	for p in points:
		var l := line_of(p, major, tol)
		if l.x != NONE and l.y != NONE:
			taken[Vector2i(l.x, l.y)] = true
	var corners := taken.keys()
	var out: Array = []
	var span := floori(max_span / major) if major > 0.0 else 0
	for a in corners:
		for b in corners:
			var ca: Vector2i = a
			var cb: Vector2i = b
			if cb.x <= ca.x or cb.y <= ca.y or cb.x - ca.x > span or cb.y - ca.y > span:
				continue
			if taken.has(Vector2i(ca.x, cb.y)) and taken.has(Vector2i(cb.x, ca.y)):
				out.append(Rect2(Vector2(ca) * major, Vector2(cb - ca) * major))
	out.sort_custom(func(r1: Rect2, r2: Rect2) -> bool:
		return r1.get_area() < r2.get_area() or (r1.get_area() == r2.get_area() and r1.position < r2.position))
	return out


## Where your companion should stand to be in circuit with you: on the bright line you're on, `gap` along it, on the
## side it's already on. If you stand on a crossing, the line it's nearer. Vector2.INF when you're on no line. A foot
## point; the body stands `foot` above it.
static func join_point(player: Vector2, companion: Vector2, major: float, tol: float, gap: float) -> Vector2:
	var l := line_of(player, major, tol)
	if l.x == NONE and l.y == NONE:
		return Vector2.INF
	var horizontal := l.y != NONE
	if l.x != NONE and l.y != NONE:
		horizontal = absf(companion.y - float(l.y) * major) <= absf(companion.x - float(l.x) * major)
	if horizontal:
		var side := 1.0 if companion.x >= player.x else -1.0
		return Vector2(player.x + side * gap, float(l.y) * major)
	var vside := 1.0 if companion.y >= player.y else -1.0
	return Vector2(float(l.x) * major, player.y + vside * gap)


# ── THE LINES OUT ───────────────────────────────────────────────────────────────────────────────────────

## How far along a line (0..length) each of its packets is at `t` seconds on the shared clock: one per person in that
## world (at most `max_n`), evenly spaced, running outward at `speed`. `salt` staggers one line from the next.
static func packets(people: int, t: float, length: float, speed: float, max_n: int, salt: int) -> Array:
	var n := clampi(people, 0, max_n)
	var out: Array = []
	if n <= 0 or length <= 0.0:
		return out
	for k in n:
		out.append(fposmod(t * speed + length * float(k) / float(n) + float(salt) * 37.0, length))
	return out


## The plug nearest `pos` within `reach` (index into the panel's slots, top to bottom), or -1. Plug i is at
## (panel.x, panel.y + i * spacing).
static func nearest_slot(pos: Vector2, panel: Vector2, spacing: float, count: int, reach: float) -> int:
	if count <= 0 or spacing <= 0.0:
		return -1
	var i := clampi(roundi((pos.y - panel.y) / spacing), 0, count - 1)
	return i if pos.distance_to(panel + Vector2(0.0, float(i) * spacing)) <= reach else -1


## How bright a line burns (0 its resting light .. 1 as bright as it goes) with `stacks` sparks in it now.
static func brightness(stacks: int, max_stacks: int) -> float:
	if stacks <= 0 or max_stacks <= 0:
		return 0.0
	return clampf(0.45 + 0.55 * float(stacks - 1) / float(maxi(1, max_stacks - 1)), 0.0, 1.0)


# ── THE DRAFT ───────────────────────────────────────────────────────────────────────────────────────────

## The Draft's cell a foot point is in, or (-1, -1) off it.
static func cell_of(p: Vector2, origin: Vector2, cell: float, cols: int, rows: int) -> Vector2i:
	if cell <= 0.0:
		return Vector2i(-1, -1)
	var c := floori((p.x - origin.x) / cell)
	var r := floori((p.y - origin.y) / cell)
	if c < 0 or r < 0 or c >= cols or r >= rows:
		return Vector2i(-1, -1)
	return Vector2i(c, r)


## The pen's next state when Use is pressed: up ("") -> "draw" -> "rub" -> up.
static func pen_next(pen: String) -> String:
	match pen:
		"":
			return "draw"
		"draw":
			return "rub"
	return ""


## Today's picture: the index into `n` pictures for UTC `day` (DayClock.shuffle, the server's twin).
static func picture_index(day: int, n: int, salt: int) -> int:
	if n <= 0:
		return -1
	return int(DayClock.shuffle(day, n, 1, salt)[0])


## A picture's lit cells, from its rows ("X" lit, "." not): [Vector2i(col, row)].
static func picture_cells(rows: Array) -> Array:
	var out: Array = []
	for r in rows.size():
		var line := String(rows[r])
		for c in line.length():
			if line[c] == "X":
				out.append(Vector2i(c, r))
	return out


## Where on the floor the picture is (its top-left cell), or (-1, -1): every "X" lit and every "." in its own box
## dark, anywhere it fits on a `cols` x `rows_n` floor. `lit` is a Dictionary of Vector2i -> anything. Scanned top
## to bottom, left to right; the first place wins (the server's twin scans the same way).
static func find_picture(lit: Dictionary, rows: Array, cols: int, rows_n: int) -> Vector2i:
	if rows.is_empty():
		return Vector2i(-1, -1)
	var h := rows.size()
	var w := String(rows[0]).length()
	for oy in range(0, rows_n - h + 1):
		for ox in range(0, cols - w + 1):
			var ok := true
			for r in h:
				var line := String(rows[r])
				for c in w:
					if lit.has(Vector2i(ox + c, oy + r)) != (line[c] == "X"):
						ok = false
						break
				if not ok:
					break
			if ok:
				return Vector2i(ox, oy)
	return Vector2i(-1, -1)


# ── THE CLOCK BREATHES ──────────────────────────────────────────────────────────────────────────────────

## Seconds since the clock's last breath began (0..period).
static func breath_age(unix_ms: int, period_s: float) -> float:
	var p := maxi(1, roundi(period_s * 1000.0))
	return float(posmod(unix_ms, p)) / 1000.0


## Which breath this is (counts up forever; the same on every client).
static func breath_number(unix_ms: int, period_s: float) -> int:
	var p := maxi(1, roundi(period_s * 1000.0))
	return floori(float(unix_ms) / float(p))


## How far the breath's ring has run from the clock, `age` seconds into a breath: -1 while the pulse is still
## climbing the beam (the first `rise_s`), then outward at `speed`.
static func breath_radius(age: float, rise_s: float, speed: float) -> float:
	if age < rise_s:
		return -1.0
	return (age - rise_s) * speed


# ── RUNNING WITH THE RUNNERS ────────────────────────────────────────────────────────────────────────────

## Which passing runner your companion might fall in beside: the nearest within `near` of it that is not running
## straight at it ([{ pos, dir }] as GridRunners.positions gives them). -1 for none.
static func runner_to_join(runners: Array, companion: Vector2, near: float) -> int:
	var best := -1
	var best_d := near
	for i in runners.size():
		var r: Dictionary = runners[i]
		var pos: Vector2 = r["pos"]
		var d := pos.distance_to(companion)
		if d > best_d:
			continue
		var dir: Vector2 = r["dir"]
		if d > 1.0 and dir.dot((companion - pos) / d) > 0.8:
			continue
		best = i
		best_d = d
	return best
