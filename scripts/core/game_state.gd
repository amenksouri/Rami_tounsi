class_name GameState
extends RefCounted
## Authoritative match. Every move goes through act(); it returns "" on
## success or an error key. Seats only ever receive view_for(seat), so hidden
## cards never leave the host.

signal event(e: Dictionary)

var rules: Dictionary
var names: Array = []
var n := 0
var rng := RandomNumberGenerator.new()

var totals: Array = []
var active: Array = []       # still in the match (below the target)
var history: Array = []      # per round: Array of points
var round_no := 0
var dealer := -1
var match_winner := -1

var phase := ""              # draw, play, freich, tafdhil, round_end, match_end
var turn := 0
var hands: Array = []
var opened: Array = []
var played: Array = []       # turns finished by each seat this round
var melds: Array = []        # each has .owner
var stock: Array = []
var discard: Array = []
var highest := 0
var taken := -1              # card taken from the discard this turn
var opened_this_turn := false
var starter_card := -1       # the first discard may not be picked up
var stock_draws := 0
var rebuilds := 0
var freich_open := false
var freich_by := -1
var freich_votes := {}
var refused := -1            # who said no to freich this round
var closer := -1
var gifts: Array = []        # jokers the closer still has to give
var gifted: Array = []
var result: Dictionary = {}


func _init(player_names: Array, options := {}, rng_seed := -1) -> void:
	names = player_names
	n = names.size()
	rules = Rules.DEFAULTS.duplicate()
	rules.merge(options, true)
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	for i in n:
		totals.append(0)
		active.append(true)

func _emit(type: String, seat: int, data := {}) -> void:
	data.type = type
	data.seat = seat
	event.emit(data)

func next_seat(s: int) -> int:
	for i in n:
		s = (s + 1) % n
		if active[s]:
			return s
	return s

func prev_seat(s: int) -> int:
	for i in n:
		s = (s - 1 + n) % n
		if active[s]:
			return s
	return s

func threshold() -> int:
	return highest + 1 if rules.rising and highest > 0 else int(rules.opening)

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

func start_round(redeal := false) -> void:
	if not redeal:
		round_no += 1
		dealer = rng.randi_range(0, n - 1) if dealer < 0 else next_seat(dealer)
	stock = range(Rules.TOTAL)
	_shuffle(stock)
	discard = []
	melds = []
	hands = []
	opened = []
	played = []
	for i in n:
		hands.append([])
		played.append(0)
		opened.append(false)
	for k in 14:
		for i in n:
			if active[i]:
				hands[i].append(stock.pop_back())
	hands[dealer].append(stock.pop_back())  # the jaray starts with 15 cards
	turn = dealer
	phase = "play"
	highest = 0
	taken = -1
	opened_this_turn = false
	starter_card = -1
	stock_draws = 0
	rebuilds = 0
	freich_open = rules.freich
	freich_by = -1
	refused = -1
	closer = -1
	gifts = []
	gifted = []
	result = {}
	_emit("deal", dealer)

## Turns this seat must still play before it may open.
func wait_left(seat: int) -> int:
	return maxi(0, Rules.WAIT_TURNS - played[seat]) if rules.wait and not opened[seat] else 0

## A card taken before opening must be used to open, so it cannot be taken while opening is barred.
func can_take(seat: int) -> bool:
	return phase == "draw" and seat == turn and not discard.is_empty() and discard.back() != starter_card and wait_left(seat) == 0

func act(seat: int, a: Dictionary) -> String:
	if seat < 0 or seat >= n or not active[seat]:
		return "err_not_playing"
	var kind: String = str(a.get("do", ""))
	match kind:
		"freich": return _call_freich(seat)
		"vote": return _vote(seat, bool(a.get("yes", false)))
		"gift": return _gift(seat, int(a.get("to", -1)))
	if seat != turn or not phase in ["draw", "play"]:
		return "err_turn"
	match kind:
		"draw": return _draw(seat)
		"take": return _take(seat)
	if phase != "play":
		return "err_draw_first"
	match kind:
		"return": return _return_taken(seat)
		"open": return _open(seat, a.get("melds", []))
		"lay": return _lay(seat, a.get("cards", []))
		"add": return _add(seat, int(a.get("meld", -1)), int(a.get("card", -1)), int(a.get("side", 0)))
		"swap": return _swap(seat, int(a.get("meld", -1)), int(a.get("card", -1)))
		"discard": return _discard(seat, int(a.get("card", -1)))
	return "err_unknown"

# ---------------------------------------------------------------- drawing

func _pull(seat: int) -> bool:
	if stock.is_empty():
		if discard.size() < 2 or rebuilds >= 2:
			_drawn_round()
			return false
		var top: int = discard.pop_back()
		stock = discard
		discard = [top]
		_shuffle(stock)
		rebuilds += 1
		_emit("rebuild", seat)
	hands[seat].append(stock.pop_back())
	stock_draws += 1
	if stock_draws >= 4:
		freich_open = false
	return true

func _draw(seat: int) -> String:
	if phase != "draw":
		return "err_already_drawn"
	if _pull(seat):
		phase = "play"
		_emit("draw", seat)
	return ""

func _take(seat: int) -> String:
	if phase != "draw":
		return "err_already_drawn"
	if discard.is_empty():
		return "err_empty"
	if discard.back() == starter_card:
		return "err_first_discard"
	if wait_left(seat) > 0:
		return "err_wait_take"
	taken = discard.pop_back()
	hands[seat].append(taken)
	phase = "play"
	_emit("take", seat, {"card": taken})
	return ""

func _return_taken(seat: int) -> String:
	if taken < 0 or not hands[seat].has(taken):
		return "err_nothing_taken"
	var c := taken
	hands[seat].erase(c)
	discard.append(c)
	taken = -1
	_emit("return", seat, {"card": c})
	if _pull(seat):
		_emit("draw", seat)
	return ""

# ---------------------------------------------------------------- melding

func _owns(seat: int, cards: Array) -> bool:
	var seen := {}
	for c in cards:
		if not (c is int) or seen.has(c) or not hands[seat].has(c):
			return false
		seen[c] = true
	return true

func _open(seat: int, groups: Variant) -> String:
	if opened[seat]:
		return "err_already_open"
	if wait_left(seat) > 0:
		return "err_wait"
	if not (groups is Array) or groups.is_empty():
		return "err_meld"
	var all := []
	var made := []
	var points := 0
	var pure := false
	for g in groups:
		if not (g is Array):
			return "err_meld"
		all.append_array(g)
	if not _owns(seat, all):
		return "err_cards"
	for g in groups:
		var m := Rules.build(g)
		if m.is_empty():
			return "err_meld"
		points += Rules.meld_value(m)
		pure = pure or Rules.is_pure_run(m)
		made.append(m)
	if not pure:
		return "err_pure"
	if points < threshold():
		return "err_points"
	if taken >= 0 and not all.has(taken):
		return "err_use_taken"
	if all.size() >= hands[seat].size():
		return "err_keep_one"
	for c in all:
		hands[seat].erase(c)
	for m in made:
		m.owner = seat
		melds.append(m)
	opened[seat] = true
	opened_this_turn = true
	highest = maxi(highest, points)
	freich_open = false
	_emit("open", seat, {"points": points})
	return ""

func _lay(seat: int, cards: Variant) -> String:
	if not opened[seat]:
		return "err_open_first"
	if not (cards is Array) or not _owns(seat, cards):
		return "err_cards"
	var m := Rules.build(cards)
	if m.is_empty():
		return "err_meld"
	if cards.size() >= hands[seat].size():
		return "err_keep_one"
	for c in cards:
		hands[seat].erase(c)
	m.owner = seat
	melds.append(m)
	_emit("lay", seat)
	return ""

func _table_check(seat: int, i: int, c: int) -> String:
	if not opened[seat]:
		return "err_open_first"
	if i < 0 or i >= melds.size() or not hands[seat].has(c):
		return "err_cards"
	return ""

func _add(seat: int, i: int, c: int, side: int) -> String:
	var e := _table_check(seat, i, c)
	if e != "":
		return e
	if hands[seat].size() < 2:
		return "err_keep_one"
	var m := Rules.extended(melds[i], c, side)
	if m.is_empty():
		return "err_no_fit"
	hands[seat].erase(c)
	melds[i] = m
	_emit("add", seat, {"card": c, "meld": i})
	return ""

func _swap(seat: int, i: int, c: int) -> String:
	var e := _table_check(seat, i, c)
	if e != "":
		return e
	var r := Rules.swapped(melds[i], c)
	if r.is_empty():
		return "err_no_fit"
	hands[seat].erase(c)
	hands[seat].append(r.joker)
	melds[i] = r.meld
	_emit("swap", seat, {"card": c, "meld": i})
	return ""

# ---------------------------------------------------------------- discarding

func _discard(seat: int, c: int) -> String:
	if not hands[seat].has(c):
		return "err_cards"
	if taken >= 0 and hands[seat].has(taken) and (not opened[seat] or c == taken):
		return "err_use_taken"
	if Rules.is_joker(c) and Rules.joker_count(hands[seat]) < hands[seat].size():
		return "err_joker_discard"
	hands[seat].erase(c)
	discard.append(c)
	starter_card = c if discard.size() == 1 and stock_draws == 0 and starter_card < 0 else starter_card
	_emit("discard", seat, {"card": c})
	played[seat] += 1
	if opened[seat] and Rules.joker_count(hands[seat]) == hands[seat].size():
		_close(seat)
		return ""
	taken = -1
	opened_this_turn = false
	turn = next_seat(seat)
	phase = "draw"
	return ""

func _close(seat: int) -> void:
	closer = seat
	gifts = hands[seat].duplicate() if rules.tafdhil else []
	_emit("close", seat)
	if gifts.is_empty():
		_score()
	else:
		phase = "tafdhil"

func _gift(seat: int, to: int) -> String:
	if phase != "tafdhil" or seat != closer:
		return "err_turn"
	if to < 0 or to >= n or to == closer or not active[to]:
		return "err_not_playing"
	var c: int = gifts.pop_back()
	hands[seat].erase(c)
	gifted.append(to)
	_emit("gift", seat, {"to": to, "card": c})
	if gifts.is_empty():
		_score()
	return ""

# ---------------------------------------------------------------- freich

func _call_freich(seat: int) -> String:
	if not freich_open or not phase in ["draw", "play"]:
		return "err_freich"
	freich_by = seat
	freich_votes = {seat: true}
	freich_votes["phase"] = phase
	phase = "freich"
	_emit("freich", seat)
	return ""

func _vote(seat: int, yes: bool) -> String:
	if phase != "freich" or freich_votes.has(seat):
		return "err_turn"
	freich_votes[seat] = yes
	_emit("vote", seat, {"yes": yes})
	if not yes:
		refused = seat
		phase = freich_votes.phase
		freich_open = false
		return ""
	for i in n:
		if active[i] and not freich_votes.has(i):
			return ""
	start_round(true)
	return ""

# ---------------------------------------------------------------- scoring

func _drawn_round() -> void:
	var pts := []
	for i in n:
		pts.append(0)
	result = {"winner": -1, "points": pts, "notes": []}
	_finish(pts)

func _score() -> void:
	var pts := []
	var notes := []
	for i in n:
		var p := 0
		if active[i] and i != closer:
			p = Rules.hand_total(hands[i]) if opened[i] else Rules.NOT_OPENED
			if rules.rami_sec and opened_this_turn:
				p *= 2
		pts.append(p)
	if rules.rami_sec and opened_this_turn:
		notes.append({"key": "note_sec", "seat": closer})
	if rules.zal3a and taken >= 0:
		var feeder := prev_seat(closer)
		pts[feeder] += Rules.ZAL3A
		notes.append({"key": "note_zal3a", "seat": feeder})
	if refused >= 0 and not opened[refused]:
		pts[refused] += Rules.REFUSED
		notes.append({"key": "note_refused", "seat": refused})
	for to in gifted:
		pts[to] += Rules.TAFDHIL
		notes.append({"key": "note_tafdhil", "seat": to})
	result = {"winner": closer, "points": pts, "notes": notes}
	_finish(pts)

func _finish(pts: Array) -> void:
	var was: Array = active.duplicate()
	for i in n:
		totals[i] += pts[i]
		if active[i] and totals[i] >= int(rules.target):
			active[i] = false
	history.append(pts)
	phase = "round_end"
	_emit("round_end", closer)
	var left: Array = range(n).filter(func(i): return active[i])
	if n - left.size() < (2 if n == 4 else 1):
		return
	# Enough players are out: the lowest total wins, a tie plays another round.
	var pool: Array = left if not left.is_empty() else range(n).filter(func(i): return was[i])
	var low: int = totals[pool[0]]
	for i in pool:
		low = mini(low, totals[i])
	var best: Array = pool.filter(func(i): return totals[i] == low)
	if best.size() == 1:
		match_winner = best[0]
		phase = "match_end"
		_emit("match_end", match_winner)
	else:
		for i in n:
			active[i] = best.has(i)

func next_round() -> void:
	if phase == "round_end":
		start_round()

# ---------------------------------------------------------------- views

func view_for(seat: int) -> Dictionary:
	var counts := []
	for h in hands:
		counts.append(h.size())
	var over := phase in ["round_end", "match_end"]
	return {
		"you": seat, "names": names.duplicate(), "rules": rules, "phase": phase, "turn": turn,
		"dealer": dealer, "round": round_no, "totals": totals.duplicate(), "active": active.duplicate(),
		"hand": hands[seat].duplicate() if seat >= 0 else [], "counts": counts, "opened": opened.duplicate(),
		"melds": melds.duplicate(true), "stock": stock.size(), "discard": discard.duplicate(),
		"threshold": threshold(), "highest": highest, "can_take": can_take(seat), "wait": wait_left(seat) if seat >= 0 else 0,
		"taken": taken if seat == turn else -1, "freich_open": freich_open, "freich_by": freich_by, "refused": refused,
		"voted": freich_votes.has(seat), "closer": closer, "gifts": gifts.size(),
		"reveal": hands.duplicate(true) if over else [], "result": result, "history": history.duplicate(true),
		"match_winner": match_winner,
	}
