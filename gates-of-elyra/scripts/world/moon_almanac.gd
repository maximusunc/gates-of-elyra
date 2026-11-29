class_name MoonAlmanac
extends RefCounted
## DEEP NIGHT's MOON-FLOWERS (Dozewood, issue #189): which of the twelve kinds are open on a UTC day. A pure function
## of the day, so everyone's wood has the same four open, with nothing stored or sent. The server has a twin
## (`Server.MoonFlowers`) held to the same test vectors, so it can tell which may be pressed today.
##
## The days run in CYCLES just long enough for every kind to open once (twelve kinds, four a day: three days). Each
## cycle shuffles the kinds by a small integer hash of its number (`mix`), and each day of it takes the next four. So
## every kind opens once in every cycle, in different company each time, and nobody waits weeks for the last one.
##
## No node references: numbers in, indices out.

const MASK := 0xFFFFFFFF


## A small integer hash of (cycle, kind index), 0..2^32-1 (the server's `mix/2` is the same).
static func mix(c: int, i: int) -> int:
	var x := (c * 73856093 + i * 19349663 + 0x5BD1E995) & MASK
	x = x ^ (x >> 15)
	x = (x * 0x2C1B3C6D) & MASK
	x = x ^ (x >> 12)
	x = (x * 0x297A2D39) & MASK
	return x ^ (x >> 15)


## How many days a cycle has: enough for every kind to open once.
static func cycle_days(n: int, per_day: int) -> int:
	return maxi(1, (n + per_day - 1) / maxi(1, per_day))


## The kind indices (0..n-1, ascending) open on UTC `day`: `per_day` of `n`.
static func open_today(day: int, n: int, per_day: int) -> Array:
	if n <= 0:
		return []
	per_day = clampi(per_day, 1, n)
	var length := cycle_days(n, per_day)
	var c := floori(float(day) / float(length)) if day < 0 else day / length
	var s := posmod(day, length)
	var order: Array = range(n)
	order.sort_custom(func(a: int, b: int) -> bool:
		var ha := mix(c, a)
		var hb := mix(c, b)
		return ha < hb or (ha == hb and a < b))
	var slice: Array = order.slice(s * per_day, s * per_day + per_day)
	for i in order:   # the last day of an uneven cycle tops up from the start of the order
		if slice.size() >= per_day:
			break
		if not slice.has(i):
			slice.append(i)
	slice.sort()
	return slice
