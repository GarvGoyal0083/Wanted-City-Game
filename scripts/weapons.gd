class_name Weapons
extends RefCounted




const PISTOL := 1
const SMG := 2
const SHOTGUN := 3
const RIFLE := 4

static var _meshes := { }
static var _mats := { }
static var _flash_mat: StandardMaterial3D
static var _hole_mat: StandardMaterial3D


static func mat(name: String) -> StandardMaterial3D:
	if _mats.has(name):
		return _mats[name]
	var m := StandardMaterial3D.new()
	match name:
		"metal":
			m.albedo_color = Color(0.09, 0.09, 0.1)
			m.metallic = 0.7
			m.roughness = 0.38
		"polymer":
			m.albedo_color = Color(0.06, 0.06, 0.065)
			m.roughness = 0.65
		"wood":
			m.albedo_color = Color(0.36, 0.2, 0.1)
			m.roughness = 0.55
		"tan":
			m.albedo_color = Color(0.42, 0.36, 0.26)
			m.roughness = 0.7
	_mats[name] = m
	return m



static func muzzle(k: int) -> Vector3:
	return [Vector3.ZERO, Vector3(0, 0.055, -0.17), Vector3(0, 0.05, -0.37), Vector3(0, 0.065, -0.74), Vector3(0, 0.055, -0.66)][k]


static func gun_mesh(k: int) -> ArrayMesh:
	if _meshes.has(k):
		return _meshes[k]
	var parts := { }
	var add := func(m: String, size: Vector3, pos: Vector3, rot_x: float) -> void:
		if not parts.has(m):
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			parts[m] = s
		_box(parts[m], size, Transform3D(Basis(Vector3.RIGHT, rot_x), pos))
	match k:
		PISTOL:
			add.call("metal", Vector3(0.032, 0.035, 0.19), Vector3(0, 0.058, -0.07), 0.0)
			add.call("polymer", Vector3(0.03, 0.03, 0.15), Vector3(0, 0.03, -0.06), 0.0)
			add.call("polymer", Vector3(0.03, 0.11, 0.045), Vector3(0, -0.02, 0.0), 0.25)
			add.call("polymer", Vector3(0.008, 0.03, 0.04), Vector3(0, 0.005, -0.04), 0.0)
		SMG:
			add.call("metal", Vector3(0.05, 0.07, 0.28), Vector3(0, 0.05, -0.1), 0.0)
			add.call("metal", Vector3(0.022, 0.022, 0.1), Vector3(0, 0.05, -0.29), 0.0)
			add.call("polymer", Vector3(0.035, 0.1, 0.045), Vector3(0, -0.02, 0.0), 0.2)
			add.call("polymer", Vector3(0.03, 0.16, 0.04), Vector3(0, -0.05, -0.13), 0.0)
			add.call("metal", Vector3(0.02, 0.02, 0.2), Vector3(0, 0.07, 0.1), 0.0)
			add.call("polymer", Vector3(0.012, 0.025, 0.02), Vector3(0, 0.095, -0.2), 0.0)
		SHOTGUN:
			add.call("metal", Vector3(0.05, 0.07, 0.26), Vector3(0, 0.05, -0.05), 0.0)
			add.call("metal", Vector3(0.03, 0.03, 0.55), Vector3(0, 0.065, -0.45), 0.0)
			add.call("wood", Vector3(0.045, 0.045, 0.24), Vector3(0, 0.025, -0.38), 0.0)
			add.call("wood", Vector3(0.045, 0.1, 0.3), Vector3(0, 0.0, 0.22), -0.15)
			add.call("wood", Vector3(0.035, 0.09, 0.045), Vector3(0, -0.02, 0.04), 0.3)
		RIFLE:
			add.call("metal", Vector3(0.05, 0.075, 0.36), Vector3(0, 0.05, -0.06), 0.0)
			add.call("tan", Vector3(0.058, 0.065, 0.24), Vector3(0, 0.05, -0.36), 0.0)
			add.call("metal", Vector3(0.022, 0.022, 0.18), Vector3(0, 0.055, -0.56), 0.0)
			add.call("polymer", Vector3(0.035, 0.18, 0.065), Vector3(0, -0.07, -0.1), -0.25)
			add.call("polymer", Vector3(0.033, 0.1, 0.045), Vector3(0, -0.02, 0.04), 0.3)
			add.call("tan", Vector3(0.042, 0.1, 0.26), Vector3(0, 0.03, 0.26), 0.0)
			add.call("metal", Vector3(0.02, 0.03, 0.3), Vector3(0, 0.1, -0.1), 0.0)
			add.call("metal", Vector3(0.012, 0.05, 0.02), Vector3(0, 0.1, -0.44), 0.0)
	var am := ArrayMesh.new()
	for m in parts:
		var s: SurfaceTool = parts[m]
		s.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, mat(m))
	_meshes[k] = am
	return am


static func _box(st: SurfaceTool, size: Vector3, xf: Transform3D) -> void:
	var h := size / 2.0
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = n.cross(u)
		var c := n * h
		var hu := u * h
		var hv := v * h
		var q := [c - hu - hv, c - hu + hv, c + hu + hv, c + hu - hv]
		for t in [[0, 1, 2], [0, 2, 3]]:
			for i in t:
				st.set_normal((xf.basis * n).normalized())
				st.add_vertex(xf * (q[i] as Vector3))


static func flash_material() -> StandardMaterial3D:
	if _flash_mat:
		return _flash_mat
	var S := 64
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var p := Vector2(x - S / 2.0, y - S / 2.0) / (S / 2.0)
			var r := p.length()
			var ang := atan2(p.y, p.x)
			var star := pow(absf(cos(ang * 3.0)), 6.0) * 0.6
			var a := clampf((1.0 - r) * 1.4 + star * (1.0 - r), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.85, 0.5, a * a))
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.albedo_texture = ImageTexture.create_from_image(img)
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_flash_mat.albedo_color = Color(1, 0.9, 0.6) * 2.0
	_flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _flash_mat


static func hole_material() -> StandardMaterial3D:
	if _hole_mat:
		return _hole_mat
	var S := 32
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var r := Vector2(x - S / 2.0 + 0.5, y - S / 2.0 + 0.5).length() / (S / 2.0)
			var a := clampf(1.0 - r, 0.0, 1.0)
			var core := 1.0 if r < 0.35 else 0.0
			img.set_pixel(x, y, Color(0.04 + 0.1 * (1.0 - core) * a, 0.035, 0.03, maxf(core, a * 0.6)))
	_hole_mat = StandardMaterial3D.new()
	_hole_mat.albedo_texture = ImageTexture.create_from_image(img)
	_hole_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hole_mat.roughness = 1.0
	_hole_mat.render_priority = 1
	return _hole_mat



static func make_flash() -> Node3D:
	var n := Node3D.new()
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.32, 0.32)
	q.mesh = qm
	q.material_override = flash_material()
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.add_child(q)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.omni_range = 4.0
	l.light_energy = 3.0
	l.shadow_enabled = false
	n.add_child(l)
	n.visible = false
	return n




class Viewmodel extends Node3D:
	var weapon := 0
	var reload_t := 0.0
	var reload_len := 1.0
	var aiming := false
	var _gun: MeshInstance3D
	var _gun_root: Node3D
	var _hands: Array = []
	var _arms: Array = []
	var _flash: Node3D
	var _flash_t := 0.0
	var _kick := 0.0
	var _bob := 0.0
	var _sway := Vector2.ZERO
	var _ads := 0.0
	var _punch := 0.0
	var skin := Color(0.78, 0.56, 0.41)
	var sleeve := Color(0.3, 0.17, 0.1)

	func _ready() -> void:
		_gun_root = Node3D.new()
		add_child(_gun_root)
		_gun = MeshInstance3D.new()
		_gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_gun_root.add_child(_gun)
		var skin_m := StandardMaterial3D.new()
		skin_m.albedo_color = skin
		skin_m.roughness = 0.6
		var sleeve_m := StandardMaterial3D.new()
		sleeve_m.albedo_color = sleeve
		sleeve_m.roughness = 0.75
		for i in 2:
			var hand := MeshInstance3D.new()
			var hb := BoxMesh.new()
			hb.size = Vector3(0.055, 0.075, 0.1)
			hand.mesh = hb
			hand.material_override = skin_m
			hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(hand)
			_hands.append(hand)
			var arm := MeshInstance3D.new()
			var cm := CapsuleMesh.new()
			cm.radius = 0.045
			cm.height = 0.5
			cm.radial_segments = 10
			cm.rings = 2
			arm.mesh = cm
			arm.material_override = sleeve_m
			arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(arm)
			_arms.append(arm)
		_flash = Weapons.make_flash()
		_flash.scale = Vector3.ONE * 0.45
		_gun_root.add_child(_flash)
		set_weapon(weapon)

	func set_weapon(k: int) -> void:
		weapon = k
		if not _gun:
			return
		_gun.mesh = Weapons.gun_mesh(k) if k > 0 else null
		_flash.position = Weapons.muzzle(k) + Vector3(0, 0, -0.08)

	func fire() -> void:
		_kick = 1.0
		_flash_t = 0.05
		_flash.visible = true
		_flash.rotation.z = randf() * TAU

	func punch() -> void:
		_punch = 0.3

	func reload(t: float) -> void:
		reload_t = t
		reload_len = t

	func muzzle_global() -> Vector3:
		return _gun_root.global_transform * Weapons.muzzle(weapon)


	func tick(delta: float, look_delta: Vector2, speed: float) -> void:
		_flash_t -= delta
		if _flash_t <= 0.0:
			_flash.visible = false
		_kick = maxf(0.0, _kick - delta * 10.0)
		_punch = maxf(0.0, _punch - delta)
		_ads = move_toward(_ads, 1.0 if aiming and reload_t <= 0.0 else 0.0, delta * 6.0)
		_sway = _sway.lerp(look_delta * 0.0012, 1.0 - exp(-10.0 * delta))
		_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-6.0 * delta))
		_bob += delta * (1.5 + speed * 1.7)
		var bob_amt := clampf(speed / 5.0, 0.0, 1.0) * (1.0 - _ads * 0.8)
		var rest := Vector3(0.17, -0.19, -0.33).lerp(Vector3(0.0, -0.135 - (0.02 if weapon == Weapons.PISTOL else 0.0), -0.27), _ads)
		var pos := rest + Vector3(sin(_bob) * 0.012, -absf(cos(_bob)) * 0.014, 0) * bob_amt
		pos += Vector3(-_sway.x * 0.6, _sway.y * 0.6, 0)
		pos.z += _kick * (0.05 if weapon != Weapons.SHOTGUN else 0.09)
		var rot := Vector3(_kick * 0.09 + _sway.y * 0.6, -_sway.x * 0.8, 0)
		if reload_t > 0.0:
			reload_t -= delta
			var u := 1.0 - reload_t / reload_len
			var d := sin(clampf(u, 0.0, 1.0) * PI)
			pos += Vector3(-0.02, -0.06, 0.03) * d
			rot += Vector3(0.35 * d, 0.25 * d, 0.6 * d)
		if weapon == 0:
			pos = Vector3(0.2, -0.22, -0.35)
			rot = Vector3.ZERO
		_gun_root.position = pos
		_gun_root.rotation = rot

		var grip := _gun_root.global_transform * Vector3(0, -0.04, 0.02)
		var fore: Vector3
		if weapon == Weapons.PISTOL:
			fore = _gun_root.global_transform * Vector3(-0.03, -0.045, 0.0)
		elif weapon == 0:
			grip = global_transform * (Vector3(0.18, -0.22, -0.38) + Vector3(0, 0, -0.25) * sin(_punch / 0.3 * PI))
			fore = global_transform * Vector3(-0.2, -0.24, -0.36)
		else:
			var z: float = [0.0, 0.0, -0.18, -0.36, -0.34][weapon]
			fore = _gun_root.global_transform * Vector3(0, -0.01, z)
		if reload_t > 0.0 and weapon > 0:
			var u2 := sin(clampf(1.0 - reload_t / reload_len, 0.0, 1.0) * PI)
			fore = fore.lerp(_gun_root.global_transform * Vector3(-0.02, -0.16, -0.1), u2)
		var shoulders := [global_transform * Vector3(0.3, -0.5, 0.15), global_transform * Vector3(-0.28, -0.5, 0.1)]
		var hands_at := [grip, fore]
		for i in 2:
			var h: MeshInstance3D = _hands[i]
			h.global_position = hands_at[i]
			h.global_basis = _gun_root.global_basis if weapon > 0 else global_basis
			var a: MeshInstance3D = _arms[i]
			var from: Vector3 = shoulders[i]
			var to: Vector3 = hands_at[i]
			a.global_position = (from + to) / 2.0
			var dir := (to - from).normalized()
			var up := dir
			var side := up.cross(global_basis.z).normalized()
			if side.length() < 0.1:
				side = global_basis.x
			var fwd := side.cross(up).normalized()
			a.global_basis = Basis(side, up, fwd).scaled(Vector3(1, from.distance_to(to) / 0.5, 1))
