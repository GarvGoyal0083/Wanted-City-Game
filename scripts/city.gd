extends Node3D





const Layout := preload("res://scripts/city_layout.gd")
const Batch := preload("res://scripts/mesh_batch.gd")
const Dress := preload("res://scripts/city_dress.gd")

const WATER_Y := -1.2
const ROAD_LIFT := 0.06
const WALK_UP := 0.14
const LIGHT_CYCLE := 24.0
const MAP_HALF := 260.0
const HM_STEP := 2.0
const OCC_CELL := 2.0
const MERGE_DIST := 6.0
const SNAP_DIST := 5.0

var mats: RefCounted
var rng := RandomNumberGenerator.new()
var light_time := 0.0
var batch: RefCounted
var dress: RefCounted


var nodes: Array[Vector3] = []
var node_deg := PackedInt32Array()
var node_r := PackedFloat32Array()
var node_signal := PackedByteArray()
var adj: Array = []
var edges: Array = []
var _control := { }
var _light_group := { }
var flow := PackedFloat32Array()


var spawn_pos := Vector3.ZERO
var giver_pos := Vector3.ZERO
var station_pos := Vector3.ZERO
var garage_pos := Vector3.ZERO
var docks_pos := Vector3.ZERO
var spray_pos := Vector3.ZERO
var guns_pos := Vector3.ZERO
var safehouse_pos := Vector3.ZERO
var hospital_pos := Vector3.ZERO
var bank_pos := Vector3.ZERO
var lookout_pos := Vector3.ZERO
var race_points: Array[Vector3] = []
var parking_spots: Array = []
var van_spot: Array = []
var specials := { }


var map_roads: Array = []
var map_buildings: Array = []
var map_water: Array = []
var map_parks: Array = []

var _noise := FastNoiseLite.new()
var _occ := PackedByteArray()
var _occ_n := 0
var _signal_mats := { }
var _lamp_lights: Node3D
var _light_tick := 0.0
var _night := 0.0
const NEON_RANGE := 70.0
var max_lamps := 12
var max_neon := 0
var _neon_lights: Node3D
var _water: MeshInstance3D
var tree_shadows: Array = []


func set_prop_shadows(on: bool) -> void:
	for mmi in tree_shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF



# More real lights on High and Ultra. Low and Medium keep their original budget.
func set_light_quality(q: int) -> void:
	max_lamps = [12, 12, 18, 24][q]
	max_neon = [0, 0, 8, 12][q]
	if dress and dress.kit:
		dress.kit.set_quality(q)
	if max_neon == 0:
		_show_nearest(_neon_lights, Vector3.ZERO, 0.0, 0)


# Things that move or appear later must not be baked into Ultra's global illumination,
# or they would leave coloured ghosts behind.
static func exclude_from_gi(root: Node) -> void:
	if root is GeometryInstance3D:
		(root as GeometryInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for ch in root.get_children():
		exclude_from_gi(ch)


static func scale_ranges(root: Node, k: float) -> void:
	if root is GeometryInstance3D:
		var g := root as GeometryInstance3D
		if g.visibility_range_end > 0.0 or g.has_meta("vr"):
			if not g.has_meta("vr"):
				g.set_meta("vr", g.visibility_range_end)
			g.visibility_range_end = float(g.get_meta("vr")) * k
		if g.visibility_range_begin > 0.0 or g.has_meta("vrb"):
			if not g.has_meta("vrb"):
				g.set_meta("vrb", g.visibility_range_begin)
			g.visibility_range_begin = float(g.get_meta("vrb")) * k
	for ch in root.get_children():
		scale_ranges(ch, k)


func build() -> void:
	rng.seed = 1337
	_noise.seed = 4242
	_noise.frequency = 0.012
	_noise.fractal_octaves = 3
	batch = Batch.new()
	_lamp_lights = Node3D.new()
	_lamp_lights.name = "LampLights"
	add_child(_lamp_lights)
	_neon_lights = Node3D.new()
	_neon_lights.name = "NeonLights"
	add_child(_neon_lights)
	add_to_group("night_lights")
	_occ_n = int(MAP_HALF * 2.0 / OCC_CELL)
	_occ.resize(_occ_n * _occ_n)

	_build_graph()
	_classify_junctions()
	_build_terrain()
	_build_water()
	_mark_roads_occupied()
	_place_specials()
	dress = Dress.new()
	dress.c = self
	dress.build_all()
	_build_road_meshes()
	_build_junction_controls()
	_build_minimap_data()
	batch.build(self)
	dress.flush()
	_invisible_walls()


func _process(delta: float) -> void:
	light_time = fmod(light_time + delta, LIGHT_CYCLE)
	_light_tick -= delta
	if _light_tick <= 0.0:
		_light_tick = 0.25
		_update_lamps()
	for g in 2:
		var st := _group_state(g)
		for col in ["red", "yellow", "green"]:
			var m: StandardMaterial3D = _signal_mats["g%d_%s" % [g, col]]
			m.emission_energy_multiplier = 5.0 if st == col else 0.05


func set_night(n: float) -> void:
	_night = n
	_lamp_lights.visible = n > 0.3
	_neon_lights.visible = n > 0.3
	if dress:
		dress.set_night(n)



func _update_lamps() -> void:
	if _night <= 0.3:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_show_nearest(_lamp_lights, cam.global_position, 110.0, max_lamps)
	if max_neon > 0:
		_show_nearest(_neon_lights, cam.global_position, NEON_RANGE, max_neon)


func _show_nearest(group: Node3D, cp: Vector3, reach: float, budget: int) -> void:
	var near := []
	for l in group.get_children():
		var d: float = (l as Node3D).position.distance_squared_to(cp)
		if d < reach * reach:
			near.append([d, l])
		else:
			l.visible = false
	near.sort_custom(func(a, b): return a[0] < b[0])
	for i in near.size():
		near[i][1].visible = i < budget


# Street lamps shine down in a wide warm cone, so the pool lands on the road
# instead of washing out the walls above the lamp.
func street_light(pos: Vector3, energy: float, rng_m: float) -> void:
	var l := SpotLight3D.new()
	l.position = pos
	l.rotation_degrees.x = -90.0
	l.spot_range = rng_m
	l.spot_angle = 70.0
	l.spot_angle_attenuation = 1.5
	l.light_energy = energy * 2.4
	l.light_color = Color(1.0, 0.74, 0.46)
	l.light_volumetric_fog_energy = 1.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = 80.0
	l.distance_fade_length = 25.0
	l.visible = false
	_lamp_lights.add_child(l)


# Coloured spill on the pavement in front of a neon sign.
func neon_light(pos: Vector3, col: Color) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.omni_range = 8.0
	l.light_energy = 1.3
	l.light_color = col
	l.light_specular = 0.4
	l.light_volumetric_fog_energy = 0.8
	l.distance_fade_enabled = true
	l.distance_fade_begin = 50.0
	l.distance_fade_length = 20.0
	l.visible = false
	_neon_lights.add_child(l)


func lamp_light(pos: Vector3, energy := 2.2, rng_m := 17.0) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.omni_range = rng_m
	l.light_energy = energy * 1.8
	l.light_color = Color(1.0, 0.8, 0.55)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 80.0
	l.distance_fade_length = 25.0
	l.visible = false
	l.light_volumetric_fog_energy = 0.15
	_lamp_lights.add_child(l)




static func _ss(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _suburb_mask(x: float, z: float) -> float:
	var west := _ss(-102.0, -135.0, x)
	var north := _ss(-110.0, -140.0, z) * _ss(30.0, 5.0, x)
	var m := maxf(west, north)
	return m * _ss(-228.0, -212.0, x) * _ss(-228.0, -212.0, z) * _ss(110.0, 75.0, z)



func height(x: float, z: float) -> float:
	var h := 0.0
	var m := _suburb_mask(x, z)
	if m > 0.0:
		h = m * maxf(0.0, 1.8 + 4.0 * _noise.get_noise_2d(x, z))
		var d := Vector2(x, z).distance_to(Layout.LOOKOUT)
		if d < 80.0:
			h += 15.0 * _ss(80.0, 0.0, d) * m
	var dx := absf(x - Layout.river_x(z))
	if dx < 18.0:
		h = minf(h, lerpf(-4.5, 0.0, _ss(11.0, 17.0, dx)))
	if x > 88.0:
		if z > Layout.QUAY_Z:
			h = -5.0
	else:
		var zc := Layout.coast_z(x)
		if z > zc - 30.0:
			h = minf(h, -4.6 * _ss(zc - 30.0, zc + 30.0, z))
	return h



func ground_y(x: float, z: float) -> float:
	return maxf(height(x, z), 0.0)


func is_water(x: float, z: float) -> bool:
	return height(x, z) < WATER_Y - 0.2




var bench_spots: Array = []
var bench_taken := { }
# Places where people do things: shop windows, bus stops, food stalls and cafe chairs.
var shop_spots: Array = []
var bus_spots: Array = []
var stall_spots: Array = []
var cafe_seats: Array = []
var cafe_taken := { }
var hq_districts: Array = [] if OS.has_environment("PV_NOHQ") else [0, 1, 2, 3, 4, 5]
var hill_trees: Array = []


func hq(p: Vector3) -> bool:
	return Layout.district_at(p.x, p.z) in hq_districts


func district_at(p: Vector3) -> int:
	return Layout.district_at(p.x, p.z)


func district_name(p: Vector3) -> String:
	return Layout.DISTRICT_NAMES[district_at(p)]


func _ground_color(x: float, z: float, h: float) -> Color:
	var n := _noise.get_noise_2d(x * 3.0, z * 3.0) * 0.06
	if h < WATER_Y - 0.4:
		return Color(0.33, 0.3, 0.22)
	var d := Layout.district_at(x, z)
	if (x < 88.0 and z > Layout.coast_z(x) - 30.0) or (d == 3 and z > 150.0):
		return Color(0.86 + n, 0.78 + n, 0.58 + n)
	if absf(x - Layout.river_x(z)) < 27.0:
		return Color(0.3 + n, 0.42 + n, 0.2)
	match d:
		0:
			return Color(0.44 + n, 0.44 + n, 0.42 + n)
		1:
			return Color(0.46 + n, 0.41 + n, 0.36 + n)
		2:
			return Color(0.5 + n, 0.5 + n, 0.48 + n)
		3:
			return Color(0.74 + n, 0.68 + n, 0.5 + n)
	return Color(0.27 + n, 0.42 + n * 2.0, 0.17)


func _build_terrain() -> void:
	var n := int(MAP_HALF * 2.0 / HM_STEP) + 1
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for iz in n:
		for ix in n:
			hs[iz * n + ix] = height(-MAP_HALF + ix * HM_STEP, -MAP_HALF + iz * HM_STEP)

	var body := StaticBody3D.new()
	body.name = "Terrain"
	add_child(body)
	var cs := CollisionShape3D.new()
	var shape := HeightMapShape3D.new()
	shape.map_width = n
	shape.map_depth = n
	var half := PackedFloat32Array()
	half.resize(n * n)
	for i in n * n:
		half[i] = hs[i] / HM_STEP
	shape.map_data = half
	cs.shape = shape
	cs.scale = Vector3.ONE * HM_STEP
	body.add_child(cs)

	var tm := StandardMaterial3D.new()
	tm.vertex_color_use_as_albedo = true
	tm.albedo_texture = mats.grass.albedo_texture
	tm.albedo_color = Color(0.62, 0.62, 0.62)
	tm.normal_enabled = true
	tm.normal_texture = mats.grass.normal_texture
	tm.normal_scale = 0.6
	tm.roughness = 0.95
	tm.uv1_triplanar = true
	tm.uv1_scale = Vector3.ONE * 0.3
	mats.surfaces.add_ground(tm, 0.45, 1.5)
	var CH := 40
	var cz := 0
	while cz < n - 1:
		var cx := 0
		while cx < n - 1:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var w := mini(CH, n - 1 - cx) + 1
			var d := mini(CH, n - 1 - cz) + 1
			for jz in d:
				for jx in w:
					var ix := cx + jx
					var iz := cz + jz
					var x := -MAP_HALF + ix * HM_STEP
					var z := -MAP_HALF + iz * HM_STEP
					var h := hs[iz * n + ix]
					var hl := hs[iz * n + maxi(ix - 1, 0)]
					var hr := hs[iz * n + mini(ix + 1, n - 1)]
					var hu := hs[maxi(iz - 1, 0) * n + ix]
					var hd := hs[mini(iz + 1, n - 1) * n + ix]
					st.set_normal(Vector3(hl - hr, 2.0 * HM_STEP, hu - hd).normalized())
					st.set_color(_ground_color(x, z, h))
					st.add_vertex(Vector3(x, h, z))
			for jz in d - 1:
				for jx in w - 1:
					var i0 := jz * w + jx
					st.add_index(i0)
					st.add_index(i0 + 1)
					st.add_index(i0 + w)
					st.add_index(i0 + 1)
					st.add_index(i0 + w + 1)
					st.add_index(i0 + w)
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = tm
			add_child(mi)
			cx += CH
		cz += CH

	var far := 1400.0
	var rx := Layout.river_x(-MAP_HALF)
	var outer := [
		[Vector2(-far, -far), Vector2(rx - 14.0, -MAP_HALF)],
		[Vector2(rx + 14.0, -far), Vector2(far, -MAP_HALF)],
		[Vector2(-far, -MAP_HALF), Vector2(-MAP_HALF, Layout.coast_z(-MAP_HALF) - 8.0)],
		[Vector2(MAP_HALF, -MAP_HALF), Vector2(far, Layout.QUAY_Z)],
	]
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.25, 0.36, 0.17)
	gm.albedo_texture = mats.grass.albedo_texture
	gm.uv1_triplanar = true
	gm.uv1_scale = Vector3.ONE * 0.05
	gm.roughness = 0.95
	gm.vertex_color_use_as_albedo = true
	gm.albedo_color = Color(1, 1, 1)
	gm.uv1_scale = Vector3.ONE * 0.08
	mats.surfaces.add_ground(gm, 0.3, 1.9)
	var hn := FastNoiseLite.new()
	_hn = hn
	hn.seed = 77
	hn.frequency = 0.0035
	hn.fractal_octaves = 4
	var tn := FastNoiseLite.new()
	tn.seed = 78
	tn.frequency = 0.02

	var tree_cells: Array[Vector2] = []
	for o in outer:
		var a: Vector2 = o[0]
		var b: Vector2 = o[1]
		var step := 25.0
		var nx := int(ceilf((b.x - a.x) / step)) + 1
		var nz := int(ceilf((b.y - a.y) / step)) + 1
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var H := PackedFloat32Array()
		H.resize(nx * nz)
		for iz in nz:
			for ix in nx:
				var x := minf(a.x + ix * step, b.x)
				var z := minf(a.y + iz * step, b.y)
				H[iz * nx + ix] = _outer_h(x, z, hn)
		for iz in nz:
			for ix in nx:
				var x := minf(a.x + ix * step, b.x)
				var z := minf(a.y + iz * step, b.y)
				var h := H[iz * nx + ix]
				var hl := H[iz * nx + maxi(ix - 1, 0)]
				var hr := H[iz * nx + mini(ix + 1, nx - 1)]
				var hu := H[maxi(iz - 1, 0) * nx + ix]
				var hd := H[mini(iz + 1, nz - 1) * nx + ix]
				st.set_normal(Vector3(hl - hr, 2.0 * step, hu - hd).normalized())
				var dry := clampf(h / 140.0 + 0.35 * hn.get_noise_2d(x * 3.0, z * 3.0), 0.0, 1.0)
				st.set_color(Color(0.17, 0.25, 0.1).lerp(Color(0.38, 0.34, 0.19), dry * 0.75))
				st.add_vertex(Vector3(x, h - 0.05, z))
				if h > 4.0 and tn.get_noise_2d(x, z) > -0.05:
					tree_cells.append(Vector2(x, z))
		for iz in nz - 1:
			for ix in nx - 1:
				var i0 := iz * nx + ix
				st.add_index(i0)
				st.add_index(i0 + 1)
				st.add_index(i0 + nx)
				st.add_index(i0 + 1)
				st.add_index(i0 + nx + 1)
				st.add_index(i0 + nx)
		var mi2 := MeshInstance3D.new()
		mi2.mesh = st.commit()
		mi2.material_override = gm
		add_child(mi2)

	var trng := RandomNumberGenerator.new()
	trng.seed = 4242
	var per_cell := minf(2.0, 5000.0 / maxf(1.0, tree_cells.size()))
	for cell in tree_cells:
		var n_here := int(per_cell) + (1 if trng.randf() < per_cell - floorf(per_cell) else 0)
		for k in n_here:
			var tx := cell.x + trng.randf_range(-11.0, 11.0)
			var tz := cell.y + trng.randf_range(-11.0, 11.0)
			hill_trees.append(Vector3(tx, _outer_h(tx, tz, hn) - 0.3, tz))


var _hn: FastNoiseLite



func world_height(x: float, z: float) -> float:
	if absf(x) <= MAP_HALF and absf(z) <= MAP_HALF:
		return height(x, z)
	return _outer_h(x, z, _hn)




func _outer_h(x: float, z: float, hn: FastNoiseLite) -> float:
	var d := maxf(maxf(absf(x) - MAP_HALF, absf(z) - MAP_HALF), 0.0)
	var ramp := _ss(30.0, 300.0, d)
	var h := ramp * (25.0 + 95.0 * (hn.get_noise_2d(x, z) * 0.5 + 0.5))
	if z > -60.0:
		h *= _ss(Layout.QUAY_Z - 20.0, -60.0, z)
	var dr := absf(x - Layout.river_x(z))
	h *= _ss(20.0, 90.0, dr)

	var af := Layout.AIRFIELD
	var ax := maxf(maxf(af.position.x - x, x - af.end.x), 0.0)
	var az := maxf(maxf(af.position.y - z, z - af.end.y), 0.0)
	h *= _ss(0.0, 80.0, maxf(ax, az))
	return h


func _build_water() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D wave_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.03, 0.13, 0.17);
uniform vec3 shallow : source_color = vec3(0.07, 0.27, 0.3);
uniform float wetness = 0.0;
varying vec2 wpos;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wpos = w.xz;
	VERTEX.y += sin(w.x * 0.21 + TIME * 1.3) * 0.06 + cos(w.z * 0.17 + TIME * 1.1) * 0.06;
}
void fragment() {
	vec2 uv1 = wpos * 0.045 + vec2(TIME * 0.012, TIME * 0.007);
	vec2 uv2 = wpos * 0.08 - vec2(TIME * 0.009, TIME * 0.015);
	vec3 n1 = texture(wave_normal, uv1).rgb;
	vec3 n2 = texture(wave_normal, uv2).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = 0.7 + wetness * 0.5;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep, shallow, 0.35 + 0.3 * n1.g);
	ROUGHNESS = 0.05 + wetness * 0.1;
	METALLIC = 0.15;
	SPECULAR = 0.7;
	ALPHA = 1.0;
	EMISSION = vec3(0.0);
	RIM = 0.0;
	ALBEDO += f * 0.08;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.as_normal_map = true
	nt.bump_strength = 6.0
	var fn := FastNoiseLite.new()
	fn.frequency = 0.03
	fn.fractal_octaves = 3
	nt.noise = fn
	mat.set_shader_parameter("wave_normal", nt)
	_water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1600, 1600)
	pm.subdivide_width = 120
	pm.subdivide_depth = 120
	_water.mesh = pm
	_water.material_override = mat
	_water.position = Vector3(0, WATER_Y, 250)
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)


func set_wet(w: float) -> void:
	if dress and dress.kit:
		dress.kit.set_wet(w)
	if _water:
		(_water.material_override as ShaderMaterial).set_shader_parameter("wetness", w)




func _invisible_walls() -> void:
	var af := Layout.AIRFIELD
	var gap := [-44.0, -16.0]
	var specs := [[Vector3(520, 40, 2), Vector3(0, 10, -249)], [Vector3(2, 40, 700), Vector3(249, 10, 0)],
			[Vector3(520, 40, 2), Vector3(0, 10, 300)],
			[Vector3(2, 40, 350 + gap[0]), Vector3(-249, 10, (-350 + gap[0]) / 2.0)],
			[Vector3(2, 40, 350 - gap[1]), Vector3(-249, 10, (350 + gap[1]) / 2.0)]]
	var w := -249.0 - af.position.x
	specs.append([Vector3(w, 40, 2), Vector3((af.position.x - 249.0) / 2.0, 10, af.position.y)])
	specs.append([Vector3(w, 40, 2), Vector3((af.position.x - 249.0) / 2.0, 10, af.end.y)])
	specs.append([Vector3(2, 40, af.size.y), Vector3(af.position.x, 10, af.get_center().y)])
	for spec in specs:
		var body := StaticBody3D.new()
		body.collision_layer = 32
		body.collision_mask = 0
		body.position = spec[1]
		add_child(body)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = spec[0]
		cs.shape = bs
		body.add_child(cs)




func _fillet(pts: Array, r: float) -> Array:
	if r <= 0.0 or pts.size() < 3:
		return pts.duplicate()
	var out := [pts[0]]
	for i in range(1, pts.size() - 1):
		var a: Vector2 = pts[i - 1]
		var p: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d1 := (p - a).normalized()
		var d2 := (b - p).normalized()
		var ang := acos(clampf(d1.dot(d2), -1.0, 1.0))
		if ang < 0.02:
			out.append(p)
			continue
		var t := minf(r * tan(ang / 2.0), 0.45 * minf(a.distance_to(p), p.distance_to(b)))
		var s := p - d1 * t
		var e := p + d2 * t
		var steps := maxi(3, int(ang * 10.0))
		for k in steps + 1:
			var u := float(k) / steps
			out.append(s.lerp(p, u).lerp(p.lerp(e, u), u))
	out.append(pts[pts.size() - 1])
	return out


func _resample(pts: Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.append(pts[0])
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var L := a.distance_to(b)
		if L < 0.01:
			continue
		var k := maxi(1, ceili(L / step))
		for j in range(1, k + 1):
			out.append(a.lerp(b, float(j) / k))
	return out


var _npos: Array[Vector2] = []

func _node_at(p: Vector2) -> int:
	for i in _npos.size():
		if _npos[i].distance_to(p) < MERGE_DIST:
			return i
	_npos.append(p)
	return _npos.size() - 1



func _project(pts: PackedVector2Array, p: Vector2) -> Array:
	var best := [INF, 0.0, Vector2.ZERO]
	for i in pts.size() - 1:
		var a := pts[i]
		var ab := pts[i + 1] - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-06), 0.0, 1.0)
		var q := a + ab * t
		var d := q.distance_to(p)
		if d < best[0]:
			best = [d, i + t, q]
	return best


func _build_graph() -> void:
	var roads := []
	for r in Layout.ROADS:
		var k: Dictionary = Layout.KINDS[r.kind]
		roads.append({ "name": r.name, "kind": r.kind, "k": k, "pts": _resample(_fillet(r.pts, r.get("r", 0.0)), 4.0) })
	var cuts := []
	for i in roads.size():
		cuts.append([])

	for i in roads.size():
		var P: PackedVector2Array = roads[i].pts
		for end in [0, P.size() - 1]:
			var p: Vector2 = P[end]
			var best_j := -1
			var best: Array = [SNAP_DIST, 0.0, Vector2.ZERO]
			for j in roads.size():
				if j == i:
					continue
				var pr := _project(roads[j].pts, p)
				if pr[0] < best[0]:
					best = pr
					best_j = j
			var node: int
			if best_j >= 0:
				node = _node_at(best[2])
				cuts[best_j].append([best[1], node])
			else:
				node = _node_at(p)
			cuts[i].append([float(end), node])

	var cell := 24.0
	var grid := { }
	for i in roads.size():
		var P: PackedVector2Array = roads[i].pts
		for s in P.size() - 1:
			var lo := Vector2(minf(P[s].x, P[s + 1].x), minf(P[s].y, P[s + 1].y))
			var hi := Vector2(maxf(P[s].x, P[s + 1].x), maxf(P[s].y, P[s + 1].y))
			for gx in range(floori(lo.x / cell), floori(hi.x / cell) + 1):
				for gz in range(floori(lo.y / cell), floori(hi.y / cell) + 1):
					var key := Vector2i(gx, gz)
					if not grid.has(key):
						grid[key] = []
					grid[key].append(Vector2i(i, s))
	for key in grid:
		var list: Array = grid[key]
		for x in list.size():
			for y in range(x + 1, list.size()):
				var A: Vector2i = list[x]
				var B: Vector2i = list[y]
				if A.x == B.x:
					continue
				var p1: Vector2 = roads[A.x].pts[A.y]
				var r1: Vector2 = roads[A.x].pts[A.y + 1] - p1
				var p2: Vector2 = roads[B.x].pts[B.y]
				var r2: Vector2 = roads[B.x].pts[B.y + 1] - p2
				var den := r1.cross(r2)
				if absf(den) < 1e-06:
					continue
				var t := (p2 - p1).cross(r2) / den
				var u := (p2 - p1).cross(r1) / den
				if t < 0.0 or t > 1.0 or u < 0.0 or u > 1.0:
					continue
				var node := _node_at(p1 + r1 * t)
				cuts[A.x].append([A.y + t, node])
				cuts[B.x].append([B.y + u, node])

	var raw := []
	for i in roads.size():
		var list: Array = cuts[i]
		list.sort_custom(func(a, b): return a[0] < b[0])
		var clean := []
		for c in list:
			if clean.is_empty() or clean[clean.size() - 1][1] != c[1]:
				clean.append(c)
		var P: PackedVector2Array = roads[i].pts
		for k in clean.size() - 1:
			var s0: float = clean[k][0]
			var s1: float = clean[k + 1][0]
			var na: int = clean[k][1]
			var nb: int = clean[k + 1][1]
			if na == nb:
				continue
			var pts := PackedVector2Array([_npos[na]])
			for idx in range(floori(s0) + 1, ceili(s1)):
				if float(idx) > s0 + 0.05 and float(idx) < s1 - 0.05:
					pts.append(P[idx])
			pts.append(_npos[nb])
			raw.append({ "a": na, "b": nb, "pts": pts, "road": roads[i] })

	for pass_i in 2:
		var deg := { }
		for e in raw:
			deg[e.a] = deg.get(e.a, 0) + 1
			deg[e.b] = deg.get(e.b, 0) + 1
		var kept := []
		for e in raw:
			var L := 0.0
			for q in e.pts.size() - 1:
				L += e.pts[q].distance_to(e.pts[q + 1])
			if L < 9.0 and (deg[e.a] == 1 or deg[e.b] == 1):
				continue
			kept.append(e)
		raw = kept

	var remap := { }
	for e in raw:
		for nn in [e.a, e.b]:
			if not remap.has(nn):
				remap[nn] = nodes.size()
				var p2: Vector2 = _npos[nn]
				nodes.append(Vector3(p2.x, ground_y(p2.x, p2.y) + ROAD_LIFT, p2.y))
				adj.append([])
	for e in raw:
		var id := edges.size()
		var ed := _make_edge(remap[e.a], remap[e.b], e.pts, e.road)
		edges.append(ed)
		adj[ed.a].append(id)
		adj[ed.b].append(id)
	node_deg.resize(nodes.size())
	for i in nodes.size():
		node_deg[i] = adj[i].size()
	for e in edges:
		e.deadend = node_deg[e.a] == 1 or node_deg[e.b] == 1


func _make_edge(a: int, b: int, pts2: PackedVector2Array, road: Dictionary) -> Dictionary:
	var k: Dictionary = road.k
	var pts := PackedVector3Array()
	var cum := PackedFloat32Array()
	var bridge := PackedByteArray()
	var L := 0.0
	for i in pts2.size():
		var p := pts2[i]
		var h := height(p.x, p.y)
		pts.append(Vector3(p.x, maxf(h, 0.0) + ROAD_LIFT, p.y))
		if i > 0:
			L += pts2[i - 1].distance_to(p)
		cum.append(L)
		bridge.append(1 if h < -0.3 else 0)

	var wide := bridge.duplicate()
	for i in bridge.size():
		if bridge[i] == 1:
			for j in range(maxi(0, i - 2), mini(bridge.size(), i + 3)):
				wide[j] = 1
	var work := false
	if road.name == "Central Ave":
		var mid := (pts2[0] + pts2[pts2.size() - 1]) / 2.0
		work = mid.y > Layout.CONSTRUCTION[0].y and mid.y < Layout.CONSTRUCTION[1].y
	return { "a": a, "b": b, "pts": pts, "cum": cum, "len": L, "bridge": wide, "kind": road.kind,
		"name": road.name, "w": k.w, "sw": k.sw, "lanes": k.lanes, "speed": k.speed, "rank": k.rank,
		"deadend": false, "work": work, "ta": 0, "tb": pts.size() - 1 }


func _classify_junctions() -> void:
	node_r.resize(nodes.size())
	node_signal.resize(nodes.size())
	for n in nodes.size():
		var maxw := 0.0
		var ranks := []
		var big := 0
		var has_hwy := false
		for e in adj[n]:
			var ed: Dictionary = edges[e]
			maxw = maxf(maxw, ed.w)
			if ed.kind == "alley":
				continue
			ranks.append(ed.rank)
			if ed.kind == "avenue" or ed.kind == "road":
				big += 1
			if ed.kind == "highway":
				has_hwy = true
		node_r[n] = maxw * 0.58 + 2.0 if node_deg[n] >= 3 else 0.0
		var through := ranks.size()
		node_signal[n] = 1 if through >= 3 and big >= 2 and not has_hwy else 0
		if through < 3:
			continue
		var top: int = ranks.max()
		var all_same: bool = ranks.min() == top
		var axis := Vector3.ZERO
		for e in adj[n]:
			var ed: Dictionary = edges[e]
			if ed.kind == "alley":
				continue
			var key := "%d:%d" % [n, e]
			if node_signal[n] == 1:
				_control[key] = 1
				var d := _dir_away(e, n)
				if axis == Vector3.ZERO:
					axis = d
				_light_group[key] = 0 if absf(d.dot(axis)) > 0.7 else 1
			elif all_same or ed.rank < top:
				_control[key] = 2

	for e in edges:
		var ra: float = node_r[e.a]
		var rb: float = node_r[e.b]
		var n: int = e.pts.size()
		var ta := 0
		while ta < n - 1 and e.cum[ta] < ra:
			ta += 1
		var tb := n - 1
		while tb > 0 and e.len - e.cum[tb] < rb:
			tb -= 1
		if ta > tb:
			ta = (ta + tb) / 2
			tb = ta
		e.ta = ta
		e.tb = tb


func _dir_away(e: int, n: int) -> Vector3:
	var ed: Dictionary = edges[e]
	var P: PackedVector3Array = ed.pts
	var k := mini(2, P.size() - 1)
	var d: Vector3 = (P[k] - P[0]) if ed.a == n else (P[P.size() - 1 - k] - P[P.size() - 1])
	d.y = 0
	return d.normalized()






func pt_count(e: int) -> int:
	return edges[e].pts.size()


func edge_pt(e: int, fwd: bool, i: int) -> Vector3:
	var P: PackedVector3Array = edges[e].pts
	i = clampi(i, 0, P.size() - 1)
	return P[i] if fwd else P[P.size() - 1 - i]


func edge_dir(e: int, fwd: bool, i: int) -> Vector3:
	var n := pt_count(e)
	var d := edge_pt(e, fwd, mini(i + 1, n - 1)) - edge_pt(e, fwd, maxi(i - 1, 0))
	d.y = 0
	return d.normalized()


static func right_of(d: Vector3) -> Vector3:
	return Vector3(-d.z, 0, d.x)


func lane_pt(e: int, fwd: bool, i: int, off: float) -> Vector3:
	return edge_pt(e, fwd, i) + right_of(edge_dir(e, fwd, i)) * off


func start_index(e: int, fwd: bool) -> int:
	var ed: Dictionary = edges[e]
	return ed.ta if fwd else ed.pts.size() - 1 - ed.tb


func end_index(e: int, fwd: bool) -> int:
	var ed: Dictionary = edges[e]
	return ed.tb if fwd else ed.pts.size() - 1 - ed.ta


func end_node(e: int, fwd: bool) -> int:
	return edges[e].b if fwd else edges[e].a


func start_node(e: int, fwd: bool) -> int:
	return edges[e].a if fwd else edges[e].b


func lane_offsets(e: int) -> Array:
	var ed: Dictionary = edges[e]
	return [ed.lanes[0]] if ed.work else ed.lanes


func drivable(e: int) -> bool:
	return edges[e].kind != "alley"



func control_at(node: int, e: int) -> int:
	return _control.get("%d:%d" % [node, e], 0)


func _group_state(g: int) -> String:
	var t := light_time if g == 0 else fmod(light_time + LIGHT_CYCLE / 2.0, LIGHT_CYCLE)
	if t < 9.5:
		return "green"
	if t < 12.0:
		return "yellow"
	return "red"


func light_for(node: int, e: int) -> String:
	return _group_state(_light_group.get("%d:%d" % [node, e], 0))




func next_options(node: int, from_e: int, traffic := true) -> Array:
	var out := []
	for e in adj[node]:
		if e == from_e:
			continue
		var ed: Dictionary = edges[e]
		if traffic and (ed.kind == "alley" or ed.deadend):
			continue
		out.append([e, ed.a == node])
	if out.is_empty() and from_e >= 0:
		out.append([from_e, edges[from_e].a == node])
	return out



func pick_next(node: int, from_e: int, from_fwd: bool) -> Array:
	var opts := next_options(node, from_e, true)
	if opts.size() == 1:
		return opts[0]
	var din := edge_dir(from_e, from_fwd, end_index(from_e, from_fwd)) if from_e >= 0 else Vector3.ZERO
	var total := 0.0
	var weights := []
	for o in opts:
		var dout := edge_dir(o[0], o[1], start_index(o[0], o[1]))
		var w := 1.0 + 1.5 * maxf(0.0, din.dot(dout))
		if edges[o[0]].kind == "highway":
			w *= 0.6
		weights.append(w)
		total += w
	var r := rng.randf() * total
	for i in opts.size():
		r -= weights[i]
		if r <= 0.0:
			return opts[i]
	return opts[opts.size() - 1]



func nearest_road(pos: Vector3, drivable_only := true, heading := Vector3.ZERO) -> Dictionary:
	var best := { "e": -1, "i": 0, "dist": INF, "fwd": true }
	for e in edges.size():
		var ed: Dictionary = edges[e]
		if drivable_only and ed.kind == "alley":
			continue
		var P: PackedVector3Array = ed.pts
		for i in P.size():
			var d := Vector2(P[i].x - pos.x, P[i].z - pos.z).length()
			if d < best.dist:
				best = { "e": e, "i": i, "dist": d, "fwd": true }
	if best.e >= 0:
		var ed: Dictionary = edges[best.e]
		var fwd := true
		if heading != Vector3.ZERO:
			fwd = edge_dir(best.e, true, best.i).dot(heading) >= 0.0
		else:

			var side: float = (pos - ed.pts[best.i]).dot(right_of(edge_dir(best.e, true, best.i)))
			fwd = side >= 0.0
		best.fwd = fwd
		if not fwd:
			best.i = ed.pts.size() - 1 - best.i
	return best



func road_point(x: float, z: float) -> Vector3:
	var r := nearest_road(Vector3(x, 0, z))
	if r.e < 0:
		return Vector3(x, ground_y(x, z), z)
	return edge_pt(r.e, r.fwd, r.i)



func random_traffic_spot(from: Vector3, min_d: float, max_d: float, kinds := []) -> Dictionary:
	var total := 0.0
	for ed in edges:
		if ed.kind != "alley" and not ed.deadend:
			total += ed.len
	for attempt in 60:
		var r := rng.randf() * total
		var e := 0
		for k in edges.size():
			var ed: Dictionary = edges[k]
			if ed.kind == "alley" or ed.deadend:
				continue
			r -= ed.len
			if r <= 0.0:
				e = k
				break
		var ed2: Dictionary = edges[e]
		if not kinds.is_empty() and not (ed2.kind in kinds):
			continue
		var fwd := rng.randf() < 0.5
		var s := start_index(e, fwd)
		var t := end_index(e, fwd)
		if t - s < 2:
			continue
		var i := rng.randi_range(s, t - 1)
		var lanes := lane_offsets(e)
		var lane := rng.randi() % lanes.size()
		var p := lane_pt(e, fwd, i, lanes[lane])
		var d := p.distance_to(from)
		if d < min_d or d > max_d:
			continue
		var dir := edge_dir(e, fwd, i)
		return { "e": e, "fwd": fwd, "i": i, "lane": lane, "pos": p, "yaw": atan2(-dir.x, -dir.z) }
	return { }



func walk_offset(e: int) -> float:
	var ed: Dictionary = edges[e]
	if ed.kind == "alley":
		return 1.8
	return ed.w / 2.0 + ed.sw / 2.0


func walkable(e: int) -> bool:
	return edges[e].kind != "highway"


func random_sidewalk_spot(from: Vector3, min_d: float, max_d: float) -> Dictionary:
	for attempt in 60:
		var e := rng.randi() % edges.size()
		if not walkable(e):
			continue
		var ed: Dictionary = edges[e]
		if ed.bridge.count(1) > ed.pts.size() / 2:
			continue
		var fwd := rng.randf() < 0.5
		var s := start_index(e, fwd)
		var t := end_index(e, fwd)
		if t - s < 1:
			continue
		var i := rng.randi_range(s, t)
		var p := lane_pt(e, fwd, i, walk_offset(e))
		var d := p.distance_to(from)
		if d < min_d or d > max_d:
			continue
		return { "e": e, "fwd": fwd, "i": i, "pos": p }
	return { }



func update_flow(target: Vector3) -> void:
	var near := nearest_road(target, false)
	var n := nodes.size()
	flow.resize(n)
	flow.fill(INF)
	if near.e < 0:
		return
	var ed: Dictionary = edges[near.e]
	var i_fwd: int = near.i if near.fwd else ed.pts.size() - 1 - near.i
	flow[ed.a] = ed.cum[i_fwd]
	flow[ed.b] = ed.len - ed.cum[i_fwd]
	var done := PackedByteArray()
	done.resize(n)
	for iter in n:
		var u := -1
		var best := INF
		for k in n:
			if done[k] == 0 and flow[k] < best:
				best = flow[k]
				u = k
		if u < 0:
			break
		done[u] = 1
		for e in adj[u]:
			var ee: Dictionary = edges[e]
			var v: int = ee.b if ee.a == u else ee.a
			var nd: float = flow[u] + ee.len
			if nd < flow[v]:
				flow[v] = nd



func flow_next(node: int, from_e: int) -> Array:
	var best := []
	var best_d := INF
	for e in adj[node]:
		var ed: Dictionary = edges[e]
		var other: int = ed.b if ed.a == node else ed.a
		var d: float = ed.len + (flow[other] if flow.size() > other else 0.0)
		if e == from_e:
			d += 40.0
		if d < best_d:
			best_d = d
			best = [e, ed.a == node]
	return best


func random_node_between(from: Vector3, min_d: float, max_d: float) -> int:
	var opts := []
	for i in nodes.size():
		var d := nodes[i].distance_to(from)
		if d > min_d and d < max_d:
			opts.append(i)
	if opts.is_empty():
		return -1
	return opts[rng.randi() % opts.size()]




func _occ_index(x: float, z: float) -> int:
	var cx := int((x + MAP_HALF) / OCC_CELL)
	var cz := int((z + MAP_HALF) / OCC_CELL)
	if cx < 0 or cz < 0 or cx >= _occ_n or cz >= _occ_n:
		return -1
	return cz * _occ_n + cx


func occ_disc(p: Vector3, r: float) -> void:
	var steps := ceili(r / OCC_CELL)
	for dz in range(-steps, steps + 1):
		for dx in range(-steps, steps + 1):
			var x := p.x + dx * OCC_CELL
			var z := p.z + dz * OCC_CELL
			if Vector2(x - p.x, z - p.z).length() <= r:
				var k := _occ_index(x, z)
				if k >= 0:
					_occ[k] = 1



func occ_rect(center: Vector3, yaw: float, w: float, d: float, test_only: bool, pad := 0.6) -> bool:
	var ax := Vector3(cos(yaw), 0, -sin(yaw))
	var az := Vector3(sin(yaw), 0, cos(yaw))
	var ext := Vector2(w, d).length() / 2.0 + pad
	var steps := ceili(ext / OCC_CELL)
	var c0x := floorf((center.x + MAP_HALF) / OCC_CELL)
	var c0z := floorf((center.z + MAP_HALF) / OCC_CELL)
	for dz in range(-steps, steps + 1):
		for dx in range(-steps, steps + 1):
			var cx := int(c0x) + dx
			var cz := int(c0z) + dz
			var x := -MAP_HALF + (cx + 0.5) * OCC_CELL
			var z := -MAP_HALF + (cz + 0.5) * OCC_CELL
			var rel := Vector3(x - center.x, 0, z - center.z)
			if absf(rel.dot(ax)) > w / 2.0 + pad or absf(rel.dot(az)) > d / 2.0 + pad:
				continue
			if cx < 0 or cz < 0 or cx >= _occ_n or cz >= _occ_n:
				if test_only:
					return false
				continue
			var k := cz * _occ_n + cx
			if test_only:
				if _occ[k] != 0:
					return false
			else:
				_occ[k] = 1
	return true


func occ_block(center: Vector3, yaw: float, w: float, d: float, pad: float) -> Vector2:
	var ax := Vector3(cos(yaw), 0, -sin(yaw))
	var az := Vector3(sin(yaw), 0, cos(yaw))
	for cz in _occ_n:
		for cx in _occ_n:
			var x := -MAP_HALF + (cx + 0.5) * OCC_CELL
			var z := -MAP_HALF + (cz + 0.5) * OCC_CELL
			var rel := Vector3(x - center.x, 0, z - center.z)
			if absf(rel.dot(ax)) > w / 2.0 + pad or absf(rel.dot(az)) > d / 2.0 + pad:
				continue
			if _occ[cz * _occ_n + cx] != 0:
				return Vector2(x, z)
	return Vector2.INF


func occ_free(p: Vector3) -> bool:
	var k := _occ_index(p.x, p.z)
	return k >= 0 and _occ[k] == 0


func _mark_roads_occupied() -> void:
	for ed in edges:
		var P: PackedVector3Array = ed.pts
		var r: float = ed.w / 2.0 + ed.sw - 0.8
		for i in P.size():
			occ_disc(P[i], r)
			if i < P.size() - 1:
				occ_disc((P[i] + P[i + 1]) / 2.0, r)
	for n in nodes.size():
		if node_r[n] > 0.0:
			var sw := 0.0
			for e in adj[n]:
				sw = maxf(sw, edges[e].sw)
			occ_disc(nodes[n], node_r[n] + sw - 0.8)

	for cz in _occ_n:
		for cx in _occ_n:
			var x := -MAP_HALF + (cx + 0.5) * OCC_CELL
			var z := -MAP_HALF + (cz + 0.5) * OCC_CELL
			var h := height(x, z)
			if h < -0.15 or absf(x - Layout.river_x(z)) < 19.0:
				_occ[cz * _occ_n + cx] = 1
			elif x < 88.0 and z > 150.0:
				_occ[cz * _occ_n + cx] = 1
			elif x > 88.0 and z > 147.0:
				_occ[cz * _occ_n + cx] = 1
	var pr := Layout.PLAZA
	occ_rect(Vector3(pr.get_center().x, 0, pr.get_center().y), 0.0, pr.size.x, pr.size.y, false, 0.0)





func frontage(anchor: Vector2, w: float, d: float, setback := 1.0) -> Dictionary:
	var best := { "e": -1, "i": 0, "dist": INF }
	for e in edges.size():
		var ed: Dictionary = edges[e]
		if ed.kind == "alley" or ed.kind == "highway":
			continue
		var P: PackedVector3Array = ed.pts
		for i in range(ed.ta, ed.tb + 1):
			var dd := Vector2(P[i].x - anchor.x, P[i].z - anchor.y).length()
			if dd < best.dist:
				best = { "e": e, "i": i, "dist": dd }
	var ed: Dictionary = edges[best.e]
	var p: Vector3 = ed.pts[best.i]
	var dir := edge_dir(best.e, true, best.i)
	var right := right_of(dir)
	var s := 1.0 if (Vector3(anchor.x, 0, anchor.y) - p).dot(right) >= 0.0 else -1.0
	var n := right * s
	var f0: float = ed.w / 2.0 + ed.sw + setback
	var center := p + n * (f0 + d / 2.0)
	center.y = ground_y(center.x, center.z)
	var yaw := atan2(-n.x, -n.z)
	var door: Vector3 = p + n * (ed.w / 2.0 + ed.sw * 0.5)
	door.y = ground_y(door.x, door.z)
	var curb: Vector3 = p + n * (ed.w / 2.0 - 1.8)
	return { "e": best.e, "i": best.i, "fwd": s > 0.0, "n": n, "dir": dir, "center": center, "yaw": yaw,
		"door": door, "curb": curb, "w": w, "d": d, "road": ed }


func _place_specials() -> void:
	for sp in Layout.SPECIALS:
		var f := frontage(sp[1], sp[2], sp[3])
		f["h"] = sp[4]
		f["kind"] = sp[0]
		specials[sp[0]] = f
		occ_rect(f.center, f.yaw, f.w, f.d, false, 1.0)
		match sp[0]:
			"bank":
				bank_pos = f.curb
			"station":
				station_pos = f.door
			"hospital":
				hospital_pos = f.door
			"garage":
				garage_pos = f.curb

				var e: int = f.e
				var fwd: bool = f.fwd
				var i_t: int = f.i if fwd else pt_count(e) - 1 - f.i
				var j := clampi(i_t + 3, start_index(e, fwd) + 1, end_index(e, fwd) - 1)
				if absf(j - i_t) < 2:
					j = clampi(i_t - 3, start_index(e, fwd) + 1, end_index(e, fwd) - 1)
				var vd := edge_dir(e, fwd, j)
				van_spot = [lane_pt(e, fwd, j, edges[e].w / 2.0 - 1.4) + Vector3.UP * 0.3, atan2(-vd.x, -vd.z)]
			"spray":
				spray_pos = f.curb
			"guns":
				guns_pos = f.door
			"safehouse":
				safehouse_pos = f.door
	var pc := Layout.PLAZA.get_center()
	giver_pos = Vector3(pc.x, ROAD_LIFT, pc.y)
	spawn_pos = giver_pos + Vector3(-5, 0.5, 4)
	docks_pos = Vector3(Layout.DOCKS_POINT.x, 0.0, Layout.DOCKS_POINT.y)
	lookout_pos = Vector3(Layout.LOOKOUT.x, ground_y(Layout.LOOKOUT.x, Layout.LOOKOUT.y), Layout.LOOKOUT.y)
	for rp in Layout.RACE_POINTS:
		var best := 0
		for i in nodes.size():
			if Vector2(nodes[i].x, nodes[i].z).distance_to(rp) < Vector2(nodes[best].x, nodes[best].z).distance_to(rp):
				best = i
		race_points.append(nodes[best])
	for pp in Layout.PARKING:
		var best := { "e": -1, "i": 0, "dist": INF }
		for e in edges.size():
			var ed: Dictionary = edges[e]
			if ed.kind != "avenue" and ed.kind != "road":
				continue
			for i in range(ed.ta + 1, ed.tb):
				var dd := Vector2(ed.pts[i].x - pp.x, ed.pts[i].z - pp.y).length()
				if dd < best.dist:
					best = { "e": e, "i": i, "dist": dd }
		if best.e < 0:
			continue
		var ed: Dictionary = edges[best.e]
		var dir := edge_dir(best.e, true, best.i)
		var side := 1.0 if (Vector3(pp.x, 0, pp.y) - ed.pts[best.i]).dot(right_of(dir)) >= 0.0 else -1.0
		var travel := dir * side
		var pos: Vector3 = ed.pts[best.i] + right_of(dir) * side * (ed.w / 2.0 - 1.1)
		parking_spots.append([pos + Vector3.UP * 0.3, atan2(-travel.x, -travel.z)])




func _road_y(p: Vector3, on_bridge: bool) -> float:
	return p.y if on_bridge else ground_y(p.x, p.z) + ROAD_LIFT



func _sub(ed: Dictionary, s0: float, s1: float) -> Array:
	var P: PackedVector3Array = ed.pts
	var C: PackedFloat32Array = ed.cum
	var pts := []
	var br := []
	if s1 - s0 < 0.5:
		return [pts, br]
	for i in P.size() - 1:
		var a := C[i]
		var b := C[i + 1]
		if b < s0 or a > s1:
			continue
		if pts.is_empty():
			var t := clampf((s0 - a) / maxf(b - a, 0.001), 0.0, 1.0)
			pts.append(P[i].lerp(P[i + 1], t))
			br.append(ed.bridge[i] == 1)
		if b <= s1:
			pts.append(P[i + 1])
			br.append(ed.bridge[i + 1] == 1)
		else:
			var t := clampf((s1 - a) / maxf(b - a, 0.001), 0.0, 1.0)
			pts.append(P[i].lerp(P[i + 1], t))
			br.append(ed.bridge[i] == 1)
			break
	return [pts, br]


func _dirs(pts: Array) -> Array:
	var out := []
	for i in pts.size():
		var d: Vector3 = pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		d.y = 0
		out.append(d.normalized())
	return out



func strip(pts: Array, br: Array, o0: float, o1: float, up: float, mat: Material, layer := 0,
		dashed := false, uv_len := 0.25) -> void:
	if pts.size() < 2:
		return
	var D := _dirs(pts)
	var s := 0.0
	for i in pts.size() - 1:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var seg := Vector2(p1.x - p0.x, p1.z - p0.z).length()
		if dashed and i % 2 == 1:
			s += seg
			continue
		var r0 := right_of(D[i])
		var r1 := right_of(D[i + 1])
		var a := p0 + r0 * o0
		var b := p0 + r0 * o1
		var c := p1 + r1 * o1
		var d := p1 + r1 * o0
		a.y = _road_y(a if not br[i] else p0, br[i]) + up
		b.y = _road_y(b if not br[i] else p0, br[i]) + up
		c.y = _road_y(c if not br[i + 1] else p1, br[i + 1]) + up
		d.y = _road_y(d if not br[i + 1] else p1, br[i + 1]) + up
		var u0 := s * uv_len
		s += seg
		var u1 := s * uv_len
		batch.quad(a, b, c, d, Vector3.UP, [Vector2(o0 * uv_len, u0), Vector2(o1 * uv_len, u0),
			Vector2(o1 * uv_len, u1), Vector2(o0 * uv_len, u1)], mat, layer, Color.WHITE, (p0 + p1) / 2.0)



func _curb_face(pts: Array, br: Array, o: float, sgn: float, mat: Material = null) -> void:
	if mat == null:
		mat = mats.curb
	var D := _dirs(pts)
	var su := 0.0
	for i in pts.size() - 1:
		var r0 := right_of(D[i])
		var r1 := right_of(D[i + 1])
		var a: Vector3 = pts[i] + r0 * o
		var d: Vector3 = pts[i + 1] + r1 * o
		a.y = _road_y(a if not br[i] else pts[i], br[i])
		d.y = _road_y(d if not br[i + 1] else pts[i + 1], br[i + 1])
		var b := a + Vector3.UP * WALK_UP
		var c := d + Vector3.UP * WALK_UP
		var u0 := su
		su += a.distance_to(d) * 0.25
		batch.quad(a, d, c, b, -r0 * sgn, [Vector2(u0, 0), Vector2(su, 0), Vector2(su, WALK_UP * 0.25), Vector2(u0, WALK_UP * 0.25)],
			mat, 0, Color.WHITE, (a + d) / 2.0)


func _build_road_meshes() -> void:
	for e in edges.size():
		var ed: Dictionary = edges[e]
		var hw: float = ed.w / 2.0
		var ra: float = node_r[ed.a]
		var rb: float = node_r[ed.b]
		var L: float = ed.len
		var q := hq(ed.pts[ed.pts.size() / 2])
		var m_road: Material = mats.asphalt
		if q:
			m_road = mats.road_worn_hq if ed.kind == "alley" else mats.asphalt_hq
		var m_walk: Material = mats.sidewalk_hq if q else mats.sidewalk
		var m_curb: Material = mats.curb_hq if q else mats.curb
		var m_w: Material = mats.marking_white_worn if q else mats.marking_white
		var m_y: Material = mats.marking_yellow_worn if q else mats.marking_yellow
		var full := _sub(ed, 0.0, L)
		strip(full[0], full[1], -hw, hw, 0.0, m_road, 0)

		if ed.sw > 0.0:
			var side := _sub(ed, ra, L - rb)
			for sgn in [-1.0, 1.0]:
				var o0: float = hw * sgn
				var o1: float = (hw + ed.sw) * sgn
				if q:

					var oc: float = (hw + 0.3) * sgn
					strip(side[0], side[1], minf(o0, oc), maxf(o0, oc), WALK_UP, m_curb, 0)
					strip(side[0], side[1], minf(oc, o1), maxf(oc, o1), WALK_UP, m_walk, 0)
				else:
					strip(side[0], side[1], minf(o0, o1), maxf(o0, o1), WALK_UP, m_walk, 0)
				_curb_face(side[0], side[1], o0, sgn, m_curb)
		elif ed.kind == "highway":
			var side := _sub(ed, 0.0, L)
			for sgn in [-1.0, 1.0]:
				strip(side[0], side[1], minf(hw * sgn, (hw + 1.5) * sgn), maxf(hw * sgn, (hw + 1.5) * sgn), 0.0, m_curb, 0)

		var mk := _sub(ed, ra + 1.0, L - rb - 1.0)
		var mp: Array = mk[0]
		var mb: Array = mk[1]
		match ed.kind:
			"highway":
				strip(mp, mb, -0.3, -0.12, 0.012, m_y, 1)
				strip(mp, mb, 0.12, 0.3, 0.012, m_y, 1)
				for sgn in [-1.0, 1.0]:
					strip(mp, mb, 3.75 * sgn - 0.08, 3.75 * sgn + 0.08, 0.012, m_w, 1, true)
					strip(mp, mb, (hw - 0.5) * sgn - 0.1, (hw - 0.5) * sgn + 0.1, 0.012, m_w, 1)
			"avenue":
				strip(mp, mb, -0.3, -0.12, 0.012, m_y, 1)
				strip(mp, mb, 0.12, 0.3, 0.012, m_y, 1)
				for sgn in [-1.0, 1.0]:
					strip(mp, mb, 3.2 * sgn - 0.08, 3.2 * sgn + 0.08, 0.012, m_w, 1, true)
					strip(mp, mb, (hw - 0.35) * sgn - 0.08, (hw - 0.35) * sgn + 0.08, 0.012, m_w, 1)
			"road":
				strip(mp, mb, -0.09, 0.09, 0.012, m_y, 1, true)
				for sgn in [-1.0, 1.0]:
					strip(mp, mb, (hw - 0.35) * sgn - 0.08, (hw - 0.35) * sgn + 0.08, 0.012, m_w, 1)
			"street":
				strip(mp, mb, -0.08, 0.08, 0.012, m_y, 1, true)
		if q:
			_road_wear(e)
		if ed.bridge.has(1):
			_build_bridge(ed)

		var m2 := PackedVector2Array()
		for p in ed.pts:
			m2.append(Vector2(p.x, p.z))
		var col := Color(0.12, 0.12, 0.14)
		if ed.kind == "highway":
			col = Color(0.55, 0.45, 0.2)
		elif ed.kind == "alley":
			col = Color(0.2, 0.2, 0.22)
		map_roads.append([m2, ed.w + ed.sw * 1.2, col])

	for n in nodes.size():
		var c := nodes[n]
		var r := node_r[n]
		if r <= 0.0:
			if node_deg[n] == 1:
				var e: int = adj[n][0]
				_disc(c, edges[e].w / 2.0, 0.0, mats.asphalt)
				if Vector2(c.x, c.z).distance_to(Layout.LOOKOUT) < 20.0:
					_disc(c, 14.0, -0.01, mats.asphalt)
			elif node_deg[n] == 2:
				var w := 0.0
				for e in adj[n]:
					w = maxf(w, edges[e].w)
				_disc(c, w / 2.0, 0.0, mats.asphalt)
			continue
		var sw := 0.0
		for e in adj[n]:
			sw = maxf(sw, edges[e].sw)
		var qn := hq(c)
		if sw > 0.0:
			_disc(c, r + sw, -0.035, mats.sidewalk_hq if qn else mats.sidewalk)
		_disc(c, r - 0.6, 0.0, mats.asphalt_hq if qn else mats.asphalt)
		if qn:
			var mh := c + Vector3(rng_wear.randf_range(-2, 2), 0, rng_wear.randf_range(-2, 2))
			mh.y = _road_y(c, false) + 0.0
			dress.mm("manhole", Transform3D(Basis(Vector3.UP, rng_wear.randf() * TAU).scaled(Vector3.ONE * 1.1), mh))
		if node_signal[n] == 1:
			_crosswalks(n)


var rng_wear := RandomNumberGenerator.new()



func _road_wear(e: int) -> void:
	var ed: Dictionary = edges[e]
	rng_wear.seed = 7000 + e
	var lanes: Array = ed.lanes if ed.has("lanes") else lane_offsets(e)
	var s: float = node_r[ed.a] + 4.0
	var s_end: float = ed.len - node_r[ed.b] - 4.0
	var P: PackedVector3Array = ed.pts
	while s < s_end:
		var at := _edge_at(ed, s)
		var p: Vector3 = at[0]
		var d: Vector3 = at[1]
		if height(p.x, p.z) < -0.3:
			s += 10.0
			continue
		var r := right_of(d)
		var yaw := atan2(d.x, d.z)
		var lane: float = lanes[rng_wear.randi() % lanes.size()] * (1.0 if rng_wear.randf() < 0.5 else -1.0)
		var roll := rng_wear.randf()
		var hw: float = ed.w / 2.0
		if roll < 0.45:
			var q := p + r * lane + d * rng_wear.randf_range(-2, 2)
			q.y = _road_y(q, false) + 0.006
			var sc := rng_wear.randf_range(0.8, 1.6)
			dress.mm("oil", Transform3D(Basis(Vector3.UP, rng_wear.randf() * TAU).scaled(Vector3(sc, 1, sc * 1.4)), q))
		elif roll < 0.75:
			var q := p + r * rng_wear.randf_range(-hw + 1.0, hw - 1.0)
			q.y = _road_y(q, false) + 0.005
			var sc := rng_wear.randf_range(1.5, 3.5)
			dress.mm("crack", Transform3D(Basis(Vector3.UP, rng_wear.randf() * TAU).scaled(Vector3(sc, 1, sc)), q))
		elif roll < 0.88:
			var q := p + r * lane
			q.y = _road_y(q, false) + 0.004
			dress.mm("patch", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(rng_wear.randf_range(1.5, 2.8), 1, rng_wear.randf_range(1.5, 4.0))), q))
		else:
			var q := p + r * lane
			q.y = _road_y(q, false)
			dress.mm("manhole", Transform3D(Basis(Vector3.UP, rng_wear.randf() * TAU).scaled(Vector3.ONE * 1.1), q))
		s += rng_wear.randf_range(9.0, 22.0)



func _edge_at(ed: Dictionary, s: float) -> Array:
	var P: PackedVector3Array = ed.pts
	var C: PackedFloat32Array = ed.cum
	for i in P.size() - 1:
		if C[i + 1] >= s:
			var t := clampf((s - C[i]) / maxf(C[i + 1] - C[i], 0.001), 0.0, 1.0)
			var d := P[i + 1] - P[i]
			d.y = 0
			return [P[i].lerp(P[i + 1], t), d.normalized()]
	var d2 := P[P.size() - 1] - P[P.size() - 2]
	d2.y = 0
	return [P[P.size() - 1], d2.normalized()]


func _disc(c: Vector3, r: float, up: float, mat: Material) -> void:
	var seg := 20
	var on_bridge := height(c.x, c.z) < -0.3
	for k in seg:
		var a0 := TAU * k / seg
		var a1 := TAU * (k + 1) / seg
		var p0 := c + Vector3(cos(a0), 0, sin(a0)) * r
		var p1 := c + Vector3(cos(a1), 0, sin(a1)) * r
		var cc := c
		cc.y = _road_y(c, on_bridge) + up
		p0.y = _road_y(p0, on_bridge) + up
		p1.y = _road_y(p1, on_bridge) + up
		batch.tri(cc, p0, p1, Vector3.UP, Vector2(cc.x, cc.z) * 0.25, Vector2(p0.x, p0.z) * 0.25,
			Vector2(p1.x, p1.z) * 0.25, mat, 0, Color.WHITE, c)


func _crosswalks(n: int) -> void:
	var c := nodes[n]
	for e in adj[n]:
		var ed: Dictionary = edges[e]
		if ed.kind == "alley":
			continue
		var d := -_dir_away(e, n)
		var right := right_of(d)
		var hw: float = ed.w / 2.0
		var base := c - d * (node_r[n] + 1.6)
		base.y = c.y + 0.012
		var yaw := atan2(d.x, d.z)
		var k := -hw + 0.7
		while k <= hw - 0.7:
			dress.mm("zebra_worn" if hq(c) else "zebra", Transform3D(Basis(Vector3.UP, yaw), base + right * k))
			k += 1.1
		var stop := c - d * (node_r[n] + 3.6) + right * (hw / 2.0)
		stop.y = c.y + 0.012
		dress.mm("stopline", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(hw / 3.6, 1, 1)), stop))


func _build_bridge(ed: Dictionary) -> void:
	var P: PackedVector3Array = ed.pts
	var half: float = ed.w / 2.0 + ed.sw + (1.5 if ed.kind == "highway" else 0.0)
	var body := StaticBody3D.new()
	add_child(body)
	var faces := PackedVector3Array()
	for i in P.size() - 1:
		if ed.bridge[i] == 0 or ed.bridge[i + 1] == 0:
			continue
		var a := P[i]
		var b := P[i + 1]
		var d := Vector3(b.x - a.x, 0, b.z - a.z)
		var L := d.length()
		d = d / L
		var r := right_of(d)
		var y := a.y - 0.02
		var al := Vector3(a.x, y, a.z) - r * half
		var ar := Vector3(a.x, y, a.z) + r * half
		var bl := Vector3(b.x, y, b.z) - r * half
		var br := Vector3(b.x, y, b.z) + r * half
		faces.append_array([al, ar, br, al, br, bl])

		var mid := (a + b) / 2.0
		var yaw := atan2(d.x, d.z)
		batch.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, y - 0.65, mid.z)), Vector3(half * 2.0 + 0.6, 1.2, L + 0.05),
			mats.curb, mats.curb, 0, Color.WHITE, true)
		for sgn in [-1.0, 1.0]:
			var rp: Vector3 = Vector3(mid.x, y, mid.z) + r * (half + 0.15) * sgn
			batch.box(Transform3D(Basis(Vector3.UP, yaw), rp + Vector3.UP * 0.55), Vector3(0.3, 1.1, L + 0.05), mats.curb, mats.curb, 0)
			batch.box(Transform3D(Basis(Vector3.UP, yaw), rp + Vector3.UP * 1.15), Vector3(0.12, 0.1, L + 0.05), mats.metal_light, mats.metal_light, 1)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(0.4, 1.4, L + 0.1)
			cs.shape = bs
			cs.transform = Transform3D(Basis(Vector3.UP, yaw), rp + Vector3.UP * 0.7)
			body.add_child(cs)
		if i % 3 == 0:
			var pier_h := y + 5.0
			batch.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, y - pier_h / 2.0 - 0.6, mid.z)), Vector3(half * 1.4, pier_h, 1.4), mats.curb, mats.curb, 1)
		if i % 4 == 0:
			for sgn in [-1.0, 1.0]:
				var lp: Vector3 = Vector3(mid.x, y, mid.z) + r * (half - 0.3) * sgn
				dress.lamp(lp, -r * sgn, 8.0)
	var cs2 := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	cs2.shape = shape
	body.add_child(cs2)




func _build_junction_controls() -> void:
	for axis in 2:
		for col in ["red", "yellow", "green"]:
			var m := StandardMaterial3D.new()
			m.albedo_color = { "red": Color(0.5, 0.05, 0.05), "yellow": Color(0.5, 0.4, 0.05), "green": Color(0.05, 0.45, 0.15) }[col]
			m.emission_enabled = true
			m.emission = { "red": Color(1, 0.1, 0.05), "yellow": Color(1, 0.7, 0.1), "green": Color(0.2, 1, 0.4) }[col]
			_signal_mats["g%d_%s" % [axis, col]] = m
	for n in nodes.size():
		if node_deg[n] < 3:
			continue
		var c := nodes[n]
		var named := []
		for e in adj[n]:
			var ed: Dictionary = edges[e]
			if ed.kind == "alley":
				continue
			var ctl := control_at(n, e)
			var d := -_dir_away(e, n)
			var right := right_of(d)
			var hw: float = ed.w / 2.0
			var corner := c - d * (node_r[n] + 0.8) + right * (hw + 0.9)
			corner.y = ground_y(corner.x, corner.z) + WALK_UP
			var face := Basis(Vector3.UP, atan2(-d.x, -d.z) + PI)
			if ctl == 1:
				var g: int = _light_group.get("%d:%d" % [n, e], 0)
				dress.mm("signal_pole", Transform3D(Basis(), corner + Vector3(0, 2.75, 0)))

				var arm_len := hw + 0.4
				var arm_mid := corner + Vector3(0, 5.4, 0) - right * (arm_len / 2.0)
				dress.mm("signal_arm", Transform3D(Basis(Vector3.UP, atan2(right.x, right.z)).scaled(Vector3(1, 1, arm_len)), arm_mid))
				for head in [corner + Vector3(0, 3.4, 0) - d * 0.25, corner + Vector3(0, 4.9, 0) - right * (hw * 0.55) - d * 0.0]:
					dress.mm("signal_head", Transform3D(face, head))
					var cols := ["red", "yellow", "green"]
					for k in 3:
						dress.mm("g%d_%s" % [g, cols[k]], Transform3D(face, head + Vector3(0, 0.35 - k * 0.35, 0) - d * 0.17))
			elif ctl == 2:
				dress.mm("sign_pole", Transform3D(Basis(), corner + Vector3(0, 1.25, 0)))
				var oct_basis := Basis(Vector3.UP, atan2(-d.x, -d.z)) * Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, PI / 8)
				dress.mm("stop_sign", Transform3D(oct_basis, corner + Vector3(0, 2.35, 0) - d * 0.06))
				dress.label("STOP", corner + Vector3(0, 2.35, 0) - d * 0.1, Color.WHITE, 40, atan2(-d.x, -d.z) + PI, 45.0, 0.009)
				var stop := c - d * (node_r[n] + 1.2) + right * (hw / 2.0)
				stop.y = ground_y(stop.x, stop.z) + ROAD_LIFT + 0.012
				dress.mm("stopline", Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)).scaled(Vector3(hw / 3.6, 1, 1)), stop))
			if named.size() < 2 and not (ed.name in named) and ed.kind != "highway":
				named.append(ed.name)
				var sp := c - d * (node_r[n] + 1.4) - right * (hw + 1.1)
				sp.y = ground_y(sp.x, sp.z) + WALK_UP
				dress.mm("sign_pole", Transform3D(Basis(), sp + Vector3(0, 1.25, 0)))
				var blade_yaw := atan2(d.x, d.z) + PI / 2.0
				dress.mm("street_blade", Transform3D(Basis(Vector3.UP, blade_yaw), sp + Vector3(0, 2.6, 0)))
				var bz := Vector3(sin(blade_yaw), 0, cos(blade_yaw))
				dress.label(ed.name, sp + Vector3(0, 2.6, 0) + bz * 0.04, Color.WHITE, 30, blade_yaw, 40.0, 0.008)
				dress.label(ed.name, sp + Vector3(0, 2.6, 0) - bz * 0.04, Color.WHITE, 30, blade_yaw + PI, 40.0, 0.008)




func _build_minimap_data() -> void:
	var sea := PackedVector2Array()
	var x := -320.0
	while x <= 320.0:
		sea.append(Vector2(x, Layout.coast_z(x) - (10.0 if x < 88.0 else 0.0)))
		x += 8.0
	sea.append(Vector2(320, 900))
	sea.append(Vector2(-320, 900))
	map_water.append(sea)
	var river := PackedVector2Array()
	var z := -330.0
	while z < 190.0:
		river.append(Vector2(Layout.river_x(z) - 13.0, z))
		z += 8.0
	z = 190.0
	while z >= -330.0:
		river.append(Vector2(Layout.river_x(z) + 13.0, z))
		z -= 8.0
	map_water.append(river)
	var pr := Layout.PLAZA
	map_parks.append(PackedVector2Array([pr.position, Vector2(pr.end.x, pr.position.y), pr.end, Vector2(pr.position.x, pr.end.y)]))



func free_bench(from: Vector3, min_d: float, max_d: float) -> int:
	var cands := []
	for i in bench_spots.size():
		if bench_taken.has(i):
			continue
		var d: float = (bench_spots[i].pos as Vector3).distance_to(from)
		if d >= min_d and d <= max_d:
			cands.append(i)
	if cands.is_empty():
		return -1
	return cands[rng.randi() % cands.size()]
