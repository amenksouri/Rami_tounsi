extends Node
## Development helper, active only with arguments after "--":
##   solo|host|join=IP|join=CODE   online|local   demo (play my seat like a bot)   fast   shots=DIR   for=SECONDS
var main: Node
var shots := ""
var demo := false
var fast := false
var n := 0
var limit := 60.0
var busy := false
var rounds := 0
var humans := 2

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Loc.music = false
	for x in a:
		if x.begins_with("shots="): shots = x.trim_prefix("shots=")
		if x.begins_with("for="): limit = float(x.trim_prefix("for="))
		if x.begins_with("name="): Loc.player_name = x.trim_prefix("name=")
		if x.begins_with("lang="): Loc.lang = x.trim_prefix("lang=")
		if x.begins_with("humans="): humans = int(x.trim_prefix("humans="))
	demo = "demo" in a
	Loc.online = "online" in a
	Net.said.connect(func(_s, w, t): print("CHAT ", w, ": ", t))
	fast = "fast" in a
	if fast: Net.bot_delay = 0.01
	Net.view_received.connect(_view)
	Net.refused.connect(func(e): print("REFUSED ", e))
	Net.closed.connect(func(r): print("CLOSED ", r))
	Net.notice.connect(func(k, w): print("NOTICE ", k, " ", w))
	await get_tree().create_timer(0.8).timeout
	await shot("menu")
	if "solo" in a:
		main._start(false)
	elif "host" in a:
		main._start(true)
		while Net.lobby.seats.filter(func(s): return not s.bot).size() < humans and not Net.by_code or Net.by_code and Net.room_code == "": await get_tree().create_timer(0.1).timeout
		if Net.by_code: print("ROOM ", Net.room_code)
		if Net.web: JavaScriptBridge.eval("localStorage.setItem('room', '%s')" % Net.room_code, true)
		Net.chat("Asslema, chkoun yal3ab?"); await get_tree().create_timer(1.0).timeout
		await shot("lobby")
		while Net.lobby.seats.filter(func(s): return not s.bot).size() < humans: await get_tree().create_timer(0.1).timeout
		if Net.web: await get_tree().create_timer(4).timeout
		Net.start_match()
	for x in a:
		if x.begins_with("join="): main._connect(x.trim_prefix("join="))
	if "talk" in a: await get_tree().create_timer(6).timeout; Net.chat("[b]Ena hedher[/b] الله معاك"); main.hud.toggle_chat() if main.hud else null
	if "perf" in a: await perf()
	if "crowd" in a: await crowd(); get_tree().quit()
	if "click" in a: await click_test(); get_tree().quit()
	if shots != "":
		while true:
			await get_tree().create_timer(3.0).timeout
			await shot("play")

func shot(tag: String) -> void:
	if shots == "": return
	await RenderingServer.frame_post_draw
	n += 1
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [shots, n, tag])

func _process(d: float) -> void:
	limit -= d
	if limit < 0:
		print("TIME UP after %d rounds, fps %d" % [rounds, Engine.get_frames_per_second()]); get_tree().quit()

func _view(v: Dictionary, ev: Array) -> void:
	for e in ev:
		if e.type == "round_end": rounds += 1; print("%s sees round %d end %s" % [Loc.player_name, v.round, v.totals])
		if e.type == "match_end": print("%s sees match end, winner %s" % [Loc.player_name, v.names[v.match_winner]]); await get_tree().create_timer(3 if shots != "" else 1).timeout; await shot("end"); get_tree().quit(); return
	if not demo or busy: return
	busy = true
	await get_tree().create_timer(0.02 if fast else 1.0).timeout
	busy = false
	var cur: Dictionary = main.table.view
	if cur.is_empty(): return
	if cur.phase == "round_end":
		if Net.is_host:
			if not fast: await get_tree().create_timer(4).timeout
			Net.next_round()
		return
	var a := Bot.choose(cur)
	if not a.is_empty(): Net.send(a)

func perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().create_timer(5).timeout
	var lamp: SpotLight3D = main.table.get_children().filter(func(c): return c is SpotLight3D)[0]
	for t in [["base", func(): pass], ["no shadow", func(): lamp.shadow_enabled = false], ["no msaa", func(): get_viewport().msaa_3d = 0], ["no table", func(): main.table.visible = false]]:
		t[1].call()
		await get_tree().create_timer(1).timeout
		var f := Engine.get_frames_drawn()
		await get_tree().create_timer(3).timeout
		print("%s: %.0f fps, %d draws" % [t[0], (Engine.get_frames_drawn() - f) / 3.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])

# ---- real mouse events on a rigged hand
func mouse(at: Vector2, down: bool, held := false) -> void:
	var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at
	if held: m.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(m, true)
	if held: return
	var b := InputEventMouseButton.new(); b.button_index = MOUSE_BUTTON_LEFT; b.pressed = down; b.position = at; b.global_position = at
	get_viewport().push_input(b, true)
func click(at: Vector2) -> void:
	mouse(at, true); await wait(0.05); mouse(at, false); await wait(0.25)
func drag(from: Vector2, to: Vector2) -> void:
	mouse(from, true); await wait(0.05)
	for i in 6: mouse(from.lerp(to, (i + 1) / 6.0), true, true); await wait(0.03)
	mouse(to, false); await wait(0.6)
func wait(t: float) -> void: await get_tree().create_timer(t).timeout
func at3(p: Vector3) -> Vector2: return main.table.cam.unproject_position(p)
func card_at(c: int) -> Vector2:   # the visible left strip of a hand card
	var n: Node3D = main.table._cards[c]
	return at3(n.transform * Vector3(-0.25, 0, -0.25))
func button(id: String) -> Vector2:
	var b: Button = main.hud._buttons[id]; return b.global_position + b.size / 2
func expect(ok: bool, what: String) -> void: print("ok   " if ok else "FAIL ", what)
## A late-game table: every player has opened with many melds.
func crowd() -> void:
	var g := Net.state; Net.bot_delay = 9999; Net._bot_timer.stop()
	var ms := []
	for s in 4:
		ms.append([s, range(s * 13, s * 13 + 5)]); ms.append([(s + 1) % 4, range(s * 13 + 5, s * 13 + 9)])
		ms.append([s, range(52 + s * 13 + 9, 52 + s * 13 + 13)]); ms.append([(s + 2) % 4, [52 + s * 13, 52 + s * 13 + 1, 104 + s]])
	g.melds = []; g.freich_open = false
	for m in ms: var b := Rules.build(m[1]); b.owner = m[0]; g.melds.append(b)
	for s in 4: g.opened[s] = true; g.hands[s] = [57 + s * 13, 56 + s * 13, 55 + s * 13]
	g.discard = [9, 22, 35]; g.turn = 0; g.phase = "play"; Net._broadcast(); Net._bot_timer.stop()
	await wait(3); await shot("crowd")
	var T: Table3D = main.table
	for i in g.melds.size():      # tapping the index of any meld must pick that meld
		var hit := T._table_at(at3(T._cards[g.melds[i].cards[0]].transform * Vector3(-0.18, 0, -0.32)))
		expect(hit.get("i", -1) == i and hit.kind == "meld", "tap on meld %d of seat %d" % [i, g.melds[i].owner])

func click_test() -> void:
	var T: Table3D = main.table; var g := Net.state; Net.bot_delay = 9999; Net._bot_timer.stop()
	var c := func(s, r, d := 0): return Rules.make(s, r, d)
	var hand := [c.call(1, 10), c.call(1, 11), c.call(1, 12), c.call(1, 13), c.call(0, 9), c.call(2, 9), c.call(3, 9), c.call(0, 13), c.call(2, 13), 104, c.call(0, 2), c.call(2, 5), c.call(1, 9), c.call(3, 3)]
	g.hands[0] = hand; g.stock = range(108).filter(func(x): return not hand.has(x)); g.hands[1] = g.stock.slice(0, 14); g.stock = g.stock.slice(14)
	g.discard = [c.call(3, 7, 1)]; g.starter_card = -1; g.turn = 0; g.phase = "draw"; g.freich_open = false; g.played = [0, 9, 9, 9]
	Net._events = [{"type": "deal", "seat": 0}]; Net._broadcast(); Net._bot_timer.stop(); await wait(2.6)
	await shot("dealt")
	await click(at3(T.stock_at)); await wait(0.6)
	expect(g.phase == "play" and T.order.size() == 15, "click on the stock draws")
	T.selected = {hand[0]: 1, hand[1]: 1, hand[2]: 1}; T.stage(); await wait(0.2)
	expect(T.staged.is_empty() and T.view.wait == 2 and not T.staged_info().ready, "no opening during the first two turns"); await shot("wait")
	T.selected = {}; g.played[0] = 2; Net._broadcast(); Net._bot_timer.stop(); await wait(0.5)
	var groups := [hand.slice(0, 4), hand.slice(4, 7), hand.slice(7, 10)]
	for gr in groups:
		for x in gr: await click(card_at(x))
		expect(T.selected.size() == gr.size(), "clicks select %d cards" % gr.size())
		if gr == groups[0]: await shot("selected")
		await click(button("stage")); await wait(0.4)
	expect(T.staged.size() == 3 and T.staged_info().points == 97, "three melds staged, 97 points: %s" % [T.staged_info()])
	await shot("staged")
	await click(button("open")); await wait(0.7)
	expect(g.opened[0] and g.melds.size() == 3, "opened")
	var before := T.order.duplicate(); var first: int = T.order[0]; var last: int = T.order[-1]
	await drag(card_at(first), card_at(last) + Vector2(60, 0))
	expect(T.order[-1] == first and T.order.size() == before.size(), "drag reorders the hand")
	var nine: int = c.call(1, 9)
	await drag(card_at(nine), at3(T._cards[c.call(1, 10)].position)); await wait(0.4)
	expect(g.melds[0].cards.size() == 5, "drag extends a run")
	await shot("opened")
	var two: int = c.call(0, 2)
	await drag(card_at(two), at3(T.discard_at)); await wait(0.4)
	expect(g.discard.back() == two and g.turn == g.next_seat(0), "drag to the discard ends the turn")
	g.turn = 0; g.phase = "draw"; Net._broadcast(); Net._bot_timer.stop(); await wait(0.3)
	await click(at3(T.discard_at)); await wait(0.5)
	expect(T.view.hand.has(two), "click on the discard takes it")
	g.refused = 1; g.hands[0] = [104, two]; g.taken = -1; g.melds[2].cards = [c.call(0, 13), c.call(2, 13), 105]; Net._broadcast(); Net._bot_timer.stop(); await wait(0.5)
	await click(card_at(two)); await click(button("throw")); await wait(0.6)
	expect(g.phase == "tafdhil" and main.hud._ask != null, "closing with a joker asks for tafdhil"); await shot("tafdhil")
	var b: Button = main.hud._ask.find_children("*", "Button", true, false)[0]; await click(b.global_position + b.size / 2); await wait(2.4)
	expect(g.phase == "round_end" and main.hud._scores != null and g.result.points[1] >= 150, "scores are shown, with the refused freich"); await shot("scores")
	Net.next_round(); await wait(0.4); g.freich_open = true; g.act(1, {"do": "freich"}); Net._broadcast(); Net._bot_timer.stop(); await wait(2.5); await shot("freich")
	expect(main.hud._ask != null, "freich question")
	for who in [0, 1, 2, 3]:
		g.phase = "play"; g.freich_votes = {}; g.refused = who; Net._broadcast(); Net._bot_timer.stop(); await wait(0.4)
		expect(range(4).all(func(i): return main.hud._plates[i].name.text.contains(Loc.t("refused")) == (i == who)), "refusal shown beside player %d" % who); await shot("refused%d" % who)
	main.show_menu(); await wait(0.3); main.show_setup(true); await wait(0.3); await shot("setup")
	for on in [true, false]:
		var sw: Control = main.screen.find_child("Mode", true, false).get_child(1 if on else 0)
		await click(sw.global_position + sw.size / 2); await wait(0.2)
		expect(Loc.online == on, "host screen: %s" % ("online" if on else "local"))
		if on: await shot("setup_online")
		main.show_join(); await wait(0.3); await shot("join_online" if on else "join_local")
		expect((Net._listener == null) == on, "only local mode searches the network"); main.show_setup(true); await wait(0.2)
	Loc.online = true; main.show_join(); main._connect("AB2"); expect(main.where == "join" and not Net.online, "short code refused")
	if Loc.lang != "tn": Loc.lang = "en"
	main.show_menu(); await wait(0.3); await shot("menu_end"); main.screen.add_child(Hud.rules_panel()); await wait(0.3); await shot("rules")
