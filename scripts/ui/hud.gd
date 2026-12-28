class_name Hud
extends Control
## Everything drawn over the table: name plates, buttons, messages, scores.

signal leave

var table: Table3D
var view := {}
var _plates: Array = []
var _status := Look.label("", 20)
var _info := Look.label("", 16, Look.GOLD)
var _buttons := {}
var _bar := HBoxContainer.new()
var _sortbar := HBoxContainer.new()
var _toasts := VBoxContainer.new()
var _ask: Control
var _ask_key := ""
var _scores: Control
var _bubbles := {}
var _score_wait := 0
var _chat_button: Button
var _chat: ChatPanel
var _unread := 0


func _init(t: Table3D) -> void:
	table = t

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.position = Vector2(14, 12)
	top.add_theme_constant_override("separation", 14)
	add_child(top)
	top.add_child(Look.button(Loc.t("leave"), func(): leave.emit()))
	top.add_child(_info)
	var right := HBoxContainer.new()
	add_child(right)
	right.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 12)
	right.grow_horizontal = GROW_DIRECTION_BEGIN
	_chat_button = Look.button(Loc.t("chat"), toggle_chat)
	right.add_child(_chat_button)
	right.add_child(Look.button(Loc.t("rules"), func(): add_child(rules_panel())))
	right.add_child(Look.button(Loc.t("music"), func(): Loc.music = not Loc.music; Loc.save()))
	right.add_child(Look.button(Loc.t("sound"), func(): Loc.sound = not Loc.sound; Loc.save()))

	for n in [_status, _bar, _sortbar]:
		add_child(n)
	_status.add_theme_constant_override("outline_size", 8)
	_status.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	_info.add_theme_constant_override("outline_size", 6)
	_info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	var act := func(id: String, f: Callable):
		_buttons[id] = Look.button(Loc.t(id), f)
		_bar.add_child(_buttons[id])
	act.call("stage", table.stage)
	act.call("open", table.open_staged)
	act.call("unstage", table.unstage)
	act.call("throw", table.throw_selected)
	act.call("return", func(): Net.send({"do": "return"}))
	act.call("freich_call", func(): Net.send({"do": "freich"}))
	_sortbar.add_child(Look.label(Loc.t("sort"), 15))
	for m in ["combo", "suit", "rank"]:
		var b := Look.button(Loc.t("sort_" + m), func(): table.sort_hand(m))
		b.add_theme_font_size_override("font_size", 14)
		_sortbar.add_child(b)
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toasts.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_toasts)
	table.changed.connect(refresh)
	table.toast.connect(func(k): toast(Loc.t(k), true))
	Net.refused.connect(_on_refused)
	Net.said.connect(_on_said)
	_chat = ChatPanel.new()
	_chat.visible = false
	_fit_notch()
	get_viewport().size_changed.connect(_fit_notch)
	add_child(_chat)
	Net.notice.connect(func(k, who): toast(Loc.t(k) % who))

## Keeps the interface clear of a phone's camera notch.
func _fit_notch() -> void:
	if not OS.has_feature("mobile"):
		return
	var safe := DisplayServer.get_display_safe_area()
	var win := Vector2(DisplayServer.window_get_size())
	var k := get_viewport_rect().size.x / win.x
	offset_left = maxf(0, safe.position.x * k)
	offset_right = -maxf(0, (win.x - safe.end.x) * k)

func _on_refused(e: String) -> void:
	toast(Loc.t(e), true)
	table.layout()

func toast(text: String, bad := false) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Look.box(Color(0.45, 0.08, 0.1, 0.92) if bad else Color(0.08, 0.06, 0.05, 0.88), Look.GOLD.darkened(0.3), 1, 9, 9))
	p.add_child(Look.label(text, 17))
	p.size_flags_horizontal = SIZE_SHRINK_CENTER
	_toasts.add_child(p)
	if _toasts.get_child_count() > 3:
		_toasts.get_child(0).queue_free()
	var tw := p.create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)

func toggle_chat() -> void:
	_chat.visible = not _chat.visible
	_unread = 0
	_chat_button.text = Loc.t("chat")
	if _chat.visible:
		_chat.focus()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo():
		if e.keycode in [KEY_ENTER, KEY_KP_ENTER] and not _chat.visible or e.keycode == KEY_ESCAPE and _chat.visible:
			toggle_chat()

func _on_said(seat: int, _who: String, text: String) -> void:
	if not _chat.visible:
		_unread += 1
		_chat_button.text = "%s (%d)" % [Loc.t("chat"), _unread]
	Sfx.play("place", -14)
	bubble(seat, text)

func bubble(seat: int, text: String) -> void:
	if seat >= _plates.size():
		return
	if _bubbles.has(seat) and is_instance_valid(_bubbles[seat]):
		_bubbles[seat].queue_free()
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Look.box(Look.CREAM, Look.RED, 2, 14, 10))
	p.add_child(Look.label(text if text.length() <= 42 else text.left(40) + "…", 17, Color(0.2, 0.08, 0.06)))
	add_child(p)
	_bubbles[seat] = p
	var tw := p.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)

# ---------------------------------------------------------------- views

func set_view(v: Dictionary, events: Array) -> void:
	var before := view
	view = v
	if _plates.size() != v.names.size():
		for p in _plates:
			p.root.queue_free()
		_plates = []
		for i in v.names.size():
			_plates.append(_make_plate())
	var who := func(s: int) -> String: return Loc.t("me") if s == v.you else v.names[s]
	for e in events:
		match e.type:
			"deal":
				Sfx.play("shuffle", -4)
				_close_scores()
			"open":
				Sfx.play("open", -6)
				toast(Loc.t("ev_open") % [v.names[e.seat], e.points])
			"rebuild":
				Sfx.play("shuffle", -8)
				toast(Loc.t("ev_rebuild"))
			"swap":
				toast(Loc.t("ev_swap") % v.names[e.seat])
			"vote":
				toast(Loc.t("ev_yes" if e.yes else "ev_no") % v.names[e.seat])
			"round_end":
				Sfx.play("win" if e.seat == v.you else "lose", -6, 0.5)
	if table.my_turn() and v.phase == "draw" and (before.is_empty() or before.turn != v.you):
		Sfx.play("turn", -10)
	if v.phase in ["round_end", "match_end"] and _scores == null:
		_show_scores_later()
	_update_ask(who)
	refresh()

func _make_plate() -> Dictionary:
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(box)
	var name_l := Look.label("", 18)
	var sub := Look.label("", 14, Look.GOLD)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_l)
	box.add_child(sub)
	add_child(p)
	move_child(p, 0)
	return {"root": p, "name": name_l, "sub": sub}

func refresh() -> void:
	if view.is_empty() or table.view.is_empty():
		return
	var v := view
	_info.text = "%s    %s" % [Loc.t("round") % v.round, _opening_text()]
	for i in _plates.size():
		var p: Dictionary = _plates[i]
		var on: bool = v.turn == i and v.phase in ["draw", "play"]
		p.root.add_theme_stylebox_override("panel", Look.box(Color(0.3, 0.2, 0.05, 0.92) if on else Color(0.07, 0.05, 0.05, 0.82), Look.GOLD if on else Color(0.5, 0.4, 0.25, 0.5), 2 if on else 1, 10, 7))
		p.name.text = v.names[i] + (" (%s)" % Loc.t("refused") if v.get("refused", -1) == i else "")
		var bits := [Loc.t("pts_n") % v.totals[i]]
		if not v.active[i]:
			bits.append(Loc.t("out"))
		else:
			bits.append(Loc.t("stock_n") % v.counts[i])
			if v.opened[i]:
				bits.append(Loc.t("opened"))
			if v.dealer == i:
				bits.append(Loc.t("dealer"))
		p.sub.text = "  ·  ".join(bits)
		p.root.reset_size()
	var mine := table.my_turn()
	var play: bool = mine and v.phase == "play"
	var opened: bool = v.opened[v.you]
	_buttons.stage.visible = play
	_buttons.stage.disabled = table.selected.size() < 3
	_buttons.open.visible = play and not opened and not table.staged.is_empty()
	_buttons.unstage.visible = _buttons.open.visible
	_buttons["throw"].visible = play
	_buttons["throw"].disabled = table.selected.size() != 1
	_buttons["return"].visible = play and v.taken >= 0 and v.hand.has(v.taken)
	_buttons.freich_call.visible = v.freich_open and v.active[v.you] and v.phase in ["draw", "play"]
	var s := ""
	match v.phase:
		"draw", "play":
			s = Loc.t("turn_of") % v.names[v.turn] if not mine else Loc.t(("your_turn_draw" if v.can_take else "your_turn_draw_only") if v.phase == "draw" else "your_turn_play" if v.get("wait", 0) == 0 else "your_turn_wait")
		"freich": s = Loc.t("freich_wait")
		"tafdhil": s = Loc.t("gift_wait") % v.names[v.closer]
	if _buttons.open.visible:
		var i := table.staged_info()
		_buttons.open.disabled = not i.ready
		_buttons.open.text = "%s  %d / %d" % [Loc.t("open"), i.points, v.threshold]
		if not i.pure:
			s = "%s : %s" % [Loc.t("open"), Loc.t("need_pure")] if Loc.lang == "fr" else "%s: %s" % [Loc.t("open"), Loc.t("need_pure")]
	_status.text = s

func _opening_text() -> String:
	var w: int = view.get("wait", 0)
	return Loc.t("threshold") % view.threshold if w == 0 else Loc.t("wait_1") if w == 1 else Loc.t("wait_n") % w

func _process(_d: float) -> void:
	if view.is_empty() or table.view.is_empty():
		return
	for i in _plates.size():
		var r: Control = _plates[i].root
		var pl := table.place_of(i)
		if pl == "me":
			r.position = Vector2(14, size.y * 0.728 - r.size.y / 2)
		else:
			var c := table.cam.unproject_position(table.seat_point(pl)) - position
			var off: Vector2 = {"top": Vector2(210, -6), "left": Vector2(0, -150), "right": Vector2(0, -150)}[pl]
			r.position = (c + off - r.size / 2).clamp(Vector2(8, 58), size - r.size - Vector2(8, 8))
			if pl == "top":
				r.position.y = 58
		if _bubbles.has(i) and is_instance_valid(_bubbles[i]):
			var b: Control = _bubbles[i]
			b.position = (r.position + Vector2(r.size.x / 2 - b.size.x / 2, r.size.y + 6 if pl != "me" else -b.size.y - 6)).clamp(Vector2(8, 8), size - b.size - Vector2(8, 8))
	_bar.reset_size()
	_status.reset_size()
	_sortbar.reset_size()
	_chat.position = Vector2(size.x - _chat.size.x - 12, 62)
	var y := size.y * 0.7
	_bar.position = Vector2(size.x / 2 - _bar.size.x / 2, y - 22)
	_status.position = Vector2(size.x / 2 - _status.size.x / 2, y - 54)
	_sortbar.position = Vector2(size.x - _sortbar.size.x - 14, y - _sortbar.size.y - (66 if size.x < 1200 else 30))
	_toasts.reset_size()
	_toasts.position = Vector2(size.x / 2 - _toasts.size.x / 2, size.y * 0.2)

# ---------------------------------------------------------------- questions

func _update_ask(who: Callable) -> void:
	var key := ""
	if view.phase == "freich" and not view.voted and view.active[view.you]:
		key = "freich"
	elif view.phase == "tafdhil" and view.closer == view.you:
		key = "gift%d" % view.gifts
	if key == _ask_key:
		return
	_ask_key = key
	if _ask:
		_ask.queue_free()
		_ask = null
	if key == "":
		return
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var text: String
	if key == "freich":
		text = Loc.t("freich_ask") % who.call(view.freich_by)
		row.add_child(Look.button(Loc.t("freich_yes"), func(): Net.send({"do": "vote", "yes": true}), 130))
		row.add_child(Look.button(Loc.t("freich_no"), func(): Net.send({"do": "vote", "yes": false}), 130))
	else:
		text = Loc.t("gift_ask")
		for i in view.names.size():
			if i != view.you and view.active[i]:
				row.add_child(Look.button("%s (%d)" % [view.names[i], view.totals[i]], func(): Net.send({"do": "gift", "to": i}), 130))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	col.add_child(Look.label(text, 20))
	if key == "freich":
		col.add_child(Look.label(Loc.t("freich_risk"), 16, Look.GOLD))
	col.add_child(row)
	_ask = centered(col, false)
	add_child(_ask)

## Wraps content in a centred panel; blocking panels dim the table.
static func centered(content: Control, block := true) -> Control:
	var c := CenterContainer.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	var p := PanelContainer.new()
	p.add_child(content)
	p.layout_direction = LAYOUT_DIRECTION_RTL if Loc.lang == "tn" else LAYOUT_DIRECTION_LTR
	c.add_child(p)
	if not block:
		return c
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.add_child(c)
	return dim

static func rules_panel() -> Control:
	var col := VBoxContainer.new()
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	if Loc.lang == "tn":
		r.text_direction = TEXT_DIRECTION_RTL
		r.add_theme_font_override("bold_font", Look.title_font())
	r.text = Loc.rules_text()
	r.custom_minimum_size = Vector2(820, 400 if Look.phone else 500)
	r.scroll_active = true
	col.add_child(r)
	var root := centered(col)
	var b := Look.button(Loc.t("back"), func(): root.queue_free(), 160)
	b.size_flags_horizontal = SIZE_SHRINK_CENTER
	col.add_child(b)
	return root

# ---------------------------------------------------------------- scores

func _close_scores() -> void:
	_score_wait += 1
	if _scores:
		_scores.queue_free()
		_scores = null

func _show_scores_later() -> void:
	_score_wait += 1
	var ticket := _score_wait
	await get_tree().create_timer(1.6).timeout
	if ticket == _score_wait and view.phase in ["round_end", "match_end"]:
		_show_scores()

## How the points of one player add up, for example "hand 2, joker +100".
func _score_detail(v: Dictionary, i: int) -> String:
	if v.result.winner < 0 or i == v.result.winner or (v.reveal[i].is_empty() and v.result.points[i] == 0):
		return ""
	var bits := [Loc.t("sc_hand" if v.opened[i] else "sc_closed") % (Rules.hand_total(v.reveal[i]) if v.opened[i] else Rules.NOT_OPENED)]
	var jokers := 0
	for n in v.result.notes:
		if n.key == "note_sec":
			bits.append(Loc.t("sc_sec"))
		elif n.seat == i and n.key == "note_zal3a":
			bits.append(Loc.t("sc_zal3a"))
		elif n.seat == i and n.key == "note_refused":
			bits.append(Loc.t("sc_refused"))
		elif n.seat == i and n.key == "note_tafdhil":
			jokers += Rules.TAFDHIL
	if jokers > 0:
		bits.append(Loc.t("sc_joker") % jokers)
	return ("، " if Loc.lang == "tn" else ", ").join(bits)

func _show_scores() -> void:
	var v := view
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	var head := Loc.t("round_drawn")
	if v.phase == "match_end":
		head = Loc.t("match_won") % v.names[v.match_winner]
	elif v.result.winner >= 0:
		head = Loc.t("round_won") % v.names[v.result.winner]
	var title := Look.label(head, 30, Look.GOLD)
	title.add_theme_font_override("font", Look.title_font())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 8)
	for h in ["", "left_cards", "points", "total"]:
		g.add_child(Look.label(Loc.t(h) if h != "" else "", 15, Look.GOLD))
	for i in v.names.size():
		var who := VBoxContainer.new()
		who.add_theme_constant_override("separation", 0)
		who.alignment = BoxContainer.ALIGNMENT_CENTER
		who.add_child(Look.label(v.names[i] + ("" if v.active[i] or v.phase == "match_end" else "  (%s)" % Loc.t("out")), 20, Look.GOLD if i == v.result.winner else Look.CREAM))
		var why := _score_detail(v, i)
		if why != "":
			who.add_child(Look.label(why, 14, Color(0.8, 0.74, 0.64)))
		g.add_child(who)
		var cards := HBoxContainer.new()
		cards.custom_minimum_size = Vector2(500, 62)
		cards.add_theme_constant_override("separation", -10)
		var hand: Array = v.reveal[i].duplicate()
		hand.sort_custom(func(a, b): return Table3D._key(a, true) < Table3D._key(b, true))
		for c in hand:
			var t := TextureRect.new()
			t.texture = load("res://assets/cards/%s.png" % Rules.texture_name(c))
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.custom_minimum_size = Vector2(43, 60)
			t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			cards.add_child(t)
		g.add_child(cards)
		g.add_child(Look.label("+%d" % v.result.points[i], 20))
		g.add_child(Look.label(str(v.totals[i]), 22, Look.GOLD))
	col.add_child(g)
	for n in v.result.notes:
		col.add_child(Look.label(Loc.t(n.key) % v.names[n.seat], 16))
	var b: Control
	if v.phase == "match_end":
		b = Look.button(Loc.t("menu"), func(): leave.emit(), 200)
	elif Net.is_host:
		b = Look.button(Loc.t("next"), func(): Net.next_round(), 200)
	else:
		b = Look.label(Loc.t("wait_host"), 17)
	b.size_flags_horizontal = SIZE_SHRINK_CENTER
	col.add_child(b)
	_scores = centered(col)
	add_child(_scores)
