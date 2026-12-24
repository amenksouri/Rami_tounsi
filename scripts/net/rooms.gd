class_name Rooms
extends Node
## Rooms for the browser version. Browsers cannot open ports, so players are
## linked directly to the host with WebRTC. Two public MQTT brokers are only
## used to introduce them; the game itself never passes through them. Anyone can
## listen to those brokers, so introductions are encrypted with the room code.

signal ready_with(code: String)
signal failed(reason: String)

const BROKERS := ["wss://broker.emqx.io:8084/mqtt", "wss://broker.hivemq.com:8884/mqtt"]
const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const CODE_LENGTH := 6
const ICE := {"iceServers": [{"urls": ["stun:stun.l.google.com:19302", "stun:stun.cloudflare.com:3478"]}]}
const MAX_LINKS := 8


## Just enough MQTT 3.1.1 to subscribe to one topic and publish.
class Broker:
	var url: String
	var topic: String
	var online := false
	var inbox: Array = []            # payloads received
	var sent := 0                    # how much of the outbox went through here
	var _ws: WebSocketPeer
	var _hello := false
	var _buf := PackedByteArray()
	var _ping := 0
	var _retry := 0

	func _init(u: String, t: String) -> void:
		url = u
		topic = t

	static func _text(s: String) -> PackedByteArray:
		var b := s.to_utf8_buffer()
		return PackedByteArray([b.size() >> 8, b.size() & 255]) + b

	func _packet(kind: int, body: PackedByteArray) -> void:
		var h := PackedByteArray([kind])
		var n := body.size()
		while true:
			h.append((n & 127) | (128 if n > 127 else 0))
			n >>= 7
			if n == 0:
				break
		_ws.send(h + body)

	func publish(to: String, payload: PackedByteArray) -> void:
		_packet(0x30, _text(to) + payload)

	func close() -> void:
		if _ws:
			_ws.close()
		_ws = null
		online = false

	func poll() -> void:
		var now := Time.get_ticks_msec()
		if _ws == null:
			if now < _retry:
				return
			_ws = WebSocketPeer.new()
			_ws.supported_protocols = PackedStringArray(["mqtt"])
			_hello = false
			_buf = PackedByteArray()
			if _ws.connect_to_url(url) != OK:
				_ws = null
				_retry = now + 4000
			return
		_ws.poll()
		var st := _ws.get_ready_state()
		if st == WebSocketPeer.STATE_CLOSED:
			_ws = null
			online = false
			_retry = now + 4000
			return
		if st != WebSocketPeer.STATE_OPEN:
			return
		if not _hello:
			_hello = true
			_ping = now
			_packet(0x10, _text("MQTT") + PackedByteArray([4, 2, 0, 60]) + _text("rami" + Rooms.random_code(16)))
		if now - _ping > 25000:
			_ping = now
			_packet(0xC0, PackedByteArray())
		while _ws.get_available_packet_count() > 0:
			_buf.append_array(_ws.get_packet())
		_parse()

	func _parse() -> void:
		while _buf.size() >= 2:
			var n := 0
			var i := 1
			while true:
				if i >= _buf.size():
					return
				n |= (_buf[i] & 127) << (7 * (i - 1))
				i += 1
				if _buf[i - 1] < 128 or i > 4:
					break
			if n > 65536:
				close()
				return
			if _buf.size() < i + n:
				return
			var kind := _buf[0] >> 4
			var body := _buf.slice(i, i + n)
			_buf = _buf.slice(i + n)
			if kind == 2 and n >= 2 and body[1] == 0:
				_packet(0x82, PackedByteArray([0, 1]) + _text(topic) + PackedByteArray([0]))
			elif kind == 9:
				online = true
			elif kind == 3 and n > 2:
				inbox.append(body.slice(2 + (body[0] << 8 | body[1])))


var code := ""
var hosting := false
var _peer: WebRTCMultiplayerPeer
var _links := {}              # other side's id -> WebRTCPeerConnection
var _early := {}              # candidates that arrived before their offer
var _brokers: Array = []
var _outbox: Array = []       # [topic, encrypted payload]
var _seen := {}               # both brokers deliver the same messages
var _key := PackedByteArray()
var _base := ""
var _me := ""
var _announced := false
var _answered := false
var _deadline := 0
var _crypto := Crypto.new()


static func random_code(n: int) -> String:
	var s := ""
	for b in Crypto.new().generate_random_bytes(n):
		s += LETTERS[b % LETTERS.length()]
	return s

## Accepts a code or a whole invitation link.
static func clean_code(s: String) -> String:
	s = s.to_upper()
	var at := s.find("ROOM=")
	if at >= 0:
		s = s.substr(at + 5)
	var out := ""
	for ch in s:
		if LETTERS.contains(ch):
			out += ch
	return out.left(CODE_LENGTH)

func host() -> MultiplayerPeer:
	_begin(true, random_code(CODE_LENGTH))
	_peer.create_server()
	return _peer

func join(room: String) -> MultiplayerPeer:
	_begin(false, room)
	_peer.create_client(randi_range(2, 0x7ffffffe))
	return _peer

func _begin(as_host: bool, room: String) -> void:
	stop()
	hosting = as_host
	code = room
	_me = "host" if as_host else random_code(16)
	_key = ("rami-tounsi/" + room).to_utf8_buffer()
	for i in 4000:                   # slow on purpose: makes guessing codes expensive
		_key = _sha(_key)
	_base = "ramitounsi/2/" + _sha(_key + "topic".to_utf8_buffer()).hex_encode().left(24) + "/"
	_peer = WebRTCMultiplayerPeer.new()
	_deadline = Time.get_ticks_msec() + 35000
	_announced = false
	_answered = false
	for u in BROKERS:
		_brokers.append(Broker.new(u, _base + _me))

func stop() -> void:
	_close_brokers()
	_peer = null
	_links = {}
	_early = {}
	_seen = {}

func _close_brokers() -> void:
	for b in _brokers:
		b.close()
	_brokers = []
	_outbox = []

static func _sha(b: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	return h.finish()

func _seal(d: Dictionary) -> PackedByteArray:
	var plain := JSON.stringify(d).to_utf8_buffer()
	var pad := 16 - plain.size() % 16
	for i in pad:
		plain.append(pad)
	var iv := _crypto.generate_random_bytes(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _key, iv)
	var c := iv + aes.update(plain)
	aes.finish()
	return _crypto.hmac_digest(HashingContext.HASH_SHA256, _sha(_key), c) + c

func _unseal(b: PackedByteArray) -> Dictionary:
	if b.size() < 64 or b.size() % 16 != 0 or b.size() > 32768:
		return {}
	var c := b.slice(32)
	if not _crypto.constant_time_compare(b.slice(0, 32), _crypto.hmac_digest(HashingContext.HASH_SHA256, _sha(_key), c)):
		return {}
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _key, c.slice(0, 16))
	var plain := aes.update(c.slice(16))
	aes.finish()
	var d = JSON.parse_string(plain.slice(0, plain.size() - plain[-1]).get_string_from_utf8())
	return d if d is Dictionary else {}

func _send(to: String, d: Dictionary) -> void:
	d.from = _me
	d.n = random_code(10)
	_outbox.append([_base + to, _seal(d)])

func _process(_d: float) -> void:
	if _peer == null:
		return
	if not hosting:
		if _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_close_brokers()           # introduced: the brokers are no longer needed
			return
		if Time.get_ticks_msec() > _deadline:
			failed.emit("net_fail" if _answered or not _announced else "room_none")
			return
	for b in _brokers:
		b.poll()
		if not b.online:
			continue
		if not _announced:
			_announced = true
			if hosting:
				ready_with.emit(code)
			elif _link("host", 1):
				_links["host"].create_offer()
			_deadline = Time.get_ticks_msec() + 15000
		while b.sent < _outbox.size():
			b.publish(_outbox[b.sent][0], _outbox[b.sent][1])
			b.sent += 1
		while not b.inbox.is_empty():
			_receive(_unseal(b.inbox.pop_front()))
			if _brokers.is_empty():
				return

func _receive(m: Dictionary) -> void:
	var src := str(m.get("from", ""))
	var once := str(m.get("n", ""))
	if src == "" or _seen.has(once):
		return
	_seen[once] = true
	match str(m.get("t", "")):
		"offer":
			if hosting and not _links.has(src) and _links.size() < 64 and _peer.get_peers().size() < MAX_LINKS:
				var id := int(str(m.get("peer", 0)))
				if id > 1 and id < 0x7fffffff and not _peer.has_peer(id) and _link(src, id):
					_links[src].set_remote_description("offer", str(m.get("sdp", "")))
					for c in _early.get(src, []):
						_receive_candidate(src, c)
					_early.erase(src)
		"answer":
			if not hosting and _links.has(src) and not _answered:
				_answered = true
				_deadline = Time.get_ticks_msec() + 25000
				_links[src].set_remote_description("answer", str(m.get("sdp", "")))
				for c in _early.get(src, []):
					_receive_candidate(src, c)
				_early.erase(src)
		"ice":
			if _links.has(src) and (hosting or _answered):
				_receive_candidate(src, m)
			elif _early.size() < 64:
				if not _early.has(src):
					_early[src] = []
				if _early[src].size() < 40:
					_early[src].append(m)

func _receive_candidate(src: String, m: Dictionary) -> void:
	_links[src].add_ice_candidate(str(m.get("mid", "")), int(str(m.get("line", 0))), str(m.get("name", "")))

func _link(to: String, id: int) -> bool:
	var c := WebRTCPeerConnection.new()
	if c.initialize(ICE) != OK:
		return false
	c.session_description_created.connect(func(type: String, sdp: String):
		if _peer:
			c.set_local_description(type, sdp)
			_send(to, {"t": type, "sdp": sdp, "peer": _peer.get_unique_id()}))
	c.ice_candidate_created.connect(func(mid: String, line: int, name_: String):
		if _peer:
			_send(to, {"t": "ice", "mid": mid, "line": line, "name": name_}))
	if _peer.add_peer(c, id) != OK:
		return false
	_links[to] = c
	return true
