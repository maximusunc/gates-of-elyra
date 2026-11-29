class_name DreamAlmanac
extends RefCounted
## THE NIGHTLY DREAM (Dozewood, issue #187): which landmark each nap spot dreams of, today. A pure function of
## the UTC date, so everyone's companion dreams the same dreams on the same day, with nothing stored or sent.
## The server has a twin (`Server.DreamAlmanac`) held to the same test vectors, so it can tell which dreams'
## gifts may be claimed today.
##
##   * Spot 0 (the hollow by the landing, where the secret is learned) always dreams the FIXED landmark (the
##     Crooked Arch): the secret's place has to stay put.
##   * Spots 1, 2 and 3 dream of the ROTATING landmarks, one each, shifting by one each day: spot k on day d
##     dreams rotating[(d + k - 1) mod n]. With four rotating landmarks and three spots, one rests each day.
##
## No node references: numbers and strings in, keys out.

const DAY_MS := 86_400_000


## The UTC day number of a moment (ms since the Unix epoch).
static func day_of(unix_ms: int) -> int:
	return floori(float(unix_ms) / float(DAY_MS)) if unix_ms < 0 else unix_ms / DAY_MS


## Which rotating landmark spot `spot` dreams of on `day`, as an index into a list of `n`, or -1 for the fixed
## landmark (spot 0, or no rotating landmarks at all).
static func rotating_index(spot: int, day: int, n: int) -> int:
	if spot <= 0 or n <= 0:
		return -1
	return posmod(day + spot - 1, n)


## Each spot's landmark key on `day`: `fixed` for spot 0, the rotation for the rest.
static func today(day: int, spots: int, fixed: String, rotating: Array) -> Array:
	var out: Array = []
	for s in spots:
		var i := rotating_index(s, day, rotating.size())
		out.append(fixed if i < 0 else String(rotating[i]))
	return out
