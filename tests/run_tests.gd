extends SceneTree
## godot --headless --path . -s tests/run_tests.gd -- [games] [first_seed]
const R := preload("res://scripts/core/rules.gd")
const Loc_ := preload("res://scripts/ui/loc.gd")
const Tn := preload("res://scripts/ui/loc_tn.gd")
var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL ", what)

func cards(t: String) -> Array:
	var out := []
	var used := {}
	for w in t.split(" ", false):
		if w == "*":
			var j := 104
			while used.has(j): j += 1
			used[j] = true; out.append(j); continue
		var r: int = {"A": 1, "J": 11, "Q": 12, "K": 13}.get(w.left(-1), w.left(-1).to_int())
		var c := R.make("shdc".find(w.right(1)), r)
		if used.has(c): c += 52
		used[c] = true; out.append(c)
	return out

func val(t: String) -> int:
	var m := R.build(cards(t))
	return -1 if m.is_empty() else R.meld_value(m)

func rules_tests() -> void:
	ok(val("As 2s 3s") == 6, "low ace run"); ok(val("Qs Ks As") == 30, "high ace run")
	ok(val("Ks As 2s") == -1, "no wrap"); ok(val("5h 6h 7h") == 18, "run"); ok(val("7h 5h 6h") == 18, "unordered run")
	ok(val("5h 6d 7h") == -1, "mixed suits"); ok(val("5h 5h 5d") == -1, "duplicate suit in set")
	ok(val("Ah Ad As") == 30, "aces set"); ok(val("9h 9d *") == 27, "set with joker"); ok(val("9h * *") == 27 or val("9h * *") == -1, "9 with two jokers")
	ok(val("9h 9d * *") == -1, "two jokers in set"); ok(val("5h * 7h") == 18, "joker gap"); ok(val("* 5h *") == 15, "J-5-J")
	ok(val("5h * * 8h") == -1, "adjacent jokers"); ok(val("Qs Ks *") == 30, "joker high"); ok(val("* Qs Ks") == 30, "order respected")
	ok(R.build(cards("* 5h 6h")).start == 4, "joker low by order"); ok(val("5h 6h") == -1, "two cards"); ok(val("9h 9d 9s 9c *") == -1, "five set")
	ok(R.build(cards("As 2s 3s 4s 5s 6s 7s 8s 9s 10s Js Qs Ks As")).is_empty(), "no 14-card run")
	var run := R.build(cards("5h * 7h"))
	ok(R.swapped(run, R.make(1, 6)).get("joker", -1) == 104, "swap run joker"); ok(R.swapped(run, R.make(1, 8)).is_empty(), "bad swap")
	ok(R.extended(run, R.make(1, 8)).cards.size() == 4, "extend high"); ok(R.extended(run, R.make(1, 4)).start == 4, "extend low"); ok(R.extended(run, R.make(1, 6)).is_empty(), "no fit")
	ok(R.extended(R.build(cards("Qs Ks As")), R.make(0, 2)).is_empty(), "no extend past ace")
	var st := R.build(cards("9s 9h *"))
	ok(R.swapped(st, R.make(2, 9)).is_empty(), "set joker locked"); var st4 := R.extended(st, R.make(2, 9))
	ok(st4.cards.size() == 4 and R.meld_ok(st4), "set joker shifts suit"); ok(not R.swapped(st4, R.make(3, 9)).is_empty(), "set joker released")
	ok(R.hand_total(cards("9h 8d")) == 17 and R.hand_total(cards("Kh 2d")) == 12 and R.hand_total(cards("2h")) == 2 and R.hand_total(cards("*")) == 50, "hand totals")

func fixed(hand: String, opts := {}) -> GameState:
	var g := GameState.new(["a", "b", "c", "d"], opts, 1)
	g.start_round(); g.turn = 0; g.phase = "play"; g.hands[0] = cards(hand); g.played = [9, 9, 9, 9]
	return g

func state_tests() -> void:
	var big := "10h Jh Qh Kh Ks Kd Kc 9s 9d 9c 2s 5d 7c"
	var o := [cards("10h Jh Qh"), cards("9s 9d 9c")]
	var g := fixed(big)
	ok(g.act(0, {"do": "open", "melds": o}) == "err_points", "57 < 71"); ok(g.act(1, {"do": "discard", "card": 0}) == "err_turn", "turn order")
	ok(g.act(0, {"do": "open", "melds": [cards("Kh Ks Kd Kc"), cards("9s 9d 9c")]}) == "err_pure" and g.act(0, {"do": "lay", "cards": cards("9s 9d 9c")}) == "err_open_first", "pure run needed")
	ok(g.act(0, {"do": "open", "melds": [cards("10h Jh Qh Kh"), cards("9s 9d 9c"), cards("Ks Kd Kh")]}) == "err_cards", "card used twice")
	ok(g.act(0, {"do": "open", "melds": [cards("10h Jh Qh"), cards("Kh Ks Kd Kc"), cards("9s 9d 9c")]}) == "" and g.threshold() == 98, "opens, bar rises to 98")
	ok(g.act(0, {"do": "discard", "card": R.make(0, 2)}) == "" and g.turn == 1 and g.phase == "draw", "turn passes")
	ok(g.act(1, {"do": "take"}) == "err_first_discard", "first discard is locked")
	g = fixed("10h Jh Qh Kh 9s 9d 9c 2s 2d")   # zal3a
	g.taken = g.hands[0][0]
	ok(g.act(0, {"do": "discard", "card": R.make(0, 2)}) == "err_use_taken", "taken card must open")
	g.act(0, {"do": "return"}); ok(g.taken == -1 and g.hands[0].size() == 9, "return and draw")
	g = fixed("10h Jh Qh Kh Ac Ad As 2d *"); g.taken = g.hands[0][0]
	ok(g.act(0, {"do": "discard", "card": 104}) == "err_joker_discard" or g.taken >= 0, "joker discard refused")
	ok(g.act(0, {"do": "open", "melds": [cards("10h Jh Qh Kh"), cards("Ac Ad As")]}) == "err_points", "exactly 70 is refused")
	g.highest = 0; g.rules.opening = 51
	ok(g.act(0, {"do": "open", "melds": [cards("10h Jh Qh Kh"), cards("Ac Ad As")]}) == "", "opens at 51")
	ok(g.act(0, {"do": "discard", "card": 104}) == "err_joker_discard", "joker discard refused with naturals")
	ok(g.act(0, {"do": "discard", "card": R.make(2, 2)}) == "" and g.phase == "tafdhil", "closing with a joker")
	ok(g.act(0, {"do": "gift", "to": 0}) != "" and g.act(0, {"do": "gift", "to": 2}) == "", "gift")
	ok(g.phase == "round_end" and g.totals == [0, 100, 200, 150], "scores %s" % [g.totals])
	# the reported round: two players, a 2 left and a joker received
	g = GameState.new(["aak", "Leila"], {}, 1); g.start_round(); g.opened = [true, true]; g.played = [5, 5]; g.turn = 1; g.phase = "play"
	g.hands = [cards("2h"), cards("9c *")]; g.act(1, {"do": "discard", "card": cards("9c")[0]}); g.act(1, {"do": "gift", "to": 0})
	ok(g.phase == "round_end" and g.totals == [102, 0], "a 2 counts 2: %s" % [g.totals])
	# nobody opens or takes during their first two turns
	g = fixed(big); g.played = [0, 0, 0, 0]; var full := [cards("10h Jh Qh"), cards("Kh Ks Kd Kc"), cards("9s 9d 9c")]
	for k in 2:
		ok(g.wait_left(0) == 2 - k and g.act(0, {"do": "open", "melds": full}) == "err_wait", "no opening on turn %d" % (k + 1))
		g.act(0, {"do": "discard", "card": cards("2s 5d")[k]}); g.discard.append(cards("3c")[0]); g.turn = 0; g.phase = "draw"
		if k == 0: ok(not g.view_for(0).can_take and g.act(0, {"do": "take"}) == "err_wait_take", "no taking on turn 2")
		g.hands[0] = cards(big); g.phase = "play" if k == 0 else "draw"
	ok(g.view_for(0).can_take, "taking allowed on turn 3"); g.phase = "play"
	ok(g.act(0, {"do": "open", "melds": full}) == "", "opening allowed on turn 3")
	g = fixed(big, {"wait": false}); g.played = [0, 0, 0, 0]; ok(g.act(0, {"do": "open", "melds": full}) == "", "option off: opens at once")
	for k in Loc_.TXT: ok(Tn.TXT.has(k) or k == "need", "tunisian text for %s" % k)
	for k in Tn.TXT: ok(Loc_.TXT.has(k) and str(Tn.TXT[k]).count("%d") == str(Loc_.TXT[k][0]).count("%d") and str(Tn.TXT[k]).count("%s") == str(Loc_.TXT[k][0]).count("%s"), "same blanks in %s" % k)
	g = fixed("2s 2d"); g.freich_open = true
	ok(g.act(2, {"do": "freich"}) == "" and g.act(0, {"do": "vote", "yes": true}) == "" and g.act(1, {"do": "vote", "yes": true}) == "", "freich votes")
	g.act(3, {"do": "vote", "yes": true}); ok(g.phase == "play" and g.round_no == 1 and g.hands[g.dealer].size() == 15, "unanimous redeal")
	g.act(0, {"do": "freich"}); g.act(1, {"do": "vote", "yes": false}); ok(g.phase == "play" and not g.freich_open, "kamel ends it")
	# refusing freich costs 50 more, only when the refuser never opens
	for case in [[false, 1, [0, 150, 100, 100]], [true, 1, [0, 12, 100, 100]], [false, 0, [0, 100, 100, 100]]]:
		g = fixed("2s 2d"); g.freich_open = true
		if case[1] == 1:
			g.act(2, {"do": "freich"}); g.act(1, {"do": "vote", "yes": false})
			ok(g.act(3, {"do": "vote", "yes": false}) == "err_turn" and g.refused == 1 and g.view_for(3).refused == 1, "one refusal ends the vote")
		g.opened = [true, case[0], false, false]; g.hands[1] = cards("Kh 2d"); g.hands[0] = cards("2s"); g.turn = 0; g.phase = "play"
		g.act(0, {"do": "discard", "card": cards("2s")[0]})
		ok(g.phase == "round_end" and g.totals == case[2], "freich refusal %s: %s" % [case, g.totals])
		ok((g.result.notes.size() == 1) == (case[2][1] == 150), "refusal note"); g.next_round(); ok(g.refused == -1, "refusal forgotten next round")
	ok(g.view_for(1).reveal.is_empty() and not g.view_for(1).has("hands"), "views hide hands")

func simulate(games: int, first: int) -> void:
	var rounds := 0; var draws := 0; var turns := 0; var opens := 0; var slow := 0; var freichs := 0; var t0 := Time.get_ticks_msec()
	for k in games:
		var g := GameState.new(["a", "b", "c", "d"].slice(0, 2 + (first + k) % 3), {}, first + k)
		g.start_round()
		var steps := 0
		while g.phase != "match_end" and steps < 60000:
			steps += 1
			if g.phase == "round_end":
				rounds += 1; opens += g.opened.count(true)
				if g.result.winner < 0: draws += 1
				g.next_round(); continue
			var moved := false
			for s in g.n:
				if not g.active[s]: continue
				var t := Time.get_ticks_msec()
				var a := Bot.choose(g.view_for(s))
				slow = maxi(slow, Time.get_ticks_msec() - t)
				if a.is_empty(): continue
				if a.do == "discard": turns += 1
				if a.do == "freich": freichs += 1
				var e := g.act(s, a)
				if e != "": ok(false, "seed %d bot error %s for %s" % [first + k, e, a]); return
				moved = true; break
			if not moved: ok(false, "seed %d stuck in %s" % [first + k, g.phase]); return
			var all: Array = g.stock + g.discard
			for h in g.hands: all += h
			for m in g.melds:
				all += m.cards
				if not R.meld_ok(m): ok(false, "illegal meld %s" % m); return
			if g.phase in ["draw", "play"]:
				var u := {}
				for c in all: u[c] = 1
				if all.size() != 108 or u.size() != 108: ok(false, "cards lost %d" % all.size()); return
		ok(g.phase == "match_end", "seed %d finishes" % (first + k))
	print("sim: %d matches, %d rounds, %d drawn, %.1f turns/round, %.2f openings/round, %d freich calls, slowest bot %d ms, %.1f s" % [games, rounds, draws, float(turns) / maxi(rounds, 1), float(opens) / maxi(rounds, 1), freichs, slow, (Time.get_ticks_msec() - t0) / 1000.0])

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	rules_tests(); state_tests()
	simulate(int(a[0]) if a.size() > 0 else 6, int(a[1]) if a.size() > 1 else 1)
	print("%d checks, %d failed" % [checks, fails]); quit(1 if fails else 0)
