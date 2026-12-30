extends RefCounted
## Builds a car from a Blender model instead of code.
## The .glb needs a mesh called "Body" and wheels Wheel_FL, Wheel_FR, Wheel_RL, Wheel_RR.
## Materials are matched by name, so repainting, brake lights and damage keep working.

const MODELS := {  # key = CarModel.Kind
	0: "res://models/cars/sedan.glb",
	2: "res://models/cars/suv.glb",
	4: "res://models/cars/sports.glb",
}
## The motorbike has its own parts: Body, Wheel_F, Wheel_R and Fork (all that turns with the handlebar).
const BIKE := "res://models/cars/ninja_h2r.glb"
const BIKE_KIND := 8
const RAKE := 0.42  # how far the fork leans back, in radians
const POLICE := "res://models/cars/police.glb"  # also needs SirenA (red) and SirenB (blue)
## Extra models that sometimes replace one kind. Kept only on this PC (not in git).
const EXTRA := {2: ["res://models/cars/bmw_x4.glb", 0.6], 4: ["res://models/cars/sports_lite.glb", 0.5]}

static var force_extra := false  # the next car of that kind uses the extra model
static var _scenes := {}
static var _wheel_meshes := {}


## Fills `out` like CarModel.build does. Returns false if there is no model for this kind.
static func build(parent: Node3D, kind: int, out: Dictionary, M: Dictionary, police := false) -> bool:
	if kind == BIKE_KIND:
		return _build_bike(out, M)
	var path: String = POLICE if police else MODELS.get(kind, "")
	if not police and EXTRA.has(kind):
		var e: Array = EXTRA[kind]
		if ResourceLoader.exists(e[0]) and (force_extra or randf() < float(e[1])):
			path = e[0]
		force_extra = false
	if path == "" or not ResourceLoader.exists(path):
		return false
	if not _scenes.has(path):
		_scenes[path] = load(path)
	var scene: PackedScene = _scenes[path]
	if scene == null:
		return false
	var src := scene.instantiate()
	var src_body := src.find_child("Body", true, false) as MeshInstance3D
	if src_body == null:
		src.free()
		return false

	out.head = _light(Color(0.95, 0.95, 0.92), Color(1, 0.95, 0.85), 0.5, 0.1)
	out.brake = _light(Color(0.55, 0.02, 0.02), Color(1, 0.05, 0.03), 0.4, 0.15)
	var mats := {
		"Paint": M.paint, "Glass": M.glass, "Trim": M.trim, "Chrome": M.chrome, "Grille": M.grille,
		"Plate": M.plate, "Amber": M.amber, "Rubber": M.rubber, "Rim": M.rim, "RimDark": M.rim_dark,
		"Headlight": out.head, "Taillight": out.brake,
	}
	# Each car gets its own body mesh, because every car has its own paint colour.
	var mi := MeshInstance3D.new()
	mi.mesh = _with_materials(src_body.mesh, mats)
	(out.body as Node3D).add_child(mi)

	for n in ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]:
		var w := src.find_child(n, true, false) as MeshInstance3D
		if w == null:
			continue
		var pivot := Node3D.new()
		pivot.position = w.position
		parent.add_child(pivot)
		var spinner := Node3D.new()
		pivot.add_child(spinner)
		if not _wheel_meshes.has(w.mesh):
			_wheel_meshes[w.mesh] = _with_materials(w.mesh, mats)
		var wheel := MeshInstance3D.new()
		wheel.mesh = _wheel_meshes[w.mesh]
		wheel.basis = w.basis
		spinner.add_child(wheel)
		out.spinners.append(spinner)
		if w.position.z < 0.0:
			out.pivots.append(pivot)
	if police:
		for i in 2:
			var part := src.find_child(["SirenA", "SirenB"][i], true, false) as MeshInstance3D
			var siren := MeshInstance3D.new()
			siren.mesh = part.mesh if part else null
			siren.visible = false
			siren.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(out.body as Node3D).add_child(siren)
			# A soft glow on the street. It follows the flashing, because car.gd hides the siren.
			var glow := OmniLight3D.new()
			glow.position = Vector3(-0.35 if i == 0 else 0.35, 1.75, 0.1)
			glow.light_color = Color(1, 0.08, 0.05) if i == 0 else Color(0.1, 0.25, 1)
			glow.light_energy = 2.5
			glow.omni_range = 9.0
			glow.shadow_enabled = false
			glow.distance_fade_enabled = true
			glow.distance_fade_begin = 45.0
			glow.distance_fade_length = 15.0
			siren.add_child(glow)
			out.siren.append(siren)
	src.free()
	return true


static func has_bike() -> bool:
	return ResourceLoader.exists(BIKE)


## Everything hangs on the body, because a bike leans into the corners with its wheels.
static func _build_bike(out: Dictionary, M: Dictionary) -> bool:
	if not has_bike():
		return false
	if not _scenes.has(BIKE):
		_scenes[BIKE] = load(BIKE)
	var src: Node = (_scenes[BIKE] as PackedScene).instantiate()
	out.head = _light(Color(0.95, 0.95, 0.92), Color(1, 0.95, 0.85), 0.5, 0.1)
	out.brake = _light(Color(0.55, 0.02, 0.02), Color(1, 0.05, 0.03), 0.4, 0.15)
	(M.paint as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED  # thin panels, seen from both sides
	var mats := { "Paint": M.paint, "Headlight": out.head, "Taillight": out.brake }
	var body: Node3D = out.body
	var front: Node3D = null
	for n in ["Body", "Wheel_F", "Wheel_R", "Fork"]:
		var part := src.find_child(n, true, false) as MeshInstance3D
		if part == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = _with_materials(part.mesh, mats)
		if n == "Body":
			body.add_child(mi)
		elif n == "Fork":
			front.add_child(mi)
		else:
			var pivot := Node3D.new()
			pivot.position = part.position
			body.add_child(pivot)
			var spinner := Node3D.new()
			pivot.add_child(spinner)
			spinner.add_child(mi)
			out.spinners.append(spinner)
			if n == "Wheel_F":
				front = pivot
				out.pivots.append(pivot)
	src.free()
	return true


static func _with_materials(mesh: Mesh, mats: Dictionary) -> Mesh:
	var m: Mesh = mesh.duplicate()
	for s in m.get_surface_count():
		var old := m.surface_get_material(s)
		if old and mats.has(old.resource_name):
			m.surface_set_material(s, mats[old.resource_name])
	return m


static func _light(albedo: Color, glow: Color, energy: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.emission_enabled = true
	m.emission = glow
	m.emission_energy_multiplier = energy
	return m
