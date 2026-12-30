extends RefCounted

const CarGlb := preload("res://scripts/car_glb.gd")





enum Kind { SEDAN, HATCH, SUV, CONVERTIBLE, SPORTS, VAN, PICKUP, TAXI, BIKE }
const KIND_NAMES := ["Sedan", "Hatchback", "SUV", "Convertible", "Sports", "Van", "Pickup", "Taxi", "Motorbike"]




const SPEC := {
	Kind.SEDAN: { "L": 4.6, "hw": 0.92, "y0": 0.3, "wz": 1.4,
		"belt": [[0.0, 0.62], [0.05, 0.74], [0.18, 0.84], [0.32, 0.9], [0.75, 0.95], [0.92, 0.96], [0.98, 0.86], [1.0, 0.7]],
		"wid": [[0.0, 0.78], [0.06, 0.93], [0.2, 1.0], [0.85, 1.0], [0.97, 0.94], [1.0, 0.84]],
		"cab": [[0.3, 0.0], [0.44, 1.4], [0.66, 1.42], [0.83, 0.0]], "pillars": [0.555] },
	Kind.HATCH: { "L": 4.0, "hw": 0.88, "y0": 0.3, "wz": 1.22,
		"belt": [[0.0, 0.62], [0.06, 0.76], [0.22, 0.86], [0.4, 0.92], [0.93, 0.98], [1.0, 0.8]],
		"wid": [[0.0, 0.8], [0.07, 0.94], [0.2, 1.0], [0.9, 1.0], [1.0, 0.9]],
		"cab": [[0.3, 0.0], [0.45, 1.42], [0.86, 1.4], [0.97, 0.0]], "pillars": [0.6] },
	Kind.SUV: { "L": 4.75, "hw": 0.98, "y0": 0.42, "wz": 1.45,
		"belt": [[0.0, 0.8], [0.05, 0.98], [0.2, 1.08], [0.35, 1.12], [0.95, 1.16], [1.0, 1.0]],
		"wid": [[0.0, 0.86], [0.06, 0.97], [0.2, 1.0], [0.92, 1.0], [1.0, 0.94]],
		"cab": [[0.27, 0.0], [0.4, 1.82], [0.93, 1.82], [0.99, 0.0]], "pillars": [0.55, 0.78] },
	Kind.CONVERTIBLE: { "L": 4.45, "hw": 0.92, "y0": 0.28, "wz": 1.36,
		"belt": [[0.0, 0.58], [0.06, 0.7], [0.22, 0.8], [0.4, 0.84], [0.85, 0.86], [0.97, 0.82], [1.0, 0.66]],
		"wid": [[0.0, 0.8], [0.07, 0.95], [0.2, 1.0], [0.88, 1.0], [1.0, 0.86]],
		"cab": [[0.34, 0.0], [0.44, 1.22], [0.45, 0.0]], "pillars": [], "open": [0.45, 0.78] },
	Kind.SPORTS: { "L": 4.4, "hw": 0.97, "y0": 0.22, "wz": 1.36,
		"belt": [[0.0, 0.46], [0.06, 0.58], [0.25, 0.7], [0.45, 0.76], [0.85, 0.82], [0.96, 0.8], [1.0, 0.62]],
		"wid": [[0.0, 0.8], [0.06, 0.95], [0.25, 0.97], [0.45, 0.93], [0.78, 1.03], [1.0, 0.9]],
		"cab": [[0.36, 0.0], [0.52, 1.18], [0.66, 1.17], [0.88, 0.0]], "pillars": [] },
	Kind.VAN: { "L": 5.0, "hw": 0.98, "y0": 0.38, "wz": 1.62,
		"belt": [[0.0, 0.8], [0.05, 0.98], [0.15, 1.08], [1.0, 1.12]],
		"wid": [[0.0, 0.88], [0.05, 0.97], [0.15, 1.0], [1.0, 1.0]],
		"cab": [[0.1, 0.0], [0.24, 2.15], [0.985, 2.15], [1.0, 0.0]], "pillars": [0.3], "panel": 0.33 },
	Kind.PICKUP: { "L": 5.1, "hw": 0.98, "y0": 0.45, "wz": 1.65,
		"belt": [[0.0, 0.82], [0.06, 1.02], [0.2, 1.1], [1.0, 1.12]],
		"wid": [[0.0, 0.88], [0.06, 0.97], [0.2, 1.0], [1.0, 1.0]],
		"cab": [[0.26, 0.0], [0.36, 1.85], [0.55, 1.85], [0.57, 0.0]], "pillars": [0.45], "bed": 0.6 },
	Kind.BIKE: { "L": 2.1 },   # only exists as a 3D model, see car_glb.gd
}

const RING := 18
const STEP := 0.12


static func spec(kind: int) -> Dictionary:
	return SPEC[Kind.SEDAN if kind == Kind.TAXI else kind]


static func length(kind: int) -> float:
	return spec(kind).L




static func build(parent: Node3D, kind: int, paint: Color, police: bool, wheel_r: float) -> Dictionary:
	var out := { "pivots": [], "spinners": [], "siren": [] }
	var body := Node3D.new()
	parent.add_child(body)
	out.body = body
	var S: Dictionary = spec(kind)
	if kind == Kind.TAXI:
		paint = Color(0.98, 0.76, 0.08)
	if police:
		paint = Color(0.06, 0.07, 0.1)
	var M := _materials(paint)
	out.paint = M.paint
	out.glass = M.glass
	if CarGlb.build(parent, kind, out, M, police):
		return out
	var L: float = S.L
	var hw: float = S.hw
	var wz: float = S.wz
	var wr: float = wheel_r * (1.12 if kind in [Kind.SUV, Kind.PICKUP, Kind.VAN] else 1.0)


	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_st := int(L / STEP) + 1
	var rings := []
	for i in n_st + 1:
		var u := float(i) / n_st
		var z := -L / 2.0 + u * L
		var belt := _key(S.belt, u)
		var half := hw * _key(S.wid, u)
		var bottom: float = S.y0

		for wzz in [-wz, wz]:
			var dz: float = absf(z - wzz)
			var ar := wr + 0.1
			if dz < ar:
				bottom = maxf(bottom, wr + sqrt(ar * ar - dz * dz) * 0.92)
		bottom = minf(bottom, belt - 0.12)
		rings.append(_ring(z, half, bottom, belt))
	_loft(st, rings, true)
	_cap(st, rings[0], Vector3(0, 0, -1))
	_cap(st, rings[rings.size() - 1], Vector3(0, 0, 1))
	_commit(body, st, M.paint)


	var cab: Array = S.cab
	var u0: float = cab[0][0]
	var u1: float = cab[cab.size() - 1][0]
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pst := SurfaceTool.new()
	pst.begin(Mesh.PRIMITIVE_TRIANGLES)

	var cabk := []
	for k in cab:
		cabk.append([k[0], k[1] if k[1] > 0.0 else _key(S.belt, k[0])])
	var cab_rings := []
	var cab_u := []
	var n_c := maxi(4, int((u1 - u0) * L / 0.1))
	for i in n_c + 1:
		var u := lerpf(u0, u1, float(i) / n_c)
		var z := -L / 2.0 + u * L
		var belt := _key(S.belt, u) - 0.01
		var top := maxf(_key(cabk, u), belt + 0.02)
		var half := hw * _key(S.wid, u)
		cab_rings.append(_cab_ring(z, half, belt, top))
		cab_u.append(u)
	var pillars: Array = S.get("pillars", [])
	var panel_from: float = S.get("panel", 2.0)
	for i in cab_rings.size() - 1:
		var ra: Array = cab_rings[i]
		var rb: Array = cab_rings[i + 1]
		var um: float = (cab_u[i] + cab_u[i + 1]) / 2.0
		var is_pillar := false
		for p in pillars:
			if absf(um - p) < 0.012:
				is_pillar = true
		var first_or_last := i == 0 or i == cab_rings.size() - 2
		for j in ra.size() - 1:
			var roof_seg := j >= 3 and j <= ra.size() - 5
			var side_seg := not roof_seg
			var target := gst
			var flat_top: bool = ra[3].y - ra[0].y > 0.35 and rb[3].y - rb[0].y > 0.35
			if roof_seg and flat_top:
				target = pst
			elif side_seg and (is_pillar or first_or_last or um > panel_from):
				target = pst
			_quad(target, ra[j], rb[j], rb[j + 1], ra[j + 1])
	_commit(body, gst, M.glass)
	_commit(body, pst, M.paint)


	var front := -L / 2.0
	var rear := L / 2.0
	var fb := _key(S.belt, 0.03)
	var rb2 := _key(S.belt, 0.97)
	var fhw := hw * _key(S.wid, 0.04)
	var rhw := hw * _key(S.wid, 0.96)
	var y0: float = S.y0

	_box(body, Vector3(fhw * 2.0 + 0.02, 0.2, 0.22), Vector3(0, y0 + 0.08, front + 0.1), M.trim)
	_box(body, Vector3(rhw * 2.0 + 0.02, 0.2, 0.22), Vector3(0, y0 + 0.08, rear - 0.1), M.trim)
	_box(body, Vector3(fhw * 0.9, 0.16, 0.04), Vector3(0, fb - 0.2, front + 0.03), M.grille)
	_box(body, Vector3(fhw * 0.94, 0.03, 0.05), Vector3(0, fb - 0.1, front + 0.03), M.chrome)
	_box(body, Vector3(0.52, 0.12, 0.02), Vector3(0, y0 + 0.2, front - 0.005), M.plate)
	_box(body, Vector3(0.52, 0.12, 0.02), Vector3(0, y0 + 0.28, rear + 0.005), M.plate)

	for sx in [-1.0, 1.0]:
		_box(body, Vector3(0.05, 0.1, L * 0.42), Vector3(sx * (hw - 0.02), y0 + 0.06, 0), M.trim)
		if kind != Kind.SPORTS:
			var bu := (u0 + u1) / 2.0
			_box(body, Vector3(0.03, 0.025, (u1 - u0) * L * 0.85), Vector3(sx * (hw * _key(S.wid, bu) - 0.03), _key(S.belt, bu) - 0.02, -L / 2.0 + bu * L), M.chrome)

		var mu := u0 + 0.09
		_box(body, Vector3(0.16, 0.1, 0.08), Vector3(sx * (hw * _key(S.wid, mu) + 0.05), _key(S.belt, mu) + 0.13, -L / 2.0 + mu * L), M.paint)

	var head := StandardMaterial3D.new()
	head.albedo_color = Color(0.95, 0.95, 0.92)
	head.metallic = 0.3
	head.roughness = 0.1
	head.emission_enabled = true
	head.emission = Color(1, 0.95, 0.85)
	head.emission_energy_multiplier = 0.5
	out.head = head
	var brake := StandardMaterial3D.new()
	brake.albedo_color = Color(0.55, 0.02, 0.02)
	brake.roughness = 0.15
	brake.emission_enabled = true
	brake.emission = Color(1, 0.05, 0.03)
	brake.emission_energy_multiplier = 0.4
	out.brake = brake
	for sx in [-1.0, 1.0]:
		_box(body, Vector3(0.36, 0.1, 0.08), Vector3(sx * (fhw - 0.26), fb - 0.1, front + 0.05), head)
		_box(body, Vector3(0.3, 0.12, 0.06), Vector3(sx * (rhw - 0.22), rb2 - 0.12, rear - 0.02), brake)
		_box(body, Vector3(0.1, 0.1, 0.03), Vector3(sx * (rhw - 0.46), rb2 - 0.12, rear - 0.01), M.amber)

	match kind:
		Kind.CONVERTIBLE:
			_convertible_cockpit(body, S, M)
		Kind.PICKUP:
			_pickup_bed(body, S, M)
		Kind.TAXI:
			_box(body, Vector3(0.7, 0.2, 0.28), Vector3(0, _key(S.cab, 0.55) + 0.12, -L / 2.0 + 0.55 * L), M.taxi_sign)
			for sz in [-1.0, 1.0]:
				var l := Label3D.new()
				l.text = "TAXI"
				l.font_size = 40
				l.pixel_size = 0.005
				l.modulate = Color(0.1, 0.1, 0.1)
				l.position = Vector3(0, _key(S.cab, 0.55) + 0.12, -L / 2.0 + 0.55 * L + sz * 0.145)
				l.rotation.y = 0.0 if sz > 0 else PI
				body.add_child(l)

			for sx in [-1.0, 1.0]:
				_box(body, Vector3(0.02, 0.08, L * 0.5), Vector3(sx * (hw + 0.005), _key(S.belt, 0.5) - 0.2, 0.05), M.trim)
		Kind.SPORTS:
			_box(body, Vector3(hw * 1.6, 0.04, 0.3), Vector3(0, _key(S.belt, 0.96) + 0.2, L / 2.0 - 0.2), M.trim)
			for sx in [-0.6, 0.6]:
				_box(body, Vector3(0.05, 0.2, 0.08), Vector3(sx, _key(S.belt, 0.96) + 0.1, L / 2.0 - 0.2), M.trim)

	if police:

		var white := StandardMaterial3D.new()
		white.albedo_color = Color(0.95, 0.95, 0.96)
		white.metallic = 0.3
		white.roughness = 0.25
		white.clearcoat_enabled = true
		for sx in [-1.0, 1.0]:
			_box(body, Vector3(0.02, _key(S.belt, 0.5) - y0 - 0.2, L * 0.36), Vector3(sx * (hw + 0.004), (y0 + _key(S.belt, 0.5)) / 2.0 + 0.05, -0.05), white)
			var l := Label3D.new()
			l.text = "PVPD"
			l.font_size = 48
			l.pixel_size = 0.006
			l.modulate = Color(0.05, 0.08, 0.25)
			l.position = Vector3(sx * (hw + 0.02), (y0 + _key(S.belt, 0.5)) / 2.0 + 0.05, -0.05)
			l.rotation.y = sx * PI / 2
			body.add_child(l)
		var ru := 0.55
		var ry := _key(S.cab, ru)
		_box(body, Vector3(1.2, 0.07, 0.3), Vector3(0, ry + 0.04, -L / 2.0 + ru * L), M.trim)
		for i in 2:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(1, 0.1, 0.1) if i == 0 else Color(0.15, 0.3, 1)
			m.emission_enabled = true
			m.emission = m.albedo_color
			m.emission_energy_multiplier = 4.0
			var mi := _box(body, Vector3(0.5, 0.12, 0.26), Vector3((i * 2 - 1) * 0.3, ry + 0.13, -L / 2.0 + ru * L), m)
			out.siren.append(mi)


	var tire := CylinderMesh.new()
	tire.top_radius = wr
	tire.bottom_radius = wr
	tire.height = 0.24
	tire.radial_segments = 22
	tire.rings = 1
	var rim := CylinderMesh.new()
	rim.top_radius = wr * 0.64
	rim.bottom_radius = wr * 0.64
	rim.height = 0.245
	rim.radial_segments = 16
	rim.rings = 1
	var spoke_m := BoxMesh.new()
	spoke_m.size = Vector3(0.25, wr * 1.2, 0.07)
	for sx in [-1.0, 1.0]:
		for z in [-wz, wz]:
			var pivot := Node3D.new()
			pivot.position = Vector3(sx * (hw - 0.14), wr, z)
			parent.add_child(pivot)
			var spinner := Node3D.new()
			pivot.add_child(spinner)
			var t := MeshInstance3D.new()
			t.mesh = tire
			t.material_override = M.rubber
			t.rotation.z = PI / 2
			spinner.add_child(t)
			var r := MeshInstance3D.new()
			r.mesh = rim
			r.material_override = M.rim_dark
			r.rotation.z = PI / 2
			spinner.add_child(r)
			for k in 5:
				var spoke := MeshInstance3D.new()
				spoke.mesh = spoke_m
				spoke.material_override = M.rim
				spoke.rotation.x = k * TAU / 5.0
				spoke.position.x = sx * 0.01
				spinner.add_child(spoke)
			out.spinners.append(spinner)
			if z < 0:
				out.pivots.append(pivot)


	merge(body, out.siren)
	for sp in out.spinners:
		merge(sp, [])
	return out




static var _shared := { }


static func _materials(paint: Color) -> Dictionary:
	if _shared.is_empty():
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.05, 0.065, 0.08)
		glass.metallic = 0.8
		glass.roughness = 0.02
		_shared.glass = glass
		_shared.trim = _mat(Color(0.05, 0.05, 0.055), 0.65)
		_shared.grille = _mat(Color(0.02, 0.02, 0.025), 0.5, 0.4)
		_shared.chrome = _mat(Color(0.85, 0.86, 0.88), 0.08, 1.0)
		_shared.plate = _mat(Color(0.95, 0.94, 0.88), 0.4)
		_shared.rubber = _mat(Color(0.04, 0.04, 0.045), 0.92)
		_shared.rim = _mat(Color(0.62, 0.62, 0.62), 0.35, 0.7)
		_shared.rim_dark = _mat(Color(0.12, 0.12, 0.12), 0.5, 0.3)
		_shared.well = _mat(Color(0.015, 0.015, 0.015), 0.9)
		var amber := _mat(Color(0.9, 0.45, 0.05), 0.2)
		amber.emission_enabled = true
		amber.emission = Color(1, 0.5, 0.1)
		amber.emission_energy_multiplier = 0.2
		_shared.amber = amber
		var ts := _mat(Color(1.0, 0.95, 0.75), 0.4)
		ts.emission_enabled = true
		ts.emission = Color(1, 0.9, 0.6)
		ts.emission_energy_multiplier = 0.6
		_shared.taxi_sign = ts
		_shared.seat = _mat(Color(0.22, 0.12, 0.08), 0.6)
		_shared.bed = _mat(Color(0.08, 0.08, 0.085), 0.8)
	var M := _shared.duplicate()
	var p := StandardMaterial3D.new()
	p.albedo_color = paint
	p.metallic = 0.6
	p.roughness = 0.3
	p.clearcoat_enabled = true
	p.clearcoat = 1.0
	p.clearcoat_roughness = 0.05
	M.paint = p
	return M


static func _mat(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m




static func _key(keys: Array, u: float) -> float:
	if u <= keys[0][0]:
		return keys[0][1]
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if u <= b[0]:
			var t: float = (u - a[0]) / maxf(b[0] - a[0], 0.0001)
			t = t * t * (3.0 - 2.0 * t)
			return lerpf(a[1], b[1], t)
	return keys[keys.size() - 1][1]



static func _ring(z: float, half: float, y0: float, y1: float) -> Array:
	var pts := []
	var yc := (y0 + y1) / 2.0
	var hh := (y1 - y0) / 2.0
	var e := 2.0 / 5.0
	for k in RING:
		var t := TAU * k / RING - PI / 2.0
		var c := cos(t)
		var s := sin(t)
		var x := half * signf(c) * pow(absf(c), e)
		var y := yc + hh * signf(s) * pow(absf(s), e)

		if y < yc:
			x *= 1.0 - 0.06 * (yc - y) / maxf(hh, 0.01)
		pts.append(Vector3(x, y, z))
	pts.append(pts[0])
	return pts



static func _cab_ring(z: float, half: float, belt: float, top: float) -> Array:
	var h := top - belt
	var bw := half * 0.94
	var tw := half * 0.74
	return [
		Vector3(-bw, belt, z),
		Vector3(-lerpf(bw, tw, 0.55), belt + h * 0.55, z),
		Vector3(-tw, belt + h * 0.92, z),
		Vector3(-tw * 0.86, top, z),
		Vector3(-tw * 0.3, top + 0.02, z),
		Vector3(tw * 0.3, top + 0.02, z),
		Vector3(tw * 0.86, top, z),
		Vector3(tw, belt + h * 0.92, z),
		Vector3(lerpf(bw, tw, 0.55), belt + h * 0.55, z),
		Vector3(bw, belt, z),
	]


static func _loft(st: SurfaceTool, rings: Array, smooth: bool) -> void:
	if smooth:
		st.set_smooth_group(0)
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		for j in a.size() - 1:
			_quad(st, a[j], b[j], b[j + 1], a[j + 1])


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:

	var mid := (a + b + c + d) / 4.0
	var out := Vector3(mid.x, mid.y - 0.7, 0.0)
	var n := (b - a).cross(d - a)
	if n.dot(out) > 0.0:
		for v in [a, d, c, a, c, b]:
			st.set_uv(Vector2(v.z, v.y))
			st.add_vertex(v)
	else:
		for v in [a, b, c, a, c, d]:
			st.set_uv(Vector2(v.z, v.y))
			st.add_vertex(v)


static func _cap(st: SurfaceTool, ring: Array, n: Vector3) -> void:
	st.set_smooth_group(4294967295)
	var c := Vector3.ZERO
	for p in ring:
		c += p
	c /= ring.size()
	for j in ring.size() - 1:
		var a: Vector3 = ring[j]
		var b: Vector3 = ring[j + 1]
		var tri := [c, a, b]
		if (a - c).cross(b - c).dot(n) > 0.0:
			tri = [c, b, a]
		for v in tri:
			st.set_uv(Vector2(v.x, v.y))
			st.add_vertex(v)
	st.set_smooth_group(0)


static func _commit(parent: Node3D, st: SurfaceTool, m: Material) -> void:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	parent.add_child(mi)


static func _convertible_cockpit(body: Node3D, S: Dictionary, M: Dictionary) -> void:
	var L: float = S.L
	for sx in [-0.42, 0.42]:
		for row in [0.52, 0.68]:
			var z: float = -L / 2.0 + row * L
			var by := _key(S.belt, row)
			_box(body, Vector3(0.5, 0.12, 0.5), Vector3(sx, by + 0.02, z), M.seat)
			_box(body, Vector3(0.5, 0.55, 0.12), Vector3(sx, by + 0.3, z + 0.25), M.seat)

	var wu := 0.44
	_box(body, Vector3(S.hw * 1.5, 0.04, 0.05), Vector3(0, 1.2, -L / 2.0 + wu * L), M.chrome)

	var sw := TorusMesh.new()
	sw.inner_radius = 0.15
	sw.outer_radius = 0.19
	sw.rings = 12
	sw.ring_segments = 4
	var mi := MeshInstance3D.new()
	mi.mesh = sw
	mi.material_override = M.trim
	mi.position = Vector3(-0.42, _key(S.belt, 0.5) + 0.22, -L / 2.0 + 0.47 * L)
	mi.rotation.x = PI / 2 - 0.4
	body.add_child(mi)


static func _pickup_bed(body: Node3D, S: Dictionary, M: Dictionary) -> void:
	var L: float = S.L
	var bu: float = S.bed
	var z0 := -L / 2.0 + bu * L
	var z1 := L / 2.0 - 0.06
	var top := _key(S.belt, 0.8)
	var half: float = S.hw

	_box(body, Vector3(half * 2.0 - 0.18, 0.02, z1 - z0 - 0.12), Vector3(0, top + 0.005, (z0 + z1) / 2.0), M.bed)
	for sx in [-1.0, 1.0]:
		_box(body, Vector3(0.08, 0.22, z1 - z0), Vector3(sx * (half - 0.04), top + 0.11, (z0 + z1) / 2.0), M.paint)
	_box(body, Vector3(half * 2.0, 0.22, 0.08), Vector3(0, top + 0.11, z1 - 0.02), M.paint)
	_box(body, Vector3(half * 2.0, 0.22, 0.08), Vector3(0, top + 0.11, z0), M.paint)



static func merge(parent: Node3D, skip: Array) -> void:
	var tools := { }
	var mats := { }
	for ch in parent.get_children():
		if not (ch is MeshInstance3D) or ch in skip:
			continue
		var mi := ch as MeshInstance3D
		var m: Material = mi.material_override
		var id := m.get_instance_id()
		if not tools.has(id):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[id] = st
			mats[id] = m
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var xf := mi.transform
			var st: SurfaceTool = tools[id]
			var order: Array = idx if idx.size() > 0 else range(verts.size())
			for k in order:
				st.set_normal((xf.basis * norms[k]).normalized())
				st.add_vertex(xf * verts[k])
		parent.remove_child(mi)
		mi.free()
	var am := ArrayMesh.new()
	for id in tools:
		(tools[id] as SurfaceTool).commit(am)
		am.surface_set_material(am.get_surface_count() - 1, mats[id])
	var out := MeshInstance3D.new()
	out.mesh = am
	parent.add_child(out)


static func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = m
	parent.add_child(mi)
	return mi
