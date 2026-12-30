extends RefCounted







const CHUNK := 96.0
const DETAIL_RANGE := 260.0
const SMALL_RANGE := 150.0

var _groups := { }


func _surface(pos: Vector3, mat: Material, layer: int) -> Dictionary:
	var key := "%d,%d,%d" % [floori(pos.x / CHUNK), floori(pos.z / CHUNK), layer]
	if not _groups.has(key):
		_groups[key] = { }
	var g: Dictionary = _groups[key]
	var id := mat.get_instance_id()
	if not g.has(id):
		g[id] = { "mat": mat, "v": PackedVector3Array(), "n": PackedVector3Array(),
			"uv": PackedVector2Array(), "c": PackedColorArray() }
	return g[id]



func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, ua: Vector2, ub: Vector2, uc: Vector2,
		mat: Material, layer := 0, col := Color.WHITE, at := Vector3.INF) -> void:
	var s := _surface(a if at == Vector3.INF else at, mat, layer)
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
		var tu := ub
		ub = uc
		uc = tu
	s.v.append_array([a, b, c])
	s.n.append_array([n, n, n])
	s.uv.append_array([ua, ub, uc])
	s.c.append_array([col, col, col])



func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, uvs: Array,
		mat: Material, layer := 0, col := Color.WHITE, at := Vector3.INF) -> void:
	var p := a if at == Vector3.INF else at
	tri(a, b, c, n, uvs[0], uvs[1], uvs[2], mat, layer, col, p)
	tri(a, c, d, n, uvs[0], uvs[2], uvs[3], mat, layer, col, p)



func quad_n(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		nd: Vector3, uvs: Array, mat: Material, layer := 0, at := Vector3.INF) -> void:
	var s := _surface(a if at == Vector3.INF else at, mat, layer)
	var n := (na + nb + nc + nd).normalized()
	var flip := (b - a).cross(c - a).dot(n) > 0.0
	if flip:
		s.v.append_array([a, c, b, a, d, c])
		s.n.append_array([na, nc, nb, na, nd, nc])
		s.uv.append_array([uvs[0], uvs[2], uvs[1], uvs[0], uvs[3], uvs[2]])
	else:
		s.v.append_array([a, b, c, a, c, d])
		s.n.append_array([na, nb, nc, na, nc, nd])
		s.uv.append_array([uvs[0], uvs[1], uvs[2], uvs[0], uvs[2], uvs[3]])
	for i in 6:
		s.c.append(Color.WHITE)




func box(xf: Transform3D, size: Vector3, side_mat: Material, top_mat: Material = null,
		layer := 0, col := Color.WHITE, bottom := false, v_origin := NAN) -> void:
	var h := size / 2.0
	var bx := xf.basis.x.normalized()
	var by := xf.basis.y.normalized()
	var bz := xf.basis.z.normalized()
	var o := xf.origin
	var corner := func(sx: float, sy: float, sz: float) -> Vector3:
		return o + bx * (h.x * sx) + by * (h.y * sy) + bz * (h.z * sz)
	var y0 := -h.y / 8.0
	var y1 := h.y / 8.0
	if not is_nan(v_origin):

		y0 = (xf.origin.y - h.y - v_origin) / 8.0
		y1 = (xf.origin.y + h.y - v_origin) / 8.0
	var u_x := size.x / 8.0
	var u_z := size.z / 8.0

	quad(corner.call(-1, -1, 1), corner.call(1, -1, 1), corner.call(1, 1, 1), corner.call(-1, 1, 1), bz,
		[Vector2(0, -y0), Vector2(u_x, -y0), Vector2(u_x, -y1), Vector2(0, -y1)], side_mat, layer, col, o)
	quad(corner.call(1, -1, -1), corner.call(-1, -1, -1), corner.call(-1, 1, -1), corner.call(1, 1, -1), -bz,
		[Vector2(0, -y0), Vector2(u_x, -y0), Vector2(u_x, -y1), Vector2(0, -y1)], side_mat, layer, col, o)
	quad(corner.call(1, -1, 1), corner.call(1, -1, -1), corner.call(1, 1, -1), corner.call(1, 1, 1), bx,
		[Vector2(0, -y0), Vector2(u_z, -y0), Vector2(u_z, -y1), Vector2(0, -y1)], side_mat, layer, col, o)
	quad(corner.call(-1, -1, -1), corner.call(-1, -1, 1), corner.call(-1, 1, 1), corner.call(-1, 1, -1), -bx,
		[Vector2(0, -y0), Vector2(u_z, -y0), Vector2(u_z, -y1), Vector2(0, -y1)], side_mat, layer, col, o)
	var tm := top_mat if top_mat else side_mat
	quad(corner.call(-1, 1, 1), corner.call(1, 1, 1), corner.call(1, 1, -1), corner.call(-1, 1, -1), by,
		[Vector2(0, u_z), Vector2(u_x, u_z), Vector2(u_x, 0), Vector2(0, 0)], tm, layer, col, o)
	if bottom:
		quad(corner.call(-1, -1, -1), corner.call(1, -1, -1), corner.call(1, -1, 1), corner.call(-1, -1, 1), -by,
			[Vector2(0, 0), Vector2(u_x, 0), Vector2(u_x, u_z), Vector2(0, u_z)], tm, layer, col, o)



func gable(xf: Transform3D, size: Vector3, roof_mat: Material, wall_mat: Material, layer := 0) -> void:
	var h := size / 2.0
	var bx := xf.basis.x.normalized()
	var by := xf.basis.y.normalized()
	var bz := xf.basis.z.normalized()
	var o := xf.origin
	var e1 := o + bx * h.x - bz * h.z
	var e2 := o + bx * h.x + bz * h.z
	var w1 := o - bx * h.x - bz * h.z
	var w2 := o - bx * h.x + bz * h.z
	var r1 := o + bx * h.x + by * size.y
	var r2 := o - bx * h.x + by * size.y
	var n1 := (by * h.z + bz * size.y).normalized()
	var n2 := (by * h.z - bz * size.y).normalized()
	var L := size.x / 4.0
	quad(w2, e2, r1, r2, n1, [Vector2(0, 1), Vector2(L, 1), Vector2(L, 0), Vector2(0, 0)], roof_mat, layer, Color.WHITE, o)
	quad(e1, w1, r2, r1, n2, [Vector2(0, 1), Vector2(L, 1), Vector2(L, 0), Vector2(0, 0)], roof_mat, layer, Color.WHITE, o)
	tri(e1, e2, r1, bx, Vector2(0, 0), Vector2(size.z / 8.0, 0), Vector2(size.z / 16.0, -size.y / 8.0), wall_mat, layer, Color.WHITE, o)
	tri(w1, w2, r2, -bx, Vector2(0, 0), Vector2(size.z / 8.0, 0), Vector2(size.z / 16.0, -size.y / 8.0), wall_mat, layer, Color.WHITE, o)


func build(parent: Node) -> int:
	var count := 0
	for key in _groups:
		var parts: PackedStringArray = key.split(",")
		var layer := int(parts[2])
		var am := ArrayMesh.new()
		var g: Dictionary = _groups[key]
		for id in g:
			var s: Dictionary = g[id]
			if s.v.is_empty():
				continue
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = s.v
			arr[Mesh.ARRAY_NORMAL] = s.n
			arr[Mesh.ARRAY_TEX_UV] = s.uv
			arr[Mesh.ARRAY_COLOR] = s.c
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(am.get_surface_count() - 1, s.mat)
		if am.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = am
		if layer == 1:

			mi.visibility_range_end = DETAIL_RANGE
			mi.visibility_range_end_margin = 20.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif layer == 2:
			mi.visibility_range_end = SMALL_RANGE
			mi.visibility_range_end_margin = 15.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		count += 1
	_groups.clear()
	return count
