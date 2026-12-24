class_name Card3D
extends MeshInstance3D
## One physical card: rounded corners, real thickness, face and back.

const W := 0.63
const H := 0.88
const T := 0.008
static var _mesh: ArrayMesh
static var _faces := {}
static var _back: StandardMaterial3D
static var _edge: StandardMaterial3D

var id := -1
var big := false:                  # large-index face, for table cards on a phone
	set(v):
		if v != big:
			big = v
			_retint()
var tint := Color.WHITE:
	set(v):
		if v != tint:
			tint = v
			_retint()
var _from: Transform3D
var _to: Transform3D
var _t := 1.0
var _dur := 0.3
var _arc := 0.0
var _wait := 0.0
var free_on_arrival := false
var sound := ""

static func mesh_shared() -> ArrayMesh:
	if _mesh:
		return _mesh
	var ring := PackedVector2Array()
	var r := 0.042
	for q in 4:
		var c := Vector2((W / 2 - r) * (1 if q in [0, 3] else -1), (H / 2 - r) * (1 if q in [0, 1] else -1))
		for i in 7:
			var a := (q + i / 6.0) * PI / 2
			ring.append(c + Vector2(cos(a), sin(a)) * r)
	_mesh = ArrayMesh.new()
	for side in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var y := T / 2 if side == 0 else -T / 2
		for i in ring.size():
			var tri := [Vector2.ZERO, ring[i], ring[(i + 1) % ring.size()]]
			if side == 1:
				tri.reverse()
			for p in tri:
				st.set_normal(Vector3(0, 1 if side == 0 else -1, 0))
				st.set_uv(Vector2((p.x if side == 0 else -p.x) / W + 0.5, p.y / H + 0.5))
				st.add_vertex(Vector3(p.x, y, p.y))
		st.commit(_mesh)
	var se := SurfaceTool.new()
	se.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		for v in [[a, 1], [a, -1], [b, 1], [b, 1], [a, -1], [b, -1]]:
			var p: Vector2 = v[0]
			se.set_normal(Vector3(p.x, 0, p.y).normalized())
			se.set_uv(Vector2(0, v[1] * 0.5 + 0.5))
			se.add_vertex(Vector3(p.x, v[1] * T / 2, p.y))
	se.commit(_mesh)
	return _mesh

static func _paper(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.55
	m.metallic_specular = 0.12
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func face(c: int, large := false) -> StandardMaterial3D:
	var n := ("big/" if large else "") + Rules.texture_name(c)
	if not _faces.has(n):
		_faces[n] = _paper(load("res://assets/cards/%s.png" % n))
	return _faces[n]

static func back() -> StandardMaterial3D:
	if not _back:
		_back = _paper(load("res://assets/cards/back.png"))
	return _back

static func edge() -> StandardMaterial3D:
	if not _edge:
		_edge = _paper(null)
		_edge.albedo_color = Color(0.86, 0.84, 0.78)
	return _edge

func _init(card := -1) -> void:
	id = card
	mesh = mesh_shared()
	set_surface_override_material(0, face(card) if card >= 0 else back())
	set_surface_override_material(1, back())
	set_surface_override_material(2, edge())

func _retint() -> void:
	if id < 0:
		return
	if tint == Color.WHITE:
		set_surface_override_material(0, face(id, big))
	else:
		var m: StandardMaterial3D = face(id, big).duplicate()
		m.albedo_color = tint
		set_surface_override_material(0, m)

func fly(to: Transform3D, dur := 0.35, arc := 0.0, wait := 0.0) -> void:
	if _t < 1.0 and _to.is_equal_approx(to):
		return
	if _t >= 1.0 and transform.is_equal_approx(to):
		_to = to
		return
	_from = transform
	_to = to
	_dur = dur
	_arc = arc
	_wait = wait
	_t = 0.0

func snap(to: Transform3D) -> void:
	_t = 1.0
	_to = to
	transform = to

func _process(d: float) -> void:
	if _t >= 1.0:
		return
	if _wait > 0:
		_wait -= d
		return
	if _t == 0.0 and _arc > 0:
		Sfx.play("slide", -6)
	_t = minf(1.0, _t + d / _dur)
	var k := 1.0 - pow(1.0 - _t, 3.0)
	var x := _from.interpolate_with(_to, k)
	x.origin.y += sin(k * PI) * _arc
	transform = x
	if _t >= 1.0:
		if sound != "":
			Sfx.play(sound, -4)
			sound = ""
		if free_on_arrival:
			queue_free()
