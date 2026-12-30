extends RefCounted



var asphalt: StandardMaterial3D
var sidewalk: StandardMaterial3D
var curb: StandardMaterial3D
var grass: StandardMaterial3D
var pier: StandardMaterial3D
var roof: StandardMaterial3D
var marking_white: StandardMaterial3D
var marking_yellow: StandardMaterial3D
var metal_dark: StandardMaterial3D
var metal_light: StandardMaterial3D
var glass: StandardMaterial3D
var storefront: StandardMaterial3D
var water: StandardMaterial3D
var bark: StandardMaterial3D
var leaves: Array[StandardMaterial3D] = []
var lamp_bulb: StandardMaterial3D
var facades: Array[StandardMaterial3D] = []
var night_materials: Array[StandardMaterial3D] = []
var facades_uv: Array[StandardMaterial3D] = []
var painted: StandardMaterial3D
var wet := 0.0


var asphalt_hq: StandardMaterial3D
var road_worn_hq: StandardMaterial3D
var sidewalk_hq: StandardMaterial3D
var curb_hq: StandardMaterial3D
var grass_hq: StandardMaterial3D
var marking_white_worn: StandardMaterial3D
var marking_yellow_worn: StandardMaterial3D
var oil_stain: StandardMaterial3D
var crack_decal: StandardMaterial3D
var patch_decal: StandardMaterial3D
var soil: StandardMaterial3D
var facades_hq: Array[StandardMaterial3D] = []
var towers_hq: Array[StandardMaterial3D] = []
var walls_plain: Array[StandardMaterial3D] = []  # the six facade walls without windows
var roof_clay: StandardMaterial3D
var roof_grey: StandardMaterial3D
var bark_hq: StandardMaterial3D
var balcony_glass: StandardMaterial3D
var hedge: StandardMaterial3D
var leaf_cards: Array[StandardMaterial3D] = []
var surfaces: RefCounted               # better ground, paint and walls for High and Ultra
var kit: RefCounted


func _init() -> void:
	asphalt = _noise_material(Color(0.2, 0.2, 0.22), 0.05, 11, 0.3, 0.82, 0.8, 0.5)
	sidewalk = _tiles_material(Color(0.62, 0.61, 0.58), 512, 6, 21, 0.25)
	curb = _noise_material(Color(0.7, 0.69, 0.66), 0.05, 31, 0.4, 0.8, 2.0, 0.5)
	grass = _noise_material(Color(0.26, 0.4, 0.17), 0.1, 41, 0.45, 0.95, 2.0, 0.35)
	pier = _planks_material(Color(0.45, 0.36, 0.27))
	roof = _noise_material(Color(0.32, 0.31, 0.3), 0.1, 51, 0.5, 0.9, 3.0, 0.3)
	marking_white = _plain(Color(0.92, 0.92, 0.9), 0.6)
	marking_yellow = _plain(Color(0.95, 0.75, 0.2), 0.6)
	metal_dark = _plain(Color(0.12, 0.12, 0.13), 0.4, 0.8)
	metal_light = _plain(Color(0.7, 0.72, 0.75), 0.25, 1.0)
	bark = _noise_material(Color(0.33, 0.24, 0.17), 0.2, 61, 0.5, 0.95, 6.0, 1.0)
	for g in [Color(0.2, 0.38, 0.14), Color(0.26, 0.42, 0.16), Color(0.18, 0.32, 0.15)]:
		var m := _noise_material(g, 0.3, 71, 0.6, 0.9, 5.0, 0.5)
		leaves.append(m)

	glass = StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.1, 0.12)
	glass.metallic = 0.6
	glass.roughness = 0.05

	storefront = StandardMaterial3D.new()
	storefront.albedo_color = Color(0.1, 0.12, 0.14)
	storefront.metallic = 0.5
	storefront.roughness = 0.08
	storefront.emission_enabled = true
	storefront.emission = Color(1.0, 0.85, 0.6)
	night_materials.append(storefront)

	lamp_bulb = StandardMaterial3D.new()
	lamp_bulb.albedo_color = Color(1, 0.95, 0.85)
	lamp_bulb.emission_enabled = true
	lamp_bulb.emission = Color(1.0, 0.74, 0.44)
	night_materials.append(lamp_bulb)

	water = StandardMaterial3D.new()
	water.albedo_color = Color(0.05, 0.16, 0.2)
	water.metallic = 0.3
	water.roughness = 0.05
	water.normal_enabled = true
	water.normal_texture = _normal_from(_noise(256, 0.03, 81, 3), 6.0)
	water.normal_scale = 0.5
	water.uv1_scale = Vector3(40, 20, 1)


	var tints := {
		"brick": [Color(0.75, 0.42, 0.32), Color(0.6, 0.35, 0.28)],
		"plaster": [Color(0.92, 0.85, 0.72), Color(0.85, 0.7, 0.6), Color(0.75, 0.82, 0.8), Color(0.9, 0.9, 0.86)],
		"concrete": [Color(0.7, 0.7, 0.68), Color(0.55, 0.56, 0.58)],
		"glass": [Color(0.45, 0.6, 0.65), Color(0.35, 0.42, 0.5)],
	}
	var sd := 100
	for style in tints:
		for tint in tints[style]:
			sd += 1
			facades.append(_facade(style, tint, sd))
	for f in facades:
		var u := f.duplicate() as StandardMaterial3D
		u.uv1_triplanar = false
		u.uv1_scale = Vector3.ONE
		facades_uv.append(u)
	painted = StandardMaterial3D.new()
	painted.vertex_color_use_as_albedo = true
	painted.roughness = 0.75
	_make_hq()
	surfaces = preload("res://scripts/surfaces.gd").new()
	surfaces.mats = self
	surfaces.add_ground(grass, 0.45, 1.65, true)


## Called once, when the whole city stands.
func track_surfaces(city: Node, others: Array) -> void:
	kit = city.dress.kit
	surfaces.track([city] + others)
	kit.set_detail(surfaces.on, surfaces)


## Also used by the slowdown protection in day_night.gd.
func set_surface_detail(on: bool) -> void:
	surfaces.set_on(on)
	if kit:
		kit.set_detail(on, surfaces)


func _pbr(name: String, uv_scale: float, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/%s_diff.jpg" % name)
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load("res://textures/%s_nor.jpg" % name)
	m.roughness_texture = load("res://textures/%s_rough.jpg" % name)
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m




func _pbr_uv(name: String, per_m: float, tint := Color.WHITE) -> StandardMaterial3D:
	var m := _pbr(name, 1.0, tint)
	m.uv1_triplanar = false
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3(per_m * 4.0, per_m * 4.0, 1)
	return m


func _make_hq() -> void:
	asphalt_hq = _pbr_uv("asphalt_02", 0.2, Color(0.82, 0.82, 0.84))
	road_worn_hq = _pbr_uv("road_damaged", 0.16, Color(0.9, 0.9, 0.9))
	sidewalk_hq = _pbr_uv("concrete_pavement", 0.4, Color(1.0, 0.98, 0.94))
	curb_hq = _pbr_uv("brushed_concrete", 0.8, Color(1.05, 1.04, 1.0))
	grass_hq = _pbr("leafy_grass", 0.35, Color(0.95, 1.0, 0.85))
	soil = _noise_material(Color(0.28, 0.2, 0.14), 0.2, 141, 0.5, 0.95, 4.0, 1.0)
	marking_white_worn = _worn(Color(0.9, 0.9, 0.86), 151)
	marking_yellow_worn = _worn(Color(0.93, 0.72, 0.18), 152)
	oil_stain = _decal(_stain_image(161), 0.3)
	crack_decal = _decal(_crack_image(171), 0.9)
	patch_decal = _decal(_patch_image(181), 0.75)
	roof_clay = _pbr("clay_roof_tiles_02", 0.35, Color(0.86, 1.0, 1.25))
	roof_grey = _pbr("grey_roof_tiles", 0.3, Color(0.95, 0.96, 1.05))
	for r in [roof_clay, roof_grey]:
		r.uv1_triplanar = false
		r.uv1_world_triplanar = false
		r.uv1_scale = Vector3(2.0, 1.6, 1)
	bark_hq = _pbr("bark_platanus", 1.0)
	hedge = _pbr("leafy_grass", 0.9, Color(0.55, 0.75, 0.45))
	balcony_glass = StandardMaterial3D.new()
	balcony_glass.albedo_color = Color(0.55, 0.7, 0.75, 0.35)
	balcony_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	balcony_glass.roughness = 0.05
	balcony_glass.metallic = 0.4

	var walls := [
		["white_stucco", 2.0, Color(1.0, 0.98, 0.94), Color(0.25, 0.25, 0.27), 301],
		["white_stucco", 2.0, Color(1.0, 0.86, 0.74), Color(0.95, 0.95, 0.93), 302],
		["yellow_plaster", 2.0, Color(1.0, 0.95, 0.85), Color(0.95, 0.95, 0.93), 303],
		["red_brick_03", 1.0, Color(1.0, 0.95, 0.92), Color(0.92, 0.92, 0.9), 304],
		["concrete_wall_008", 2.7, Color(0.95, 0.95, 0.95), Color(0.18, 0.18, 0.2), 305],
		["painted_plaster_wall", 2.0, Color(0.82, 0.92, 0.95), Color(0.95, 0.95, 0.93), 306],
	]
	for w in walls:
		var m := _facade_hq(w[0], w[1], w[2], w[3], w[4])
		facades_hq.append(m)
		var pm := _pbr(w[0], 1.0, w[2])
		var scan = load("res://textures/%s_diff.jpg" % w[0])
		if scan is Image:                  # these scans are imported as pictures, not as textures
			scan = scan.duplicate()
			if scan.is_compressed():
				scan.decompress()
			pm.albedo_texture = _tex(scan)
		pm.uv1_triplanar = false
		pm.uv1_world_triplanar = false
		pm.uv1_scale = Vector3(8.0 / w[1], 8.0 / w[1], 1)
		walls_plain.append(pm)
		night_materials.append(m)
	towers_hq.append(_tower_glass(Color(0.42, 0.55, 0.62), Color(0.75, 0.78, 0.8), 311))
	towers_hq.append(_tower_glass(Color(0.3, 0.38, 0.45), Color(0.2, 0.22, 0.25), 312))
	towers_hq.append(_tower_glass(Color(0.5, 0.52, 0.45), Color(0.85, 0.83, 0.78), 313))




func _facade_hq(wall: String, scan_m: float, tint: Color, frame: Color, sd: int) -> StandardMaterial3D:
	var S := 512
	var px_per_m := S / 6.4
	var src: Image = load("res://textures/%s_diff.jpg" % wall)
	src = src.duplicate()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGB8)
	var cell := maxi(16, int(scan_m * px_per_m))
	src.resize(cell, cell, Image.INTERPOLATE_BILINEAR)
	var img := Image.create(S, S, false, Image.FORMAT_RGB8)
	for y in range(0, S, cell):
		for x in range(0, S, cell):
			img.blit_rect(src, Rect2i(0, 0, mini(cell, S - x), mini(cell, S - y)), Vector2i(x, y))
	var height := img.duplicate() as Image
	height.adjust_bcs(0.6, 0.6, 0.0)
	var rough := Image.create(S, S, false, Image.FORMAT_RGB8)
	rough.fill(Color(0.88, 0.88, 0.88))
	var emit := Image.create(S, S, false, Image.FORMAT_RGB8)
	emit.fill(Color.BLACK)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var bay := S / 2
	for bx in 2:
		for fy in 2:

			var ww := int(1.4 * px_per_m)
			var wh := int(1.7 * px_per_m)
			var x0 := bx * bay + (bay - ww) / 2
			var y0 := fy * bay + bay - int(0.9 * px_per_m) - wh
			var r := Rect2i(x0, y0, ww, wh)
			var fr := r.grow(6)
			img.fill_rect(fr, frame)
			height.fill_rect(fr, Color(0.75, 0.75, 0.75))

			for yy in wh:
				var t := float(yy) / wh
				var g := Color(0.32, 0.4, 0.48).lerp(Color(0.12, 0.15, 0.19), t)
				img.fill_rect(Rect2i(x0, y0 + yy, ww, 1), g)
			img.fill_rect(Rect2i(x0 + ww / 2 - 2, y0, 4, wh), frame)
			img.fill_rect(Rect2i(x0, y0 + wh / 3, ww, 3), frame)
			img.fill_rect(Rect2i(fr.position.x - 6, fr.end.y, fr.size.x + 12, 8), Color(0.85, 0.84, 0.8))
			height.fill_rect(Rect2i(fr.position.x - 6, fr.end.y, fr.size.x + 12, 8), Color(0.85, 0.85, 0.85))
			height.fill_rect(r, Color(0.15, 0.15, 0.15))
			rough.fill_rect(r, Color(0.06, 0.06, 0.06))

			if rng.randf() < 0.35:
				var bh := int(wh * rng.randf_range(0.2, 0.6))
				img.fill_rect(Rect2i(x0, y0, ww, bh), Color(0.85, 0.82, 0.75) * rng.randf_range(0.8, 1.0))
			if rng.randf() < 0.5:
				var warm := Color(1.0, rng.randf_range(0.75, 0.9), rng.randf_range(0.45, 0.7))
				emit.fill_rect(r, warm * rng.randf_range(0.5, 1.0))

	for fy in 2:
		img.fill_rect(Rect2i(0, fy * bay + bay - 6, S, 6), (tint * 0.8).lerp(Color(0.6, 0.6, 0.6), 0.5))
		height.fill_rect(Rect2i(0, fy * bay + bay - 6, S, 6), Color(0.8, 0.8, 0.8))
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _tex(img)
	m.roughness_texture = _tex(rough)
	m.roughness = 1.0
	m.normal_enabled = true
	m.normal_texture = _normal_from(height, 3.0)
	m.emission_enabled = true
	m.emission = Color.WHITE
	m.emission_texture = _tex(emit)
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_energy_multiplier = 0.0
	m.uv1_scale = Vector3(8.0 / 6.4, 8.0 / 6.4, 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m



func _tower_glass(glass_col: Color, mullion: Color, sd: int) -> StandardMaterial3D:
	var S := 256
	var px := S / 6.4
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var img := Image.create(S, S, false, Image.FORMAT_RGB8)
	var rough := Image.create(S, S, false, Image.FORMAT_RGB8)
	var emit := Image.create(S, S, false, Image.FORMAT_RGB8)
	var height := Image.create(S, S, false, Image.FORMAT_RGB8)
	emit.fill(Color.BLACK)
	height.fill(Color(0.4, 0.4, 0.4))
	rough.fill(Color(0.04, 0.04, 0.04))
	for yy in S:
		var t := float(yy % int(3.2 * px)) / (3.2 * px)
		img.fill_rect(Rect2i(0, yy, S, 1), glass_col.lerp(glass_col * 0.7, t))
	for fy in 2:
		var band := Rect2i(0, int(fy * 3.2 * px + 2.6 * px), S, int(0.6 * px))
		img.fill_rect(band, glass_col * 0.55)
		rough.fill_rect(band, Color(0.3, 0.3, 0.3))
		for k in 4:
			if rng.randf() < 0.45:
				emit.fill_rect(Rect2i(int(k * 1.6 * px), int(fy * 3.2 * px), int(1.6 * px), int(2.6 * px)), Color(1.0, 0.92, 0.75) * rng.randf_range(0.4, 0.9))
	for k in 5:
		var x := int(k * 1.6 * px)
		img.fill_rect(Rect2i(x - 2, 0, 4, S), mullion)
		height.fill_rect(Rect2i(x - 2, 0, 4, S), Color(0.8, 0.8, 0.8))
		rough.fill_rect(Rect2i(x - 2, 0, 4, S), Color(0.35, 0.35, 0.35))
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(img)
	m.albedo_color = Color(1, 1, 1)
	m.metallic = 0.65
	m.roughness_texture = _tex(rough)
	m.roughness = 1.0
	m.normal_enabled = true
	m.normal_texture = _normal_from(height, 2.0)
	m.emission_enabled = true
	m.emission = Color.WHITE
	m.emission_texture = _tex(emit)
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_energy_multiplier = 0.0
	m.uv1_scale = Vector3(8.0 / 6.4, 8.0 / 6.4, 1)
	night_materials.append(m)
	return m



func _worn(col: Color, sd: int) -> StandardMaterial3D:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.frequency = 0.04
	n.fractal_octaves = 4
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var v := n.get_noise_2d(x, y) * 0.5 + 0.5
			var g := 0.8 + 0.2 * v
			img.set_pixel(x, y, Color(g, g, g, 1.0 if v > 0.33 else 0.0))
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = _tex(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.roughness = 0.65
	m.uv1_scale = Vector3.ONE * 1.4
	return m


func _decal(img: Image, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.roughness = rough
	m.render_priority = 1
	return m



func _stain_image(sd: int) -> Image:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.frequency = 0.05
	var S := 128
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var d := Vector2(x - S / 2.0, y - S / 2.0).length() / (S / 2.0)
			var a := clampf((1.0 - d) * 1.6 + n.get_noise_2d(x, y) * 0.8, 0.0, 1.0) * 0.6
			img.set_pixel(x, y, Color(0.03, 0.03, 0.025, a))
	return img



func _crack_image(sd: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var walkers := [[Vector2(S / 2.0, 10.0), PI / 2.0, 1.0]]
	var steps := 0
	while not walkers.is_empty() and steps < 4000:
		steps += 1
		var w: Array = walkers.pop_back()
		var p: Vector2 = w[0]
		var a: float = w[1]
		var life: float = w[2]
		for k in int(80 * life):
			a += rng.randf_range(-0.35, 0.35)
			p += Vector2(cos(a), sin(a)) * 1.5
			if p.x < 1 or p.y < 1 or p.x > S - 2 or p.y > S - 2:
				break
			var wd := 1 if life < 0.7 else 2
			img.fill_rect(Rect2i(int(p.x), int(p.y), wd, wd), Color(0.02, 0.02, 0.02, 0.85))
			if rng.randf() < 0.025 and life > 0.4:
				walkers.append([p, a + rng.randf_range(-1.2, 1.2), life * 0.6])
	return img



func _patch_image(sd: int) -> Image:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.frequency = 0.2
	var S := 64
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var edge := mini(mini(x, y), mini(S - 1 - x, S - 1 - y))
			var a := 0.85 if edge > 1 else 0.95
			var g := 0.09 + n.get_noise_2d(x, y) * 0.02
			if edge <= 1:
				g = 0.04
			img.set_pixel(x, y, Color(g, g, g * 1.05, a))
	return img


func set_night(amount: float) -> void:
	storefront.emission_energy_multiplier = amount * 0.2
	lamp_bulb.emission_energy_multiplier = amount * 7.0
	for m in facades:
		m.emission_energy_multiplier = amount * 2.5
	for m in facades_uv:
		m.emission_energy_multiplier = amount * 2.5
	for m in facades_hq:
		m.emission_energy_multiplier = amount * 0.7
	for m in towers_hq:
		m.emission_energy_multiplier = amount * 1.0




func set_quality(q: int) -> void:
	var all: Array = [asphalt_hq, road_worn_hq, sidewalk_hq, curb_hq, grass_hq, hedge, roof_clay, roof_grey]
	all.append_array(facades_hq)
	all.append_array(towers_hq)
	for m in all:
		if m:
			m.normal_enabled = q >= 1 and m.normal_texture != null
	set_surface_detail(q >= 2)



func set_wet(amount: float) -> void:
	wet = amount
	surfaces.set_wet(amount)
	asphalt.roughness = lerpf(0.82, 0.12, amount)
	asphalt.metallic_specular = lerpf(0.5, 0.9, amount)
	asphalt.albedo_color = Color(0.2, 0.2, 0.22).lerp(Color(0.12, 0.12, 0.14), amount) * 1.6
	sidewalk.roughness = lerpf(0.85, 0.3, amount)
	curb.roughness = lerpf(0.8, 0.35, amount)

	for m in [asphalt_hq, road_worn_hq, sidewalk_hq, curb_hq]:
		m.roughness = lerpf(1.0, 0.2, amount)
	asphalt_hq.albedo_color = Color(0.82, 0.82, 0.84).lerp(Color(0.55, 0.55, 0.58), amount)
	road_worn_hq.albedo_color = Color(0.9, 0.9, 0.9).lerp(Color(0.6, 0.6, 0.62), amount)
	sidewalk_hq.albedo_color = Color(1.0, 0.98, 0.94).lerp(Color(0.75, 0.74, 0.72), amount)




func _noise(size: int, freq: float, sd: int, octaves := 5) -> Image:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.frequency = freq
	n.fractal_octaves = octaves
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var img := n.get_seamless_image(size, size)
	img.convert(Image.FORMAT_RGB8)
	return img


func _tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _normal_from(height: Image, strength: float) -> ImageTexture:
	var n := height.duplicate() as Image
	n.convert(Image.FORMAT_RGBA8)
	n.bump_map_to_normal_map(strength)
	return _tex(n)



func _noise_material(base: Color, freq: float, sd: int, contrast: float, rough: float,
		bump: float, uv_scale: float) -> StandardMaterial3D:
	var h := _noise(256, freq, sd)
	var alb := h.duplicate() as Image
	alb.adjust_bcs(1.0, contrast, 1.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = base * 1.6
	m.albedo_texture = _tex(alb)
	m.roughness = rough
	m.normal_enabled = true
	m.normal_texture = _normal_from(h, bump)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	return m



func _tiles_material(base: Color, size: int, tiles: int, sd: int, uv_scale: float) -> StandardMaterial3D:
	var img := _noise(size, 0.05, sd)
	img.adjust_bcs(1.0, 0.15, 1.0)
	var step := size / tiles
	var seam := Color(0.35, 0.35, 0.35)
	for i in tiles:
		img.fill_rect(Rect2i(i * step, 0, 3, size), seam)
		img.fill_rect(Rect2i(0, i * step, size, 3), seam)
	var m := StandardMaterial3D.new()
	m.albedo_color = base * 1.4
	m.albedo_texture = _tex(img)
	m.roughness = 0.85
	m.normal_enabled = true
	m.normal_texture = _normal_from(img, 2.0)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	return m


func _planks_material(base: Color) -> StandardMaterial3D:
	var img := _noise(256, 0.02, 91, 3)
	img.resize(256, 256)
	img.adjust_bcs(1.0, 0.5, 1.0)
	for i in 8:
		img.fill_rect(Rect2i(0, i * 32, 256, 2), Color(0.15, 0.15, 0.15))
	var m := StandardMaterial3D.new()
	m.albedo_color = base * 1.5
	m.albedo_texture = _tex(img)
	m.roughness = 0.8
	m.normal_enabled = true
	m.normal_texture = _normal_from(img, 2.0)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.25
	return m


func _plain(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m



func _facade(style: String, tint: Color, sd: int) -> StandardMaterial3D:
	var S := 256
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var wall := _noise(S, 0.06, sd, 4)
	wall.adjust_bcs(1.0, 0.25, 1.0)
	var rough := Image.create(S, S, false, Image.FORMAT_RGB8)
	rough.fill(Color(0.85, 0.85, 0.85))
	var emit := Image.create(S, S, false, Image.FORMAT_RGB8)
	emit.fill(Color.BLACK)
	var height := Image.create(S, S, false, Image.FORMAT_RGB8)
	height.fill(Color(0.6, 0.6, 0.6))

	if style == "brick":
		var bw := 16
		var bh := 6
		for row in S / bh:
			var off := (bw / 2) if row % 2 == 1 else 0
			for col in S / bw + 1:
				var shade := rng.randf_range(0.82, 1.0)
				var r := Rect2i(col * bw - off, row * bh, bw - 2, bh - 1)
				wall.fill_rect(r, Color(shade, shade, shade))
				height.fill_rect(r, Color(0.8, 0.8, 0.8))
	elif style == "concrete":
		for row in 4:
			wall.fill_rect(Rect2i(0, row * 64 + 60, S, 4), Color(0.55, 0.55, 0.55))
	var glass_style := style == "glass"
	var win_col := Color(0.12, 0.16, 0.2)
	var frame := Color(0.95, 0.95, 0.95) if style != "concrete" else Color(0.3, 0.3, 0.32)

	if glass_style:

		wall.fill(Color(0.55, 0.6, 0.65))
		rough.fill(Color(0.06, 0.06, 0.06))
		for i in 4:
			for j in 4:
				var r := Rect2i(i * 64 + 3, j * 64 + 3, 58, 58)
				wall.fill_rect(r, Color(0.35, 0.42, 0.48) * rng.randf_range(0.85, 1.05))
				if rng.randf() < 0.45:
					emit.fill_rect(r, Color(1.0, 0.9, 0.7) * rng.randf_range(0.4, 0.9))
				height.fill_rect(r, Color(0.5, 0.5, 0.5))
	else:
		for wx in 2:
			for wy in 2:
				var r := Rect2i(wx * 128 + 34, wy * 128 + 30, 60, 74)
				wall.fill_rect(r.grow(5), frame)
				wall.fill_rect(r, win_col)
				wall.fill_rect(Rect2i(r.position.x + 28, r.position.y, 4, r.size.y), frame)
				wall.fill_rect(Rect2i(r.position.x - 8, r.end.y + 5, r.size.x + 16, 6), frame)
				rough.fill_rect(r, Color(0.05, 0.05, 0.05))
				height.fill_rect(r.grow(5), Color(0.7, 0.7, 0.7))
				height.fill_rect(r, Color(0.3, 0.3, 0.3))
				if rng.randf() < 0.5:
					var warm := Color(1.0, rng.randf_range(0.75, 0.9), rng.randf_range(0.45, 0.7))
					emit.fill_rect(r, warm * rng.randf_range(0.5, 1.0))

	var m := StandardMaterial3D.new()
	m.albedo_color = tint * 1.25 if not glass_style else tint * 1.6
	m.albedo_texture = _tex(wall)
	m.roughness_texture = _tex(rough)
	m.roughness = 1.0
	m.metallic = 0.25 if glass_style else 0.0
	m.normal_enabled = true
	m.normal_texture = _normal_from(height, 4.0)
	m.emission_enabled = true
	m.emission = Color.WHITE
	m.emission_texture = _tex(emit)
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_energy_multiplier = 0.0
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / 8.0
	return m
