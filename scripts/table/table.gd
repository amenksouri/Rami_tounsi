class_name Table3D
extends Node3D
## The café table: draws a view of the game in 3D and turns clicks and drags
## into moves. It holds no rules beyond hints; the host decides everything.

signal move(action: Dictionary)
signal toast(key: String)
signal changed                     # selection or staging changed

const FELT := Vector2(7.0, 4.2)
const HAND_DEPTH := 5.9
const MAX_DISCARD_SHOWN := 14

# On a phone the cards on the felt are larger, with a big index.
var on_table := 1.42 if Look.phone else 1.12
var stock_at := Vector3(-0.6, 0, -0.5) if Look.phone else Vector3(-0.55, 0, -0.35)
var discard_at := Vector3(0.6, 0, -0.5) if Look.phone else Vector3(0.55, 0, -0.35)

var view := {}
var order: Array = []              # my hand, in the order I arranged it
var selected := {}
var staged: Array = []             # melds waiting for the opening
var cam: Camera3D
var _cards := {}                   # card id -> Card3D
var _backs: Array = []             # per seat: anonymous Card3D of opponents
var _root := Node3D.new()
var _stock: Card3D
var _glow: Array = []
var _hover := -1
var _press := -1
var _press_at := Vector2.ZERO
var _dragging := false
var _fresh := -1                   # last card drawn, shown raised for a moment
var _clock := 0.0


func _ready() -> void:
	_build_room()
	add_child(_root)
	_stock = Card3D.new()
	_root.add_child(_stock)
	_stock.set_process(false)
	for p in [stock_at, discard_at]:
		var g := MeshInstance3D.new()
		g.mesh = Card3D.mesh_shared()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1, 0.8, 0.3, 0)
		g.material_override = m
		g.scale = Vector3(1.16 * on_table, 0.5, 1.116 * on_table)
		g.position = p + Vector3(0, 0.004, 0)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(g)
		_glow.append(m)
	get_viewport().size_changed.connect(_resized)
	_resized()

func _resized() -> void:
	var s := get_viewport().get_visible_rect().size
	var base := deg_to_rad(38.0)
	cam.fov = rad_to_deg(2 * atan(tan(base / 2) * maxf(1.0, 1.74 / (s.x / s.y))))
	if not view.is_empty():
		layout()

func _mat(c: Color, rough := 0.5, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _part(mesh: Mesh, at: Vector3, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.position = at
	i.material_override = mat
	parent.add_child(i)
	return i

func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = 40
	return c

func _build_room() -> void:
	cam = Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 12.6, 6.9), Vector3(0, 0, 0.62))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.02, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.9, 0.78)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR   # keeps card colours true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var lamp := SpotLight3D.new()       # the lamp hanging over the table
	lamp.position = Vector3(0.8, 9.5, -1.6)
	lamp.light_color = Color(1.0, 0.87, 0.68)
	lamp.light_energy = 0.75
	lamp.spot_range = 20
	lamp.spot_angle = 50
	lamp.spot_attenuation = 0.6
	lamp.spot_angle_attenuation = 1.3
	add_child(lamp)
	lamp.look_at_from_position(lamp.position, Vector3(0, 0, 0.3), Vector3.FORWARD)
	var key := DirectionalLight3D.new()    # casts the shadows: far more precise on thin cards
	key.rotation_degrees = Vector3(-62, -28, 0)
	key.light_energy = 0.42
	key.light_color = Color(1.0, 0.94, 0.84)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 24
	key.shadow_bias = 0.03
	key.shadow_normal_bias = 0.8
	add_child(key)
	var front := DirectionalLight3D.new()  # lights only the hand held towards the camera
	front.light_cull_mask = 2
	front.light_energy = 0.1
	front.light_color = Color(1.0, 0.95, 0.88)
	add_child(front)
	front.global_transform.basis = cam.global_transform.basis

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(60, 60)
	var tiles := _surface("tiles", 0.5)
	tiles.uv1_scale = Vector3(23, 23, 1)
	tiles.albedo_color = Color(0.3, 0.26, 0.23)
	_part(floor_mesh, Vector3(0, -6, 0), tiles)
	var felt := PlaneMesh.new()
	felt.size = FELT * 2
	_part(felt, Vector3.ZERO, _surface("felt", 0.97))
	var rim := 0.55
	for s in [-1, 1]:
		_plank(Vector3(FELT.x * 2 + rim * 2, 0.4, rim), Vector3(0, -0.12, s * (FELT.y + rim / 2)), 0.0)
		_plank(Vector3(FELT.y * 2, 0.4, rim), Vector3(s * (FELT.x + rim / 2), -0.12, 0), PI / 2)
	_tea(Vector3(-6.15, 0, -3.35))
	_tea(Vector3(6.2, 0, -3.3))
	_jasmine(Vector3(5.45, 0.05, -3.6))

func _surface(n: String, rough: float) -> StandardMaterial3D:
	var m := _mat(Color.WHITE, rough)
	m.albedo_texture = load("res://assets/surfaces/%s.jpg" % n)
	m.metallic_specular = 0.2 if rough > 0.9 else 0.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _plank(size: Vector3, at: Vector3, yaw: float) -> void:
	var b := BoxMesh.new()
	b.size = size
	var m := _surface("wood", 0.38)
	m.uv1_scale = Vector3(3, 2, 1)     # a box unwraps its faces on a 3x2 sheet
	_part(b, at, m).rotation.y = yaw

func _tea(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	_part(_cyl(0.52, 0.4, 0.05), Vector3(0, 0.03, 0), _mat(Color(0.93, 0.92, 0.88), 0.2), n)
	_part(_cyl(0.43, 0.43, 0.012), Vector3(0, 0.058, 0), _mat(Color(0.12, 0.25, 0.5), 0.2), n)
	_part(_cyl(0.39, 0.39, 0.016), Vector3(0, 0.06, 0), _mat(Color(0.95, 0.94, 0.9), 0.2), n)
	_part(_cyl(0.26, 0.19, 0.52), Vector3(0, 0.33, 0), _mat(Color(0.42, 0.16, 0.03), 0.15), n)
	_part(_cyl(0.285, 0.2, 0.72), Vector3(0, 0.42, 0), _mat(Color(1, 1, 1, 0.16), 0.03), n)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.272
	ring.outer_radius = 0.294
	_part(ring, Vector3(0, 0.77, 0), _mat(Color(0.95, 0.75, 0.3), 0.2, 0.9), n)
	for i in 5:                          # pine nuts float on the tea
		var nut := SphereMesh.new()
		nut.radius = 0.028
		nut.height = 0.09
		var p := _part(nut, Vector3(cos(i * 2.1) * 0.13, 0.6, sin(i * 2.4) * 0.12), _mat(Color(0.96, 0.87, 0.66), 0.5), n)
		p.rotation = Vector3(PI / 2, i * 1.3, 0)
	for i in 3:
		var leaf := SphereMesh.new()
		leaf.radius = 0.07
		leaf.height = 0.02
		var l := _part(leaf, Vector3(cos(i * 2.0 + 1) * 0.1, 0.63 + i * 0.015, sin(i * 2.0 + 1) * 0.1), _mat(Color(0.08, 0.32, 0.09), 0.6), n)
		l.scale = Vector3(1.5, 1, 0.8)
		l.rotation.y = i * 1.9

func _jasmine(at: Vector3) -> void:      # a machmoum left on the table
	var n := Node3D.new()
	n.position = at
	n.rotation.y = 0.7
	add_child(n)
	var stem := _part(_cyl(0.035, 0.02, 0.7), Vector3(0, 0.0, 0.42), _mat(Color(0.45, 0.36, 0.2), 0.8), n)
	stem.rotation.x = PI / 2
	var thread := _part(_cyl(0.05, 0.045, 0.2), Vector3(0, 0.0, 0.2), _mat(Color(0.75, 0.08, 0.1), 0.6), n)
	thread.rotation.x = PI / 2
	var bud := SphereMesh.new()
	bud.radius = 0.045
	bud.height = 0.12
	var white := _mat(Color(0.98, 0.97, 0.9), 0.6)
	for i in 34:
		var a := i * 2.399
		var r := sqrt(i / 34.0) * 0.2
		var b := _part(bud, Vector3(cos(a) * r, 0.09 + 0.09 * (1 - r / 0.2), sin(a) * r * 0.9), white, n)
		b.rotation = Vector3(sin(a) * r * 4, 0, -cos(a) * r * 4)

# ---------------------------------------------------------------- geometry

func place_of(seat: int) -> String:
	var n: int = view.names.size()
	var rel: int = (seat - view.you + n) % n
	if rel == 0:
		return "me"
	return [["top"], ["left", "right"], ["left", "top", "right"]][n - 2][rel - 1]

func _seat_dir(place: String) -> Vector3:
	return {"me": Vector3(0, 0, 1), "top": Vector3(0, 0, -1), "left": Vector3(-1, 0, 0), "right": Vector3(1, 0, 0)}[place]

func seat_point(place: String) -> Vector3:
	return {"me": Vector3(0, 0.6, 4.4), "top": Vector3(0, 0.36, -4.3), "left": Vector3(-6.75, 0.36, 0.1), "right": Vector3(6.75, 0.36, 0.1)}[place]

func _held(seat: int, i: int, count: int) -> Transform3D:
	var pl := place_of(seat)
	var d := _seat_dir(pl)
	var l := 0.75
	var y := d * cos(l) + Vector3.DOWN * sin(l)
	var z := Vector3.DOWN * cos(l) - d * sin(l)
	var b := Basis(y.cross(z), y, z)
	var u := i - (count - 1) / 2.0
	var p := seat_point(pl) + b.x * u * 0.15 - b.z * (-absf(u) * absf(u) * 0.004) - y * i * 0.004
	return Transform3D(b * Basis(Vector3.UP, -u * 0.035), p)

func _hand_basis() -> Basis:
	var cb := cam.global_transform.basis
	return Basis(cb.x, cb.z, -cb.y)

func _in_hand(i: int, count: int, raise: float) -> Transform3D:
	var vs := get_viewport().get_visible_rect().size
	var c := cam.project_position(Vector2(vs.x / 2, vs.y * 0.865), HAND_DEPTH)
	var b := _hand_basis()
	var u := i - (count - 1) / 2.0
	var step := minf(0.4, 5.3 / maxf(count, 1))
	var p := c + b.x * u * step - b.z * (raise - u * u * 0.0026) + b.y * i * 0.011
	return Transform3D(b * Basis(Vector3.UP, -u * 0.011), p)

func _flat(p: Vector3, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(on_table, 1, on_table)), p)

## Lays melds in rows inside a player's part of the table.
func _meld_spots(place: String, sizes: Array) -> Array:
	var zone: Rect2 = {"me": Rect2(-4.6, 0.72, 9.2, 2.05), "top": Rect2(-3.9, -3.55, 7.8, 2.05),
		"left": Rect2(-6.1, -1.45, 4.7, 2.1), "right": Rect2(1.4, -1.45, 4.7, 2.1)}[place]
	var step := 0.28
	var gap := 1.02                  # between rows
	if Look.phone:                   # rows may overlap: the index at the top stays visible
		step = 0.36
		gap = 0.72
		zone = {"me": Rect2(-5.2, 0.3, 10.4, 2.05), "top": Rect2(-4.9, -3.55, 6.85, 2.05),
			"left": Rect2(-6.1, -1.69, 4.8, 2.05), "right": Rect2(1.35, -1.69, 4.8, 2.05)}[place]
	var cw := Card3D.W * on_table
	var rows := []
	for attempt in 8:
		rows = [[]]
		var x := 0.0
		for i in sizes.size():
			var w: float = cw + (sizes[i] - 1) * step
			if x > 0 and x + w > zone.size.x:
				rows.append([])
				x = 0.0
			rows[-1].append([i, w])
			x += w + 0.16
		if rows.size() * gap <= zone.size.y + 0.1 - (0.5 if Look.phone else 0.0):
			break
		step *= 0.88
	var rh := minf(1.27 if Look.phone and rows.size() == 1 else gap, zone.size.y / rows.size())
	var out := []
	out.resize(sizes.size())
	var top := zone.position.y + Card3D.H * on_table / 2
	if Look.phone:
		if place in ["left", "right"]:   # rows grow away from my own melds
			top += (2 - rows.size()) * rh if rows.size() > 1 else 0.72
	elif place in ["left", "right"]:
		top = -0.4 - (rows.size() - 1) * rh / 2
	for r in rows.size():
		var total := -0.16
		for e in rows[r]:
			total += e[1] + 0.16
		var x := zone.get_center().x - total / 2
		if Look.phone and place == "top":   # centred, but clear of the name tag
			x = minf(-total / 2, zone.end.x - total)
		for e in rows[r]:
			var line := []
			for k in sizes[e[0]]:
				var p := Vector3(x + cw / 2 + k * step, 0.008 + k * 0.009 + r * (0.05 if Look.phone else 0.004), top + r * rh)
				line.append(_flat(p, sin(e[0] * 7.3 + k * 2.1) * 0.012))
			out[e[0]] = line
			x += e[1] + 0.16
	return out

# ---------------------------------------------------------------- views

func reset() -> void:
	for c in _cards.values():
		c.queue_free()
	_cards = {}
	for seat in _backs:
		for c in seat:
			c.queue_free()
	_backs = []
	order = []
	selected = {}
	staged = []
	view = {}

func my_turn() -> bool:
	return not view.is_empty() and view.turn == view.you and view.phase in ["draw", "play"]

func set_view(v: Dictionary, events: Array) -> void:
	var old := view
	var dealt := old.is_empty()
	for e in events:
		if e.type == "deal":
			dealt = true
	if dealt:
		reset()
	view = v
	for i in v.names.size():
		if _backs.size() <= i:
			_backs.append([])
	order = order.filter(func(c): return v.hand.has(c))
	_fresh = -1
	for c in v.hand:
		if not order.has(c):
			order.append(c)
			if not dealt:
				_fresh = c
	if dealt:
		_sort("suit")
	for c in selected.keys():
		if not v.hand.has(c):
			selected.erase(c)
	staged = staged.filter(func(g): return g.all(func(c): return v.hand.has(c))) if my_turn() and not v.opened[v.you] else []
	if _press >= 0 and not v.hand.has(_press):
		_press = -1
		_dragging = false
	var actor := {}
	for e in events:
		if e.has("card"):
			actor[e.card] = e.seat
	layout(actor, dealt)
	changed.emit()

func staged_ids() -> Array:
	var out := []
	for g in staged:
		out.append_array(g)
	return out

func loose() -> Array:
	var st := staged_ids()
	return order.filter(func(c): return not st.has(c))

func layout(actor := {}, dealt := false) -> void:
	if view.is_empty():
		return
	var goal := {}
	var hand := loose()
	for i in hand.size():
		var up := 0.2 if selected.has(hand[i]) else (0.06 if hand[i] == _hover else 0.0)
		goal[hand[i]] = _in_hand(i, hand.size(), up)
	var shown: Array = view.discard.slice(maxi(0, view.discard.size() - MAX_DISCARD_SHOWN))
	for i in shown.size():
		var c: int = shown[i]
		var j := Vector3(sin(c * 3.7) * 0.07, 0.006 + i * 0.009, cos(c * 5.1) * 0.06)
		goal[c] = _flat(discard_at + j, sin(c * 2.3) * 0.3)
	var owners := {}
	var fits := _fitting()
	for seat in view.names.size():
		var idx := range(view.melds.size()).filter(func(i): return view.melds[i].owner == seat)
		var sizes: Array = idx.map(func(i): return view.melds[i].cards.size())
		var groups: Array = idx.map(func(i): return view.melds[i].cards)
		if seat == view.you:
			for g in staged:
				sizes.append(g.size())
				groups.append(g)
		if sizes.is_empty():
			continue
		var spots := _meld_spots(place_of(seat), sizes)
		for k in groups.size():
			var tint := Color.WHITE
			if k >= idx.size():
				tint = Color(1.0, 0.93, 0.72)
			elif fits.has(idx[k]):
				tint = Color(0.72, 1.0, 0.76)
			for q in groups[k].size():
				goal[groups[k][q]] = spots[k][q]
				owners[groups[k][q]] = seat
				if _cards.has(groups[k][q]):
					_cards[groups[k][q]].tint = tint
	# cards that left the visible table
	for c in _cards.keys():
		if goal.has(c):
			continue
		var node: Card3D = _cards[c]
		_cards.erase(c)
		if actor.has(c) and actor[c] != view.you:
			node.fly(_held(actor[c], 6, 13), 0.4, 0.8)
			node.free_on_arrival = true
		else:
			node.queue_free()
	var deck := stock_at + Vector3(0, 0.25, 0)
	var flip := Basis(Vector3.BACK, PI)
	for c in goal:
		var mine: bool = hand.has(c)
		var node: Card3D = _cards.get(c)
		var wait := 0.0
		if node == null:
			node = Card3D.new(c)
			_root.add_child(node)
			_cards[c] = node
			if mine:
				node.snap(Transform3D(flip, deck))
				wait = 0.35 + hand.find(c) * 0.09 if dealt else 0.0
			elif owners.has(c) and owners[c] != view.you or actor.has(c) and actor[c] != view.you:
				var from: int = actor[c] if actor.has(c) else owners[c]
				node.snap(_held(from, 6, 13))
			else:
				node.snap(goal[c])
			node.sound = "" if mine else "place"
		elif not mine and node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			node.sound = "place"
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mine else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		node.layers = 3 if mine else 1
		node.big = Look.phone and not mine
		if mine:
			node.tint = Color(1.0, 0.94, 0.74) if c == view.taken or c == _fresh else Color.WHITE
		elif not owners.has(c):
			node.tint = Color.WHITE
		if _dragging and c == _press:
			continue
		var far := node.position.distance_to(goal[c].origin)
		node.fly(goal[c], 0.16 if far < 0.5 else 0.42, 0.0 if far < 1.2 else 0.7, wait)
	# opponents' hands
	for seat in view.names.size():
		if seat == view.you:
			continue
		var want: int = view.counts[seat] if view.active[seat] else 0
		var list: Array = _backs[seat]
		while list.size() > want:
			list.pop_back().queue_free()
		while list.size() < want:
			var b := Card3D.new()
			_root.add_child(b)
			b.snap(Transform3D(flip, deck))
			list.append(b)
			b.fly(_held(seat, list.size() - 1, want), 0.45, 0.6, 0.35 + list.size() * 0.09 + 0.03 * seat if dealt else 0.0)
		for i in list.size():
			if not dealt:
				list[i].fly(_held(seat, i, want), 0.45)
	_stock.visible = view.stock > 0
	var thick: float = view.stock * 0.6
	_stock.transform = Transform3D(flip.scaled(Vector3(on_table, maxf(thick, 1), on_table)), stock_at + Vector3(0, thick * Card3D.T / 2, 0))

## Melds that accept the single selected or dragged card.
func _fitting() -> Dictionary:
	var out := {}
	if not my_turn() or view.phase != "play" or not view.opened[view.you]:
		return out
	var c: int = _press if _dragging else (selected.keys()[0] if selected.size() == 1 else -1)
	if c < 0:
		return out
	for i in view.melds.size():
		if not Rules.extended(view.melds[i], c).is_empty() or not Rules.swapped(view.melds[i], c).is_empty():
			out[i] = true
	return out

func _process(d: float) -> void:
	_clock += d
	var a := 0.35 + 0.3 * sin(_clock * 4.0) if my_turn() and view.phase == "draw" else 0.0
	_glow[0].albedo_color.a = a
	_glow[1].albedo_color.a = a if not view.is_empty() and view.can_take else 0.0
	if _dragging and _cards.has(_press):
		var b := _hand_basis()
		var p := cam.project_position(get_viewport().get_mouse_position(), HAND_DEPTH - 0.35)
		_cards[_press].snap(Transform3D(b, p))

# ---------------------------------------------------------------- picking

func _hit(node: Node3D, at: Vector2) -> bool:
	var pts := PackedVector2Array()
	for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
		pts.append(cam.unproject_position(node.transform * Vector3(k[0] * Card3D.W / 2, 0, k[1] * Card3D.H / 2)))
	return Geometry2D.is_point_in_polygon(at, pts)

func _hand_at(at: Vector2) -> int:
	var h := loose()
	for i in range(h.size() - 1, -1, -1):
		if _cards.has(h[i]) and _hit(_cards[h[i]], at):
			return h[i]
	return -1

## {kind: meld|staged|stock|discard|none, ...}
func _table_at(at: Vector2) -> Dictionary:
	var found := {}
	var height := -1.0
	for i in view.melds.size():
		for c in view.melds[i].cards:
			if _cards.has(c) and _cards[c].position.y > height and _hit(_cards[c], at):
				height = _cards[c].position.y       # rows can overlap: the top card wins
				var mid: Vector2 = cam.unproject_position((_cards[view.melds[i].cards[0]].position + _cards[view.melds[i].cards[-1]].position) / 2)
				found = {"kind": "meld", "i": i, "side": -1 if at.x < mid.x else 1}
	if not found.is_empty():
		return found
	for i in staged.size():
		for c in staged[i]:
			if _hit(_cards[c], at):
				return {"kind": "staged", "i": i}
	var ds := cam.unproject_position(discard_at)
	var st := cam.unproject_position(stock_at)
	var r := absf(st.x - ds.x) * 0.5
	if absf(at.x - ds.x) < r and absf(at.y - ds.y) < r * 1.35:
		return {"kind": "discard"}
	if absf(at.x - st.x) < r and absf(at.y - st.y) < r * 1.35:
		return {"kind": "stock"}
	return {"kind": "none"}

func _over_hand(at: Vector2) -> bool:
	return at.y > get_viewport().get_visible_rect().size.y * 0.77

func _unhandled_input(e: InputEvent) -> void:
	if view.is_empty():
		return
	if e is InputEventMouseMotion:
		if _press >= 0 and not _dragging and e.position.distance_to(_press_at) > 9:
			_dragging = true
			_hover = -1
			Sfx.play("slide", -12)
			layout()
		elif _press < 0:
			var h := _hand_at(e.position)
			if h != _hover:
				_hover = h
				layout()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press = _hand_at(e.position)
			_press_at = e.position
			if _press < 0:
				_click_table(e.position)
		elif _press >= 0:
			var c := _press
			var was := _dragging
			_press = -1
			_dragging = false
			if was:
				_drop(c, e.position)
			else:
				if selected.has(c):
					selected.erase(c)
				else:
					selected[c] = true
			layout()
			changed.emit()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		selected = {}
		layout()
		changed.emit()

func _click_table(at: Vector2) -> void:
	var t := _table_at(at)
	match t.kind:
		"stock":
			move.emit({"do": "draw"})
		"discard":
			if view.phase == "play" and my_turn() and not selected.is_empty():
				throw_selected()
			else:
				move.emit({"do": "take"})
		"staged":
			staged.remove_at(t.i)
			layout()
			changed.emit()
		"meld":
			if selected.is_empty():
				return
			var m: Dictionary = view.melds[t.i]
			if selected.size() == 1:
				_to_meld(t.i, selected.keys()[0], t.side)
				return
			var todo := order.filter(func(c): return selected.has(c))
			var progress := true
			while progress and not todo.is_empty():   # find an order in which the cards fit
				progress = false
				for c in todo:
					var n := Rules.extended(m, c)
					if not n.is_empty():
						m = n
						todo.erase(c)
						move.emit({"do": "add", "meld": t.i, "card": c, "side": 0})
						progress = true
						break
			if not todo.is_empty():
				toast.emit("err_no_fit")

func _to_meld(i: int, c: int, side: int) -> void:
	if not Rules.swapped(view.melds[i], c).is_empty():
		move.emit({"do": "swap", "meld": i, "card": c})
	else:
		move.emit({"do": "add", "meld": i, "card": c, "side": side})

func _drop(c: int, at: Vector2) -> void:
	if _over_hand(at):
		var rest := loose()
		rest.erase(c)
		var k := 0
		while k < rest.size() and cam.unproject_position(_cards[rest[k]].position).x < at.x:
			k += 1
		order.erase(c)
		if k >= rest.size():
			order.append(c)
		else:
			order.insert(order.find(rest[k]), c)
		return
	var t := _table_at(at)
	match t.kind:
		"meld":
			_to_meld(t.i, c, t.side)
		"discard":
			throw_card(c)
		_:
			if selected.size() >= 3 and selected.has(c):
				stage()
			elif my_turn():
				toast.emit("err_select")

# ---------------------------------------------------------------- commands

func stage() -> void:
	if not my_turn():
		toast.emit("err_turn")
	elif view.phase != "play":
		toast.emit("err_draw_first")
	elif selected.size() < 3:
		toast.emit("err_select")
	else:
		var ids := order.filter(func(c): return selected.has(c))
		var m := Rules.build(ids)
		if m.is_empty():
			toast.emit("err_meld")
		elif view.opened[view.you]:
			move.emit({"do": "lay", "cards": ids})
		elif view.get("wait", 0) > 0:
			toast.emit("err_wait")
		else:
			staged.append(m.cards)
			selected = {}
			layout()
			changed.emit()

func unstage() -> void:
	staged = []
	layout()
	changed.emit()

func staged_info() -> Dictionary:
	var pts := 0
	var pure := false
	for g in staged:
		var m := Rules.build(g)
		pts += Rules.meld_value(m)
		pure = pure or Rules.is_pure_run(m)
	return {"points": pts, "pure": pure, "ready": pure and pts >= view.threshold and view.get("wait", 0) == 0}

func open_staged() -> void:
	move.emit({"do": "open", "melds": staged})

func throw_selected() -> void:
	if selected.size() != 1:
		toast.emit("err_one")
	else:
		throw_card(selected.keys()[0])

func throw_card(c: int) -> void:
	# A finished opening that was only staged is validated on the way out.
	if my_turn() and view.phase == "play" and not staged.is_empty() and staged_info().ready:
		open_staged()
	move.emit({"do": "discard", "card": c})

func sort_hand(mode: String) -> void:
	_sort(mode)
	layout()

func _sort(mode: String) -> void:
	var by_suit := func(a, b): return _key(a, true) < _key(b, true)
	var by_rank := func(a, b): return _key(a, false) < _key(b, false)
	if mode != "combo":
		order.sort_custom(by_suit if mode == "suit" else by_rank)
		return
	var out := []
	for g in Bot.solve(order).melds:
		out.append_array(Rules.build(g).cards)
	var rest := order.filter(func(c): return not out.has(c))
	rest.sort_custom(by_suit)
	order = out + rest

static func _key(c: int, suits_first: bool) -> int:
	if Rules.is_joker(c):
		return 10000 + c
	# black and red alternate so neighbouring suits are easy to tell apart
	var s: int = [0, 1, 3, 2][Rules.suit(c)]
	return (s * 20 + Rules.rank(c) if suits_first else Rules.rank(c) * 5 + s) * 2 + c / 52
