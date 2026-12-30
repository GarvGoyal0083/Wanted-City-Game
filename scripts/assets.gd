extends RefCounted





static var _cache := { }





static func mesh(path: String, max_tris: int, skip: Array = [], xf := Transform3D.IDENTITY) -> ArrayMesh:
	var key := "%s|%d|%s|%s" % [path, max_tris, str(skip), str(xf)]
	if _cache.has(key):
		return _cache[key]
	var sc: PackedScene = load(path)
	if sc == null:
		push_warning("missing asset " + path)
		return null
	var root := sc.instantiate()
	var parts := []
	var total := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var bad := false
		for w in skip:
			if String(mi.name).contains(w):
				bad = true
		if bad:
			continue
		var t := Transform3D.IDENTITY
		var n: Node = mi
		while n != root and n is Node3D:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		for s in mi.mesh.get_surface_count():
			parts.append([mi.mesh, s, xf * t])
			total += _tri_count(mi.mesh, s)

	var bb := AABB()
	for i in parts.size():
		var b: AABB = parts[i][2] * (parts[i][0] as Mesh).get_aabb()
		bb = b if i == 0 else bb.merge(b)
	var shift := Transform3D(Basis(), -Vector3(bb.get_center().x, bb.position.y, bb.get_center().z))
	for p in parts:
		p[2] = shift * p[2]

	var keep := clampf(float(max_tris) / maxf(total, 1.0), 0.0, 1.0)
	var by_mat := { }
	for p in parts:
		var m: Mesh = p[0]
		var s: int = p[1]
		var arr: Array = m.surface_get_arrays(s)
		var idx := _lod_indices(m, s, int(_tri_count(m, s) * keep))
		if idx.size() > 0:
			arr[Mesh.ARRAY_INDEX] = idx
		arr[Mesh.ARRAY_TANGENT] = null
		var tmp := ArrayMesh.new()
		tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _strip(arr))
		var mat := m.surface_get_material(s)
		var id := mat.get_instance_id() if mat else 0
		if not by_mat.has(id):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			by_mat[id] = [st, mat]
		(by_mat[id][0] as SurfaceTool).append_from(tmp, 0, p[2])
	var out := ArrayMesh.new()
	for id in by_mat:
		var st: SurfaceTool = by_mat[id][0]
		st.generate_tangents()
		st.commit(out)
		var mat: Material = by_mat[id][1]
		if mat is BaseMaterial3D:
			mat = (mat as BaseMaterial3D).duplicate()

			(mat as BaseMaterial3D).roughness = maxf((mat as BaseMaterial3D).roughness, 0.5)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	root.free()
	_cache[key] = out
	return out


static func tris(m: Mesh) -> int:
	var t := 0
	for s in m.get_surface_count():
		t += _tri_count(m, s)
	return t


static func _strip(arr: Array) -> Array:

	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
		out[k] = arr[k]
	return out


static func _tri_count(m: Mesh, s: int) -> int:
	var arr := m.surface_get_arrays(s)
	if arr[Mesh.ARRAY_INDEX] != null:
		return (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3



static func _lod_indices(m: Mesh, s: int, want: int) -> PackedInt32Array:
	var d: Dictionary = RenderingServer.mesh_get_surface(m.get_rid(), s)
	var best := PackedInt32Array()
	if not d.has("lods"):
		return best
	var vcount: int = d.get("vertex_count", 0)
	var pick: PackedByteArray
	var isz := 2 if vcount <= 65535 else 4
	for lod in d.lods:
		var bytes: PackedByteArray = lod.index_data
		pick = bytes
		if bytes.size() / isz / 3 <= want:
			break
	if pick.is_empty():
		return best
	if isz == 4:
		return pick.to_int32_array()
	var n := pick.size() / 2
	best.resize(n)
	for i in n:
		best[i] = pick[i * 2] | (pick[i * 2 + 1] << 8)
	return best
