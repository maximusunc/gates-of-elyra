class_name TestChannelRecovery
## Tests for ChannelRecovery: what the client does when the server's side of its world breaks while the
## connection stays up (one quiet rejoin, then the card). Pure, driven with a hand-wound clock.

static func run_all() -> int:
	var fails := 0
	print("TestChannelRecovery")
	fails += _test_first_loss_rejoins()
	fails += _test_second_loss_soon_gives_up()
	fails += _test_loss_much_later_rejoins_again()
	fails += _test_refused_or_silent_rejoin_gives_up()
	fails += _test_try_again()
	fails += _test_reset()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_first_loss_rejoins() -> int:
	var fails := 0
	var r := ChannelRecovery.new()
	fails += _ok(r.lost(1000) == "rejoin", "the first loss is retried quietly")
	fails += _ok(r.state == ChannelRecovery.REJOINING, "…and we're rejoining")
	fails += _ok(not r.timed_out(1000 + ChannelRecovery.REJOIN_TIMEOUT_MS - 1), "a rejoin has a while to answer")
	fails += _ok(r.joined() and r.state == ChannelRecovery.OK, "a welcome ends the rejoin")
	fails += _ok(not r.joined(), "a welcome with no rejoin under way isn't a recovery")
	return fails


static func _test_second_loss_soon_gives_up() -> int:
	var fails := 0
	var r := ChannelRecovery.new()
	r.lost(1000)
	r.joined()
	fails += _ok(r.lost(1000 + ChannelRecovery.WINDOW_MS - 1) == "broken", "breaking again within a minute gives up")
	fails += _ok(r.lost(999999) == "broken", "once given up, it stays given up")
	var r2 := ChannelRecovery.new()
	r2.lost(1000)
	fails += _ok(r2.lost(1200) == "broken", "breaking again while still rejoining gives up")
	return fails


static func _test_loss_much_later_rejoins_again() -> int:
	var fails := 0
	var r := ChannelRecovery.new()
	r.lost(1000)
	r.joined()
	fails += _ok(r.lost(1000 + ChannelRecovery.WINDOW_MS) == "rejoin", "a loss a minute or more later is a fresh one-off")
	return fails


static func _test_refused_or_silent_rejoin_gives_up() -> int:
	var fails := 0
	var r := ChannelRecovery.new()
	fails += _ok(not r.join_failed(), "a refused join with no rejoin under way is someone else's business")
	r.lost(1000)
	fails += _ok(r.join_failed() and r.state == ChannelRecovery.BROKEN, "a refused rejoin gives up")
	var r2 := ChannelRecovery.new()
	r2.lost(1000)
	fails += _ok(r2.timed_out(1000 + ChannelRecovery.REJOIN_TIMEOUT_MS), "a rejoin that never answers gives up")
	fails += _ok(not r2.timed_out(1000 + 2 * ChannelRecovery.REJOIN_TIMEOUT_MS), "…once")
	return fails


static func _test_try_again() -> int:
	var fails := 0
	var r := ChannelRecovery.new()
	r.lost(1000)
	r.lost(2000)
	r.retry(5000)
	fails += _ok(r.state == ChannelRecovery.REJOINING, "Try again rejoins")
	fails += _ok(r.joined(), "…and can succeed")
	fails += _ok(r.lost(6000) == "broken", "breaking straight after Try again shows the card again, no second quiet retry")
	return fails


static func _test_reset() -> int:
	var fails := 0
	var r := ChannelRecovery.new()
	r.lost(1000)
	r.lost(2000)
	r.reset()
	fails += _ok(r.state == ChannelRecovery.OK and r.lost(3000) == "rejoin", "a new connection or another world starts afresh")
	return fails
