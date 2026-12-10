class_name TestReconnect
## Tests for ReconnectPlan (how many quiet tries after a drop, and how long between them) and HeartbeatWatch
## (noticing a link that died without closing). Both pure; the clock is wound by hand.

static func run_all() -> int:
	var fails := 0
	print("TestReconnect")
	fails += _test_plan_tries_then_gives_up()
	fails += _test_plan_starts_afresh()
	fails += _test_heartbeat_answered()
	fails += _test_heartbeat_unanswered()
	fails += _test_heartbeat_resent_keeps_first_clock()
	fails += _test_heartbeat_other_replies()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_plan_tries_then_gives_up() -> int:
	var fails := 0
	var p := ReconnectPlan.new()
	fails += _ok(not p.trying() and not p.quiet(), "nothing is being tried at first")
	var waits: Array = []
	for i in ReconnectPlan.DELAYS.size():
		waits.append(p.next_delay())
		fails += _ok(p.quiet(), "quiet try %d keeps the gate down" % (i + 1))
	fails += _ok(waits == ReconnectPlan.DELAYS, "each quiet try waits its turn: %s" % [waits])
	fails += _ok(waits[0] <= 1.0 and waits[-1] > waits[0], "…the first soon, the later ones longer")
	fails += _ok(p.trying(), "…and a try is under way")
	var patient: Array = []
	for i in ReconnectPlan.PATIENT_DELAYS.size():
		patient.append(p.next_delay())
		fails += _ok(not p.quiet() and p.trying(), "patient try %d shows the gate, still trying" % (i + 1))
	fails += _ok(patient == ReconnectPlan.PATIENT_DELAYS, "then each patient try waits its turn: %s" % [patient])
	var total := 0.0
	for w in waits + patient:
		total += float(w)
	fails += _ok(total >= 120.0, "…riding out a server restart of a couple of minutes (%.0f s in all)" % total)
	fails += _ok(p.next_delay() < 0.0, "after the last try there are none left (the gate says so)")
	fails += _ok(p.next_delay() < 0.0, "…and asking again doesn't wrap round")
	return fails


static func _test_plan_starts_afresh() -> int:
	var fails := 0
	var p := ReconnectPlan.new()
	p.next_delay()
	p.next_delay()
	p.succeeded()
	fails += _ok(not p.trying(), "a success ends the tries")
	fails += _ok(p.next_delay() == ReconnectPlan.DELAYS[0], "a later drop gets the full set again")
	return fails


static func _test_heartbeat_answered() -> int:
	var fails := 0
	var h := HeartbeatWatch.new()
	fails += _ok(not h.dead(999999), "nothing sent, nothing dead")
	h.sent("5", 1000)
	fails += _ok(not h.dead(1000 + HeartbeatWatch.REPLY_TIMEOUT_MS - 1), "a heartbeat has a while to be answered")
	h.replied("5")
	fails += _ok(not h.dead(1000 + HeartbeatWatch.REPLY_TIMEOUT_MS * 10), "an answered heartbeat keeps the link alive")
	return fails


static func _test_heartbeat_unanswered() -> int:
	var fails := 0
	var h := HeartbeatWatch.new()
	h.sent("5", 1000)
	fails += _ok(h.dead(1000 + HeartbeatWatch.REPLY_TIMEOUT_MS), "an unanswered heartbeat means the link is gone")
	h.reset()
	fails += _ok(not h.dead(1000 + HeartbeatWatch.REPLY_TIMEOUT_MS * 2), "a new connection starts clean")
	return fails


static func _test_heartbeat_resent_keeps_first_clock() -> int:
	var fails := 0
	var h := HeartbeatWatch.new()
	h.sent("5", 1000)
	h.sent("9", 1000 + HeartbeatWatch.REPLY_TIMEOUT_MS - 100)
	fails += _ok(h.dead(1000 + HeartbeatWatch.REPLY_TIMEOUT_MS), "sending more doesn't keep a silent link alive")
	h.replied("9")
	fails += _ok(not h.dead(1000 + HeartbeatWatch.REPLY_TIMEOUT_MS * 3), "…but the newest one's answer does")
	return fails


static func _test_heartbeat_other_replies() -> int:
	var fails := 0
	var h := HeartbeatWatch.new()
	h.sent("5", 1000)
	h.replied("4")
	h.replied("")
	fails += _ok(h.dead(1000 + HeartbeatWatch.REPLY_TIMEOUT_MS), "replies to other messages don't count as the heartbeat's")
	return fails
