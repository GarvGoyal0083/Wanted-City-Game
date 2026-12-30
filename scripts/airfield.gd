extends Node3D




const Layout := preload("res://scripts/city_layout.gd")
const AircraftScript := preload("res://scripts/aircraft.gd")

const RUNWAY := Rect2(-760, -100, 440, 30)
const APRON := Rect2(-370, -50, 95, 90)
const TAXI := Rect2(-350, -72, 15, 24)
const ROAD := Rect2(-300, -38, 44, 16)
const PLANE_SPOT := Vector3(-322, 0.05, -18)
const HELI_SPOT := Vector3(-291, 0.16, 18)

var game: Node
var mats: RefCounted
var plane: CharacterBody3D
var heli: CharacterBody3D


func build(g: Node) -> void:
	game = g
	mats = g.mats
	name = "Airfield"
	_ground_collision()
	_surface(ROAD, 0.03, mats.asphalt_hq)
	var concrete: StandardMaterial3D = mats.curb_hq.duplicate()
	concrete.albedo_color = Color(0.66, 0.66, 0.65)
	_surface(APRON, 0.02, concrete)
	_surface(TAXI, 0.025, mats.asphalt_hq)
	_surface(RUNWAY, 0.03, mats.asphalt_hq)
	_markings()
	_lights()
	_hangar(Vector3(-335, 0, 22))
	_tower(Vector3(-300, 0, -62))
	_helipad(Vector3(HELI_SPOT.x, 0, HELI_SPOT.z))
	_windsock(Vector3(-395, 0, -112))
	_fence()
	var sign := Label3D.new()
	sign.text = "VERANO AIRFIELD"
	sign.font_size = 120
	sign.pixel_size = 0.014
	sign.modulate = Color(0.95, 0.95, 0.92)
	sign.outline_size = 0
	sign.position = Vector3(-335, 8.3, 9.5)
	sign.rotation.y = PI
	sign.visibility_range_end = 250.0
	add_child(sign)
	var gate := Label3D.new()
	gate.text = "AIRFIELD  >"
	gate.font_size = 64
	gate.pixel_size = 0.02
	gate.modulate = Color(1, 1, 1)
	gate.outline_modulate = Color(0.05, 0.25, 0.1)
	gate.outline_size = 18
	gate.position = Vector3(-226, 4.2, -41)
	gate.rotation.y = PI / 2.0
	gate.visibility_range_end = 150.0
	add_child(gate)
	_spawn_aircraft()


func _spawn_aircraft() -> void:
	plane = AircraftScript.new()
	plane.game = game
	game.add_child(plane)
	plane.setup(AircraftScript.Kind.PLANE, PLANE_SPOT, PI / 2.0)
	heli = AircraftScript.new()
	heli.game = game
	game.add_child(heli)
	heli.setup(AircraftScript.Kind.HELI, HELI_SPOT, PI / 2.0)
	game.aircraft = [plane, heli]


func _ground_collision() -> void:
	var af: Rect2 = Layout.AIRFIELD
	var body := StaticBody3D.new()
	add_child(body)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(af.size.x + 4.0, 2.0, af.size.y)
	cs.shape = b
	cs.position = Vector3(af.get_center().x + 2.0, -1.0, af.get_center().y)
	body.add_child(cs)



func _surface(r: Rect2, y: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y),
		Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)]
	for i in [0, 1, 2, 0, 2, 3]:
		var p: Vector3 = c[i]
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p.x, p.z) / 4.0)
		st.set_tangent(Plane(1, 0, 0, 1))
		st.add_vertex(p)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 1500.0
	add_child(mi)


func _multi(mesh: Mesh, mat: Material, xfs: Array, range_end := 600.0) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = mesh
	m.instance_count = xfs.size()
	for i in xfs.size():
		m.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = m
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = range_end
	add_child(mmi)


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _plain(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _markings() -> void:
	var y := 0.045
	var cz := RUNWAY.get_center().y
	var dashes := []
	var x := RUNWAY.position.x + 60.0
	while x < RUNWAY.end.x - 60.0:
		dashes.append(Transform3D(Basis(), Vector3(x, y, cz)))
		x += 24.0
	_multi(_box(Vector3(12.0, 0.02, 0.9)), mats.marking_white_worn, dashes)

	var keys := []
	for end_x in [RUNWAY.position.x + 8.0, RUNWAY.end.x - 8.0]:
		for k in 8:
			var z := RUNWAY.position.y + 3.0 + k * 3.4 + (0.0 if k < 4 else 3.4 * 0.0)
			keys.append(Transform3D(Basis(), Vector3(end_x, y, z + 0.3)))
	_multi(_box(Vector3(14.0, 0.02, 1.8)), mats.marking_white_worn, keys)
	var bars := []
	for end_x in [RUNWAY.position.x + 90.0, RUNWAY.end.x - 90.0]:
		for sz in [-1.0, 1.0]:
			bars.append(Transform3D(Basis(), Vector3(end_x, y, cz + sz * 6.0)))
	_multi(_box(Vector3(22.0, 0.02, 3.0)), mats.marking_white_worn, bars)

	var sides := []
	for sz in [-1.0, 1.0]:
		sides.append(Transform3D(Basis(), Vector3(RUNWAY.get_center().x, y, cz + sz * 14.0)))
	_multi(_box(Vector3(RUNWAY.size.x - 4.0, 0.02, 0.5)), mats.marking_white_worn, sides)

	for spec in [["27", RUNWAY.end.x - 32.0, PI / 2.0], ["09", RUNWAY.position.x + 32.0, -PI / 2.0]]:
		var l := Label3D.new()
		l.text = spec[0]
		l.font_size = 256
		l.pixel_size = 0.05
		l.modulate = Color(0.92, 0.92, 0.88)
		l.outline_size = 0
		l.double_sided = false
		l.position = Vector3(spec[1], y + 0.01, cz)
		l.rotation = Vector3(-PI / 2.0, spec[2], 0)
		l.visibility_range_end = 400.0
		add_child(l)

	var tx := TAXI.get_center().x
	_multi(_box(Vector3(0.3, 0.02, TAXI.size.y + 30.0)), mats.marking_yellow_worn,
		[Transform3D(Basis(), Vector3(tx, y, -45.0))])
	_multi(_box(Vector3(TAXI.size.x - 1.0, 0.02, 0.6)), mats.marking_yellow_worn,
		[Transform3D(Basis(), Vector3(tx, y, -66.0)), Transform3D(Basis(), Vector3(tx, y, -67.2))])

	var box := []
	for sz in [-1.0, 1.0]:
		box.append(Transform3D(Basis(), Vector3(PLANE_SPOT.x, y, PLANE_SPOT.z + sz * 7.0)))
	_multi(_box(Vector3(12.0, 0.02, 0.3)), mats.marking_yellow_worn, box)


func _lights() -> void:
	var white := []
	var ends := []
	var x := RUNWAY.position.x
	while x <= RUNWAY.end.x + 0.1:
		for sz in [-1.0, 1.0]:
			white.append(Transform3D(Basis(), Vector3(x, 0.25, RUNWAY.get_center().y + sz * 16.0)))
		x += 30.0
	for k in 9:
		var z := RUNWAY.position.y + 1.0 + k * 3.5
		ends.append(Transform3D(Basis(), Vector3(RUNWAY.position.x - 2.0, 0.25, z)))
		ends.append(Transform3D(Basis(), Vector3(RUNWAY.end.x + 2.0, 0.25, z)))
	var post := _box(Vector3(0.25, 0.5, 0.25))
	_multi(post, mats.lamp_bulb, white, 1400.0)
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.3, 1.0, 0.4)
	green.emission_enabled = true
	green.emission = Color(0.2, 1.0, 0.35)
	mats.night_materials.append(green)
	_multi(post, green, ends, 1400.0)
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.3, 0.45, 1.0)
	blue.emission_enabled = true
	blue.emission = Color(0.25, 0.4, 1.0)
	mats.night_materials.append(blue)
	var tl := []
	for z in range(-48, -70, -6):
		for sx in [-1.0, 1.0]:
			tl.append(Transform3D(Basis(), Vector3(TAXI.get_center().x + sx * 8.0, 0.25, z)))
	_multi(post, blue, tl, 600.0)


func _static_box(size: Vector3, pos: Vector3, mat: Material, collide := true) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _box(size)
	mi.material_override = mat
	mi.position = pos
	mi.visibility_range_end = 1200.0
	add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		body.position = pos
		add_child(body)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = size
		cs.shape = b
		body.add_child(cs)



func _hangar(c: Vector3) -> void:
	var W := 34.0
	var D := 24.0
	var H := 7.0
	var wall := _plain(Color(0.72, 0.74, 0.76), 0.5, 0.6)
	var trim := _plain(Color(0.12, 0.18, 0.35), 0.5, 0.3)
	_static_box(Vector3(W, H, 0.4), c + Vector3(0, H / 2.0, D / 2.0), wall)
	for sx in [-1.0, 1.0]:
		_static_box(Vector3(0.4, H, D), c + Vector3(sx * W / 2.0, H / 2.0, 0), wall)
		_static_box(Vector3(1.2, H, 0.8), c + Vector3(sx * (W / 2.0 - 0.6), H / 2.0, -D / 2.0), trim)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var R := W / 2.0 + 0.4
	var rise := 4.8
	var n := 20
	for k in n:
		var a0 := PI * k / n
		var a1 := PI * (k + 1) / n
		var p0 := Vector3(cos(a0) * R, H + sin(a0) * rise, 0)
		var p1 := Vector3(cos(a1) * R, H + sin(a1) * rise, 0)
		var n0 := Vector3(cos(a0) / R, sin(a0) / rise, 0).normalized()
		var n1 := Vector3(cos(a1) / R, sin(a1) / rise, 0).normalized()
		var zf := -D / 2.0 - 0.5
		var zb := D / 2.0 + 0.5
		var q := [p0 + Vector3(0, 0, zf), p1 + Vector3(0, 0, zf), p1 + Vector3(0, 0, zb), p0 + Vector3(0, 0, zb)]
		var nn := [n0, n1, n1, n0]
		for t in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nn[t])
			st.add_vertex(q[t])

		for v in [Vector3(0, H, zb - 0.6), p1 + Vector3(0, 0, zb - 0.6), p0 + Vector3(0, 0, zb - 0.6)]:
			st.set_normal(Vector3.BACK)
			st.add_vertex(v)
	var roof_m: StandardMaterial3D = wall.duplicate()
	roof_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rm := MeshInstance3D.new()
	rm.mesh = st.commit()
	rm.material_override = roof_m
	rm.position = c
	rm.visibility_range_end = 1200.0
	add_child(rm)

	_static_box(Vector3(W, 2.6, 0.5), c + Vector3(0, H + 1.3, -D / 2.0 - 0.05), trim, false)
	_static_box(Vector3(W - 1.0, 0.03, D - 1.0), c + Vector3(0, 0.04, 0), _plain(Color(0.3, 0.3, 0.3)), false)


func _tower(c: Vector3) -> void:
	var concrete: Material = mats.curb_hq
	_static_box(Vector3(5, 13, 5), c + Vector3(0, 6.5, 0), concrete)
	_static_box(Vector3(9, 0.5, 9), c + Vector3(0, 13.25, 0), concrete)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.1, 0.16, 0.2)
	glass.metallic = 0.8
	glass.roughness = 0.05
	_static_box(Vector3(8, 3.2, 8), c + Vector3(0, 15.1, 0), glass)
	_static_box(Vector3(9.4, 0.5, 9.4), c + Vector3(0, 16.95, 0), _plain(Color(0.15, 0.15, 0.16)))
	_static_box(Vector3(0.15, 3.0, 0.15), c + Vector3(2.5, 18.7, 2.5), _plain(Color(0.6, 0.6, 0.6), 0.4, 0.8), false)
	var beacon := StandardMaterial3D.new()
	beacon.albedo_color = Color(1, 0.2, 0.15)
	beacon.emission_enabled = true
	beacon.emission = Color(1, 0.15, 0.1)
	mats.night_materials.append(beacon)
	_static_box(Vector3(0.35, 0.35, 0.35), c + Vector3(2.5, 20.3, 2.5), beacon, false)

	_static_box(Vector3(12, 4, 8), c + Vector3(5, 2, 4), _plain(Color(0.85, 0.82, 0.75)))


func _helipad(c: Vector3) -> void:
	var pad := CylinderMesh.new()
	pad.top_radius = 9.0
	pad.bottom_radius = 9.2
	pad.height = 0.16
	pad.radial_segments = 32
	var mi := MeshInstance3D.new()
	mi.mesh = pad
	mi.material_override = _plain(Color(0.3, 0.31, 0.32), 0.85)
	mi.position = c + Vector3(0, 0.08, 0)
	add_child(mi)
	var ring := TorusMesh.new()
	ring.inner_radius = 7.4
	ring.outer_radius = 8.0
	ring.rings = 32
	ring.ring_segments = 4
	var rmi := MeshInstance3D.new()
	rmi.mesh = ring
	rmi.material_override = mats.marking_yellow_worn
	rmi.scale = Vector3(1, 0.05, 1)
	rmi.position = c + Vector3(0, 0.16, 0)
	add_child(rmi)
	var white: Material = mats.marking_white_worn
	for sx in [-1.0, 1.0]:
		_static_box(Vector3(0.9, 0.02, 6.0), c + Vector3(sx * 2.0, 0.17, 0), white, false)
	_static_box(Vector3(3.2, 0.02, 0.9), c + Vector3(0, 0.17, 0), white, false)
	var body := StaticBody3D.new()
	body.position = c + Vector3(0, 0.08, 0)
	add_child(body)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 9.0
	cyl.height = 0.16
	cs.shape = cyl
	body.add_child(cs)


func _windsock(c: Vector3) -> void:
	_static_box(Vector3(0.15, 6.0, 0.15), c + Vector3(0, 3.0, 0), _plain(Color(0.8, 0.8, 0.8), 0.4, 0.8), false)
	var sock := CylinderMesh.new()
	sock.top_radius = 0.45
	sock.bottom_radius = 0.2
	sock.height = 3.0
	sock.radial_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = sock
	mi.material_override = _plain(Color(1.0, 0.45, 0.1), 0.7)
	mi.position = c + Vector3(-1.4, 5.6, 0.6)
	mi.rotation = Vector3(0.35, 0, PI / 2.0 - 0.2)
	add_child(mi)



func _fence() -> void:
	var af: Rect2 = Layout.AIRFIELD
	var posts := []
	var rails := []
	var sides := [[Vector2(af.position.x, af.position.y), Vector2(-250, af.position.y)],
		[Vector2(af.position.x, af.end.y), Vector2(-250, af.end.y)],
		[Vector2(af.position.x, af.position.y), Vector2(af.position.x, af.end.y)]]
	for s in sides:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var L := a.distance_to(b)
		var n := int(L / 5.0)
		var d := (b - a) / L
		var yaw := atan2(d.x, d.y)
		for i in n + 1:
			var p := a + d * (L * i / n)
			posts.append(Transform3D(Basis(), Vector3(p.x, 1.0, p.y)))
		for h in [0.6, 1.9]:
			var m := (a + b) / 2.0
			rails.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1, 1, L)), Vector3(m.x, h, m.y)))
	var metal := _plain(Color(0.55, 0.56, 0.55), 0.4, 0.8)
	_multi(_box(Vector3(0.08, 2.0, 0.08)), metal, posts, 300.0)
	_multi(_box(Vector3(0.04, 0.04, 1.0)), metal, rails, 400.0)
