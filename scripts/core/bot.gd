class_name Bot
extends RefCounted
## Computer player. It only looks at view_for(seat): no peeking at hidden cards.

## Finds the best disjoint melds in a hand.
## Returns {melds: Array[Array], value, used, pure}.
static func solve(hand: Array, need_pure := false, max_use := 99) -> Dictionary:
	var cands := _candidates(hand)
	var by_low := {}
	for c in cands:
		var low := 0
		while not (c.mask >> low) & 1:
			low += 1
		if not by_low.has(low):
			by_low[low] = []
		by_low[low].append(c)
	var ctx := {"best": -1, "picked": [], "pure": false, "used": 0, "value": 0, "seen": {}, "need": need_pure, "max": max_use, "n": hand.size(), "by": by_low}
	_search(ctx, 0, 0, 0, 0, false, [])
	var out := []
	for c in ctx.picked:
		out.append(c.cards)
	return {"melds": out, "value": ctx.value, "used": ctx.used, "pure": ctx.pure}

static func _search(ctx: Dictionary, pos: int, mask: int, value: int, used: int, pure: bool, picked: Array) -> void:
	if (pure or not ctx.need) and value > ctx.best and used > 0:
		ctx.best = value
		ctx.value = value
		ctx.picked = picked.duplicate()
		ctx.pure = pure
		ctx.used = used
	while pos < ctx.n and ((mask >> pos) & 1 or not ctx.by.has(pos)):
		pos += 1
	if pos >= ctx.n or ctx.seen.size() > 6000:
		return
	var key := (mask << 6) | (pos << 1) | int(pure)
	if ctx.seen.get(key, -1) >= value:
		return
	ctx.seen[key] = value
	for c in ctx.by[pos]:
		if c.mask & mask == 0 and used + c.cards.size() <= ctx.max:
			picked.append(c)
			_search(ctx, pos + 1, mask | c.mask, value + c.value, used + c.cards.size(), pure or c.pure, picked)
			picked.pop_back()
	_search(ctx, pos + 1, mask, value, used, pure, picked)

static func _candidates(hand: Array) -> Array:
	var at := {}   # suit*20+rank -> positions (rank 14 = high ace)
	var jokers := []
	for i in hand.size():
		var c: int = hand[i]
		if Rules.is_joker(c):
			jokers.append(i)
			continue
		var ranks := [Rules.rank(c)]
		if ranks[0] == 1:
			ranks.append(14)
		for r in ranks:
			var k: int = Rules.suit(c) * 20 + r
			if not at.has(k):
				at[k] = []
			at[k].append(i)
	var out := []
	for s in 4:
		for start in range(1, 13):
			for size in range(3, 6):
				if start + size - 1 > 14:
					break
				var keys := []
				for r in range(start, start + size):
					keys.append(s * 20 + r)
				_combine(hand, at, jokers, keys, out)
	for r in range(1, 14):
		for skip in range(-1, 4):
			var keys := []
			for s in 4:
				if s != skip:
					keys.append(s * 20 + r)
			_combine(hand, at, jokers, keys, out)
	return out

static func _combine(hand: Array, at: Dictionary, jokers: Array, keys: Array, out: Array) -> void:
	var missing := 0
	for k in keys:
		if not at.has(k):
			missing += 1
	if missing > 1 or (missing == 1 and jokers.is_empty()):
		return
	var picks := [[]]
	for k in keys:
		var next := []
		for p in picks:
			for i in (at[k] if at.has(k) else jokers):
				if not p.has(i):
					next.append(p + [i])
		picks = next
	for p in picks:
		var cards := []
		var mask := 0
		for i in p:
			cards.append(hand[i])
			mask |= 1 << i
		var m := Rules.build(cards)
		if not m.is_empty():
			out.append({"cards": cards, "mask": mask, "value": Rules.meld_value(m), "pure": Rules.is_pure_run(m)})


## How much a loose card is worth keeping.
static func keep_score(c: int, hand: Array, view: Dictionary) -> float:
	if Rules.is_joker(c):
		return 1000.0
	var score := 0.0
	var gone := {}   # copies already visible elsewhere
	for x in view.discard:
		gone[x % 52] = gone.get(x % 52, 0) + 1
	for m in view.melds:
		for x in m.cards:
			if not Rules.is_joker(x):
				gone[x % 52] = gone.get(x % 52, 0) + 1
	var twin := false
	for o in hand:
		if o == c or Rules.is_joker(o):
			continue
		if o % 52 == c % 52:
			twin = true
			continue
		if Rules.rank(o) == Rules.rank(c):
			score += 3.0
		elif Rules.suit(o) == Rules.suit(c):
			var d: int = absi(Rules.rank(o) - Rules.rank(c))
			if Rules.rank(o) == 1 or Rules.rank(c) == 1:
				d = mini(d, 13 - d)
			score += [0.0, 4.5, 3.0][d] if d <= 2 else 0.0
	if twin:
		score *= 0.45
	score -= gone.get(c % 52, 0) * 0.8
	var you: int = view.you
	if view.opened[you]:
		score -= Rules.hand_value(c) * 0.25
	else:
		score += Rules.hand_value(c) * 0.12   # high cards help to reach the opening
	return score

static func _best_discard(view: Dictionary) -> int:
	var hand: Array = view.hand
	var keep := {}
	for g in solve(hand).melds:
		for c in g:
			keep[c] = true
	var best := -1
	var low := INF
	for c in hand:
		if c == view.taken or (Rules.is_joker(c) and Rules.joker_count(hand) < hand.size()):
			continue
		var s := keep_score(c, hand, view) + (40.0 if keep.has(c) else 0.0)
		var any_open: bool = view.opened.has(true)
		if any_open:
			for m in view.melds:
				if not Rules.extended(m, c).is_empty() or not Rules.swapped(m, c).is_empty():
					s += 5.0   # do not feed the table
					break
		if s < low:
			low = s
			best = c
	return best if best >= 0 else hand[0]

static func _opening(view: Dictionary, hand: Array, must := -1) -> Array:
	if view.get("wait", 0) > 0:
		return []
	var r := solve(hand, true, hand.size() - 1)
	if r.value < view.threshold or not r.pure:
		return []
	if must >= 0:
		for g in r.melds:
			if g.has(must):
				return r.melds
		return []
	return r.melds

static func wants_freich(view: Dictionary) -> bool:
	var hand: Array = view.hand
	var links := 0.0
	for c in hand:
		links += minf(keep_score(c, hand, view), 9.0)
	return Rules.joker_count(hand) == 0 and solve(hand).used < 3 and links < 58.0

## The next action for this seat, {} if there is nothing to do.
static func choose(view: Dictionary) -> Dictionary:
	var you: int = view.you
	var hand: Array = view.hand
	if view.phase == "freich":
		return {} if view.voted else {"do": "vote", "yes": wants_freich(view)}
	if view.phase == "tafdhil":
		if view.closer != you:
			return {}
		var to := -1
		for i in view.names.size():   # hurt the leader
			if i != you and view.active[i] and (to < 0 or view.totals[i] < view.totals[to]):
				to = i
		return {"do": "gift", "to": to}
	if view.turn != you:
		return {}
	if view.phase == "draw":
		if view.can_take:
			var c: int = view.discard.back()
			var with: Array = hand + [c]
			if not view.opened[you]:
				if not _opening(view, with, c).is_empty():
					return {"do": "take"}
			else:
				var r := solve(with, false, with.size() - 1)
				if r.used > solve(hand, false, hand.size() - 1).used:
					return {"do": "take"}
				for m in view.melds:
					if not Rules.swapped(m, c).is_empty():
						return {"do": "take"}
		return {"do": "draw"}
	if view.phase != "play":
		return {}
	if view.freich_open and not view.opened[you] and wants_freich(view):
		return {"do": "freich"}
	if not view.opened[you]:
		var g := _opening(view, hand, view.taken)
		if not g.is_empty():
			return {"do": "open", "melds": g}
		if view.taken >= 0:
			return {"do": "return"}
		return {"do": "discard", "card": _best_discard(view)}
	# Opened: free jokers first, then lay, then extend.
	for i in view.melds.size():
		for c in hand:
			if not Rules.swapped(view.melds[i], c).is_empty():
				return {"do": "swap", "meld": i, "card": c}
	var naturals: int = hand.size() - Rules.joker_count(hand)
	if hand.size() > 1:
		var r := solve(hand, false, hand.size() - 1)
		if not r.melds.is_empty():
			return {"do": "lay", "cards": r.melds[0]}
		if naturals > 1:
			for c in hand:
				if Rules.is_joker(c):
					continue
				for i in view.melds.size():
					if not Rules.extended(view.melds[i], c).is_empty():
						return {"do": "add", "meld": i, "card": c}
		# A stuck joker costs 50: park it unless the round is about to be closed.
		if naturals > 1:
			for c in hand:
				if Rules.is_joker(c) and hand.size() <= 4 and view.counts.min() <= 3:
					for i in view.melds.size():
						if not Rules.extended(view.melds[i], c).is_empty():
							return {"do": "add", "meld": i, "card": c}
	if view.taken >= 0 and hand.has(view.taken) and naturals == 1:
		return {"do": "return"}
	return {"do": "discard", "card": _best_discard(view)}
