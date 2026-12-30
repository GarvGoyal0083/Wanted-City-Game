extends RefCounted




static var _mats := { }


static func leaf_material(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var img: Image = _palm_frond_image() if kind == "palm" else _leaf_cluster_image(kind.hash())
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.45
	m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.75
	m.vertex_color_use_as_albedo = true

	m.backlight_enabled = true
	m.backlight = Color(0.25, 0.3, 0.12)
	_mats[kind] = m
	return m



static func _leaf_cluster_image(sd: int) -> Image:
	var S := 256
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in 900:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * S * 0.46
		var c := Vector2(S / 2.0, S / 2.0) + Vector2(cos(a), sin(a)) * r
		var ang := rng.randf() * TAU
		var L := rng.randf_range(7.0, 13.0)
		var Wd := L * 0.45
		var shade := rng.randf_range(0.55, 1.0) * (1.0 - 0.35 * r / (S * 0.46))
		var col := Color(0.35 * shade, 0.55 * shade, 0.22 * shade, 1.0)
		var dx := Vector2(cos(ang), sin(ang))
		var dy := Vector2(-dx.y, dx.x)
		for yy in range(-int(L), int(L) + 1):
			for xx in range(-int(L), int(L) + 1):
				var q := Vector2(xx, yy)
				var u := q.dot(dx) / L
				var v := q.dot(dy) / Wd
				if u * u + v * v <= 1.0:
					var px := int(c.x) + xx
					var py := int(c.y) + yy
					if px >= 0 and py >= 0 and px < S and py < S:
						img.set_pixel(px, py, col.lightened(0.15 * (1.0 - absf(v))))
	return img



static func _palm_frond_image() -> Image:
	var W := 256
	var H := 64
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var mid := H / 2
	img.fill_rect(Rect2i(0, mid - 1, W, 3), Color(0.42, 0.45, 0.2, 1))
	var x := 6
	while x < W - 4:
		var t := float(x) / W
		var L := int(lerpf(26.0, 8.0, t * t))
		for side in [-1, 1]:
			for k in L:
				var px := x + k / 2
				var py: int = mid + side * (k + 1)
				if px < W and py >= 0 and py < H:
					var g := 0.75 + 0.25 * sin(x * 0.7)
					img.fill_rect(Rect2i(px, py, 3, 1), Color(0.38 * g, 0.58 * g, 0.2 * g, 1))
		x += 2
	return img



static func _canopy(st: SurfaceTool, center: Vector3, radius: float, clusters: int, rng: RandomNumberGenerator, col: Color) -> void:
	for i in clusters:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 0.8), rng.randf_range(-1, 1)).normalized()
		var p := center + dir * radius * rng.randf_range(0.35, 0.8)
		var s := radius * rng.randf_range(0.48, 0.68)
		var yaw := rng.randf() * PI
		for k in 3:
			var bas := Basis(Vector3.UP, yaw + k * PI / 3.0) * Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4))
			var ax := bas.x * s
			var ay := bas.y * s
			var corners := [p - ax - ay, p + ax - ay, p + ax + ay, p - ax + ay]
			var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
			var c2 := col * rng.randf_range(0.85, 1.1)
			c2.a = 1.0
			for t in [[0, 1, 2], [0, 2, 3]]:
				for j in t:
					var v: Vector3 = corners[j]
					st.set_color(c2)
					st.set_normal(((v - center).normalized() + Vector3.UP * 0.3).normalized())
					st.set_uv(uvs[j])
					st.add_vertex(v)


static func _tube(st: SurfaceTool, path: Array, radii: Array, sides: int, uv_v_per_m := 0.5) -> void:
	var vacc := 0.0
	for i in path.size() - 1:
		var p0: Vector3 = path[i]
		var p1: Vector3 = path[i + 1]
		var d := (p1 - p0).normalized()
		var ref := Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.FORWARD
		var a1 := d.cross(ref).normalized()
		var a2 := d.cross(a1).normalized()
		var v0 := vacc
		vacc += p0.distance_to(p1) * uv_v_per_m
		for j in sides:
			var t0 := TAU * j / sides
			var t1 := TAU * (j + 1) / sides
			var n0 := a1 * cos(t0) + a2 * sin(t0)
			var n1 := a1 * cos(t1) + a2 * sin(t1)
			var q := [p0 + n0 * radii[i], p0 + n1 * radii[i], p1 + n1 * radii[i + 1], p1 + n0 * radii[i + 1]]
			var nn := [n0, n1, n1, n0]
			var uv := [Vector2(float(j) / sides, v0), Vector2(float(j + 1) / sides, v0), Vector2(float(j + 1) / sides, vacc), Vector2(float(j) / sides, vacc)]
			for t in [[0, 1, 2], [0, 2, 3]]:
				for k in t:
					st.set_color(Color.WHITE)
					st.set_normal(nn[k])
					st.set_uv(uv[k])
					st.add_vertex(q[k])



static func street_tree(variant: int, far := false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 500 + variant
	var out := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk_top := Vector3(rng.randf_range(-0.2, 0.2), 3.2, rng.randf_range(-0.2, 0.2))
	_tube(st, [Vector3.ZERO, trunk_top * 0.5, trunk_top], [0.2, 0.16, 0.12], 5 if far else 7)
	if not far:
		for k in 3:
			var a := k * TAU / 3.0 + rng.randf() * 0.6
			var tip := trunk_top + Vector3(cos(a) * 1.3, rng.randf_range(0.9, 1.6), sin(a) * 1.3)
			_tube(st, [trunk_top, tip], [0.1, 0.04], 5)
	st.generate_tangents()
	st.commit(out)
	var ls := SurfaceTool.new()
	ls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var green: Color = [Color(0.85, 1.0, 0.8), Color(1.0, 1.0, 0.85), Color(0.8, 0.95, 0.75)][variant % 3]
	_canopy(ls, trunk_top + Vector3(0, 1.8, 0), 2.6, 4 if far else 13, rng, green)
	ls.commit(out)
	return out



static func palm(variant: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + variant
	var out := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.6, 1.6)
	var path := []
	var radii := []
	var H := 12.0
	for k in 7:
		var t := k / 6.0
		path.append(Vector3(0, t * H, 0) + lean * t * t)
		radii.append(lerpf(0.26, 0.17, t) * (1.25 if k == 0 else 1.0))
	_tube(st, path, radii, 7, 1.2)
	st.generate_tangents()
	st.commit(out)
	var top: Vector3 = path[-1]
	var fs := SurfaceTool.new()
	fs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_fronds := 12
	for f in n_fronds:
		var a := f * TAU / n_fronds + rng.randf_range(-0.15, 0.15)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3.UP.cross(dir).normalized()
		var L := rng.randf_range(3.6, 4.6)
		var rise := rng.randf_range(0.2, 0.8)
		var segs := 5
		for k in segs:
			var t0 := float(k) / segs
			var t1 := float(k + 1) / segs
			var c0 := top + dir * (L * t0) + Vector3.UP * (rise * t0 * 2.0 - 2.4 * t0 * t0)
			var c1 := top + dir * (L * t1) + Vector3.UP * (rise * t1 * 2.0 - 2.4 * t1 * t1)
			var w0 := 1.0 * (1.0 - t0 * 0.55)
			var w1 := 1.0 * (1.0 - t1 * 0.55)

			var droop := Vector3.DOWN * 0.3
			for sgn in [-1.0, 1.0]:
				var q := [c0, c1, c1 + side * w1 * sgn + droop, c0 + side * w0 * sgn + droop]
				var vv: float = 0.5 + 0.5 * sgn
				var uv := [Vector2(t0, 0.5), Vector2(t1, 0.5), Vector2(t1, vv), Vector2(t0, vv)]
				var n := (c1 - c0).cross(side * sgn + droop).normalized()
				if n.y < 0:
					n = -n
				for tri in [[0, 1, 2], [0, 2, 3]]:
					for j in tri:
						fs.set_color(Color(1, 1, 0.9))
						fs.set_normal(n)
						fs.set_uv(uv[j])
						fs.add_vertex(q[j])
	fs.commit(out)
	return out
