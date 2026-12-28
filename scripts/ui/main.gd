extends Node
## Menus and the switch between them and the table.

var ui := CanvasLayer.new()
var screen: Control
var table: Table3D
var hud: Hud
var theme: Theme
var size_pick := 4
var options := Rules.DEFAULTS.duplicate()
var message := ""
var upnp_text := ""
var last_address := ""
var where := ""
var lobby_chat: ChatPanel
var invited := false
const PAGE := "https://amenksouri.github.io/Rami_tounsi/"    # invitation links sent from the installed game


func _ready() -> void:
	Look.phone = Look.is_phone()
	if Look.phone:
		get_window().content_scale_factor = 1.2
	get_tree().quit_on_go_back = false
	Look.add_arabic()
	theme = Look.theme()
	table = Table3D.new()
	add_child(table)
	table.move.connect(Net.send)
	add_child(ui)
	Net.game_started.connect(_on_started)
	Net.view_received.connect(_on_view)
	Net.closed.connect(func(r): message = Loc.t(r); show_menu())
	Net.lobby_changed.connect(func(): if where in ["lobby", "connecting"]: show_lobby())
	Net.tables_changed.connect(func(): if where == "join": _fill_tables())
	Net.upnp_done.connect(func(a): upnp_text = Loc.t("upnp_ok") % a if a != "" else Loc.t("upnp_fail"); if where == "lobby": show_lobby())
	show_menu()
	if Net.web:                      # opened from an invitation link
		last_address = Rooms.clean_code(str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('room') || ''", true)))
		if last_address != "":
			invited = true
			show_menu()
	if not OS.get_cmdline_user_args().is_empty() and ResourceLoader.exists("res://tests/driver.gd"):
		var d: Node = load("res://tests/driver.gd").new()
		d.set("main", self)
		add_child(d)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:      # Android back button
		if where == "menu":
			get_tree().quit()
		elif where != "game":                        # never leave a match by accident
			show_menu()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and e.keycode == KEY_F11:
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func _swap(name_: String, content: Control) -> void:
	where = name_
	if name_ != "join":
		Net.search(false)
	if screen:
		screen.queue_free()
	hud = null
	screen = content
	screen.theme = theme
	ui.add_child(screen)
	if name_ != "lobby" and lobby_chat:
		lobby_chat.queue_free()
		lobby_chat = null
	if name_ == "lobby":
		if not lobby_chat:
			lobby_chat = ChatPanel.new()
			lobby_chat.theme = theme
			ui.add_child(lobby_chat)
			lobby_chat.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
			lobby_chat.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			lobby_chat.grow_vertical = Control.GROW_DIRECTION_BOTH
		ui.move_child(lobby_chat, -1)

func _column(width := 420) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.custom_minimum_size.x = width
	c.add_theme_constant_override("separation", 8 if Look.phone else 12)
	return c

func _heading(text: String, size := 30) -> Label:
	var l := Look.label(text, size, Look.GOLD)
	l.add_theme_font_override("font", Look.title_font())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _note(text: String) -> Label:
	var l := Look.label(text, 15, Look.GOLD)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func show_menu() -> void:
	table.reset()
	Net.leave()
	var c := _column()
	c.add_child(_heading("Rami Tounsi", 58))
	var sub := Look.label(Loc.t("subtitle"), 17)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(sub)
	if message != "":
		c.add_child(_note(message))
		message = ""
	var row := HBoxContainer.new()
	row.add_child(Look.label(Loc.t("name")))
	var e := LineEdit.new()
	e.text = Loc.player_name
	e.max_length = 14
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.text_changed.connect(func(t): Loc.player_name = t)
	row.add_child(e)
	c.add_child(row)
	if invited:
		c.add_child(Look.button(Loc.t("room_go") % last_address, func(): Loc.save(); _connect(last_address)))
	c.add_child(Look.button(Loc.t("solo"), func(): Loc.save(); show_setup(false)))
	c.add_child(Look.button(Loc.t("host"), func(): Loc.save(); show_setup(true)))
	c.add_child(Look.button(Loc.t("join"), func(): Loc.save(); show_join()))
	c.add_child(Look.button(Loc.t("rules"), func(): screen.add_child(Hud.rules_panel())))
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	for l in [["fr", "Français"], ["en", "English"], ["tn", "تونسي"]]:
		if l[0] != Loc.lang:
			foot.add_child(Look.button(l[1], func(): Loc.lang = l[0]; Loc.save(); show_menu()))
	foot.add_child(Look.button(Loc.t("music"), func(): Loc.music = not Loc.music; Loc.save()))
	if not Net.web:
		foot.add_child(Look.button(Loc.t("quit"), func(): get_tree().quit()))
	c.add_child(foot)
	_swap("menu", Hud.centered(c))

func _online() -> bool:
	return Net.web or (Loc.online and Net.can_online())

## Local / Online switch at the top of the host and join screens. Browsers are always online.
func _mode_switch(c: VBoxContainer, refresh: Callable) -> void:
	if Net.web:
		return
	var row := HBoxContainer.new()
	row.name = "Mode"
	for on in [false, true]:
		var chosen: bool = on == _online()
		var b := Look.button(Loc.t("mode_online" if on else "mode_local"), func():
			if Loc.online != on:
				Loc.online = on
				Loc.save()
				refresh.call())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = on and not Net.can_online()
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, Look.box(Color(0.13, 0.4, 0.28) if chosen else Color(0.2, 0.16, 0.15), Look.GOLD if chosen else Look.GOLD.darkened(0.6), 2 if chosen else 1, 8, 8))
		row.add_child(b)
	c.add_child(row)
	c.add_child(_note(Loc.t("online_none" if not Net.can_online() else "online_note" if _online() else "local_note")))

func show_setup(online: bool) -> void:
	var c := _column(460)
	c.add_child(_heading(Loc.t("table_options")))
	if online:
		_mode_switch(c, func(): show_setup(true))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 30)
	g.add_theme_constant_override("v_separation", 4 if Look.phone else 10)
	var pick := func(key: String, values: Array, current: int, f: Callable):
		g.add_child(Look.label(Loc.t(key)))
		var o := OptionButton.new()
		o.focus_mode = Control.FOCUS_NONE
		for v in values:
			o.add_item(str(v))
		o.select(values.find(current))
		o.item_selected.connect(func(i): f.call(values[i]))
		g.add_child(o)
	pick.call("players", [2, 3, 4], size_pick, func(v): size_pick = v)
	pick.call("opening", [51, 71], options.opening, func(v): options.opening = v)
	pick.call("target", [201, 401, 501], options.target, func(v): options.target = v)
	for key in ["rising", "freich", "zal3a", "tafdhil", "rami_sec", "wait"]:
		var b := CheckBox.new()
		b.text = Loc.t(key)
		b.button_pressed = options[key]
		b.focus_mode = Control.FOCUS_NONE
		b.toggled.connect(func(on): options[key] = on)
		g.add_child(b)
	c.add_child(g)
	c.add_child(Look.button(Loc.t("host" if online else "start"), func(): _start(online)))
	c.add_child(Look.button(Loc.t("back"), show_menu))
	_swap("setup", Hud.centered(c))

func _start(online: bool) -> void:
	if not online:
		Net.solo(size_pick, options.duplicate())
		return
	upnp_text = ""
	if Net.host(size_pick, options.duplicate(), _online()) == OK:
		show_lobby()
	else:
		message = Loc.t("net_port") % Net.PORT
		show_menu()

func show_lobby() -> void:
	var c := _column(480)
	c.add_child(_heading(Loc.t("lobby")))
	for s in Net.lobby.seats:
		c.add_child(Look.label("%s%s" % [s.name, "   (%s)" % Loc.t("bot_seat") if s.bot else ""], 20, Look.GOLD if not s.bot else Color(0.7, 0.65, 0.58)))
	if Net.is_host:
		if Net.by_code:
			if Net.room_code == "":
				c.add_child(_note(Loc.t("room_wait")))
			else:
				c.add_child(_note(Loc.t("room")))
				c.add_child(_heading(Net.room_code, 40))
				var copy := Look.button(Loc.t("room_copy"), func(): DisplayServer.clipboard_set(invite_link()))
				copy.pressed.connect(func(): copy.text = Loc.t("room_copied"))
				c.add_child(copy)
				c.add_child(_note(Loc.t("room_tab" if Net.web else "room_app")))
		else:
			c.add_child(_note(Loc.t("share") + "\n" + "   ".join(Net.local_addresses())))
		if Net.by_code:
			pass
		elif upnp_text != "":
			c.add_child(_note(upnp_text))
		else:
			c.add_child(Look.button(Loc.t("upnp"), func(): upnp_text = Loc.t("upnp_wait"); Net.open_upnp(); show_lobby()))
		c.add_child(Look.button(Loc.t("start"), Net.start_match))
	else:
		c.add_child(_note(Loc.t("wait_host")))
	c.add_child(Look.button(Loc.t("leave"), show_menu))
	_swap("lobby", Hud.centered(c))

var _found: VBoxContainer

func invite_link() -> String:
	return (str(JavaScriptBridge.eval("location.origin + location.pathname", true)) if Net.web else PAGE) + "?room=" + Net.room_code

func show_join() -> void:
	var c := _column(480)
	c.add_child(_heading(Loc.t("join")))
	var by_code := _online()
	_mode_switch(c, show_join)
	if message != "":
		c.add_child(_note(message))
		message = ""
	_found = VBoxContainer.new()
	if not by_code:
		c.add_child(Look.label(Loc.t("lan"), 15, Look.GOLD))
	c.add_child(_found)
	c.add_child(Look.label(Loc.t("room_code" if by_code else "address"), 15, Look.GOLD))
	var e := LineEdit.new()
	e.text = last_address if by_code == (Rooms.clean_code(last_address) == last_address) else ""
	e.placeholder_text = Loc.t("room_hint") if by_code else "192.168.1.20"
	e.text_submitted.connect(func(t): _connect(t))
	c.add_child(e)
	c.add_child(Look.button(Loc.t("connect"), func(): _connect(e.text)))
	c.add_child(Look.button(Loc.t("back"), show_menu))
	_swap("join", Hud.centered(c))
	Net.search(not by_code)
	_fill_tables()

func _fill_tables() -> void:
	for x in _found.get_children():
		x.queue_free()
	if _online():
		return
	if Net.tables.is_empty():
		_found.add_child(Look.label(Loc.t("lan_none"), 16))
	for ip in Net.tables:
		var t: Dictionary = Net.tables[ip]
		_found.add_child(Look.button("%s   %d / %d" % [t.name, t.players, t.size], func(): _connect(ip)))

func _connect(address: String) -> void:
	address = address.strip_edges()
	if address == "":
		return
	if _online():
		address = Rooms.clean_code(address)
		if address.length() != Rooms.CODE_LENGTH:
			message = Loc.t("code_bad")
			show_join()
			return
	last_address = address
	if Net.join(address, _online()) != OK:
		message = Loc.t("net_fail")
		show_menu()
		return
	var c := _column()
	c.add_child(_heading(Loc.t("connecting")))
	c.add_child(Look.button(Loc.t("back"), show_menu))
	_swap("connecting", Hud.centered(c))

func _on_started() -> void:
	table.reset()
	var h := Hud.new(table)
	_swap("game", h)
	hud = h
	h.leave.connect(show_menu)

func _on_view(v: Dictionary, ev: Array) -> void:
	table.set_view(v, ev)
	if hud:
		hud.set_view(v, ev)
