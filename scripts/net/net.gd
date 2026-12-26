extends Node
## Tables: solo, hosting and joining. The host runs the GameState and sends
## each player only what that player may see.

signal lobby_changed
signal game_started
signal view_received(view: Dictionary, events: Array)
signal refused(error: String)
signal closed(reason: String)
signal said(seat: int, who: String, text: String)
signal notice(key: String, player: String)
signal upnp_done(address: String)
signal tables_changed

const PORT := 47777
const BEACON_PORT := 47778
const PROTOCOL := 2
const CHAT_MAX := 140
const BOT_NAMES := ["Sami", "Leïla", "Hédi", "Salma", "Mongi", "Rim"]
const PHRASES := ["Bravo !", "Aya, fissa3 !", "Ya weldi !", "Mabrouk !", "Yezzi !", "Zal3a !"]

var is_host := false
var online := false
var lobby := {"seats": [], "options": {}}   # seats: [{name, bot}]
var state: GameState
var my_seat := 0
var tables := {}                             # ip -> {name, players, size, seen}
var bot_delay := 0.95
var chat_log: Array = []
var web := OS.has_feature("web")            # browsers can only play online
var by_code := false                         # this table is online (room code), not on the local network
var rooms := Rooms.new()
var room_code := ""

var _peers: Array = []                       # host: peer id per seat, 0 = bot
var _events: Array = []
var _bot_timer := Timer.new()
var _beacon: PacketPeerUDP
var _beacon_timer := Timer.new()
var _listener: PacketPeerUDP
var _last_chat := {}
var _upnp: UPNP
var _upnp_thread: Thread


func _ready() -> void:
	_bot_timer.one_shot = true
	_bot_timer.timeout.connect(_bot_step)
	add_child(_bot_timer)
	_beacon_timer.wait_time = 1.5
	_beacon_timer.timeout.connect(_send_beacon)
	add_child(_beacon_timer)
	add_child(rooms)
	rooms.ready_with.connect(func(c):
		room_code = c
		lobby_changed.emit())
	rooms.failed.connect(func(r): _drop(r))
	multiplayer.peer_disconnected.connect(_peer_left)
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, PROTOCOL, Loc.player_name))
	multiplayer.connection_failed.connect(func(): _drop("net_fail"))
	multiplayer.server_disconnected.connect(func(): _drop("net_lost"))

static func clean_name(s: String) -> String:
	s = s.strip_edges().strip_escapes().replace("[", "").replace("]", "").left(14)
	return s if s != "" else "Joueur"

# ---------------------------------------------------------------- lobby

func solo(size: int, options: Dictionary) -> void:
	leave()
	_make_table(size, options)
	start_match()

## Online tables need WebRTC: built into browsers, an add-on elsewhere (absent on 32-bit phones).
func can_online() -> bool:
	return web or ClassDB.class_exists("WebRTCLibPeerConnection")

func host(size: int, options: Dictionary, code := web) -> int:
	leave()
	by_code = code
	if by_code:
		multiplayer.multiplayer_peer = rooms.host()
		online = true
		_make_table(size, options)
		return OK
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(PORT, 8)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = p
	online = true
	_make_table(size, options)
	_beacon = PacketPeerUDP.new()
	_beacon.set_broadcast_enabled(true)
	_beacon.set_dest_address("255.255.255.255", BEACON_PORT)
	_beacon_timer.start()
	_send_beacon()
	return OK

func _make_table(size: int, options: Dictionary) -> void:
	is_host = true
	my_seat = 0
	_peers = [1]
	var seats := [{"name": clean_name(Loc.player_name), "bot": false}]
	var names := BOT_NAMES.filter(func(x): return x != seats[0].name)
	names.shuffle()
	for i in size - 1:
		seats.append({"name": names[i], "bot": true})
		_peers.append(0)
	lobby = {"seats": seats, "options": options}
	lobby_changed.emit()

func join(address: String, code := web) -> int:
	leave()
	by_code = code
	if by_code:
		address = Rooms.clean_code(address)
		if address.length() != Rooms.CODE_LENGTH:
			return ERR_INVALID_PARAMETER
		multiplayer.multiplayer_peer = rooms.join(address)
		online = true
		return OK
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(address, PORT)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = p
	online = true
	return OK

func leave() -> void:
	_bot_timer.stop()
	_beacon_timer.stop()
	_beacon = null
	state = null
	is_host = false
	_events = []
	chat_log = []
	_last_chat = {}
	room_code = ""
	if online:
		online = false
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	rooms.stop()
	_close_upnp()

func _drop(reason: String) -> void:
	if online:
		leave()
		closed.emit(reason)

@rpc("any_peer", "reliable")
func _hello(protocol: int, player: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if _peers.has(id):
		return
	if protocol != PROTOCOL:
		_reject(id, "net_version")
		return
	player = clean_name(player)
	var seat := -1
	if state != null:
		# A match is running: only a seat left by the same player can be taken back.
		for i in _peers.size():
			if _peers[i] == 0 and lobby.seats[i].get("left", "") == player:
				seat = i
	else:
		seat = _peers.find(0)
	if seat < 0:
		_reject(id, "net_full")
		return
	var base := player
	var k := 2
	for i in lobby.seats.size():
		if i != seat and lobby.seats[i].name == player:
			player = "%s %d" % [base, k]
			k += 1
	_peers[seat] = id
	lobby.seats[seat] = {"name": player, "bot": false}
	_push_lobby()
	if state != null:
		_started.rpc_id(id)
		_view.rpc_id(id, state.view_for(seat), [])
		_tell("ev_joined", player)

func _reject(id: int, reason: String) -> void:
	_kicked.rpc_id(id, reason)
	await get_tree().create_timer(0.5).timeout
	if is_host and online and multiplayer.get_peers().has(id):
		multiplayer.multiplayer_peer.disconnect_peer(id)

@rpc("authority", "reliable")
func _kicked(reason: String) -> void:
	_drop(reason)

func _push_lobby() -> void:
	for i in _peers.size():
		if _peers[i] > 1:
			_lobby.rpc_id(_peers[i], lobby, i)
	lobby_changed.emit()

@rpc("authority", "reliable")
func _lobby(l: Dictionary, seat: int) -> void:
	lobby = l
	my_seat = seat
	lobby_changed.emit()

func _peer_left(id: int) -> void:
	if not is_host:
		return
	var seat := _peers.find(id)
	if seat < 0:
		return
	var who: String = lobby.seats[seat].name
	_peers[seat] = 0
	if state == null:
		var used: Array = lobby.seats.map(func(s): return s.name)
		var free := BOT_NAMES.filter(func(x): return not used.has(x))
		lobby.seats[seat] = {"name": free.pick_random(), "bot": true}
	else:
		lobby.seats[seat] = {"name": who, "bot": true, "left": who}
		_tell("ev_left", who)
		_schedule_bot()
	_push_lobby()

func _tell(key: String, player: String) -> void:
	for p in _peers:
		if p > 1:
			_notice.rpc_id(p, key, player)
	notice.emit(key, player)

@rpc("authority", "reliable")
func _notice(key: String, player: String) -> void:
	notice.emit(key, player)

# ---------------------------------------------------------------- match

func start_match() -> void:
	if not is_host:
		return
	state = GameState.new(lobby.seats.map(func(s): return s.name), lobby.options)
	state.event.connect(func(e): _events.append(e))
	for p in _peers:
		if p > 1:
			_started.rpc_id(p)
	game_started.emit()
	state.start_round()
	_broadcast()

@rpc("authority", "reliable")
func _started() -> void:
	game_started.emit()

func _broadcast() -> void:
	var ev := _events
	_events = []
	for i in _peers.size():
		if _peers[i] > 1:
			_view.rpc_id(_peers[i], state.view_for(i), ev)
	view_received.emit(state.view_for(0), ev)
	_schedule_bot(ev)

@rpc("authority", "reliable")
func _view(v: Dictionary, ev: Array) -> void:
	view_received.emit(v, ev)

## Called by the table for every move of the local player.
func send(action: Dictionary) -> void:
	if is_host:
		var e := _apply(0, action)
		if e != "":
			refused.emit(e)
	elif is_linked():
		_request.rpc_id(1, action)

@rpc("any_peer", "reliable")
func _request(action: Dictionary) -> void:
	if not is_host or state == null:
		return
	var id := multiplayer.get_remote_sender_id()
	var seat := _peers.find(id)
	if seat < 0 or not _well_formed(action):
		return
	var e := _apply(seat, action)
	if e != "":
		_refused.rpc_id(id, e)

@rpc("authority", "reliable")
func _refused(e: String) -> void:
	refused.emit(e)

static func _well_formed(a: Dictionary) -> bool:
	if a.size() > 5 or not a.get("do") is String:
		return false
	for k in ["meld", "card", "side", "to"]:
		if a.has(k) and not a[k] is int:
			return false
	if a.has("yes") and not a.yes is bool:
		return false
	for k in ["cards", "melds"]:
		if a.has(k) and (not a[k] is Array or a[k].size() > 15):
			return false
	return true

func _apply(seat: int, action: Dictionary) -> String:
	if state == null:
		return "err_turn"
	var e := state.act(seat, action)
	if e == "":
		_broadcast()
	return e

func next_round() -> void:
	if is_host and state != null and state.phase == "round_end":
		state.next_round()
		_broadcast()

# ---------------------------------------------------------------- bots

func _schedule_bot(ev := []) -> void:
	if state == null or state.phase in ["round_end", "match_end"]:
		return
	var d := bot_delay * randf_range(0.8, 1.3)
	for e in ev:
		if e.type == "deal":
			d += 2.2 * minf(bot_delay, 1.0)
	_bot_timer.start(maxf(d, 0.01))

func _bot_step() -> void:
	if state == null:
		return
	for i in _peers.size():
		if _peers[i] == 0 and state.active[i]:
			var a := Bot.choose(state.view_for(i))
			if not a.is_empty():
				var e := _apply(i, a)
				if e != "":
					push_error("bot move refused: %s %s" % [e, a])
				return

# ---------------------------------------------------------------- chat

func chat(text: String) -> void:
	text = clean_chat(text)
	if text == "":
		return
	if is_host:
		_spread(0, text)
		_bot_reply()
	elif is_linked():
		_chat.rpc_id(1, text)

func is_linked() -> bool:
	return online and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

static func clean_chat(s: String) -> String:
	return s.replace("\n", " ").strip_escapes().strip_edges().left(CHAT_MAX)

@rpc("any_peer", "reliable")
func _chat(text: String) -> void:
	var seat := _peers.find(multiplayer.get_remote_sender_id())
	text = clean_chat(text)
	if not is_host or seat < 0 or text == "":
		return
	var now := Time.get_ticks_msec()
	if now - _last_chat.get(seat, -1000) < 300:   # no flooding
		return
	_last_chat[seat] = now
	_spread(seat, text)

func _spread(seat: int, text: String) -> void:
	for p in _peers:
		if p > 1:
			_said.rpc_id(p, seat, lobby.seats[seat].name, text)
	_said(seat, lobby.seats[seat].name, text)

@rpc("authority", "reliable")
func _said(seat: int, who: String, text: String) -> void:
	chat_log.append({"name": who, "text": text})
	if chat_log.size() > 80:
		chat_log.pop_front()
	said.emit(seat, who, text)

## Alone at the table, the computer players answer now and then.
func _bot_reply() -> void:
	if state == null or _peers.any(func(p): return p > 1) or randf() < 0.35:
		return
	var game := state
	await get_tree().create_timer(randf_range(1.2, 2.6)).timeout
	if state == game:
		_spread(randi_range(1, _peers.size() - 1), PHRASES.pick_random())

# ---------------------------------------------------------------- discovery

func _send_beacon() -> void:
	if _beacon == null or state != null:
		return
	var humans: int = lobby.seats.filter(func(s): return not s.bot).size()
	_beacon.put_packet(JSON.stringify({"rami": PROTOCOL, "name": lobby.seats[0].name, "players": humans, "size": lobby.seats.size()}).to_utf8_buffer())

func search(on: bool) -> void:
	tables = {}
	if _listener:
		_listener.close()
		_listener = null
	if on and not web:
		_listener = PacketPeerUDP.new()
		if _listener.bind(BEACON_PORT) != OK:
			_listener = null

func _process(_d: float) -> void:
	if _upnp_thread and not _upnp_thread.is_alive():
		var r: Array = _upnp_thread.wait_to_finish()
		_upnp_thread = null
		if online and is_host:
			_upnp = r[1]
			upnp_done.emit(r[0])
		elif r[1] and r[0] != "":
			r[1].delete_port_mapping(PORT, "UDP")
	if _listener == null:
		return
	var dirty := false
	while _listener.get_available_packet_count() > 0:
		var raw := _listener.get_packet()
		var ip := _listener.get_packet_ip()
		if raw.size() > 300:
			continue
		var d = JSON.parse_string(raw.get_string_from_utf8())
		if d is Dictionary and d.get("rami") == float(PROTOCOL) and tables.size() < 20:
			tables[ip] = {"name": clean_name(str(d.get("name", ""))), "players": int(str(d.get("players", 1))), "size": int(str(d.get("size", 4))), "seen": Time.get_ticks_msec()}
			dirty = true
	for ip in tables.keys():
		if Time.get_ticks_msec() - tables[ip].seen > 5000:
			tables.erase(ip)
			dirty = true
	if dirty:
		tables_changed.emit()

func local_addresses() -> Array:
	return Array(IP.get_local_addresses()).filter(func(a: String): return a.contains(".") and not a.begins_with("127.") and not a.begins_with("169.254."))

## Asks the router to forward the game port. Only on the player's request.
func open_upnp() -> void:
	if _upnp_thread or _upnp:
		return
	_upnp_thread = Thread.new()
	_upnp_thread.start(func() -> Array:
		var u := UPNP.new()
		if u.discover(2500, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS or u.get_gateway() == null or not u.get_gateway().is_valid_gateway():
			return ["", null]
		if u.add_port_mapping(PORT, PORT, "Rami Tounsi", "UDP", 0) != UPNP.UPNP_RESULT_SUCCESS:
			return ["", null]
		return [u.query_external_address(), u])

func _close_upnp() -> void:
	if _upnp:
		_upnp.delete_port_mapping(PORT, "UDP")
		_upnp = null

func _exit_tree() -> void:
	if _upnp_thread:
		var r: Array = _upnp_thread.wait_to_finish()
		_upnp = r[1]
	_close_upnp()
