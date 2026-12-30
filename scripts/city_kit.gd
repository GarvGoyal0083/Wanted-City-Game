extends RefCounted
## Puts the 3D building pieces from Blender (models/city/kit.glb) onto the buildings.
## city_dress.gd still decides where every building stands. This script only dresses the plain boxes:
## each wall is divided into 3.2 m wide and 3.2 m high fields, and every field gets one piece.
## Far away the pieces are hidden and the painted box behind them is enough.

const KIT := "res://models/city/kit.glb"
const WALL_SHADER := preload("res://scripts/kit_wall.gdshader")
const GLASS_SHADER := preload("res://scripts/kit_glass.gdshader")
const BAY := 3.2
const CHUNK := 64.0
const PROUD := 0.18
const IDS := { "Wall": 0, "Frame": 1, "Stone": 2, "Dark": 3, "Accent": 4, "White": 5, "Wood": 6, "Lamp": 7,
	"Stripe": 8, "Plant": 9, "Tower": 10 }
const GLASS := { "Room": 0, "Office": 1, "Shop": 2, "Lobby": 3 }
# How far away each piece is still drawn, in metres.
const RANGES := { "win": 130.0, "win_ac": 130.0, "french": 130.0, "plain": 130.0, "door": 130.0, "shop": 140.0,
	"shop_door": 140.0, "fascia": 190.0, "awning": 190.0, "balcony": 125.0, "balcony_plants": 110.0, "corner": 130.0,
	"corner_stone": 130.0, "cornice": 220.0, "cornice_end": 220.0, "tower": 210.0, "tower_corner": 210.0,
	"lobby": 190.0, "lobby_door": 190.0, "garage_front": 120.0, "roller": 140.0, "roof_ac": 260.0, "roof_vent": 120.0,
	"roof_stairs": 260.0, "fire_escape": 130.0, "column": 320.0, "porch": 130.0, "chimney": 260.0, "pipe": 80.0 }
const CASTERS := ["balcony", "balcony_plants", "awning", "fire_escape", "porch", "column", "chimney", "roof_stairs", "lobby_door"]
const SHOP_COLS := [Color(0.04, 0.15, 0.13), Color(0.28, 0.045, 0.04), Color(0.035, 0.06, 0.14), Color(0.05, 0.05, 0.055),
	Color(0.33, 0.19, 0.06), Color(0.16, 0.06, 0.11), Color(0.10, 0.17, 0.08), Color(0.52, 0.49, 0.42)]
const DOOR_COLS := [Color(0.30, 0.05, 0.04), Color(0.05, 0.14, 0.20), Color(0.07, 0.18, 0.10), Color(0.22, 0.12, 0.06),
	Color(0.50, 0.36, 0.08), Color(0.08, 0.08, 0.09)]
const SCANS := ["white_stucco", "yellow_plaster", "red_brick_03", "concrete_wall_008", "painted_plaster_wall", "brushed_concrete"]

var c: Node3D
var ready := false
var root: Node3D
var wall_mat: ShaderMaterial
var glass_mat: ShaderMaterial
var recs: Array = []
var last := { }                        # the building that was added most recently
var _rng := RandomNumberGenerator.new()
var _pieces := { }
var _inst := { }


func setup(city: Node3D) -> void:
	c = city
	_rng.seed = 77
	root = Node3D.new()
	root.name = "BuildingKit"
	c.add_child(root)
	if OS.has_environment("PV_NOKIT") or not ResourceLoader.exists(KIT):
		return
	var scene: PackedScene = load(KIT)
	if scene == null:
		return
	_make_materials()
	var src := scene.instantiate()
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		_pieces[String(mi.name)] = _convert(mi.mesh)
	src.free()
	ready = _pieces.has("win")


func set_night(n: float) -> void:
	if ready:
		wall_mat.set_shader_parameter("night", n)
		glass_mat.set_shader_parameter("night", n)


func set_quality(q: int) -> void:
	root.visible = q > 0               # Low keeps the simple painted buildings
	if ready:
		wall_mat.set_shader_parameter("use_normal", q > 0)


## High and Ultra: ambient occlusion, uneven roughness and fine grain on the walls (called by materials.gd).
func set_detail(on: bool, surfaces: RefCounted) -> void:
	if not ready:
		return
	if on and wall_mat.get_shader_parameter("tex_arm") == null:
		surfaces.make_noise()
		var arm: Array[Image] = []
		for s in SCANS:
			var img := (load("res://textures/%s_arm.jpg" % s) as Texture2D).get_image()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGB8)
			img.clear_mipmaps()
			img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
			img.generate_mipmaps()
			arm.append(img)
		var ta := Texture2DArray.new()
		ta.create_from_images(arm)
		wall_mat.set_shader_parameter("tex_arm", ta)
		wall_mat.set_shader_parameter("tex_noise", surfaces.noise_tex)
		wall_mat.set_shader_parameter("tex_detail", surfaces.detail_tex)
	wall_mat.shader = surfaces.variant(WALL_SHADER, "#define DETAIL") if on else WALL_SHADER


func set_wet(w: float) -> void:
	if ready:
		wall_mat.set_shader_parameter("wet", w)


# ---------------------------------------------------------------- materials and pieces

func _make_materials() -> void:
	var alb: Array[Image] = []
	var nor: Array[Image] = []
	var mean := PackedVector3Array()
	for s in SCANS:
		for kind in ["diff", "nor"]:
			var res = load("res://textures/%s_%s.jpg" % [s, kind])
			var img: Image = res.duplicate() if res is Image else (res as Texture2D).get_image()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGB8)
			var px := 1024 if kind == "diff" else 512
			if img.get_width() != px or img.get_height() != px:
				img.clear_mipmaps()
				img.resize(px, px, Image.INTERPOLATE_LANCZOS)
			if kind == "diff":
				var one := img.duplicate() as Image
				one.clear_mipmaps()
				one.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
				var lin := one.get_pixel(0, 0).srgb_to_linear()
				mean.append(Vector3(lin.r, lin.g, lin.b))
			img.generate_mipmaps(kind == "nor")
			(alb if kind == "diff" else nor).append(img)
	var ta := Texture2DArray.new()
	ta.create_from_images(alb)
	var tn := Texture2DArray.new()
	tn.create_from_images(nor)
	wall_mat = ShaderMaterial.new()
	wall_mat.shader = WALL_SHADER
	wall_mat.set_shader_parameter("tex_albedo", ta)
	wall_mat.set_shader_parameter("tex_normal", tn)
	wall_mat.set_shader_parameter("layer_mean", mean)
	# The same six wall styles, in the same order, as Materials.facades_hq.
	wall_mat.set_shader_parameter("wall_layer", PackedInt32Array([0, 0, 1, 2, 3, 4]))
	wall_mat.set_shader_parameter("wall_scale", PackedFloat32Array([2.0, 2.0, 2.0, 1.45, 2.7, 2.0]))
	wall_mat.set_shader_parameter("wall_tint", PackedColorArray([Color(1.0, 0.98, 0.94), Color(1.0, 0.86, 0.74),
		Color(1.0, 0.95, 0.85), Color(1.0, 0.95, 0.92), Color(0.95, 0.95, 0.95), Color(0.82, 0.92, 0.95)]))
	wall_mat.set_shader_parameter("frame_col", PackedColorArray([Color(0.16, 0.17, 0.19), Color(0.93, 0.93, 0.90),
		Color(0.93, 0.93, 0.90), Color(0.92, 0.92, 0.88), Color(0.14, 0.14, 0.16), Color(0.93, 0.93, 0.90)]))
	glass_mat = ShaderMaterial.new()
	glass_mat.shader = GLASS_SHADER
	for m in [wall_mat, glass_mat]:
		m.set_shader_parameter("tower_col", PackedColorArray([Color(0.34, 0.50, 0.60), Color(0.24, 0.33, 0.42), Color(0.36, 0.44, 0.40)]))


# Joins all solid faces into one surface and all glass into another, so a whole wall is only two draws.
func _convert(mesh: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for pass_i in 2:
		var ids: Dictionary = IDS if pass_i == 0 else GLASS
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var ix := PackedInt32Array()
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s)
			var nm := mat.resource_name if mat else ""
			if not ids.has(nm):
				continue
			var a := mesh.surface_get_arrays(s)
			var base := v.size()
			v.append_array(a[Mesh.ARRAY_VERTEX])
			n.append_array(a[Mesh.ARRAY_NORMAL])
			for t in (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array):
				uv.append(Vector2(ids[nm], t.y))
			for i in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
				ix.append(base + i)
		if v.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = ix
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, wall_mat if pass_i == 0 else glass_mat)
	return out


func put(piece: String, xf: Transform3D, data := Color(0, 0, 0, 4), col := Color.WHITE) -> void:
	if not _pieces.has(piece):
		return
	var k := "%s|%d|%d" % [piece, floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK)]
	if not _inst.has(k):
		_inst[k] = [piece, [], [], []]
	_inst[k][1].append(xf)
	_inst[k][2].append(data)
	_inst[k][3].append(col)


# ---------------------------------------------------------------- what city_dress.gd tells us

## A building with one of the six wall styles. city_dress may change the record until flush() runs.
func wall(center: Vector3, yaw: float, w: float, d: float, y0: float, h: float, style: int) -> void:
	last = { "center": center, "yaw": yaw, "w": w, "d": d, "y0": y0, "h": h, "style": style, "nx": maxi(1, roundi(w / BAY)),
		"nz": maxi(1, roundi(d / BAY)), "nf": maxi(1, roundi(h / BAY)), "front": "", "balc": { }, "cornice": false,
		"plain_floor": -1, "fire": -1, "accent": SHOP_COLS[_rng.randi() % SHOP_COLS.size()], "awning": null, "stone": false, "porch": false }
	recs.append(last)


func bay_x(k: int) -> float:
	return -last.w / 2.0 + (k + 0.5) * last.w / last.nx


## The painted box behind the pieces. Its windows are stretched a little so they sit exactly behind the 3D ones.
func fit_box(center: Vector3, yaw: float, w: float, d: float, y0: float, h: float, bury: float, side: Material, top: Material) -> void:
	var b := Basis(Vector3.UP, yaw)
	var o := Vector3(center.x, 0, center.z)
	var v1 := -maxi(1, roundi(h / BAY)) * 0.4
	var v0 := bury / h * -v1
	for f in 4:
		var fb := b * Basis(Vector3.UP, f * PI / 2.0)
		var L := w if f % 2 == 0 else d
		var off := (d if f % 2 == 0 else w) / 2.0
		var u := maxi(1, roundi(L / BAY)) * 0.4
		var n := fb.z
		var p := func(sx: float, y: float) -> Vector3: return o + fb.x * (sx * L / 2.0) + n * off + Vector3.UP * y
		c.batch.quad(p.call(-1.0, y0 - bury), p.call(1.0, y0 - bury), p.call(1.0, y0 + h), p.call(-1.0, y0 + h), n,
			[Vector2(0, v0), Vector2(u, v0), Vector2(u, v1), Vector2(0, v1)], side, 0, Color.WHITE, o)
	var q := func(sx: float, sz: float) -> Vector3: return o + b.x * (sx * w / 2.0) + b.z * (sz * d / 2.0) + Vector3.UP * (y0 + h)
	c.batch.quad(q.call(-1.0, 1.0), q.call(1.0, 1.0), q.call(1.0, -1.0), q.call(-1.0, -1.0), Vector3.UP,
		[Vector2(0, d / 8.0), Vector2(w / 8.0, d / 8.0), Vector2(w / 8.0, 0), Vector2(0, 0)], top, 0, Color.WHITE, o)


## Glass walls of an office tower.
func tower(center: Vector3, yaw: float, w: float, d: float, y0: float, h: float, style: int) -> void:
	if not ready:
		return
	var nf := maxi(1, roundi(h / BAY))
	var sy := h / (nf * BAY)
	for f in 4:
		var fb := Basis(Vector3.UP, yaw) * Basis(Vector3.UP, f * PI / 2.0)
		var L := w if f % 2 == 0 else d
		var off := (d if f % 2 == 0 else w) / 2.0
		var n := maxi(1, roundi(L / BAY))
		var fs := fb * Basis.from_scale(Vector3(L / (n * BAY), sy, 1))
		for k in n:
			var base := center + fb.x * (-L / 2.0 + (k + 0.5) * L / n) + fb.z * off
			for fl in nf:
				put("tower", Transform3D(fs, Vector3(base.x, y0 + fl * BAY * sy, base.z)),
					Color(k * BAY + f * 40.0, fl * BAY, _rng.randf(), 6 + style))
		var corner := center + fb.x * (L / 2.0) + fb.z * off
		for fl in nf:
			put("tower_corner", Transform3D(fb * Basis.from_scale(Vector3(1, sy, 1)), Vector3(corner.x, y0 + fl * BAY * sy, corner.z)), Color(0, 0, 0, 6 + style))


# ---------------------------------------------------------------- building everything

func _dress(r: Dictionary) -> void:
	var sy: float = r.h / (r.nf * BAY)
	var st: int = r.style
	var front: String = r.front
	var two: bool = front == "lobby"
	for f in 4:
		var fb := Basis(Vector3.UP, r.yaw) * Basis(Vector3.UP, f * PI / 2.0)
		var L: float = r.w if f % 2 == 0 else r.d
		var off: float = (r.d if f % 2 == 0 else r.w) / 2.0
		var n: int = r.nx if f % 2 == 0 else r.nz
		var fs := fb * Basis.from_scale(Vector3(L / (n * BAY), sy, 1))
		var mid := n / 2
		for k in n:
			var bp: Vector3 = r.center + fb.x * (-L / 2.0 + (k + 0.5) * L / n) + fb.z * off
			for fl in r.nf:
				var seed := _rng.randf()
				var y: float = r.y0 + fl * BAY * sy
				var xf := Transform3D(fs, Vector3(bp.x, y, bp.z))
				var data := Color(k * BAY + f * 40.0, fl * BAY, seed, st)
				var piece := "win"
				if seed < 0.07 and fl > 0:
					piece = "win_ac"
				if two and f == 0:
					if fl == 0:
						put("lobby_door" if k == mid else "lobby", Transform3D(fb * Basis.from_scale(Vector3(L / (n * BAY), r.h / 6.4, 1)), xf.origin), data)
					continue
				if f == 0:
					if fl == 0 and (front == "shop" or front == "reception"):
						if front == "reception":
							data.b = 3.0             # the glass shader shows a front desk instead of shelves
						piece = "shop_door" if k == mid else "shop"
						put(piece, xf, data, r.accent)
						var fy: float = y + BAY * sy
						put("fascia", Transform3D(fb * Basis.from_scale(Vector3(L / (n * BAY), 1, 1)), Vector3(bp.x, fy, bp.z)), data, r.accent)
						if r.awning != null:
							put("awning", Transform3D(fb * Basis.from_scale(Vector3(L / (n * BAY), 1, 1)), Vector3(bp.x, fy, bp.z)), data, r.awning)
						continue
					if fl == 0 and front == "door" and k == mid:
						piece = "door"
						if r.porch:
							put("porch", Transform3D(fb, xf.origin), data)
					if fl == 0 and front == "roller" and absf(-L / 2.0 + (k + 0.5) * L / n) < 3.6:
						piece = "roller"
					if fl == 0 and front == "garage":
						piece = "garage_front"
						xf.basis = fb * Basis.from_scale(Vector3(L / BAY, r.h / 2.9, 1))
					if fl == r.plain_floor:
						piece = "plain"
					if r.balc.has(Vector2i(k, fl)):
						piece = "french"
						put("balcony_plants" if seed < 0.4 else "balcony", Transform3D(fb, xf.origin), data,
							DOOR_COLS[int(seed * 50.0) % DOOR_COLS.size()])
					if r.fire == k and fl > 0:
						put("fire_escape", Transform3D(fb, xf.origin + Vector3.UP * 0.05), data)
				elif front == "garage":
					piece = "plain"
				put(piece, xf, data, DOOR_COLS[int(seed * 97.0) % DOOR_COLS.size()])
			if r.cornice:
				put("cornice", Transform3D(fb * Basis.from_scale(Vector3(L / (n * BAY), 1, 1)), Vector3(bp.x, r.y0 + r.h, bp.z)),
					Color(k * BAY + f * 40.0, r.nf * BAY, 0, st))
		var cp: Vector3 = r.center + fb.x * (L / 2.0 - 0.015) + fb.z * (off - 0.015)
		for fl in r.nf:
			if front == "garage" and fl > 0:
				break
			put("corner_stone" if r.stone else "corner", Transform3D(fb * Basis.from_scale(Vector3(1, sy, 1)), Vector3(cp.x, r.y0 + fl * BAY * sy, cp.z)),
				Color(f * 5.0, fl * BAY, 0, st))
		if r.cornice:
			put("cornice_end", Transform3D(fb, r.center + fb.x * (L / 2.0) + fb.z * off + Vector3.UP * (r.y0 + r.h - r.center.y)), Color(0, 9, 0, st))
		if (f == 1 or f == 3) and r.nf > 1:
			var pp: Vector3 = r.center + fb.x * (L / 2.0 - 0.45) + fb.z * (off + PROUD + 0.07)
			for fl in r.nf:
				put("pipe", Transform3D(Basis.from_scale(Vector3(1, sy, 1)), Vector3(pp.x, r.y0 + fl * BAY * sy, pp.z)), Color(0, 0, 0, 4))


func flush() -> void:
	if not ready:
		return
	for r in recs:
		_dress(r)
	for k in _inst:
		var e: Array = _inst[k]
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.use_custom_data = true
		m.mesh = _pieces[e[0]]
		m.instance_count = e[1].size()
		for i in e[1].size():
			m.set_instance_transform(i, e[1][i])
			m.set_instance_custom_data(i, e[2][i])
			m.set_instance_color(i, e[3][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = m
		mmi.visibility_range_end = RANGES.get(e[0], 130.0)
		mmi.visibility_range_end_margin = 8.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if e[0] in CASTERS:
			c.tree_shadows.append(mmi)
		root.add_child(mmi)
	_inst.clear()
	recs.clear()
