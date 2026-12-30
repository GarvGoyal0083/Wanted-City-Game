extends RefCounted
## Richer ground, road paint and wall materials for High and Ultra.
## The city is built with the plain materials from materials.gd. This script remembers where they were used and
## swaps in a better version, so Low and Medium still draw exactly what they always did. The slowdown protection
## in day_night.gd can switch it off again while playing.

const SURFACE := preload("res://scripts/surface.gdshader")
const PAINT := preload("res://scripts/road_paint.gdshader")

var mats: RefCounted
var on := false
var noise_tex: ImageTexture
var detail_tex: ImageTexture
var _wet := 0.0
var _slots: Array = []                  # [mesh or node, surface (-1 = the whole node), plain material]
var _rich := { }                        # plain material -> better material
var _grounds: Array = []                # [plain material, tiles per metre, always green, brightness]
var _roots: Array = []


## A ground that takes its colour from the mesh (hills, beach) or from the material (lawns).
## "light" makes up for the shade between the leaves, so it looks as bright as the plain material.
func add_ground(m: StandardMaterial3D, per_m: float, light: float, green := false) -> void:
	_grounds.append([m, per_m, green, light])


## Finds every mesh below these nodes that uses one of the materials we have a better version of.
func track(roots: Array) -> void:
	var known := { }
	for m in _plain():
		known[m] = true
	var seen := { }
	for root in roots:
		for g in (root as Node).find_children("*", "GeometryInstance3D", true, false):
			if known.has(g.material_override):
				_slots.append([g, -1, g.material_override])
				continue
			var mesh: Mesh = null
			if g is MeshInstance3D:
				mesh = g.mesh
			elif g is MultiMeshInstance3D and g.multimesh:
				mesh = g.multimesh.mesh
			if mesh == null or seen.has(mesh):
				continue
			seen[mesh] = true
			for s in mesh.get_surface_count():
				var m := mesh.surface_get_material(s)
				if known.has(m):
					_slots.append([mesh, s, m])
	if on:
		_swap()


func set_on(want: bool) -> void:
	if want == on:
		return
	on = want
	if on and _rich.is_empty():
		_build()
	_swap()
	for a in _ao_list():
		(a[0] as StandardMaterial3D).ao_enabled = on
	set_wet(_wet, true)


func set_wet(w: float, force := false) -> void:
	if not force and absf(w - _wet) < 0.002:
		return
	_wet = w
	if not on:
		return
	for m in _rich.values():
		m.set_shader_parameter("wet", w)


func _swap() -> void:
	for s in _slots:
		if not is_instance_valid(s[0]):
			continue
		var m: Material = _rich[s[2]] if on else s[2]
		if s[1] < 0:
			s[0].material_override = m
		else:
			s[0].surface_set_material(s[1], m)


func _plain() -> Array:
	var list := [mats.asphalt, mats.asphalt_hq, mats.road_worn_hq, mats.sidewalk_hq, mats.curb_hq,
		mats.marking_white, mats.marking_yellow, mats.marking_white_worn, mats.marking_yellow_worn]
	for g in _grounds:
		list.append(g[0])
	return list


# Roofs, hedges and bark keep their normal material and only get an ambient occlusion map.
func _ao_list() -> Array:
	return [[mats.roof_clay, "clay_roof_tiles_02"], [mats.roof_grey, "grey_roof_tiles"], [mats.bark_hq, "bark_platanus"], [mats.hedge, "leafy_grass"]]


func _build() -> void:
	make_noise()
	_rich[mats.asphalt_hq] = _surface("asphalt_02", mats.asphalt_hq, "#define NOTILE", { "ao_gain": 1.25, "puddles": 1.0,
		"macro_amount": 0.17, "detail_depth": 0.35, "wet_tint": Color(0.55, 0.55, 0.58) })
	_rich[mats.asphalt] = _rich[mats.asphalt_hq]        # the ends of the streets used a plain grey noise
	_rich[mats.road_worn_hq] = _surface("road_damaged", mats.road_worn_hq, "#define NOTILE", { "ao_gain": 1.05, "puddles": 1.0,
		"macro_amount": 0.18, "detail_depth": 0.35, "wet_tint": Color(0.6, 0.6, 0.62) })
	_rich[mats.sidewalk_hq] = _surface("concrete_pavement", mats.sidewalk_hq, "#define SLABS", { "ao_gain": 1.15, "puddles": 0.6,
		"macro_amount": 0.15, "detail_depth": 0.35, "detail_scale": 5.3, "wet_tint": Color(0.75, 0.74, 0.72) })
	_rich[mats.curb_hq] = _surface("brushed_concrete", mats.curb_hq, "#define NOTILE", { "ao_gain": 1.05, "puddles": 0.2,
		"macro_amount": 0.18, "detail_depth": 0.4, "detail_scale": 3.7, "wet_tint": Color(0.8, 0.79, 0.76) })
	for g in _grounds:
		var plain: StandardMaterial3D = g[0]
		var base := _mean(plain.albedo_texture)
		var c := plain.albedo_color.srgb_to_linear()
		_rich[plain] = _surface("leafy_grass", plain, "#define GROUND\n#define NOTILE", { "uv_scale": Vector2.ONE * g[1], "ao_gain": 1.2,
			"macro_amount": 0.22, "detail_depth": 0.3, "detail_scale": 2.7, "force_green": 1.0 if g[2] else 0.0,
			"ground_gain": Vector3(base.r * c.r, base.g * c.g, base.b * c.b) * g[3] })
	for p in [[mats.marking_white, 0.55], [mats.marking_yellow, 0.55], [mats.marking_white_worn, 1.0], [mats.marking_yellow_worn, 1.0]]:
		var m := ShaderMaterial.new()
		m.shader = PAINT
		m.set_shader_parameter("paint", p[0].albedo_color)
		m.set_shader_parameter("wear", p[1])
		m.set_shader_parameter("tex_noise", noise_tex)
		m.set_shader_parameter("tex_detail", detail_tex)
		_rich[p[0]] = m
	for a in _ao_list():
		var sm: StandardMaterial3D = a[0]
		sm.ao_texture = load("res://textures/%s_arm.jpg" % a[1])
		sm.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		sm.ao_light_affect = 0.35


static var _shaders := { }


## The same shader with extra parts switched on.
static func variant(base: Shader, defines: String) -> Shader:
	var key := base.resource_path + defines
	if not _shaders.has(key):
		var sh := Shader.new()
		sh.code = base.code.replace("shader_type spatial;", "shader_type spatial;\n" + defines)
		_shaders[key] = sh
	return _shaders[key]


func _surface(scan: String, plain: StandardMaterial3D, defines: String, extra: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = variant(SURFACE, defines)
	var alb: Texture2D = load("res://textures/%s_diff.jpg" % scan)
	var mean := _mean(alb)
	m.set_shader_parameter("tex_albedo", alb)
	m.set_shader_parameter("tex_normal", load("res://textures/%s_nor.jpg" % scan))
	m.set_shader_parameter("tex_arm", load("res://textures/%s_arm.jpg" % scan))
	m.set_shader_parameter("tex_noise", noise_tex)
	m.set_shader_parameter("tex_detail", detail_tex)
	m.set_shader_parameter("mean_col", Vector3(mean.r, mean.g, mean.b))
	m.set_shader_parameter("uv_scale", Vector2(plain.uv1_scale.x, plain.uv1_scale.y))
	m.set_shader_parameter("tint", plain.albedo_color)
	for k in extra:
		m.set_shader_parameter(k, extra[k])
	return m


# Average colour of a picture, in linear light.
static func _mean(t: Texture2D) -> Color:
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
	return img.get_pixel(0, 0).srgb_to_linear()


## Two small pictures that every rich material shares: soft noise, and a fine grain with its normals.
func make_noise() -> void:
	if noise_tex:
		return
	var S := 256
	var layers: Array[PackedByteArray] = []
	for spec in [[911, 0.011, 4], [912, 0.010, 2], [913, 0.045, 4], [914, 0.09, 3]]:
		var n := FastNoiseLite.new()
		n.seed = spec[0]
		n.frequency = spec[1]
		n.fractal_octaves = spec[2]
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		var img := n.get_seamless_image(S, S)
		img.convert(Image.FORMAT_L8)
		layers.append(img.get_data())
	var grain := Image.create_from_data(S, S, false, Image.FORMAT_L8, layers[3])
	grain.convert(Image.FORMAT_RGBA8)
	grain.bump_map_to_normal_map(5.0)
	var nor := grain.get_data()
	var a := PackedByteArray()
	a.resize(S * S * 4)
	for i in S * S:
		var j := i * 4
		a[j] = layers[0][i]
		a[j + 1] = layers[1][i]
		a[j + 2] = layers[2][i]
		a[j + 3] = 255
		nor[j + 2] = layers[3][i]
	noise_tex = _tex(Image.create_from_data(S, S, false, Image.FORMAT_RGBA8, a))
	detail_tex = _tex(Image.create_from_data(S, S, false, Image.FORMAT_RGBA8, nor))


static func _tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
