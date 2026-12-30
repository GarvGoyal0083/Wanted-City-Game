extends RefCounted




const Props := preload("res://scripts/props.gd")
const Layout := preload("res://scripts/city_layout.gd")
const Assets := preload("res://scripts/assets.gd")
const Veg := preload("res://scripts/vegetation.gd")
const Kit := preload("res://scripts/city_kit.gd")
const MM_CHUNK := 128.0

const SHOPS := ["Verano Deli", "Marisol Cafe", "Harbor Hardware", "Lucky 8 Laundry", "Coastline Books",
	"Pescado Fresco", "Neon Palms Bar", "Sunset Pharmacy", "Golden Wok", "Ortega Tires", "Salt & Pepper Diner",
	"Bluefin Sushi", "Pier 9 Pawn", "Cielo Salon", "Abuela's Tacos", "Disco Donuts", "Mr. Fixit", "Vinyl Vault",
	"Panaderia Luz", "Club Marea", "Gato Negro Cafe", "Two Moons Tattoo", "Tio Pepe Shoes", "La Brujita Herbs"]
const BEACH_SHOPS := ["Taco Tide", "Surf Shack", "Shell Yeah Gifts", "Brain Freeze Ice Cream", "Wet Socks Rentals",
	"Sandy Pants Bar", "Crab Shack Lola", "Kite Kingdom"]
const TOWERS := ["VERANO TRUST", "APEX TOWER", "OKTO MEDIA", "GLASSLINE", "HOTEL MIRADOR", "SOLARA", "NIMBUS CORP"]
const ADS := [
	["FIZZ-O SODA", "Now 40% more fizz. Doctors: \"please stop\""],
	["SUE ANYBODY!", "Gordo & Gordo, Lawyers. We never sleep."],
	["CRUNCHWAVE", "The breakfast cereal for pirates"],
	["VERANO MAPS", "Lost? Don't worry, we're lost too"],
	["BIGGER BURGER", "It's too big. You can't finish it."],
	["SMILE DENTAL", "We pull. You smile. Eventually."],
	["SUNBURN SPF 2", "For the bold. For the crispy."],
	["INSURE-O-MATIC", "Insurance for your insurance"],
	["ROBO-NANNY 3000", "Mostly safe around children"],
	["VOTE SANCHEZ", "He has a hat. What more do you want?"],
]

var c: Node3D
var rng := RandomNumberGenerator.new()
var _mm := { }
var _bodies := { }
var _labels: Node3D
var neon: Array[StandardMaterial3D] = []
var _corrugated: StandardMaterial3D
var _roof_tiles: StandardMaterial3D
var _concrete: StandardMaterial3D
var _shelter_glass: StandardMaterial3D
var _awnings: Array[Color] = []
var _shop_i := 0
var _ad_i := 0
var kit: RefCounted                     # the 3D building pieces made in Blender
var _krng := RandomNumberGenerator.new()  # its own random numbers, so the city layout stays the same


func build_all() -> void:
	rng.seed = 2024
	_labels = Node3D.new()
	_labels.name = "Signs"
	c.add_child(_labels)
	_make_materials()
	kit = Kit.new()
	kit.setup(c)
	_krng.seed = 4711
	_build_specials()
	_build_plaza()
	_build_docks_yard()
	_build_beach()
	_build_lookout()
	_build_construction()
	_fill_frontages()
	_fill_blocks()
	_street_furniture()
	_power_lines()
	_build_highway_props()
	_build_riverside()
	_hill_trees()


func set_night(n: float) -> void:
	for m in neon:
		m.emission_energy_multiplier = 0.5 + n * 4.5
	if kit:
		kit.set_night(n)




func _make_materials() -> void:
	for col in [Color(1.0, 0.2, 0.6), Color(0.2, 0.9, 1.0), Color(1.0, 0.55, 0.1), Color(0.5, 1.0, 0.3), Color(0.7, 0.35, 1.0)]:
		var m := StandardMaterial3D.new()
		m.albedo_color = col * 0.6
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 1.0
		neon.append(m)

	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for x in 64:
		var v := 0.6 + 0.4 * sin(x / 64.0 * TAU * 4.0)
		for y in 64:
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	_corrugated = StandardMaterial3D.new()
	_corrugated.albedo_texture = ImageTexture.create_from_image(img)
	_corrugated.albedo_color = Color(0.55, 0.6, 0.62)
	_corrugated.metallic = 0.55
	_corrugated.roughness = 0.5
	_corrugated.uv1_scale = Vector3(4, 4, 1)
	_roof_tiles = StandardMaterial3D.new()
	_roof_tiles.albedo_color = Color(0.55, 0.25, 0.18)
	_roof_tiles.albedo_texture = c.mats.roof.albedo_texture
	_roof_tiles.roughness = 0.85
	_roof_tiles.uv1_scale = Vector3(2, 2, 1)
	_concrete = c.mats.curb
	_shelter_glass = StandardMaterial3D.new()
	_shelter_glass.albedo_color = Color(0.7, 0.85, 0.9, 0.3)
	_shelter_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shelter_glass.roughness = 0.05
	_shelter_glass.metallic = 0.2
	_awnings = [Color(0.75, 0.15, 0.15), Color(0.1, 0.45, 0.3), Color(0.15, 0.3, 0.6), Color(0.85, 0.6, 0.1),
		Color(0.5, 0.2, 0.5), Color(0.9, 0.9, 0.85)]




func mm(key: String, xf: Transform3D, col := Color.WHITE) -> void:

	var ch := 320.0 if key.begins_with("hill_tree") else MM_CHUNK
	var k := "%s|%d|%d" % [key, floori(xf.origin.x / ch), floori(xf.origin.z / ch)]
	if not _mm.has(k):
		_mm[k] = [key, [], []]
	_mm[k][1].append(xf)
	_mm[k][2].append(col)


func label(text: String, pos: Vector3, col: Color, size: int, yaw: float, range_end := 110.0, px := 0.012) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 10
	l.position = pos
	l.rotation.y = yaw
	l.visibility_range_end = range_end
	l.double_sided = false
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_labels.add_child(l)
	return l


func _body(p: Vector3) -> StaticBody3D:
	var k := Vector2i(floori(p.x / 96.0), floori(p.z / 96.0))
	if not _bodies.has(k):
		var b := StaticBody3D.new()
		c.add_child(b)
		_bodies[k] = b
	return _bodies[k]


func collide_box(xf: Transform3D, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf
	_body(xf.origin).add_child(cs)


func collide_cyl(p: Vector3, r: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	cs.shape = shape
	cs.position = p + Vector3.UP * h / 2.0
	_body(p).add_child(cs)


func _base_y(center: Vector3, yaw: float, w: float, d: float) -> float:
	var ax := Vector3(cos(yaw), 0, -sin(yaw)) * w / 2.0
	var az := Vector3(sin(yaw), 0, cos(yaw)) * d / 2.0
	var lo := INF
	for p in [center, center + ax + az, center + ax - az, center - ax + az, center - ax - az]:
		lo = minf(lo, c.ground_y(p.x, p.z))
	return lo



func building(center: Vector3, yaw: float, w: float, d: float, h: float, facade: Material,
		roof: Material = null, map_col := Color(0.5, 0.5, 0.52)) -> float:
	var y0 := _base_y(center, yaw, w, d)
	var b := Basis(Vector3.UP, yaw)
	var bury := 1.2
	var mid := Vector3(center.x, y0 + (h - bury) / 2.0, center.z)
	var style: int = c.mats.facades_hq.find(facade)
	if kit.ready and style >= 0:
		kit.fit_box(center, yaw, w, d, y0, h, bury, facade, roof if roof else c.mats.roof)
		kit.wall(center, yaw, w, d, y0, h, style)
	else:
		kit.last = { }
		c.batch.box(Transform3D(b, mid), Vector3(w, h + bury, d), facade, roof if roof else c.mats.roof, 0, Color.WHITE, false, y0)
	collide_box(Transform3D(b, mid), Vector3(w, h + bury, d))
	var ax := Vector3(cos(yaw), 0, -sin(yaw)) * w / 2.0
	var az := Vector3(sin(yaw), 0, cos(yaw)) * d / 2.0
	var p2 := Vector2(center.x, center.z)
	c.map_buildings.append([PackedVector2Array([p2 + Vector2(ax.x + az.x, ax.z + az.z), p2 + Vector2(ax.x - az.x, ax.z - az.z),
		p2 + Vector2(-ax.x - az.x, -ax.z - az.z), p2 + Vector2(-ax.x + az.x, -ax.z + az.z)]), map_col])
	return y0


func _front(center: Vector3, yaw: float, d: float) -> Vector3:
	return center + Vector3(sin(yaw), 0, cos(yaw)) * d / 2.0


func _local(center: Vector3, yaw: float, lx: float, ly: float, lz: float) -> Vector3:
	return center + Vector3(cos(yaw), 0, -sin(yaw)) * lx + Vector3.UP * ly + Vector3(sin(yaw), 0, cos(yaw)) * lz


func _shopfront(center: Vector3, yaw: float, w: float, d: float, y0: float, name: String, awning: bool, neon_strip: bool) -> void:
	var b := Basis(Vector3.UP, yaw)
	var k3: bool = kit.ready and not kit.last.is_empty()
	if k3:
		kit.last.front = "shop"
	c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + 1.7, d / 2.0 + (0.02 if k3 else 0.06))), Vector3(w - 1.0, 3.2, 0.14), c.mats.storefront, null, 1)
	c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + 3.55, d / 2.0 + 0.12)), Vector3(w - 0.4, 0.5, 0.25), c.mats.metal_dark, null, 1)
	if awning:
		var col: Color = _awnings[rng.randi() % _awnings.size()]
		var ab := b * Basis(Vector3.RIGHT, 0.3)
		if k3:
			kit.last.awning = Color(col.r * 0.75, col.g * 0.75, col.b * 0.75)
		else:
			c.batch.box(Transform3D(ab, _local(center, yaw, 0, y0 + 3.05, d / 2.0 + 0.85)), Vector3(w * 0.85, 0.12, 1.7), c.mats.painted, null, 1, col)
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var front := _local(center, yaw, 0, y0, d / 2.0)
	if name != "":
		c.shop_spots.append({ "pos": front + fwd * 1.0, "yaw": yaw, "name": name })
	if name.contains("Cafe") or name.contains("Panaderia") or name.contains("Deli"):
		_cafe(front, yaw, w)
	if name != "":
		var col2 := Color.from_hsv(rng.randf(), 0.45, 1.0)
		if k3:
			# The name sits on the sign board above the window.
			var sign := label(name, _local(center, yaw, 0, y0 + kit.last.h / kit.last.nf + 0.36, d / 2.0 + 0.36), col2.lerp(Color(1.0, 0.97, 0.9), 0.55), 64, yaw, 110.0, 0.0082)
			sign.outline_size = 4
		else:
			label(name, _local(center, yaw, 0, y0 + 4.35, d / 2.0 + 0.2), col2, 64, yaw, 90.0)
		if neon_strip:
			var tube: StandardMaterial3D = neon[rng.randi() % neon.size()]
			c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + (kit.last.h / kit.last.nf + 0.69 if k3 else 3.85), d / 2.0 + (0.40 if k3 else 0.27))), Vector3(minf(w - 1.0, name.length() * 0.42), 0.08, 0.06),
				tube, null, 1)
			c.neon_light(_local(center, yaw, 0, y0 + 3.6, d / 2.0 + 1.3), tube.emission)


## Small tables with chairs and sun umbrellas in front of a cafe. The chairs are places to sit.
func _cafe(front: Vector3, yaw: float, w: float) -> void:
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var n := 2 if w < 13.0 else 3
	for i in n:
		var t := front + fwd * 1.05 + right * (i - (n - 1) / 2.0) * minf(2.6, (w - 2.0) / n)
		mm("cafe_table", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), t))
		if i % 2 == 0:
			mm("cafe_parasol", Transform3D(Basis(), t))
		if rng.randf() < 0.6:
			mm("cafe_cup", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), t + Vector3.UP * 0.745 + right * 0.12))
		for sd in [-1.0, 1.0]:
			var at: Vector3 = t + right * sd * 0.58
			var cy: float = atan2(-right.x * sd, -right.z * sd)       # the chair looks at the table
			mm("cafe_chair", Transform3D(Basis(Vector3.UP, cy), at))
			c.cafe_seats.append({ "pos": at, "yaw": cy, "table": t })


func _next_shop(list: Array) -> String:
	_shop_i += 1
	return list[(_shop_i * 7) % list.size()]





func _fill_frontages() -> void:
	for e in c.edges.size():
		var ed: Dictionary = c.edges[e]
		if ed.kind == "highway" or ed.kind == "alley":
			continue
		for side in [-1.0, 1.0]:
			var s: float = 1.0
			var s_end: float = ed.len - 1.0
			while s < s_end:
				var at := _at(ed, s)
				var n: Vector3 = c.right_of(at[1]) * side
				var probe: Vector3 = at[0] + n * (ed.w / 2.0 + ed.sw + 10.0)
				var dist: int = c.district_at(probe)
				var st := _style(dist, ed)
				var W: float = minf(st.w, s_end - s)
				if W < 7.0 or st.w > 500.0:
					break
				var placed := 0.0
				for combo in [[W, st.d], [W, st.d * 0.7], [W * 0.6, st.d], [W * 0.6, st.d * 0.65], [W * 0.45, st.d * 0.5]]:
					var cw: float = combo[0]
					var cd: float = combo[1]
					if cw < 7.0:
						continue
					var mid := _at(ed, s + cw / 2.0)
					var nn: Vector3 = c.right_of(mid[1]) * side
					var center: Vector3 = mid[0] + nn * (ed.w / 2.0 + ed.sw + st.setback + cd / 2.0)
					var yaw := atan2(-nn.x, -nn.z)
					if c.occ_rect(center, yaw, cw, cd, true, 0.2):
						c.occ_rect(center, yaw, cw, cd, false, 0.5)
						_make_building(dist, center, yaw, cw, cd, ed, nn, mid[0])
						placed = cw
						break
				s += (placed + st.gap) if placed > 0.0 else 3.0




func _fill_blocks() -> void:
	var z := -230.0
	while z < 140.0:
		var x := -110.0
		while x < 225.0:
			var p := Vector3(x + rng.randf_range(-1.5, 1.5), 0, z + rng.randf_range(-1.5, 1.5))
			var dist: int = c.district_at(p)
			if (dist == 0 or dist == 1) and c.occ_free(p):
				var near: Dictionary = c.nearest_road(p, false)
				if near.e >= 0 and near.dist < 45.0:
					var d: Vector3 = c.edge_dir(near.e, true, near.i if near.fwd else c.pt_count(near.e) - 1 - near.i)
					var yaw := atan2(d.x, d.z)
					var W := 12.0 if dist == 0 else 8.0
					var D := 12.0 if dist == 0 else 10.0
					if c.occ_rect(p, yaw, W, D, true, 0.3):
						c.occ_rect(p, yaw, W, D, false, 0.6)
						if dist == 0 and c.hq(p):
							_downtown_hq(p, yaw, W, D, false)
						elif dist == 0:
							var h := snappedf(rng.randf_range(20.0, 56.0), 4.0)
							var y0 := building(p, yaw, W, D, h, c.mats.facades_uv[[6, 7, 8, 9][rng.randi() % 4]], null, Color(0.55, 0.56, 0.6))
							_roof_clutter(p, yaw, W, D, y0 + h)
						elif c.hq(p):
							_apartment(p, yaw, W, D, rng.randi_range(2, 3), false, true)
						else:
							building(p, yaw, W, D, rng.randi_range(2, 3) * 4.0, c.mats.facades_uv[[0, 1, 2, 3][rng.randi() % 4]], null, Color(0.62, 0.5, 0.45))
			x += 7.0
		z += 7.0


func _at(ed: Dictionary, s: float) -> Array:
	var C: PackedFloat32Array = ed.cum
	var P: PackedVector3Array = ed.pts
	var i := 0
	while i < C.size() - 2 and C[i + 1] < s:
		i += 1
	var t := clampf((s - C[i]) / maxf(C[i + 1] - C[i], 0.001), 0.0, 1.0)
	var p := P[i].lerp(P[i + 1], t)
	var d := P[i + 1] - P[i]
	d.y = 0
	return [p, d.normalized()]


func _style(dist: int, ed: Dictionary) -> Dictionary:
	match dist:
		0:
			return { "w": snappedf(rng.randf_range(14.0, 24.0), 4.0), "d": rng.randf_range(14.0, 20.0), "setback": 1.2, "gap": rng.randf_range(0.5, 3.0) }
		1:
			return { "w": [8.0, 8.0, 12.0][rng.randi() % 3], "d": rng.randf_range(10.0, 14.0), "setback": 1.0, "gap": rng.randf_range(0.0, 1.0) }
		2:
			return { "w": rng.randf_range(24.0, 40.0), "d": rng.randf_range(16.0, 24.0), "setback": 4.0, "gap": rng.randf_range(6.0, 12.0) }
		3:
			return { "w": rng.randf_range(9.0, 13.0), "d": rng.randf_range(7.0, 9.0), "setback": 1.0, "gap": rng.randf_range(3.0, 7.0) }
		5:
			return { "w": 999.0, "d": 1.0, "setback": 0.0, "gap": 0.0 }
	return { "w": rng.randf_range(13.0, 17.0), "d": rng.randf_range(7.5, 9.5), "setback": 7.0, "gap": rng.randf_range(2.0, 5.0) }


func _make_building(dist: int, center: Vector3, yaw: float, W: float, D: float, ed: Dictionary, n: Vector3, road_p: Vector3) -> void:
	var F: Array = c.mats.facades_uv
	if dist == 0 and c.hq(center):
		_downtown_hq(center, yaw, W, D, true)
		return
	if dist == 1 and c.hq(center):
		_apartment(center, yaw, W, D, rng.randi_range(2, 4), true, true)
		return
	if dist == 3 and c.hq(center):
		var bh := 3.2 if rng.randf() < 0.6 else 6.4
		var FH: Array = c.mats.facades_hq
		var by0 := building(center, yaw, W, D, bh, FH[[0, 1, 2, 5][rng.randi() % 4]], c.mats.roof, Color(0.75, 0.68, 0.55))
		c.batch.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(center.x, by0 + bh + 0.25, center.z)), Vector3(W + 0.3, 0.5, D + 0.3), c.mats.curb_hq, c.mats.roof, 1)
		if kit.ready:
			kit.last.cornice = bh > 4.0
		_shopfront(center, yaw, W, D, by0, _next_shop(BEACH_SHOPS), true, true)
		return
	match dist:
		0:
			var core := 1.0 - clampf(Vector2(center.x + 40.0, center.z - 10.0).length() / 140.0, 0.0, 0.8)
			var h := snappedf(rng.randf_range(24.0, 44.0) + rng.randf_range(0.0, 60.0) * core, 4.0)
			var fac: Material = F[[6, 7, 8, 9, 8, 9][rng.randi() % 6]]
			var y0 := building(center, yaw, W, D, h, fac, null, Color(0.55, 0.56, 0.6))
			if rng.randf() < 0.4 and h > 40.0:
				var h2 := snappedf(h * rng.randf_range(0.25, 0.5), 4.0)
				var cb := Transform3D(Basis(Vector3.UP, yaw), Vector3(center.x, y0 + h + h2 / 2.0, center.z))
				c.batch.box(cb, Vector3(W * 0.65, h2, D * 0.65), F[[8, 9, 6][rng.randi() % 3]], null, 0)
				collide_box(cb, Vector3(W * 0.65, h2, D * 0.65))
				h += h2
			_roof_clutter(center, yaw, W, D, y0 + h)
			if rng.randf() < 0.55:
				_shopfront(center, yaw, W, D, y0, _next_shop(SHOPS) if rng.randf() < 0.5 else "", false, true)
			if h > 70.0 and rng.randf() < 0.6:
				label(TOWERS[rng.randi() % TOWERS.size()], _local(center, yaw, 0, y0 + h - 3.0, D / 2.0 + 0.2),
					Color(0.85, 0.95, 1.0), 220, yaw, 600.0, 0.02)
		1:
			var floors := rng.randi_range(2, 4)
			var h := floors * 4.0
			var fac: Material = F[[0, 1, 0, 1, 2, 3, 4][rng.randi() % 7]]
			var y0 := building(center, yaw, W, D, h, fac, null, Color(0.62, 0.5, 0.45))
			var b := Basis(Vector3.UP, yaw)
			c.batch.box(Transform3D(b, Vector3(center.x, y0 + h + 0.3, center.z)), Vector3(W + 0.4, 0.6, D + 0.4), c.mats.curb, null, 1)
			_shopfront(center, yaw, W, D, y0, _next_shop(SHOPS), true, rng.randf() < 0.75)
			if floors >= 3 and rng.randf() < 0.5:
				for k in range(1, floors):
					c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + k * 4.0 + 0.1, D / 2.0 + 0.6)), Vector3(W * 0.5, 0.15, 1.2), c.mats.curb, null, 1)
					c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + k * 4.0 + 0.6, D / 2.0 + 1.15)), Vector3(W * 0.5, 0.9, 0.05), c.mats.metal_dark, null, 1)
		2:
			var h := rng.randf_range(9.0, 12.0)
			var y0 := building(center, yaw, W, D, h, _corrugated, c.mats.roof, Color(0.45, 0.5, 0.52))
			var b := Basis(Vector3.UP, yaw)
			for k in 2:
				var lx := (k - 0.5) * W * 0.45
				c.batch.box(Transform3D(b, _local(center, yaw, lx, y0 + 2.6, D / 2.0 + 0.05)), Vector3(5.0, 5.2, 0.12), c.mats.metal_dark, null, 1)
				if c.hq(center) and rng.randf() < 0.5:
					graffiti(_local(center, yaw, lx, y0 + 1.6, D / 2.0 + 0.13), yaw, 1.6)
				c.lamp_light(_local(center, yaw, lx, y0 + 6.2, D / 2.0 + 1.0), 1.6, 12.0)
				mm("lamp_bulb", Transform3D(b, _local(center, yaw, lx, y0 + 6.0, D / 2.0 + 0.4)))
			label(["PACIFICA SHIPPING", "HARBOR FREIGHT CO.", "WAREHOUSE %d" % rng.randi_range(2, 19), "COLD STORAGE", "VERANO FISH CO."][rng.randi() % 5],
				_local(center, yaw, 0, y0 + h - 1.6, D / 2.0 + 0.1), Color(0.95, 0.95, 0.9), 120, yaw, 160.0)
		3:
			var h := 4.0 if rng.randf() < 0.6 else 8.0
			var fac: Material = F[2 + rng.randi() % 4]
			var y0 := building(center, yaw, W, D, h, fac, null, Color(0.75, 0.68, 0.55))
			_shopfront(center, yaw, W, D, y0, _next_shop(BEACH_SHOPS), true, true)
		_:
			_house(center, yaw, W, D, ed, n, road_p)





func _downtown_hq(center: Vector3, yaw: float, W: float, D: float, street: bool) -> void:
	var core := 1.0 - clampf(Vector2(center.x + 40.0, center.z - 10.0).length() / 140.0, 0.0, 1.0)
	var roll := rng.randf()
	if core > 0.55 and roll < 0.75:
		_glass_tower(center, yaw, W, D, core, street)
	elif street and roll > 0.82 and W >= 16.0:
		_retail(center, yaw, W, D)
	else:
		_apartment(center, yaw, W, D, rng.randi_range(4, 8), street)


func _glass_tower(center: Vector3, yaw: float, W: float, D: float, core: float, street: bool) -> void:
	var T: Array = c.mats.towers_hq
	var fac: Material = T[rng.randi() % T.size()]
	var h := snappedf(rng.randf_range(28.0, 44.0) + rng.randf_range(0.0, 50.0) * core, 3.2)
	var b := Basis(Vector3.UP, yaw)

	var y0 := building(center, yaw, W, D, 6.4, c.mats.facades_hq[4], null, Color(0.55, 0.58, 0.64))
	var tw := W - 1.2
	var td := D - 1.2
	var mid := Vector3(center.x, y0 + 6.4 + (h - 6.4) / 2.0, center.z)
	if kit.ready:
		kit.last.front = "lobby" if street else "door"
		kit.last.cornice = true
		kit.fit_box(center, yaw, tw, td, y0 + 6.4, h - 6.4, 0.0, fac, c.mats.roof)
		kit.tower(center, yaw, tw, td, y0 + 6.4, h - 6.4, T.find(fac))
	else:
		c.batch.box(Transform3D(b, mid), Vector3(tw, h - 6.4, td), fac, c.mats.roof, 0)
	collide_box(Transform3D(b, mid), Vector3(tw, h - 6.4, td))
	var top := y0 + h
	if rng.randf() < 0.4 and h > 50.0:
		var h2 := snappedf(h * rng.randf_range(0.15, 0.3), 3.2)
		var cb := Transform3D(b, Vector3(center.x, top + h2 / 2.0, center.z))
		if kit.ready:
			kit.fit_box(center, yaw, tw * 0.65, td * 0.65, top, h2, 0.0, fac, c.mats.roof)
			kit.tower(center, yaw, tw * 0.65, td * 0.65, top, h2, T.find(fac))
		else:
			c.batch.box(cb, Vector3(tw * 0.65, h2, td * 0.65), fac, c.mats.roof, 0)
		collide_box(cb, Vector3(tw * 0.65, h2, td * 0.65))
		top += h2

	c.batch.box(Transform3D(b, Vector3(center.x, top + 0.6, center.z)), Vector3(tw * 0.9, 1.2, td * 0.9), c.mats.metal_light, c.mats.roof, 1)
	if rng.randf() < 0.4:
		c.batch.box(Transform3D(b, Vector3(center.x, top + 5.0, center.z)), Vector3(0.25, 8.0, 0.25), c.mats.metal_dark, null, 1)
	_roof_clutter(center, yaw, tw * 0.8, td * 0.8, top + 1.2)
	if street and kit.ready:
		# Far away a dark strip stands in for the tall lobby windows.
		c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + 2.9, D / 2.0 + 0.03)), Vector3(W * 0.9, 5.2, 0.06), c.mats.storefront, null, 1)
	elif street:

		c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + 2.2, D / 2.0 + 0.06)), Vector3(W * 0.6, 4.0, 0.14), c.mats.storefront, null, 1)
		c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + 4.4, D / 2.0 + 1.2)), Vector3(W * 0.7, 0.25, 2.4), c.mats.metal_light, c.mats.metal_light, 1)
	if street:
		if h > 70.0 and rng.randf() < 0.6:
			label(TOWERS[rng.randi() % TOWERS.size()], _local(center, yaw, 0, top - 3.0, td / 2.0 + 0.45),
				Color(0.85, 0.95, 1.0), 220, yaw, 600.0, 0.02)


func _apartment(center: Vector3, yaw: float, W: float, D: float, floors: int, street: bool, old_town := false) -> void:
	var FH: Array = c.mats.facades_hq
	var fac: Material = FH[rng.randi() % FH.size()] if not old_town else FH[[0, 1, 2, 3, 5][rng.randi() % 5]]
	var h := floors * 3.2
	var y0 := building(center, yaw, W, D, h, fac, c.mats.roof, Color(0.7, 0.62, 0.55))
	var b := Basis(Vector3.UP, yaw)
	var bays := int(W / 3.2)

	var rail_glass := rng.randf() < 0.5
	if kit.ready:
		kit.last.stone = _krng.randf() < (0.55 if old_town else 0.35)
		if not old_town and floors >= 4 and _krng.randf() < 0.6:
			kit.last.fire = kit.last.nx - 1        # an iron fire escape on the last row of windows
	var start := 2 if street else 1
	for f in range(start, floors):
		for k in bays:
			if (k + f) % 2 == 1 and rng.randf() < 0.85:
				continue
			var lx := -W / 2.0 + 1.6 + k * 3.2
			if absf(lx) > W / 2.0 - 1.4:
				continue
			if kit.ready:
				var kb := mini(k, kit.last.nx - 1)
				if kb != kit.last.fire:
					kit.last.balc[Vector2i(kb, f)] = true
				continue
			var fy := y0 + f * 3.2
			c.batch.box(Transform3D(b, _local(center, yaw, lx, fy + 0.08, D / 2.0 + 0.6)), Vector3(2.6, 0.16, 1.2), c.mats.curb_hq, c.mats.sidewalk_hq, 1, Color.WHITE, true)
			var rm: Material = c.mats.balcony_glass if rail_glass else c.mats.metal_dark
			c.batch.box(Transform3D(b, _local(center, yaw, lx, fy + 0.65, D / 2.0 + 1.18)), Vector3(2.6, 1.0, 0.04), rm, null, 1)
			c.batch.box(Transform3D(b, _local(center, yaw, lx, fy + 1.17, D / 2.0 + 1.18)), Vector3(2.66, 0.05, 0.08), c.mats.metal_dark, null, 1)
			for sx in [-1.3, 1.3]:
				c.batch.box(Transform3D(b, _local(center, yaw, lx + sx, fy + 0.65, D / 2.0 + 0.9)), Vector3(0.04, 1.0, 0.6), rm, null, 1)
	if floors <= 5:

		var roof_mat: Material = c.mats.roof_clay if rng.randf() < 0.6 else c.mats.roof_grey
		var rh := clampf(D * 0.3, 2.2, 4.0)
		c.batch.gable(Transform3D(b, Vector3(center.x, y0 + h - 1.2 + 1.2, center.z)), Vector3(W + (1.1 if kit.ready else 0.6), rh, D + (1.3 if kit.ready else 0.8)), roof_mat, _gable_wall(fac), 0)
		for k in rng.randi_range(1, 2):
			var cp := _local(center, yaw, rng.randf_range(-W / 3.0, W / 3.0), y0 + h + rh * 0.6, rng.randf_range(-D / 5.0, D / 5.0))
			if kit.ready:
				kit.put("chimney", Transform3D(b.scaled(Vector3(1, (rh * 0.9 + 0.8) / 2.0, 1)), cp - Vector3.UP * (rh * 0.45 + 0.4)), Color(0, 5, 0, 3), Color(0.5, 0.22, 0.14))
			else:
				c.batch.box(Transform3D(b, cp), Vector3(0.7, rh * 0.9 + 0.8, 0.7), c.mats.facades_hq[3], c.mats.metal_dark, 1)
	else:
		if kit.ready:
			kit.last.cornice = true
			if W > 10.0 and D > 10.0:
				kit.put("roof_stairs", Transform3D(b, _local(center, yaw, -W / 4.0, y0 + h, -D / 5.0)), Color(0, 5, 0, kit.last.style))
		c.batch.box(Transform3D(b, Vector3(center.x, y0 + h + 0.3, center.z)), Vector3(W + 0.2, 0.6, D + 0.2), c.mats.curb_hq, c.mats.roof, 1)
		_roof_clutter(center, yaw, W, D, y0 + h)
		if rng.randf() < 0.5:
			var tp := _local(center, yaw, W / 4.0, y0 + h + 2.5, -D / 4.0)
			mm("water_tank", Transform3D(b, tp))
	if old_town and rng.randf() < 0.3:
		var gz := rng.randf_range(-D / 4.0, D / 4.0)
		if kit.ready:                        # on the wall between two windows, not across the glass
			gz = -D / 2.0 + clampi(roundi((gz + D / 2.0) / D * kit.last.nz), 1, maxi(1, kit.last.nz - 1)) * D / kit.last.nz
		graffiti(_local(center, yaw, W / 2.0 + (0.24 if kit.ready else 0.03), y0 + 1.5, gz), yaw + PI / 2.0, 0.62 if kit.ready else 1.0)
	if street:
		if rng.randf() < 0.7:
			_shopfront(center, yaw, W, D, y0, _next_shop(SHOPS) if rng.randf() < 0.7 else "", rng.randf() < 0.6, rng.randf() < 0.4)
		else:
			if kit.ready:
				kit.last.front = "door"
			else:
				c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + 1.2, D / 2.0 + 0.05)), Vector3(1.6, 2.4, 0.1), c.mats.storefront, null, 1)
			for sx in [-1.0, 1.0]:
				var hp := _local(center, yaw, sx * (W / 4.0 + 1.0), y0 + 0.45, D / 2.0 + 0.6)
				mm("hedge", Transform3D(b.scaled(Vector3(W / 2.0 - 2.5, 1, 1)), hp))



func _retail(center: Vector3, yaw: float, W: float, D: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var h := 7.0
	var y0 := building(center, yaw, W, D, h, c.mats.facades_hq[[0, 4, 5][rng.randi() % 3]], c.mats.roof, Color(0.8, 0.7, 0.55))
	if kit.ready:
		kit.last.front = "shop"
		kit.last.plain_floor = 1
		kit.last.cornice = true
	var shops := maxi(2, int(W / 8.0))
	var sw := W / shops
	for k in shops:
		var lx := -W / 2.0 + sw * (k + 0.5)
		c.batch.box(Transform3D(b, _local(center, yaw, lx, y0 + 1.9, D / 2.0 + 0.06)), Vector3(sw - 0.8, 3.6, 0.14), c.mats.storefront, null, 1)
		label(_next_shop(SHOPS), _local(center, yaw, lx, y0 + (5.2 if kit.ready else 4.6), D / 2.0 + 0.25), Color(1, 1, 0.92), 56, yaw, 90.0, 0.01)
	var awn: Color = _awnings[rng.randi() % _awnings.size()]
	c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + (4.5 if kit.ready else 4.0), D / 2.0 + 1.4)), Vector3(W, 0.2, 2.8), c.mats.painted, c.mats.painted, 1, awn)
	for k in shops + 1:
		c.batch.box(Transform3D(b, _local(center, yaw, -W / 2.0 + k * sw, y0 + (2.25 if kit.ready else 2.0), D / 2.0 + 2.6)), Vector3(0.15, 4.5 if kit.ready else 4.0, 0.15), c.mats.metal_light, null, 1)
	c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + h + (1.3 if kit.ready else 0.4), D / 2.0 - 0.3)), Vector3(W * 0.6, 1.6, 0.3), c.mats.painted, null, 1, Color(0.95, 0.95, 0.92))
	label(["VERANO PLAZA SHOPS", "BAYSIDE CENTER", "PALM COURT MALL"][rng.randi() % 3], _local(center, yaw, 0, y0 + h + (1.3 if kit.ready else 0.4), D / 2.0 - 0.1),
		Color(0.85, 0.2, 0.15), 110, yaw, 220.0, 0.012)


func _roof_clutter(center: Vector3, yaw: float, w: float, d: float, top: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	for i in rng.randi_range(1, 3):
		var p := _local(center, yaw, rng.randf_range(-w / 3, w / 3), top + 0.6, rng.randf_range(-d / 3, d / 3))
		var sz := Vector3(rng.randf_range(1.5, 3.0), 1.2, rng.randf_range(1.5, 3.0))
		if kit.ready:
			kit.put("roof_ac", Transform3D(b.scaled_local(Vector3(sz.x / 2.4, 1.1, sz.z / 1.9)), p - Vector3.UP * 0.6))
			kit.put("roof_vent", Transform3D(b, p + b.x * (sz.x / 2.0 + 0.5) - Vector3.UP * 0.6))
		else:
			c.batch.box(Transform3D(b, p), sz, c.mats.metal_light, null, 1)
	if rng.randf() < 0.3:
		c.batch.box(Transform3D(b, _local(center, yaw, w / 4, top + 3.0, -d / 4)), Vector3(0.2, 6.0, 0.2), c.mats.metal_dark, null, 1)



func _house(center: Vector3, yaw: float, W: float, D: float, ed: Dictionary, n: Vector3, road_p: Vector3) -> void:
	var F: Array = c.mats.facades_uv
	var hw := W * rng.randf_range(0.55, 0.7)
	var floors := 1 if rng.randf() < 0.65 else 2
	var h := 3.6 * floors
	var hc := _local(center, yaw, (W - hw) / 2.0 - 0.5 if rng.randf() < 0.5 else -(W - hw) / 2.0 + 0.5, 0, 0)
	var hq: bool = c.hq(center)
	if hq:
		h = 3.2 * floors
	var wall: Material = F[2 + rng.randi() % 4] if not hq else c.mats.facades_hq[[0, 1, 2, 5, 0][rng.randi() % 5]]
	var y0 := building(hc, yaw, hw, D, h, wall, null, Color(0.75, 0.7, 0.62))
	if hq and kit.ready:
		kit.last.front = "door"
		kit.last.porch = true
	var roof_mat: Material = _roof_tiles if rng.randf() < 0.6 else c.mats.roof
	if hq:
		roof_mat = c.mats.roof_clay if rng.randf() < 0.6 else c.mats.roof_grey
	c.batch.gable(Transform3D(Basis(Vector3.UP, yaw), Vector3(hc.x, y0 + h, hc.z)), Vector3(hw + (1.1 if hq and kit.ready else 0.6), 2.2, D + (1.3 if hq and kit.ready else 0.8)), roof_mat, _gable_wall(wall) if hq else F[2], 0)
	var b := Basis(Vector3.UP, yaw)

	if not (hq and kit.ready):
		c.batch.box(Transform3D(b, _local(hc, yaw, 0, y0 + 1.1, D / 2.0 + 0.04)), Vector3(1.0, 2.1, 0.08), c.mats.metal_dark, null, 1)
	if not (hq and kit.ready):
		mm("lamp_bulb", Transform3D(b.scaled(Vector3(0.5, 0.5, 0.5)), _local(hc, yaw, 0.9, y0 + 2.4, D / 2.0 + 0.1)))

	var drive_x := -(hc - center).dot(Vector3(cos(yaw), 0, -sin(yaw)))
	drive_x = clampf(signf(drive_x) * (hw / 2.0 + 1.6), -W / 2.0 + 1.5, W / 2.0 - 1.5) if absf(drive_x) > 0.1 else W / 2.0 - 1.5
	if hq:

		var gp := _local(center, yaw, drive_x, 0, D / 2.0 - 3.2)
		var gy := building(gp, yaw, 3.2, 6.0, 2.9, wall, c.mats.roof, Color(0.7, 0.66, 0.6))
		if kit.ready:
			kit.last.front = "garage"
		mm("garage_door", Transform3D(b, _local(gp, yaw, 0, gy + 1.1, 3.03)), Color.from_hsv(rng.randf(), 0.08, rng.randf_range(0.7, 0.95)))
		if rng.randf() < 0.2:
			graffiti(_local(gp, yaw, 0, gy + 1.15, 3.07), yaw, 0.9)
	var front_gap: float = 7.0
	var dz0 := D / 2.0
	var dz1 := D / 2.0 + front_gap
	var corners := [_local(center, yaw, drive_x - 1.4, 0, dz0 - 2.0), _local(center, yaw, drive_x + 1.4, 0, dz0 - 2.0),
		_local(center, yaw, drive_x + 1.4, 0, dz1), _local(center, yaw, drive_x - 1.4, 0, dz1)]
	for k in 4:
		corners[k].y = c.ground_y(corners[k].x, corners[k].z) + 0.05
	c.batch.quad(corners[0], corners[1], corners[2], corners[3], Vector3.UP,
		[Vector2(0, 0), Vector2(1, 0), Vector2(1, 2), Vector2(0, 2)], c.mats.sidewalk, 1)

	var x := -W / 2.0 + 0.3
	while x < W / 2.0 - 0.3:
		if absf(x - drive_x) > 1.8:
			var p := _local(center, yaw, x, 0, dz1 - 0.4)
			p.y = c.ground_y(p.x, p.z) + 0.45
			mm("picket", Transform3D(b, p))
		x += 0.45
	var rail_mid := _local(center, yaw, 0, 0, dz1 - 0.4)
	rail_mid.y = c.ground_y(rail_mid.x, rail_mid.z) + 0.7
	mm("picket_rail", Transform3D(b.scaled(Vector3(W - 0.6, 1, 1)), rail_mid))
	var mb := _local(center, yaw, drive_x + 2.2, 0, dz1)
	mb.y = c.ground_y(mb.x, mb.z)
	mm("mailbox_post", Transform3D(b, mb + Vector3.UP * 0.55))
	mm("mailbox", Transform3D(b, mb + Vector3.UP * 1.15), Color.from_hsv(rng.randf(), 0.5, 0.6))

	if rng.randf() < 0.7:
		var tp := _local(center, yaw, -drive_x * 0.8, 0, dz0 + 3.5)
		if c.occ_free(tp):
			tp.y = c.ground_y(tp.x, tp.z)
			tree(tp, rng.randf_range(0.9, 1.3))




func _build_specials() -> void:
	var M = c.mats

	var F_hq: Array = [M.facades_hq[3], M.facades_hq[3], M.facades_hq[0], M.facades_hq[1], M.facades_hq[2], M.facades_hq[5],
		M.facades_hq[4], M.facades_hq[4], M.towers_hq[0], M.towers_hq[1]]
	for kind in c.specials:
		var f: Dictionary = c.specials[kind]
		var center: Vector3 = f.center
		var F: Array = F_hq if c.hq(center) else c.mats.facades_uv
		var yaw: float = f.yaw
		var b := Basis(Vector3.UP, yaw)
		var W: float = f.w
		var D: float = f.d
		var H: float = f.h
		match kind:
			"bank":
				var y0 := building(center, yaw, W, D, H, F[6], null, Color(0.9, 0.8, 0.4))
				if kit.ready:
					kit.last.cornice = true
					kit.last.front = "door"
				for k in 4:
					if kit.ready:
						kit.put("column", Transform3D(b, _local(center, yaw, -W / 2.0 + 2.5 + k * (W - 5.0) / 3.0, y0, D / 2.0 + 0.95)), Color(k * 3.0, 0, 0, 4))
						continue
					c.batch.box(Transform3D(b, _local(center, yaw, -W / 2.0 + 2.5 + k * (W - 5.0) / 3.0, y0 + 3.5, D / 2.0 + 0.8)), Vector3(0.9, 7.0, 0.9), (c.mats.curb_hq if c.hq(center) else c.mats.curb), null, 0)
				c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + 7.3, D / 2.0 + 0.8)), Vector3(W - 2.0, 0.6, 1.8), (c.mats.curb_hq if c.hq(center) else c.mats.curb), null, 0)
				_sign_on(center, yaw, D, y0 + 9.0, "VERANO SAVINGS BANK", Color(1.0, 0.85, 0.4))
			"station":
				var y0 := building(center, yaw, W, D, H, F[7], null, Color(0.4, 0.55, 1.0))
				_landmark("reception", -1, Color(0.035, 0.07, 0.20))
				_sign_on(center, yaw, D, y0 + 9.5, "POLICE", Color(0.4, 0.6, 1.0))
				for k in 2:
					mm("g0_red" if k == 0 else "beacon_blue", Transform3D(b, _local(center, yaw, (k - 0.5) * 6.0, y0 + 4.5, D / 2.0 + 0.2)))
			"hospital":
				var y0 := building(center, yaw, W, D, H, F[5], null, Color(1.0, 1.0, 1.0))
				_landmark("reception", -1, Color(0.55, 0.56, 0.56))
				_sign_on(center, yaw, D, y0 + 7.0, "ST. MARA HOSPITAL", Color(1.0, 0.35, 0.35))
				c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + 3.4, D / 2.0 + 2.5)), Vector3(10.0, 0.4, 5.0), c.mats.metal_light, null, 0)
				c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + H - 2.0, D / 2.0 + 0.15)), Vector3(3.0, 0.8, 0.1), neon[0], null, 0)
				c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + H - 2.0, D / 2.0 + 0.15)), Vector3(0.8, 3.0, 0.1), neon[0], null, 0)
			"garage":
				var y0 := building(center, yaw, W, D, H, F[1], null, Color(1.0, 0.6, 0.2))
				_landmark("roller", 1)
				c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + 2.2, D / 2.0 + 0.06)), Vector3(7.0, 4.4, 0.12), c.mats.metal_dark, null, 0)
				_sign_on(center, yaw, D, y0 + 5.6, "ROSA'S GARAGE", Color(1.0, 0.75, 0.2))
				c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + 4.95, D / 2.0 + 0.2)), Vector3(8.0, 0.1, 0.08), neon[2], null, 1)
				c.neon_light(_local(center, yaw, 0, y0 + 4.6, D / 2.0 + 1.3), neon[2].emission)
				for k in 3:
					mm("tyre", Transform3D(b * Basis(Vector3.RIGHT, PI / 2), _local(center, yaw, W / 2.0 - 1.0, y0 + 0.2 + k * 0.32, D / 2.0 + 1.0)))
			"spray":
				var y0 := building(center, yaw, W, D, H, F[3], null, Color(0.3, 1.0, 0.6))
				_landmark("roller", 1)
				c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + 2.0, D / 2.0 + 0.06)), Vector3(6.0, 4.0, 0.12), c.mats.metal_dark, null, 0)
				_sign_on(center, yaw, D, y0 + 5.0, "SPRAY SHACK  $100", Color(0.3, 1.0, 0.6))
			"guns":
				var y0 := building(center, yaw, W, D, H, F[0], null, Color(1.0, 0.35, 0.3))
				_landmark("shop", 1, Color(0.22, 0.03, 0.025))
				_shopfront(center, yaw, W, D, y0, "", false, false)
				_sign_on(center, yaw, D, y0 + 5.6, "BULLSEYE ARMS", Color(1.0, 0.35, 0.25))
			"safehouse":
				var y0 := building(center, yaw, W, D, H, F[4], null, Color(0.6, 0.9, 1.0))
				if kit.ready and not kit.last.is_empty():
					kit.last.front = "door"
				c.batch.gable(Transform3D(b, Vector3(center.x, y0 + H, center.z)), Vector3(W + (1.1 if kit.ready else 0.6), 2.4, D + (1.3 if kit.ready else 0.8)), c.mats.roof_clay if kit.ready else _roof_tiles, _gable_wall(F[4]), 0)
				if not kit.ready:
					c.batch.box(Transform3D(b, _local(center, yaw, 0, y0 + 1.1, D / 2.0 + 0.04)), Vector3(1.2, 2.2, 0.08), c.mats.metal_dark, null, 0)
				_sign_on(center, yaw, D, y0 + (4.95 if kit.ready else 3.0), "SAFEHOUSE", Color(0.6, 0.9, 1.0))


# How a mission building looks on its street side. The sign floor gets a plain wall, so the sign stays readable.
func _landmark(front: String, sign_floor: int, accent := Color(0.05, 0.05, 0.055)) -> void:
	if kit.ready and not kit.last.is_empty():
		kit.last.front = front
		kit.last.accent = accent
		kit.last.plain_floor = sign_floor
		kit.last.cornice = true


# The triangle under a pitched roof: plain wall instead of painted windows.
func _gable_wall(facade: Material) -> Material:
	var i: int = c.mats.facades_hq.find(facade)
	return c.mats.walls_plain[i] if kit.ready and i >= 0 else facade


func _sign_on(center: Vector3, yaw: float, d: float, y: float, text: String, col: Color) -> void:
	var off := 0.25
	if kit.ready and text != "ROSA'S GARAGE" and not text.begins_with("SPRAY"):
		# A dark board behind the letters, so the windows do not show through them.
		c.batch.box(Transform3D(Basis(Vector3.UP, yaw), _local(center, yaw, 0, y, d / 2.0 + 0.40)), Vector3(text.length() * 0.80 + 1.0, 1.5, 0.14),
			c.mats.metal_dark, null, 1, Color.WHITE, true)
		off = 0.49
	label(text, _local(center, yaw, 0, y, d / 2.0 + off), col, 110, yaw, 200.0)


func _build_plaza() -> void:
	var r := Layout.PLAZA
	var y: float = c.ROAD_LIFT + 0.03
	var a := Vector3(r.position.x + 2, y, r.position.y + 2)
	var b2 := Vector3(r.end.x - 2, y, r.end.y - 2)
	c.batch.quad(Vector3(a.x, y, a.z), Vector3(b2.x, y, a.z), Vector3(b2.x, y, b2.z), Vector3(a.x, y, b2.z), Vector3.UP,
		[Vector2(a.x, a.z) * 0.35, Vector2(b2.x, a.z) * 0.35, Vector2(b2.x, b2.z) * 0.35, Vector2(a.x, b2.z) * 0.35], c.mats.grass, 0)
	var ctr := Vector3(r.get_center().x, 0, r.get_center().y)
	for path in [[Vector3(a.x, 0, ctr.z - 1.5), Vector3(b2.x, 0, ctr.z + 1.5)], [Vector3(ctr.x - 1.5, 0, a.z), Vector3(ctr.x + 1.5, 0, b2.z)]]:
		var p0: Vector3 = path[0]
		var p1: Vector3 = path[1]
		c.batch.quad(Vector3(p0.x, y + 0.01, p0.z), Vector3(p1.x, y + 0.01, p0.z), Vector3(p1.x, y + 0.01, p1.z), Vector3(p0.x, y + 0.01, p1.z), Vector3.UP,
			[Vector2(p0.x, p0.z) * 0.25, Vector2(p1.x, p0.z) * 0.25, Vector2(p1.x, p1.z) * 0.25, Vector2(p0.x, p1.z) * 0.25], c.mats.sidewalk, 0)

	var fc := ctr + Vector3(14, 0, 0)
	var pool := StandardMaterial3D.new()
	pool.albedo_color = Color(0.1, 0.3, 0.4)
	pool.roughness = 0.05
	pool.metallic = 0.3
	_static_cyl(fc, 4.0, 0.8, c.mats.curb)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.6
	cm.bottom_radius = 3.6
	cm.height = 0.1
	mi.mesh = cm
	mi.material_override = pool
	mi.position = fc + Vector3(0, 0.82, 0)
	c.add_child(mi)
	_static_cyl(fc + Vector3(0, 0.8, 0), 0.5, 2.0, c.mats.curb)
	for i in 18:
		var p := Vector3(rng.randf_range(a.x + 2, b2.x - 2), 0, rng.randf_range(a.z + 2, b2.z - 2))
		if absf(p.x - ctr.x) < 3.0 or absf(p.z - ctr.z) < 3.0 or p.distance_to(ctr) < 7.0 or p.distance_to(fc) < 6.0:
			continue
		tree(p + Vector3.UP * y, rng.randf_range(0.9, 1.3))
	for k in 4:
		var bp := ctr + Vector3([-8, 8, 0, 0][k], 0, [0, 0, -8, 8][k]) + Vector3(0, 0, 3.0 if k < 2 else 0.0) + Vector3(3.0 if k >= 2 else 0.0, 0, 0)
		bench(bp, PI / 2 * k)
	food_stall(ctr + Vector3(-14, 0, -12), 0.0, "CHURROS")
	label("PLAZA VERANO", ctr + Vector3(0, 3.2, -r.size.y / 2.0 + 1.0), Color(1, 0.95, 0.8), 80, PI, 120.0)
	c.map_parks.append(PackedVector2Array())


func _static_cyl(p: Vector3, r: float, h: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	mi.mesh = cm
	mi.material_override = m
	mi.position = p + Vector3.UP * h / 2.0
	c.add_child(mi)
	collide_cyl(p, r, h)




func _build_docks_yard() -> void:
	var qz: float = Layout.QUAY_Z

	c.batch.box(Transform3D(Basis(), Vector3(169, -2.5, qz + 0.5)), Vector3(162, 5.0, 1.0), _concrete, _concrete, 0)
	var x := 92.0
	while x < 248.0:
		mm("bollard", Transform3D(Basis(), Vector3(x, 0.35, qz - 0.7)))
		x += 9.0

	var cols := [Color(0.65, 0.18, 0.12), Color(0.12, 0.32, 0.55), Color(0.18, 0.45, 0.25), Color(0.75, 0.5, 0.12),
		Color(0.55, 0.55, 0.58), Color(0.35, 0.2, 0.45)]
	for row in 2:
		var cz := 151.0 + row * 3.0
		x = 104.0
		while x < 238.0:
			if x > 132.0 and x < 168.0:
				x += 6.5
				continue
			var stack := rng.randi_range(1, 3)
			for k in stack:
				var p := Vector3(x, 1.3 + k * 2.6, cz)
				mm("container", Transform3D(Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)), p), cols[rng.randi() % cols.size()])
			collide_box(Transform3D(Basis(), Vector3(x, stack * 1.3, cz)), Vector3(6.1, stack * 2.6, 2.44))
			c.map_buildings.append([PackedVector2Array([Vector2(x - 3, cz - 1.2), Vector2(x + 3, cz - 1.2), Vector2(x + 3, cz + 1.2), Vector2(x - 3, cz + 1.2)]), Color(0.6, 0.35, 0.25)])
			x += 6.5

	var crane := StandardMaterial3D.new()
	crane.albedo_color = Color(0.85, 0.6, 0.1)
	crane.metallic = 0.5
	crane.roughness = 0.5
	for cx in [118.0, 196.0, 228.0]:
		for lx in [-5.0, 5.0]:
			for lz in [qz - 6.0, qz - 0.8]:
				var leg := Transform3D(Basis(), Vector3(cx + lx, 14.0, lz))
				c.batch.box(leg, Vector3(1.0, 28.0, 1.0), crane, crane, 0)
				collide_box(leg, Vector3(1.0, 28.0, 1.0))
			c.batch.box(Transform3D(Basis(), Vector3(cx + lx, 28.5, qz + 8.0)), Vector3(1.2, 1.2, 42.0), crane, crane, 0)
		c.batch.box(Transform3D(Basis(), Vector3(cx, 28.5, qz - 3.4)), Vector3(11.0, 1.4, 1.4), crane, crane, 0)
		c.batch.box(Transform3D(Basis(), Vector3(cx, 26.6, qz + 2.0)), Vector3(3.0, 2.5, 3.0), c.mats.metal_light, c.mats.metal_light, 0)
		c.batch.box(Transform3D(Basis(), Vector3(cx, 20.0, qz + 12.0)), Vector3(0.1, 17.0, 0.1), c.mats.metal_dark, null, 1)
		c.lamp_light(Vector3(cx, 26.0, qz - 3.4), 3.0, 30.0)
	label("PORT OF VERANO", Vector3(157.0, 31.0, qz - 3.5), Color(1, 1, 1), 200, PI, 400.0, 0.02)

	for seg in [[108.0, 172.0], [184.0, 226.0]]:
		x = seg[0]
		while x <= seg[1]:
			mm("fence_post", Transform3D(Basis(), Vector3(x, 1.0, 127.5)))
			x += 3.0
		var mid: float = (seg[0] + seg[1]) / 2.0
		for y in [0.4, 1.9]:
			mm("fence_rail", Transform3D(Basis().scaled(Vector3(seg[1] - seg[0], 1, 1)), Vector3(mid, y, 127.5)))
		mm("fence_mesh", Transform3D(Basis().scaled(Vector3(seg[1] - seg[0], 1, 1)), Vector3(mid, 1.15, 127.5)))
		collide_box(Transform3D(Basis(), Vector3(mid, 1.0, 127.5)), Vector3(seg[1] - seg[0], 2.0, 0.2))
	food_stall(Vector3(140, 0, 145), 0.0, "FISH TACOS")




func _build_beach() -> void:

	for e in c.edges.size():
		var ed: Dictionary = c.edges[e]
		if ed.name != "Ocean Drive":
			continue
		var s: float = 0.0
		var hw: float = ed.w / 2.0 + ed.sw
		var D: Array = c._dirs(Array(ed.pts))
		for i in ed.pts.size() - 1:
			var p0: Vector3 = ed.pts[i]
			var p1: Vector3 = ed.pts[i + 1]
			var r0: Vector3 = c.right_of(D[i])
			var r1: Vector3 = c.right_of(D[i + 1])
			var side := 1.0 if r0.z > 0.0 else -1.0
			if c.height(p0.x, p0.z) < -0.3 or p0.x > 88.0:
				continue
			var a := p0 + r0 * side * hw
			var b := p0 + r0 * side * (hw + 7.0)
			var cc := p1 + r1 * side * (hw + 7.0)
			var d := p1 + r1 * side * hw
			for q in [a, b, cc, d]:
				pass
			a.y = c.ground_y(a.x, a.z) + 0.2
			b.y = maxf(c.ground_y(b.x, b.z), -0.5) + 0.2
			cc.y = maxf(c.ground_y(cc.x, cc.z), -0.5) + 0.2
			d.y = c.ground_y(d.x, d.z) + 0.2
			c.batch.quad(a, b, cc, d, Vector3.UP, [Vector2(0, 0), Vector2(1.75, 0), Vector2(1.75, 1), Vector2(0, 1)], c.mats.pier, 0)
			var seg := p0.distance_to(p1)
			s += seg
			if i % 4 == 0:
				var pp := p0 + r0 * side * (hw + 6.0)
				pp.y = maxf(c.ground_y(pp.x, pp.z), 0.0)
				palm(pp + Vector3.UP * 0.2, rng.randf_range(6.0, 8.5))
			elif i % 4 == 2:
				var bp := p0 + r0 * side * (hw + 3.5)
				bp.y = c.ground_y(bp.x, bp.z) + 0.2
				bench(bp, atan2(r0.x * side, r0.z * side) + PI)
				var lp := p0 + r0 * side * (hw + 0.5)
				lp.y = c.ground_y(lp.x, lp.z) + 0.2
				lamp(lp, -r0 * side, 6.0)

	var px: float = Layout.PIER_X
	var z0 := 158.0
	var z1 := 236.0
	var deck := Transform3D(Basis(), Vector3(px, 0.35, (z0 + z1) / 2.0))
	c.batch.box(deck, Vector3(7.0, 0.4, z1 - z0), c.mats.pier, c.mats.pier, 0)
	collide_box(deck, Vector3(7.0, 0.4, z1 - z0))
	var z := z0 + 4.0
	while z < z1:
		for sx in [-3.2, 3.2]:
			mm("pier_post", Transform3D(Basis(), Vector3(px + sx, -2.0, z)))
			mm("rail_post", Transform3D(Basis(), Vector3(px + sx, 1.05, z)))
		if int(z) % 24 < 6:
			lamp(Vector3(px + 3.0, 0.55, z), Vector3(-1, 0, 0), 5.0)
		z += 6.0
	for sx in [-3.3, 3.3]:
		mm("fence_rail", Transform3D(Basis(Vector3.UP, PI / 2).scaled(Vector3(z1 - z0, 1, 1)), Vector3(px + sx, 1.5, (z0 + z1) / 2.0)))
		collide_box(Transform3D(Basis(), Vector3(px + sx, 1.0, (z0 + z1) / 2.0)), Vector3(0.2, 1.4, z1 - z0))
	c.batch.box(Transform3D(Basis(), Vector3(px, 2.6, z1 - 6.0)), Vector3(6.0, 4.0, 6.0), c.mats.facades_uv[3], c.mats.roof, 0)
	label("PIER 9", Vector3(px, 5.2, z1 - 9.05), Color(1, 0.9, 0.6), 120, PI, 160.0)
	c.map_buildings.append([PackedVector2Array([Vector2(px - 3.5, z0), Vector2(px + 3.5, z0), Vector2(px + 3.5, z1), Vector2(px - 3.5, z1)]), Color(0.55, 0.42, 0.3)])

	for lx in [-160.0, -110.0, 0.0]:
		var zc: float = Layout.coast_z(lx) - 14.0
		var base := Vector3(lx, c.ground_y(lx, zc), zc)
		for k in 4:
			mm("rail_post", Transform3D(Basis().scaled(Vector3(1.5, 2.6, 1.5)), base + Vector3((k % 2 - 0.5) * 1.6, 1.3, (k / 2 - 0.5) * 1.6)))
		c.batch.box(Transform3D(Basis(), base + Vector3(0, 3.4, 0)), Vector3(2.4, 1.6, 2.4), c.mats.painted, c.mats.painted, 1, Color(0.95, 0.85, 0.2))
		c.batch.box(Transform3D(Basis(), base + Vector3(0, 4.35, 0)), Vector3(2.8, 0.15, 2.8), c.mats.painted, c.mats.painted, 1, Color(0.85, 0.15, 0.1))
	for i in 46:
		var ux := rng.randf_range(-205.0, 25.0)
		if absf(ux - px) < 8.0:
			continue
		var zc2: float = Layout.coast_z(ux)
		var uz := rng.randf_range(zc2 - 22.0, zc2 - 11.0)
		var p := Vector3(ux, c.height(ux, uz), uz)
		if p.y < c.WATER_Y + 0.3:
			continue
		var col := Color.from_hsv(rng.randf(), 0.7, 0.9)
		if i % 2 == 0:
			mm("umbrella_pole", Transform3D(Basis(), p + Vector3.UP * 1.1))
			mm("umbrella", Transform3D(Basis(), p + Vector3.UP * 2.2), col)
		mm("towel", Transform3D(Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)), p + Vector3(rng.randf_range(-1.5, 1.5), 0.03, 1.2)), col.lightened(0.3))
	for fx in [-170.0, -95.0, -20.0]:
		var zc3: float = 160.0
		food_stall(Vector3(fx, c.ground_y(fx, zc3) + 0.2, zc3), PI, ["ICE CREAM", "HOT DOGS", "COCONUTS"][rng.randi() % 3])




func _build_lookout() -> void:
	var lp: Vector3 = c.lookout_pos

	var entry: Vector3 = c.road_point(lp.x + 12.0, lp.z + 9.0)
	var gap := atan2(entry.z - lp.z, entry.x - lp.x)
	for k in 14:
		var a := -PI * 0.15 + k * PI * 1.1 / 13.0
		var p := lp + Vector3(cos(a), 0, sin(a)) * 13.5
		p.y = c.ground_y(p.x, p.z)
		var a_mid := -PI * 0.15 + (k + 0.5) * PI * 1.1 / 13.0
		if absf(wrapf(a - gap, -PI, PI)) < 0.5:
			continue
		mm("rail_post", Transform3D(Basis(), p + Vector3.UP * 0.55))
		if k < 13 and absf(wrapf(a_mid - gap, -PI, PI)) > 0.64:
			var a2 := -PI * 0.15 + (k + 1) * PI * 1.1 / 13.0
			var p2 := lp + Vector3(cos(a2), 0, sin(a2)) * 13.5
			p2.y = c.ground_y(p2.x, p2.z)
			var mid := (p + p2) / 2.0
			var L := p.distance_to(p2)
			mm("fence_rail", Transform3D(Basis(Vector3.UP, -atan2(p2.z - p.z, p2.x - p.x)).scaled(Vector3(L, 1, 1)), mid + Vector3.UP * 1.0))
			collide_box(Transform3D(Basis(Vector3.UP, -atan2(p2.z - p.z, p2.x - p.x)), mid + Vector3.UP * 0.6), Vector3(L, 1.2, 0.2))
	for k in 3:
		var a := PI * 0.2 + k * 0.35
		var bp := lp + Vector3(cos(a), 0, sin(a)) * 11.0
		bp.y = c.ground_y(bp.x, bp.z)
		bench(bp, atan2(cos(a), sin(a)) + PI)
	var tp := lp + Vector3(cos(0.9), 0, sin(0.9)) * 12.5
	tp.y = c.ground_y(tp.x, tp.z)
	mm("sign_pole", Transform3D(Basis().scaled(Vector3(1.5, 0.5, 1.5)), tp + Vector3.UP * 0.6))
	mm("telescope", Transform3D(Basis(Vector3.UP, -0.9) * Basis(Vector3.RIGHT, -0.2), tp + Vector3.UP * 1.35))
	label("VERANO HEIGHTS LOOKOUT", lp + Vector3(0, 3.5, -10), Color(1, 0.95, 0.8), 80, 0.0, 120.0)
	lamp(lp + Vector3(-9, c.ground_y(lp.x - 9, lp.z - 6) - lp.y, -6), Vector3(1, 0, 0.5).normalized(), 6.0)




func _build_construction() -> void:
	for e in c.edges.size():
		var ed: Dictionary = c.edges[e]
		if not ed.work:
			continue
		var hw: float = ed.w / 2.0
		var s: float = ed.cum[ed.ta] + 3.0
		var s_end: float = ed.cum[ed.tb] - 3.0
		var D: Array = c._dirs(Array(ed.pts))
		var k := 0
		while s < s_end:
			var at := _at(ed, s)
			var r: Vector3 = c.right_of(at[1])
			for sgn in [-1.0, 1.0]:
				var p: Vector3 = at[0] + r * sgn * 3.3
				mm("cone", Transform3D(Basis(), p + Vector3.UP * 0.36))
				if k % 4 == 0:
					mm("cone_band", Transform3D(Basis(), p + Vector3.UP * 0.42))
			s += 3.0
			k += 1
		for sgn in [-1.0, 1.0]:
			for end in [ed.cum[ed.ta] + 2.0, s_end + 1.0]:
				var at := _at(ed, end)
				var r: Vector3 = c.right_of(at[1])
				var p: Vector3 = at[0] + r * sgn * (hw - 1.4)
				var yaw := atan2(r.x, r.z)
				mm("barrier", Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * 0.5))
				collide_box(Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * 0.5), Vector3(2.4, 1.0, 0.3))

		var mid := _at(ed, (ed.cum[ed.ta] + ed.cum[ed.tb]) / 2.0)
		var r2: Vector3 = c.right_of(mid[1])
		var dig: Vector3 = mid[0] + r2 * 5.6
		var yaw2 := atan2(mid[1].x, mid[1].z)
		c.batch.box(Transform3D(Basis(Vector3.UP, yaw2), dig + Vector3.UP * 0.02), Vector3(2.6, 0.06, 14.0), c.mats.painted, c.mats.painted, 1, Color(0.35, 0.25, 0.15))
		var dg: Vector3 = dig - mid[1] * 10.0
		var yellow := Color(0.9, 0.7, 0.1)
		c.batch.box(Transform3D(Basis(Vector3.UP, yaw2), dg + Vector3.UP * 1.0), Vector3(2.2, 1.4, 3.4), c.mats.painted, c.mats.painted, 0, yellow)
		c.batch.box(Transform3D(Basis(Vector3.UP, yaw2), dg + Vector3(0, 2.3, -0.4)), Vector3(1.8, 1.4, 1.6), c.mats.painted, c.mats.painted, 0, yellow)
		c.batch.box(Transform3D(Basis(Vector3.UP, yaw2) * Basis(Vector3.RIGHT, 0.6), dg + Vector3(0, 2.4, 2.6) - mid[1] * 0.0), Vector3(0.4, 0.4, 3.6), c.mats.painted, c.mats.painted, 0, yellow)
		collide_box(Transform3D(Basis(Vector3.UP, yaw2), dg + Vector3.UP * 1.3), Vector3(2.2, 2.6, 3.4))
		var sp: Vector3 = _at(ed, ed.cum[ed.ta] + 4.0)[0] + r2 * (hw + 1.0)
		mm("sign_pole", Transform3D(Basis(), sp + Vector3.UP * 1.25 + Vector3.UP * c.WALK_UP))
		mm("work_sign", Transform3D(Basis(Vector3.UP, yaw2 + PI) * Basis(Vector3.FORWARD, PI / 4), sp + Vector3.UP * 2.5))
		label("ROAD WORK", sp + Vector3.UP * 3.3, Color(1, 0.6, 0.1), 48, yaw2 + PI, 60.0)




func _street_furniture() -> void:
	var bus_count := 0
	for e in c.edges.size():
		var ed: Dictionary = c.edges[e]
		if ed.sw <= 0.0:
			continue
		var hw: float = ed.w / 2.0
		for side in [-1.0, 1.0]:
			var s: float = ed.cum[ed.ta] + (3.0 if side > 0 else 16.0)
			var s_end: float = ed.cum[ed.tb] - 3.0
			var k := 0
			var bus_at: float = -1.0
			if (ed.kind == "avenue" or ed.kind == "road") and ed.len > 45.0 and (e + int(side)) % 3 == 0:
				bus_at = ed.cum[ed.ta] + (ed.cum[ed.tb] - ed.cum[ed.ta]) * 0.5
			while s < s_end:
				var at := _at(ed, s)
				var d: Vector3 = at[1]
				var n: Vector3 = c.right_of(d) * side
				var on_bridge: bool = c.height(at[0].x, at[0].z) < -0.3
				var curb_p: Vector3 = at[0] + n * (hw + 0.45)
				curb_p.y = c.ground_y(curb_p.x, curb_p.z) + c.ROAD_LIFT + c.WALK_UP if not on_bridge else at[0].y + c.WALK_UP
				var inner: Vector3 = at[0] + n * (hw + ed.sw - 0.45)
				inner.y = curb_p.y
				var dist: int = c.district_at(curb_p)
				if not on_bridge:
					lamp(curb_p, -n, 7.2)
					if bus_at > 0.0 and absf(s - bus_at) < 14.0 and bus_count < 30:
						bus_stop(inner, atan2(-n.x, -n.z), d)
						bus_at = -1.0
						bus_count += 1
					elif k % 3 == 1:
						if dist == 3:
							bench(inner, atan2(-n.x, -n.z))
						elif c.hq(curb_p):
							mm("bin_hq", Transform3D(Basis(Vector3.UP, atan2(d.x, d.z) + PI / 2.0), inner + d * 4.0))
							if rng.randf() < 0.4:
								mm("trashbag", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), inner + d * 4.9 + n * 0.1))
						else:
							mm("bin", Transform3D(Basis(), inner + d * 4.0 + Vector3.UP * 0.5))
					elif k % 3 == 2 and dist != 3:
						if c.hq(curb_p):
							mm("hydrant_hq", Transform3D(Basis(Vector3.UP, atan2(n.x, n.z)), curb_p + d * 3.0 + n * 0.2))
							if rng.randf() < 0.5:
								mm("utility_box", Transform3D(Basis(Vector3.UP, atan2(-n.x, -n.z)), inner + d * 9.0 + n * 0.15))
						else:
							mm("hydrant", Transform3D(Basis(), curb_p + d * 3.0 + Vector3.UP * 0.4))
					if k % 5 == 3 and dist == 0 and ed.kind == "avenue":
						bench(inner - d * 6.0, atan2(-n.x, -n.z))
					if dist == 0 and ed.kind == "avenue" and k % 9 == 5 and rng.randf() < 0.6:
						var fp: Vector3 = inner - n * 0.6 + d * 7.0
						food_stall(fp, atan2(-n.x, -n.z), ["HOT DOGS", "TACOS", "PRETZELS", "COFFEE"][rng.randi() % 4])

					var tp: Vector3 = at[0] + n * (hw + 1.2) + d * 13.0
					tp.y = curb_p.y
					if dist == 0 and ed.kind == "avenue" and s + 13.0 < s_end and c.hq(tp) and ed.name in ["Verano Blvd", "Shore St", "Palm St"]:
						palm(tp, rng.randf_range(10.0, 15.0))
					elif dist == 0 and ed.kind == "avenue" and s + 13.0 < s_end:
						tree(tp, 0.85)
						if c.hq(tp):
							var tb := Basis(Vector3.UP, atan2(d.x, d.z))
							mm("tree_pit", Transform3D(tb, tp + Vector3.UP * 0.005))
							for k2 in 4:
								var eb := tb * Basis(Vector3.UP, k2 * PI / 2.0)
								mm("tree_pit_edge", Transform3D(eb, tp + eb.z * 0.8 + Vector3.UP * 0.02))
					elif c.hq(tp) and ed.kind == "avenue" and k % 4 == 0 and s + 13.0 < s_end:
						mm("planter", Transform3D(Basis(Vector3.UP, atan2(d.x, d.z) + PI / 2.0), tp))
					elif dist == 3 and s + 13.0 < s_end:
						palm(tp, rng.randf_range(6.0, 8.0))
				s += 26.0
				k += 1

	var spots := []
	for e in c.edges.size():
		var ed: Dictionary = c.edges[e]
		if (ed.kind == "highway" or ed.kind == "avenue") and ed.len > 60.0:
			spots.append(e)
	spots.shuffle()
	var placed := 0
	for e in spots:
		if placed >= 10:
			break
		var ed: Dictionary = c.edges[e]
		var at := _at(ed, ed.len * 0.5)
		for side in [1.0, -1.0]:
			var n: Vector3 = c.right_of(at[1]) * side
			var p: Vector3 = at[0] + n * (ed.w / 2.0 + ed.sw + 4.0)
			var yaw := atan2(-n.x, -n.z)
			if c.district_at(p) == 3 or c.is_water(p.x, p.z):
				continue
			if c.occ_rect(p, yaw, 9.0, 1.5, true, 0.2):
				c.occ_rect(p, yaw, 9.0, 1.5, false, 0.2)
				billboard(p, yaw)
				placed += 1
				break


func _build_highway_props() -> void:
	for e in c.edges.size():
		var ed: Dictionary = c.edges[e]
		if ed.kind != "highway":
			continue
		var s: float = ed.cum[ed.ta] + 10.0
		while s < ed.cum[ed.tb] - 5.0:
			var at := _at(ed, s)
			var n: Vector3 = c.right_of(at[1])
			if c.height(at[0].x, at[0].z) > -0.3:
				for sgn in [-1.0, 1.0]:
					var p: Vector3 = at[0] + n * sgn * (ed.w / 2.0 + 1.2)
					p.y = c.ground_y(p.x, p.z)
					mm("guard_post", Transform3D(Basis(), p + Vector3.UP * 0.4))
				if int(s / 45.0) % 1 == 0:
					var lp: Vector3 = at[0] + n * (ed.w / 2.0 + 1.6)
					lp.y = c.ground_y(lp.x, lp.z)
					lamp(lp, -n, 9.0)
			s += 45.0

		var P: PackedVector3Array = ed.pts
		for i in range(ed.ta, ed.tb):
			var a := P[i]
			var b := P[i + 1]
			if c.height(a.x, a.z) < -0.3:
				continue
			var d := Vector3(b.x - a.x, 0, b.z - a.z)
			var L := d.length()
			d /= L
			var n: Vector3 = c.right_of(d)
			for sgn in [-1.0, 1.0]:
				var m: Vector3 = (a + b) / 2.0 + n * sgn * (ed.w / 2.0 + 1.2)
				m.y = c.ground_y(m.x, m.z) + 0.65
				mm("guard_rail", Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)).scaled(Vector3(1, 1, L)), m))


func _build_riverside() -> void:
	var z := -225.0
	while z < 135.0:
		for sgn in [-1.0, 1.0]:
			var x: float = Layout.river_x(z) + sgn * rng.randf_range(20.0, 24.0)
			var p := Vector3(x, 0, z + rng.randf_range(-3, 3))
			if c.occ_free(p) or c.district_at(p) == 5:
				var near: Dictionary = c.nearest_road(p, false)
				if near.dist > 13.0:
					p.y = c.ground_y(p.x, p.z)
					tree(p, rng.randf_range(0.9, 1.4))
		z += 11.0




func lamp(base: Vector3, toward: Vector3, h := 7.2) -> void:
	var yaw := atan2(toward.x, toward.z)
	var s := h / 7.2
	if c.hq(base) and absf(h - 7.2) < 0.01:
		mm("lamp_curved", Transform3D(Basis(Vector3.UP, yaw), base))
		var tip := base + Vector3(0, 7.05, 0) + toward * 1.95
		mm("lamp_bulb", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(0.75, 0.6, 0.7)), tip))
		c.street_light(tip + Vector3(0, -0.3, 0), 2.0, 22.2)
		return
	mm("lamp_pole", Transform3D(Basis().scaled(Vector3(1, s, 1)), base + Vector3(0, h / 2.0, 0)))
	mm("lamp_arm", Transform3D(Basis(Vector3.UP, yaw), base + Vector3(0, h - 0.1, 0) + toward * 0.9))
	var bulb := base + Vector3(0, h - 0.25, 0) + toward * 1.8
	mm("lamp_bulb", Transform3D(Basis(Vector3.UP, yaw), bulb))
	c.street_light(bulb + Vector3(0, -0.3, 0), 2.0 if h > 6.0 else 1.4, 15.0 + h)


func tree(p: Vector3, size: float) -> void:
	collide_cyl(p, 0.25 * size, 3.0 * size)
	if c.hq(p):
		var v := rng.randi() % 3
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size * 1.15), p)
		mm("tree_hq%d" % v, xf)
		mm("tree_far%d" % v, xf)
		return
	mm("trunk", Transform3D(Basis().scaled(Vector3.ONE * size), p + Vector3(0, 1.5 * size, 0)))
	for k in 4:
		var r := rng.randf_range(1.2, 1.9) * size
		var off := Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.0, 1.2), rng.randf_range(-0.9, 0.9)) * size
		mm("leaves%d" % (rng.randi() % 3), Transform3D(Basis().scaled(Vector3(r, r * 0.85, r)), p + Vector3(0, 3.4 * size, 0) + off))


func palm(p: Vector3, h: float) -> void:
	collide_cyl(p, 0.25, h)
	if c.hq(p):
		var k := h / 12.0
		mm("palm_hq%d" % (rng.randi() % 3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * k), p))
		return
	var lean := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.03, 0.12))
	mm("palm_trunk", Transform3D(lean.scaled(Vector3(1, h / 7.0, 1)), p + lean.y * (h / 2.0)))
	var top := p + lean.y * h
	for k in 7:
		var b := Basis(Vector3.UP, k * TAU / 7.0 + rng.randf_range(-0.2, 0.2)) * Basis(Vector3.RIGHT, rng.randf_range(0.35, 0.7))
		mm("palm_leaf", Transform3D(b, top + b.z * 1.5), Color(0.25, 0.45, 0.15).lightened(rng.randf_range(0.0, 0.15)))


func bench(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	c.bench_spots.append({ "pos": p, "yaw": yaw })
	if c.hq(p):
		mm("bench_hq", Transform3D(b.scaled(Vector3.ONE * 1.25), p))
		return
	mm("bench_seat", Transform3D(b, p + Vector3.UP * 0.45))
	mm("bench_back", Transform3D(b, p + b.z * -0.22 + Vector3.UP * 0.8))
	for sx in [-0.75, 0.75]:
		mm("bench_leg", Transform3D(b, p + b.x * sx + Vector3.UP * 0.22))


func bus_stop(p: Vector3, yaw: float, along: Vector3) -> void:
	var b := Basis(Vector3.UP, yaw)
	var back := -b.z
	c.batch.box(Transform3D(b, p + back * 0.6 + Vector3.UP * 1.25), Vector3(3.6, 2.3, 0.06), _shelter_glass, null, 1)
	c.batch.box(Transform3D(b, p + back * 0.0 + Vector3.UP * 2.45), Vector3(4.0, 0.12, 1.6), c.mats.metal_dark, null, 1)
	for sx in [-1.8, 1.8]:
		c.batch.box(Transform3D(b, p + b.x * sx + back * 0.6 + Vector3.UP * 1.2), Vector3(0.08, 2.4, 0.08), c.mats.metal_light, null, 1)
	mm("bench_seat", Transform3D(b, p + back * 0.25 + Vector3.UP * 0.45))
	c.bench_spots.append({ "pos": p + back * 0.25, "yaw": yaw })
	c.bus_spots.append({ "pos": p, "yaw": yaw, "along": along })
	c.batch.box(Transform3D(b, p + b.x * 2.3 + Vector3.UP * 1.4), Vector3(0.6, 0.6, 0.06), c.mats.painted, null, 1, Color(0.1, 0.4, 0.8))
	mm("sign_pole", Transform3D(Basis(), p + b.x * 2.3 + Vector3.UP * 1.25))
	label("BUS", p + b.x * 2.3 + Vector3.UP * 1.4 + b.z * 0.05, Color.WHITE, 40, yaw, 40.0, 0.008)
	collide_box(Transform3D(b, p + back * 0.6 + Vector3.UP * 1.25), Vector3(3.6, 2.4, 0.15))


func food_stall(p: Vector3, yaw: float, text: String) -> void:
	var b := Basis(Vector3.UP, yaw)
	var col := Color.from_hsv(rng.randf(), 0.6, 0.85)
	c.batch.box(Transform3D(b, p + Vector3.UP * 0.6), Vector3(2.4, 1.2, 1.4), c.mats.painted, c.mats.metal_light, 1, col)
	c.batch.box(Transform3D(b, p + Vector3.UP * 2.35), Vector3(2.8, 0.12, 2.0), c.mats.painted, c.mats.painted, 1, Color(0.95, 0.95, 0.9))
	for sx in [-1.2, 1.2]:
		c.batch.box(Transform3D(b, p + b.x * sx + Vector3.UP * 1.75), Vector3(0.06, 1.2, 0.06), c.mats.metal_light, null, 1)
	for k in 2:
		mm("tyre", Transform3D(b * Basis(Vector3.FORWARD, PI / 2), p + b.x * (k - 0.5) * 1.6 + b.z * 0.0 + Vector3.UP * 0.25))
	label(text, p + Vector3.UP * 1.6 + b.z * 0.75, Color(1, 1, 0.85), 40, yaw, 50.0)
	c.batch.box(Transform3D(b, p + Vector3.UP * 2.0 + b.z * 0.75), Vector3(2.0, 0.06, 0.05), neon[rng.randi() % neon.size()], null, 1)
	collide_box(Transform3D(b, p + Vector3.UP * 0.6), Vector3(2.4, 1.2, 1.4))
	c.stall_spots.append({ "pos": p, "yaw": yaw, "text": text })


func billboard(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	p.y = c.ground_y(p.x, p.z)
	var ad: Array = ADS[_ad_i % ADS.size()]
	_ad_i += 1
	for sx in [-2.5, 2.5]:
		c.batch.box(Transform3D(b, p + b.x * sx + Vector3.UP * 3.5), Vector3(0.35, 7.0, 0.35), c.mats.metal_dark, null, 0)
		collide_box(Transform3D(b, p + b.x * sx + Vector3.UP * 3.5), Vector3(0.35, 7.0, 0.35))
	var bg := Color.from_hsv(rng.randf(), 0.55, 0.55)
	c.batch.box(Transform3D(b, p + Vector3.UP * 8.6), Vector3(9.0, 4.4, 0.3), c.mats.painted, c.mats.metal_dark, 0, bg)
	label(ad[0], p + Vector3.UP * 9.5 + b.z * 0.2, Color(1, 1, 0.9), 150, yaw, 260.0, 0.012)
	label(ad[1], p + Vector3.UP * 7.7 + b.z * 0.2, Color(1, 1, 1), 64, yaw, 120.0, 0.01)
	for sx in [-3.0, 0.0, 3.0]:
		mm("lamp_bulb", Transform3D(b, p + b.x * sx + Vector3.UP * 11.0 + b.z * 0.6))
	c.lamp_light(p + Vector3.UP * 10.5 + b.z * 2.0, 1.2, 9.0)




func flush() -> void:
	kit.flush()
	var meshes := { }
	for k in _mm:
		var entry: Array = _mm[k]
		var key: String = entry[0]
		if not meshes.has(key):
			meshes[key] = _mesh_for(key)
		var spec: Array = meshes[key]
		var list: Array = entry[1]
		var cols: Array = entry[2]
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = spec[3]
		m.mesh = spec[0]
		m.instance_count = list.size()
		for i in list.size():
			m.set_instance_transform(i, list[i])
			if spec[3]:
				m.set_instance_color(i, cols[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = m
		mmi.material_override = spec[1]
		if spec[2] > 0.0:
			mmi.visibility_range_end = spec[2]
		if spec.size() > 4:

			mmi.visibility_range_begin = spec[4]
			if spec[4] > 0.0:
				mmi.visibility_range_begin_margin = 10.0
			else:
				mmi.visibility_range_end_margin = 10.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

		if key == "container":
			pass
		elif key.begins_with("leaves") or key.begins_with("tree_") or key.begins_with("palm_") or key in ["trunk"]:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c.tree_shadows.append(mmi)
		else:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.add_child(mmi)
	_mm.clear()


func _box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(top: float, bottom: float, h: float, seg := 8) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	return cm


func _col_mat(col: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _plane(size: Vector2) -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = size
	return p


func _model(name: String, tris: int, skip := []) -> Mesh:
	return Assets.mesh("res://models/%s/%s_1k.scn" % [name, name], tris, skip)



func _curved_lamp_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path := []
	var radii := []
	var H := 7.2
	var R := 1.4
	for k in 5:
		path.append(Vector3(0, k * (H - R) / 4.0, 0))
		radii.append(lerpf(0.14, 0.09, k / 4.0))
	for k in range(1, 9):
		var a := k / 8.0 * PI / 2.0
		path.append(Vector3(0, H - R + sin(a) * R, R - cos(a) * R))
		radii.append(0.08)
	path.append(path[-1] + Vector3(0, -0.05, 0.35))
	radii.append(0.07)
	var sides := 8
	for i in path.size() - 1:
		var p0: Vector3 = path[i]
		var p1: Vector3 = path[i + 1]
		var d := (p1 - p0).normalized()
		var side := d.cross(Vector3.RIGHT).normalized()
		for j in sides:
			var a0 := TAU * j / sides
			var a1 := TAU * (j + 1) / sides
			var n0 := (Vector3.RIGHT * cos(a0) + side * sin(a0))
			var n1 := (Vector3.RIGHT * cos(a1) + side * sin(a1))
			var v := [p0 + n0 * radii[i], p0 + n1 * radii[i], p1 + n1 * radii[i + 1], p1 + n0 * radii[i + 1]]
			var nn := [n0, n1, n1, n0]
			for t in [[0, 2, 1], [0, 3, 2]]:
				for k in t:
					st.set_normal(nn[k])
					st.set_uv(Vector2(j / float(sides), i))
					st.add_vertex(v[k])

	var tip: Vector3 = path[-1]
	var hb := [Vector3(-0.22, -0.02, -0.15), Vector3(0.22, -0.02, -0.15), Vector3(0.18, -0.02, 0.6), Vector3(-0.18, -0.02, 0.6),
		Vector3(-0.2, 0.14, -0.15), Vector3(0.2, 0.14, -0.15), Vector3(0.12, 0.08, 0.6), Vector3(-0.12, 0.08, 0.6)]
	for f in [[0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]:
		var a: Vector3 = hb[f[0]] + tip
		var b: Vector3 = hb[f[1]] + tip
		var cc: Vector3 = hb[f[2]] + tip
		var dd: Vector3 = hb[f[3]] + tip
		var n := (b - a).cross(cc - a).normalized()
		for v in [a, b, cc, a, cc, dd]:
			st.set_normal(-n)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(v)
	return st.commit()



func _mesh_for(key: String) -> Array:
	var M = c.mats
	if key.begins_with("hill_tree"):
		var ht := Veg.street_tree(int(key.substr(9, 1)), true)
		ht.surface_set_material(0, M.bark)
		ht.surface_set_material(1, Veg.leaf_material("broad"))
		return [ht, null, 1200.0, false]
	if key.begins_with("graffiti"):
		var qm := QuadMesh.new()
		qm.size = Vector2(2.4, 1.2)
		return [qm, _graffiti_mat(int(key.substr(8))), 140.0, false]
	match key:
		"pole":
			return [_cyl(0.11, 0.15, 8.6, 6), _col_mat(Color(0.33, 0.24, 0.16), 0.9), 280.0, false]
		"crossarm":
			return [_box_mesh(Vector3(2.0, 0.12, 0.12)), _col_mat(Color(0.3, 0.22, 0.15), 0.9), 220.0, false]
		"insulator":
			return [_box_mesh(Vector3(0.08, 0.16, 0.08)), _col_mat(Color(0.55, 0.6, 0.55), 0.3), 120.0, false]
		"wire":
			return [_box_mesh(Vector3(0.025, 0.025, 1.0)), _col_mat(Color(0.05, 0.05, 0.05), 0.6), 220.0, false]
		"garage_door":
			return [_box_mesh(Vector3(2.6, 2.2, 0.06)), _garage_mat(), 200.0, true]
		"tree_hq0", "tree_hq1", "tree_hq2":
			var tm := Veg.street_tree(int(key.substr(7)))
			tm.surface_set_material(0, M.bark_hq)
			tm.surface_set_material(1, Veg.leaf_material("broad"))
			return [tm, null, 90.0, false, 0.0]
		"tree_far0", "tree_far1", "tree_far2":
			var tf := Veg.street_tree(int(key.substr(8)), true)
			tf.surface_set_material(0, M.bark)
			tf.surface_set_material(1, Veg.leaf_material("broad"))
			return [tf, null, 380.0, false, 80.0]
		"palm_hq0", "palm_hq1", "palm_hq2":
			var pm2 := Veg.palm(int(key.substr(7)))
			var pb := (M.bark_hq as StandardMaterial3D).duplicate() as StandardMaterial3D
			pb.albedo_color = Color(0.85, 0.75, 0.6)
			pm2.surface_set_material(0, pb)
			pm2.surface_set_material(1, Veg.leaf_material("palm"))
			return [pm2, null, 420.0, false]
		"water_tank":
			return [_cyl(1.1, 1.1, 2.6, 12), c.mats.bark_hq, 300.0, false]
		"hedge":
			return [_box_mesh(Vector3(1.0, 1.0, 0.9)), M.hedge, 140.0, false]
		"zebra_worn":
			return [_box_mesh(Vector3(0.6, 0.01, 2.6)), M.marking_white_worn, 160.0, false]
		"oil":
			return [_plane(Vector2.ONE), M.oil_stain, 70.0, false]
		"crack":
			return [_plane(Vector2.ONE), M.crack_decal, 70.0, false]
		"patch":
			return [_plane(Vector2.ONE), M.patch_decal, 110.0, false]
		"manhole":
			return [_model("water_manhole_cover", 300), null, 90.0, false]
		"hydrant_hq":
			return [_model("fire_hydrant", 900, ["aged"]), null, 110.0, false]
		"bin_hq":
			return [_model("metal_trash_can", 800, ["rust"]), null, 110.0, false]
		"bench_hq":
			return [_model("painted_wooden_bench", 700), null, 110.0, false]
		"utility_box":
			return [_model("utility_box_01", 500), null, 110.0, false]
		"trashbag":
			return [_model("trashbag", 500), null, 70.0, false]
		"planter":
			return [_model("planter_box_01", 600), null, 110.0, false]
		"lamp_curved":
			var lm2 := (M.metal_dark as StandardMaterial3D).duplicate() as StandardMaterial3D
			lm2.cull_mode = BaseMaterial3D.CULL_DISABLED
			return [_curved_lamp_mesh(), lm2, 320.0, false]
		"tree_pit":
			return [_box_mesh(Vector3(1.5, 0.03, 1.5)), M.soil, 120.0, false]
		"tree_pit_edge":
			return [_box_mesh(Vector3(1.7, 0.06, 0.1)), M.curb_hq, 100.0, false]
		"zebra":
			return [_box_mesh(Vector3(0.6, 0.01, 2.6)), M.marking_white, 160.0, false]
		"stopline":
			return [_box_mesh(Vector3(3.6, 0.01, 0.4)), M.marking_white, 160.0, false]
		"lamp_pole":
			return [_cyl(0.09, 0.14, 7.2), M.metal_dark, 300.0, false]
		"signal_pole":
			return [_cyl(0.11, 0.15, 5.5), M.metal_dark, 300.0, false]
		"signal_arm":
			return [_box_mesh(Vector3(0.12, 0.12, 1.0)), M.metal_dark, 300.0, false]
		"lamp_arm":
			return [_box_mesh(Vector3(0.12, 0.12, 2.0)), M.metal_dark, 300.0, false]
		"lamp_bulb":
			return [_box_mesh(Vector3(0.45, 0.15, 0.8)), M.lamp_bulb, 400.0, false]
		"signal_head":
			return [_box_mesh(Vector3(0.4, 1.15, 0.3)), M.metal_dark, 250.0, false]
		"sign_pole":
			return [_cyl(0.05, 0.05, 2.5, 6), M.metal_light, 120.0, false]
		"stop_sign":
			return [_cyl(0.4, 0.4, 0.04, 8), _col_mat(Color(0.75, 0.05, 0.05), 0.5), 120.0, false]
		"street_blade":
			return [_box_mesh(Vector3(1.9, 0.28, 0.05)), _col_mat(Color(0.05, 0.4, 0.2), 0.5), 90.0, false]
		"work_sign":
			return [_box_mesh(Vector3(0.8, 0.8, 0.05)), _col_mat(Color(1.0, 0.55, 0.05), 0.5), 90.0, false]
		"hydrant":
			return [_cyl(0.12, 0.15, 0.8), _col_mat(Color(0.7, 0.1, 0.08), 0.5), 120.0, false]
		"bin":
			return [_cyl(0.3, 0.26, 1.0, 10), _col_mat(Color(0.15, 0.3, 0.2), 0.6), 120.0, false]
		"bench_seat":
			return [_box_mesh(Vector3(1.8, 0.08, 0.5)), M.pier, 120.0, false]
		"cafe_table":
			return [Props.mesh("cafe_table"), null, 90.0, false]
		"cafe_chair":
			return [Props.mesh("cafe_chair"), null, 70.0, false]
		"cafe_parasol":
			return [Props.mesh("parasol"), null, 140.0, false]
		"cafe_cup":
			return [Props.mesh("saucer_cup"), null, 35.0, false]
		"bench_back":
			return [_box_mesh(Vector3(1.8, 0.4, 0.06)), M.pier, 120.0, false]
		"bench_leg":
			return [_box_mesh(Vector3(0.08, 0.44, 0.5)), M.metal_dark, 100.0, false]
		"trunk":
			return [_cyl(0.16, 0.26, 3.0), M.bark, 300.0, false]
		"leaves0", "leaves1", "leaves2":
			var s := SphereMesh.new()
			s.radius = 1.0
			s.height = 2.0
			s.radial_segments = 10
			s.rings = 5
			return [s, M.leaves[int(key.substr(6))], 350.0, false]
		"palm_trunk":
			return [_cyl(0.16, 0.26, 7.0), _col_mat(Color(0.45, 0.35, 0.25), 0.9), 350.0, false]
		"palm_leaf":
			var pm := PrismMesh.new()
			pm.size = Vector3(0.9, 0.06, 3.2)
			var lm := _col_mat(Color.WHITE, 0.8)
			lm.vertex_color_use_as_albedo = true
			lm.cull_mode = BaseMaterial3D.CULL_DISABLED
			return [pm, lm, 350.0, true]
		"cone":
			return [_cyl(0.03, 0.22, 0.7, 10), _col_mat(Color(1.0, 0.4, 0.05), 0.5), 120.0, false]
		"cone_band":
			return [_cyl(0.1, 0.12, 0.1, 10), M.marking_white, 80.0, false]
		"barrier":
			return [_box_mesh(Vector3(2.4, 1.0, 0.3)), _col_mat(Color(0.95, 0.45, 0.1), 0.5), 150.0, false]
		"container":
			var cm := _col_mat(Color.WHITE, 0.7, 0.3)
			cm.vertex_color_use_as_albedo = true
			cm.albedo_texture = _corrugated.albedo_texture
			cm.uv1_scale = Vector3(6, 3, 1)
			return [_box_mesh(Vector3(6.1, 2.6, 2.44)), cm, 450.0, true]
		"bollard":
			return [_cyl(0.25, 0.3, 0.7), M.metal_dark, 120.0, false]
		"fence_post":
			return [_box_mesh(Vector3(0.08, 2.0, 0.08)), M.metal_light, 150.0, false]
		"fence_rail":
			return [_box_mesh(Vector3(1.0, 0.06, 0.06)), M.metal_light, 150.0, false]
		"fence_mesh":
			var fm := _col_mat(Color(0.7, 0.72, 0.75, 0.35), 0.5, 0.6)
			fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fm.cull_mode = BaseMaterial3D.CULL_DISABLED
			return [_box_mesh(Vector3(1.0, 1.5, 0.02)), fm, 120.0, false]
		"picket":
			return [_box_mesh(Vector3(0.09, 0.9, 0.04)), _col_mat(Color(0.95, 0.95, 0.92), 0.7), 110.0, false]
		"picket_rail":
			return [_box_mesh(Vector3(1.0, 0.07, 0.05)), _col_mat(Color(0.95, 0.95, 0.92), 0.7), 110.0, false]
		"mailbox_post":
			return [_box_mesh(Vector3(0.08, 1.1, 0.08)), M.bark, 80.0, false]
		"mailbox":
			var mb := _col_mat(Color.WHITE, 0.5, 0.4)
			mb.vertex_color_use_as_albedo = true
			return [_box_mesh(Vector3(0.25, 0.25, 0.5)), mb, 80.0, true]
		"rail_post":
			return [_box_mesh(Vector3(0.08, 1.0, 0.08)), M.metal_light, 150.0, false]
		"pier_post":
			return [_cyl(0.18, 0.18, 5.0), M.bark, 200.0, false]
		"guard_post":
			return [_box_mesh(Vector3(0.12, 0.8, 0.12)), M.metal_light, 150.0, false]
		"guard_rail":
			return [_box_mesh(Vector3(0.08, 0.3, 1.0)), M.metal_light, 200.0, false]
		"tyre":
			var t := TorusMesh.new()
			t.inner_radius = 0.18
			t.outer_radius = 0.36
			t.rings = 10
			t.ring_segments = 6
			return [t, _col_mat(Color(0.05, 0.05, 0.05), 0.9), 80.0, false]
		"umbrella_pole":
			return [_cyl(0.03, 0.03, 2.2, 6), M.metal_light, 150.0, false]
		"umbrella":
			var um := _col_mat(Color.WHITE, 0.8)
			um.vertex_color_use_as_albedo = true
			um.cull_mode = BaseMaterial3D.CULL_DISABLED
			return [_cyl(0.05, 1.4, 0.5, 10), um, 200.0, true]
		"towel":
			var tm := _col_mat(Color.WHITE, 0.95)
			tm.vertex_color_use_as_albedo = true
			return [_box_mesh(Vector3(0.9, 0.02, 1.8)), tm, 120.0, true]
		"telescope":
			return [_cyl(0.08, 0.12, 0.8), M.metal_dark, 80.0, false]
		"beacon_blue":
			var bm := _col_mat(Color(0.1, 0.2, 0.6))
			bm.emission_enabled = true
			bm.emission = Color(0.2, 0.4, 1.0)
			bm.emission_energy_multiplier = 3.0
			var s2 := SphereMesh.new()
			s2.radius = 0.25
			s2.height = 0.5
			return [s2, bm, 200.0, false]
	if key.begins_with("g0_") or key.begins_with("g1_"):
		var s := SphereMesh.new()
		s.radius = 0.13
		s.height = 0.26
		s.radial_segments = 8
		s.rings = 4
		return [s, c._signal_mats[key], 250.0, false]
	push_warning("No mesh for prop " + key)
	return [_box_mesh(Vector3.ONE * 0.3), M.metal_dark, 100.0, false]





func _power_lines() -> void:
	for e in c.edges.size():
		var ed: Dictionary = c.edges[e]
		if ed.sw <= 0.0 or ed.kind in ["highway", "alley"]:
			continue
		var s: float = ed.cum[ed.ta] + 8.0
		var s_end: float = ed.cum[ed.tb] - 6.0
		var prev: Array = []
		while s < s_end:
			var at := _at(ed, s)
			var dist: int = c.district_at(at[0])
			if not (dist == 1 or dist == 2) or not c.hq(at[0]) or c.height(at[0].x, at[0].z) < -0.3:
				prev = []
				s += 30.0
				continue
			var d: Vector3 = at[1]
			var n: Vector3 = c.right_of(d)
			var p: Vector3 = at[0] + n * (ed.w / 2.0 + 0.3)
			p.y = c.ground_y(p.x, p.z) + c.ROAD_LIFT + c.WALK_UP
			var b := Basis(Vector3.UP, atan2(d.x, d.z))
			mm("pole", Transform3D(Basis(), p + Vector3.UP * 4.3))
			mm("crossarm", Transform3D(b, p + Vector3.UP * 8.2))
			collide_cyl(p, 0.16, 6.0)
			var tops := []
			for k in 3:
				var tp: Vector3 = p + Vector3.UP * 8.36 + b.x * (k - 1) * 0.85
				mm("insulator", Transform3D(b, tp - Vector3.UP * 0.08))
				tops.append(tp)
			if prev.size() == 3:
				for k in 3:
					_wire(prev[k], tops[k])
			prev = tops
			s += 30.0



func _wire(a: Vector3, b: Vector3) -> void:
	var seg := 5
	var sag := a.distance_to(b) * 0.025
	var last := a
	for i in range(1, seg + 1):
		var t := float(i) / seg
		var p := a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
		var mid := (last + p) / 2.0
		var dir := p - last
		var len := dir.length()
		if len > 0.01:
			var z := dir / len
			var x := Vector3.UP.cross(z).normalized()
			if x.length() < 0.1:
				x = Vector3.RIGHT
			var y := z.cross(x)
			mm("wire", Transform3D(Basis(x, y, z * len), mid))
		last = p



func graffiti(p: Vector3, yaw: float, size: float) -> void:
	mm("graffiti%d" % (rng.randi() % 4), Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), p))


func _hill_trees() -> void:
	for p in c.hill_trees:
		var v := rng.randi() % 3
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.2, 2.2)), p)
		mm("hill_tree%d" % v, xf)


var _graffiti_mats := { }



func _graffiti_mat(v: int) -> StandardMaterial3D:
	if _graffiti_mats.has(v):
		return _graffiti_mats[v]
	var W := 256
	var H := 128
	var r := RandomNumberGenerator.new()
	r.seed = 4100 + v
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fill := Color.from_hsv(r.randf(), r.randf_range(0.6, 0.95), r.randf_range(0.75, 1.0))
	var line := Color.from_hsv(r.randf(), 0.8, 0.25) if r.randf() < 0.6 else Color(0.05, 0.05, 0.05)
	var strokes := []
	var x := 24.0
	while x < W - 30:

		var cw := r.randf_range(26, 42)
		for k in r.randi_range(2, 3):
			var a := Vector2(x + r.randf() * cw, r.randf_range(30, 98))
			var b := Vector2(x + r.randf() * cw, r.randf_range(30, 98))
			var c2 := (a + b) / 2.0 + Vector2(r.randf_range(-14, 14), r.randf_range(-14, 14))
			strokes.append([a, c2, b])
		x += cw + r.randf_range(2, 8)
	for pass_i in 2:
		var rad := 9.0 if pass_i == 0 else 6.0
		var col := line if pass_i == 0 else fill
		for st in strokes:
			for i in 24:
				var t := i / 23.0
				var q: Vector2 = (st[0] as Vector2).lerp(st[1], t).lerp((st[1] as Vector2).lerp(st[2], t), t)
				_disc(img, q, rad, col)

	for st in strokes:
		var q: Vector2 = st[1]
		_disc(img, q + Vector2(-2, -2), 2.0, Color(1, 1, 1, 0.9))
		if r.randf() < 0.5:
			var dx := int(q.x)
			for dy in r.randi_range(8, 22):
				_disc(img, Vector2(dx, q.y + 6 + dy), 1.2, fill)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.roughness = 0.8
	_graffiti_mats[v] = m
	return m


func _disc(img: Image, c0: Vector2, rad: float, col: Color) -> void:
	for yy in range(int(c0.y - rad), int(c0.y + rad) + 1):
		for xx in range(int(c0.x - rad), int(c0.x + rad) + 1):
			if xx >= 0 and yy >= 0 and xx < img.get_width() and yy < img.get_height() and Vector2(xx, yy).distance_to(c0) <= rad:
				img.set_pixel(xx, yy, col)


var _garage: StandardMaterial3D



func _garage_mat() -> StandardMaterial3D:
	if _garage:
		return _garage
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		var rib := 0.82 + 0.18 * (1.0 if (y % 16) < 14 else 0.0) - 0.08 * float(y % 16 == 13)
		for x in 64:
			img.set_pixel(x, y, Color(rib, rib, rib))
	img.generate_mipmaps()
	_garage = StandardMaterial3D.new()
	_garage.albedo_texture = ImageTexture.create_from_image(img)
	_garage.vertex_color_use_as_albedo = true
	_garage.roughness = 0.5
	_garage.metallic = 0.2
	return _garage
