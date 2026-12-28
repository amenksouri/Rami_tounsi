class_name Rules
extends RefCounted
## Pure rules of Tunisian Rami: cards, melds and points. No state here.
##
## A card is an int 0..107: two 52-card decks followed by four jokers.
## A meld is a Dictionary:
##   {type="run", suit, start, cards}  cards[i] stands for rank start+i (14 = high ace)
##   {type="set", rank, suits, cards}  cards[i] stands for suit suits[i]

const JOKER_FROM := 104
const TOTAL := 108

const DEFAULTS := {
	"opening": 71,        # points needed for the first lay-down (hbout)
	"rising": true,       # each opening must beat the previous one
	"freich": true,       # unanimous redeal at the start of a round
	"zal3a": true,        # +50 for feeding the closing card
	"tafdhil": true,      # jokers left to the closer are given away, +100 each
	"rami_sec": false,    # opening and closing in one turn doubles the others
	"wait": true,         # nobody may open during their first two turns of a round
	"target": 401,
}
const WAIT_TURNS := 2
const ZAL3A := 50
const TAFDHIL := 100
const REFUSED := 50        # extra for refusing freich and never opening
const NOT_OPENED := 100
const JOKER_IN_HAND := 50


static func is_joker(c: int) -> bool:
	return c >= JOKER_FROM

static func suit(c: int) -> int:
	return -1 if c >= JOKER_FROM else (c % 52) / 13

static func rank(c: int) -> int:
	return 0 if c >= JOKER_FROM else (c % 13) + 1

static func make(s: int, r: int, deck := 0) -> int:
	return deck * 52 + s * 13 + r - 1

static func texture_name(c: int) -> String:
	if is_joker(c):
		return "joker_red" if c % 2 == 0 else "joker_black"
	return "%s%02d" % ["shdc"[suit(c)], rank(c)]

static func label(c: int) -> String:
	if is_joker(c):
		return "Joker"
	var names := {1: "A", 11: "J", 12: "Q", 13: "K"}
	return str(names.get(rank(c), rank(c))) + ["♠", "♥", "♦", "♣"][suit(c)]


## Value of a rank inside a meld. An ace is 1 only at the bottom of a run.
static func rank_value(r: int, low_ace := false) -> int:
	if r == 1 and low_ace:
		return 1
	return 10 if r == 1 or r >= 10 else r

static func hand_value(c: int) -> int:
	return JOKER_IN_HAND if is_joker(c) else rank_value(rank(c))

## Exact value of the cards left in a hand, not rounded.
static func hand_total(cards: Array) -> int:
	var t := 0
	for c in cards:
		t += hand_value(c)
	return t

static func meld_value(m: Dictionary) -> int:
	if m.type == "set":
		return rank_value(m.rank) * m.cards.size()
	var t := 0
	for i in m.cards.size():
		t += rank_value(m.start + i, true)
	return t

static func joker_count(cards: Array) -> int:
	var n := 0
	for c in cards:
		if is_joker(c):
			n += 1
	return n

## "Tierce sans joker": a natural run, compulsory in an opening.
static func is_pure_run(m: Dictionary) -> bool:
	return m.type == "run" and joker_count(m.cards) == 0


## Checks a run whose cards are already in table order.
static func run_ok(s: int, start: int, cards: Array) -> bool:
	if cards.size() < 3 or cards.size() > 13 or start < 1 or start + cards.size() - 1 > 14:
		return false
	var naturals := 0
	for i in cards.size():
		var c: int = cards[i]
		if is_joker(c):
			if i > 0 and is_joker(cards[i - 1]):
				return false
			continue
		naturals += 1
		if suit(c) != s or (rank(c) - 1) % 13 != (start + i - 1) % 13:
			return false
	return naturals > 0

static func meld_ok(m: Dictionary) -> bool:
	if m.type == "run":
		return run_ok(m.suit, m.start, m.cards)
	if m.cards.size() < 3 or m.cards.size() > 4 or joker_count(m.cards) > 1:
		return false
	var seen := {}
	for i in m.cards.size():
		if seen.has(m.suits[i]):
			return false
		seen[m.suits[i]] = true
		if not is_joker(m.cards[i]) and (rank(m.cards[i]) != m.rank or suit(m.cards[i]) != m.suits[i]):
			return false
	return true


## Turns loose cards into a meld, or {} when they do not form one.
## If the given order is already a legal run it is respected, which is how a
## player decides what a joker stands for; otherwise the best-paying run wins.
static func build(cards: Array) -> Dictionary:
	var naturals: Array = cards.filter(func(c): return not is_joker(c))
	var jokers: Array = cards.filter(func(c): return is_joker(c))
	if cards.size() < 3 or naturals.is_empty():
		return {}
	var same_rank := true
	for c in naturals:
		if rank(c) != rank(naturals[0]):
			same_rank = false
	if same_rank and (naturals.size() > 1):
		var m := {"type": "set", "rank": rank(naturals[0]), "suits": [], "cards": cards.duplicate()}
		var free := [0, 1, 2, 3]
		for c in naturals:
			free.erase(suit(c))
		for c in cards:
			m.suits.append(suit(c) if not is_joker(c) else (free.pop_front() if not free.is_empty() else -1))
		return m if meld_ok(m) else {}
	var s := suit(naturals[0])
	for c in naturals:
		if suit(c) != s:
			return {}
	var best := {}
	for start in range(1, 15 - cards.size() + 1):
		if run_ok(s, start, cards):
			var m := {"type": "run", "suit": s, "start": start, "cards": cards.duplicate()}
			if best.is_empty() or meld_value(m) > meld_value(best):
				best = m
	if not best.is_empty():
		return best
	for start in range(1, 15 - cards.size() + 1):
		var slots := []
		slots.resize(cards.size())
		var ok := true
		for c in naturals:
			var placed := false
			for i in cards.size():
				if slots[i] == null and (start + i - 1) % 13 == rank(c) - 1:
					slots[i] = c
					placed = true
					break
			if not placed:
				ok = false
				break
		if not ok:
			continue
		var js := jokers.duplicate()
		for i in slots.size():
			if slots[i] == null:
				slots[i] = js.pop_back()
		if run_ok(s, start, slots):
			var m := {"type": "run", "suit": s, "start": start, "cards": slots}
			if best.is_empty() or meld_value(m) > meld_value(best):
				best = m
	return best


## Adds one card to a meld. side: -1 low end, 1 high end, 0 whichever fits.
## Returns the new meld or {}.
static func extended(m: Dictionary, c: int, side := 0) -> Dictionary:
	var n: Dictionary = m.duplicate(true)
	if m.type == "set":
		if m.cards.size() >= 4:
			return {}
		var s := suit(c)
		if is_joker(c):
			for x in 4:
				if not m.suits.has(x):
					s = x
		elif m.suits.has(s):
			# The joker was standing for this suit: let it move to the last free one.
			var at: int = m.suits.find(s)
			if not is_joker(m.cards[at]):
				return {}
			for x in 4:
				if not m.suits.has(x):
					n.suits[at] = x
		n.cards.append(c)
		n.suits.append(s)
		return n if meld_ok(n) else {}
	for end in ([1, -1] if side >= 0 else [-1, 1]):
		var t: Dictionary = n.duplicate(true)
		if end == 1:
			t.cards.append(c)
		else:
			t.cards.push_front(c)
			t.start -= 1
		if meld_ok(t):
			return t
	return {}


## Replaces a table joker by the real card it stands for.
## Returns {meld, joker} or {}. A set gives its joker back only when the four
## suits are complete without it.
static func swapped(m: Dictionary, c: int) -> Dictionary:
	if is_joker(c):
		return {}
	if m.type == "set" and m.cards.size() < 4:
		return {}
	for i in m.cards.size():
		if not is_joker(m.cards[i]):
			continue
		var n: Dictionary = m.duplicate(true)
		n.cards[i] = c
		if meld_ok(n):
			return {"meld": n, "joker": m.cards[i]}
	return {}
