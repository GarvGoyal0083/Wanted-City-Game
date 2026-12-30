extends CharacterBody3D





enum Kind { PLANE, HELI }

const CarModel := preload("res://scripts/car_model.gd")
const TAKEOFF := 31.0
const THRUST := 7.5
const DRAG := 0.002
const HELI_SPEED := 36.0
const LIMIT := 1250.0

var kind := Kind.PLANE
var game: Node
var piloted := false
var wrecked := false
var health := 100.0
var speed := 0.0
var throttle := 0.0
var rotor := 0.0
var yaw := 0.0
var pitch := 0.0
var roll := 0.0
var home: Vector3
var home_yaw := 0.0
var fp_seat := Vector3(-0.3, 1.85, -1.6)
var cam_distance := 12.0
var _sink := 0.0
var _hvel := Vector3.ZERO
var _vy := 0.0
var _prop: Node3D
var _tail_rotor: Node3D
var _model: Node3D
var _paint: StandardMaterial3D
var _warned := 0.0


func setup(k: int, pos: Vector3, facing: float) -> void:
	kind = k
	home = pos
	home_yaw = facing
	if kind == Kind.HELI:
		fp_seat = Vector3(-0.35, 1.75, -1.05)
		cam_distance = 11.0
	collision_layer = 2
	collision_mask = 1 | 2
	floor_max_angle = deg_to_rad(25)
	floor_snap_length = 0.4
	add_to_group("aircraft")
	_model = Node3D.new()
	add_child(_model)
	if kind == Kind.PLANE:
		_build_plane()
	else:
		_build_heli()
	_reset()


func _reset() -> void:
	wrecked = false
	health = 100.0
	speed = 0.0
	throttle = 0.0
	rotor = 0.0
	pitch = 0.0
	roll = 0.0
	yaw = home_yaw
	_hvel = Vector3.ZERO
	_vy = 0.0
	_sink = 0.0
	velocity = Vector3.ZERO
	global_position = home
	_model.visible = true
	_paint.albedo_color = _paint.get_meta("base")
	_apply_basis()


func get_speed_kmh() -> float:
	return velocity.length() * 3.6


func altitude() -> float:
	var h: float = game.city.world_height(global_position.x, global_position.z) if game else 0.0
	return maxf(0.0, global_position.y - maxf(h, 0.0))


func controls_text() -> String:
	if kind == Kind.PLANE:
		return "Shift throttle up, Space throttle down/brake, S nose up, W nose down, A/D bank. Take off at 110 km/h."
	return "Shift climb, Space descend, W/S forward/back, A/D turn."


func damage(amount: float, _by_player := false) -> void:
	if wrecked:
		return
	health -= amount
	if health <= 0.0:
		crash()


func bullet_hit(_p: Vector3) -> void:
	pass


func _apply_basis() -> void:
	global_transform.basis = Basis.from_euler(Vector3(pitch, yaw, roll))


func _physics_process(delta: float) -> void:
	if wrecked:
		return
	var parked := not piloted and is_on_floor() and velocity.length() < 0.5 and rotor <= 0.0
	if parked:
		return
	if kind == Kind.PLANE:
		_fly_plane(delta)
	else:
		_fly_heli(delta)
	_spin(delta)
	_check_ground()


func _fly_plane(delta: float) -> void:
	var on_ground := is_on_floor()
	var pitch_in := 0.0
	var turn := 0.0
	var braking := false
	if piloted:
		pitch_in = Input.get_axis("move_forward", "move_back")
		turn = Input.get_axis("move_right", "move_left")
		if Input.is_action_pressed("sprint"):
			throttle = minf(1.0, throttle + 0.5 * delta)
		if Input.is_action_pressed("jump"):
			throttle = maxf(0.0, throttle - 0.7 * delta)
			braking = on_ground
	else:
		throttle = maxf(0.0, throttle - 0.5 * delta)
		braking = on_ground
	rotor = move_toward(rotor, 0.25 + throttle * 0.75 if piloted else 0.0, delta)
	var drag := DRAG * speed * speed + (0.5 if on_ground else 0.0)
	speed += (throttle * THRUST - drag - 9.8 * sin(pitch)) * delta
	if braking:
		speed = move_toward(speed, 0.0, 9.0 * delta)
	speed = maxf(speed, 0.0)
	var eff := clampf((speed - 15.0) / 20.0, 0.0, 1.0)
	var liftk := clampf((speed - TAKEOFF + 7.0) / 14.0, 0.0, 1.0)
	if on_ground:
		roll = lerpf(roll, 0.0, 6.0 * delta)
		yaw += turn * 0.6 * clampf(speed / 6.0, 0.0, 1.0) * (1.0 - 0.7 * eff) * delta
		if pitch_in > 0.0 and speed > TAKEOFF - 3.0:
			pitch = move_toward(pitch, 0.2, 0.5 * delta)
		else:
			pitch = move_toward(pitch, 0.0, 0.8 * delta)
		pitch = maxf(pitch, 0.0)
		_sink = 0.0
	else:
		pitch += pitch_in * 0.75 * maxf(eff, 0.25) * delta
		pitch -= (1.0 - liftk) * 0.45 * delta
		pitch = clampf(pitch, -0.75, 0.5)
		roll = lerpf(roll, turn * 0.8, 2.0 * delta)
		yaw += sin(roll) * 0.85 * maxf(eff, 0.3) * delta
		_sink += 9.8 * (1.0 - liftk) * delta
		_sink = move_toward(_sink, 0.0, 6.0 * liftk * delta)
	_apply_basis()
	var fwd := -global_transform.basis.z
	var v := fwd * speed
	v.y -= _sink
	if on_ground and liftk < 0.6:
		v.y = minf(v.y, 0.0) - 1.0
	_move(v, delta)


func _fly_heli(delta: float) -> void:
	var on_ground := is_on_floor()
	var fb := 0.0
	var turn := 0.0
	var updown := 0.0
	if piloted:
		fb = Input.get_axis("move_back", "move_forward")
		turn = Input.get_axis("move_right", "move_left")
		updown = (1.0 if Input.is_action_pressed("sprint") else 0.0) - (1.0 if Input.is_action_pressed("jump") else 0.0)
	rotor = move_toward(rotor, 1.0 if piloted else 0.0, 0.4 * delta)
	var power := rotor >= 0.95
	yaw += turn * 1.25 * (1.0 if power else 0.0) * delta
	var fwd_flat := Vector3(-sin(yaw), 0, -cos(yaw))
	var want := fwd_flat * fb * HELI_SPEED
	if not power or (on_ground and updown <= 0.0):
		want = Vector3.ZERO
	_hvel = _hvel.move_toward(want, (9.0 if power else 3.0) * delta)
	var want_vy := updown * 8.0 if power else -12.0
	if (on_ground or altitude() < 0.8) and updown <= 0.0:
		want_vy = -1.0
	elif power and want_vy < 0.0:

		want_vy = maxf(want_vy, -maxf(2.0, altitude() * 0.7))
	if not power and not on_ground:
		_vy -= 9.8 * delta * (1.0 - rotor * 0.8)
	else:
		_vy = move_toward(_vy, want_vy, 7.0 * delta)
	var hs := _hvel.dot(fwd_flat)
	pitch = lerpf(pitch, -clampf(hs / HELI_SPEED, -1.0, 1.0) * 0.22 - (want - _hvel).dot(fwd_flat) * 0.01, 3.0 * delta)
	roll = lerpf(roll, turn * 0.18 * clampf(absf(hs) / 15.0, 0.2, 1.0), 3.0 * delta)
	if on_ground:
		pitch = lerpf(pitch, 0.0, 6.0 * delta)
		roll = lerpf(roll, 0.0, 6.0 * delta)
	_apply_basis()
	speed = hs
	_move(_hvel + Vector3.UP * _vy, delta)



func _move(v: Vector3, delta: float) -> void:
	var before := v
	velocity = v
	move_and_slide()
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var n := col.get_normal()
		if n.y > 0.7:
			var drop := -before.y
			var hard := 11.0 if kind == Kind.PLANE else 7.0
			if drop > hard or absf(roll) > 0.6 or (kind == Kind.PLANE and pitch < -0.3):
				crash()
				return
			_vy = maxf(_vy, 0.0)
		else:
			var into := -before.dot(n)
			if into > 9.0:
				crash()
				return
			speed *= 0.3
			_hvel *= 0.3

	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > LIMIT:
		var back := atan2(flat.x, flat.y)
		yaw = lerp_angle(yaw, back, 0.8 * delta)
		_warned -= delta
		if _warned <= 0.0 and piloted and game:
			_warned = 4.0
			game.hud.toast("Air traffic control: turn back toward Port Verano")
	global_position.y = minf(global_position.y, 420.0)



func _check_ground() -> void:
	if not game:
		return
	var p := global_position
	var h: float = game.city.world_height(p.x, p.z)
	if h < game.city.WATER_Y and p.y < game.city.WATER_Y + 0.3:
		crash(true)
	elif absf(p.x) > 262.0 or absf(p.z) > 262.0:
		if p.y < h - 0.4:
			crash()


func _spin(delta: float) -> void:
	if kind == Kind.PLANE:
		_prop.rotate_object_local(Vector3.FORWARD, rotor * 60.0 * delta)
	else:
		_prop.rotate_object_local(Vector3.UP, rotor * 28.0 * delta)
		_tail_rotor.rotate_object_local(Vector3.RIGHT, rotor * 60.0 * delta)


func crash(in_water := false) -> void:
	if wrecked:
		return
	wrecked = true
	velocity = Vector3.ZERO
	_paint.albedo_color = Color(0.08, 0.08, 0.08)
	if game:
		game.on_aircraft_crash(self, in_water)
	if in_water:
		_model.visible = false
	get_tree().create_timer(30.0).timeout.connect(_try_respawn)


func _try_respawn() -> void:
	if not is_instance_valid(self):
		return
	if piloted or (game and game.get_chase_target().distance_to(home) < 40.0):
		get_tree().create_timer(10.0).timeout.connect(_try_respawn)
		return
	_reset()




func _mat(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _part(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	(parent if parent else _model).add_child(mi)
	return mi


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(r: float, h: float, sides := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


func _collider(size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	add_child(cs)




func _loft(sections: Array, paint_fn: Callable, sides := 16) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for s in sections:
		var ring := []
		for j in sides + 1:
			var a := TAU * j / sides
			ring.append(Vector3(cos(a) * s[1], s[3] + sin(a) * s[2], s[0]))
		rings.append(ring)
	for i in sections.size() - 1:
		for j in sides:
			var a0 := TAU * j / sides
			var a1 := TAU * (j + 1) / sides
			var q := [rings[i][j], rings[i][j + 1], rings[i + 1][j + 1], rings[i + 1][j]]
			var angs := [a0, a1, a1, a0]
			var secs := [sections[i], sections[i], sections[i + 1], sections[i + 1]]
			for t in [[0, 2, 1], [0, 3, 2]]:
				for k in t:
					var p: Vector3 = q[k]
					var s: Array = secs[k]
					var nrm := Vector3((p.x) / maxf(s[1] * s[1], 0.0001), (p.y - s[3]) / maxf(s[2] * s[2], 0.0001), 0).normalized()
					st.set_color(paint_fn.call(p.z, angs[k]))
					st.set_normal(nrm)
					st.add_vertex(p)

	for e in [0, sections.size() - 1]:
		var s: Array = sections[e]
		var c := Vector3(0, s[3], s[0])
		var n := Vector3(0, 0, -1 if e == 0 else 1)
		for j in sides:
			var a: Vector3 = rings[e][j]
			var b: Vector3 = rings[e][j + 1]
			var tri := [c, a, b] if e == 0 else [c, b, a]
			for p in tri:
				st.set_color(paint_fn.call(s[0], 0.0))
				st.set_normal(n)
				st.add_vertex(p)
	return st.commit()


func _body_mat(c: Color) -> StandardMaterial3D:
	var p := StandardMaterial3D.new()
	p.albedo_color = c
	p.set_meta("base", c)
	p.vertex_color_use_as_albedo = true
	p.metallic = 0.35
	p.roughness = 0.3
	p.clearcoat_enabled = true
	p.clearcoat = 0.8
	p.cull_mode = BaseMaterial3D.CULL_DISABLED
	return p


func _build_plane() -> void:
	_paint = _body_mat(Color.WHITE)
	var white := Color(0.94, 0.94, 0.92)
	var stripe := Color(0.75, 0.12, 0.1)
	var navy := Color(0.08, 0.12, 0.25)
	var win := Color(0.04, 0.05, 0.07)
	var body := _loft([
		[-4.05, 0.08, 0.1, 1.35], [-3.9, 0.42, 0.45, 1.35], [-3.4, 0.56, 0.62, 1.4], [-2.6, 0.62, 0.78, 1.5],
		[-1.0, 0.62, 0.8, 1.52], [0.5, 0.55, 0.66, 1.55], [2.0, 0.34, 0.42, 1.68], [3.7, 0.14, 0.2, 1.88], [4.0, 0.06, 0.08, 1.9]],
		func(z: float, a: float) -> Color:
			var s := sin(a)
			if z > -2.7 and z < -0.6 and s > 0.15 and s < 0.85:
				return win
			if absf(s + 0.05) < 0.12:
				return stripe if z < 3.0 else navy
			if s < -0.6:
				return Color(0.6, 0.62, 0.64)
			return white)
	_part(body, _paint, Vector3.ZERO).layers = 4
	var wing_m := _mat(white, 0.35, 0.3)
	var dark := _mat(Color(0.1, 0.1, 0.11), 0.6)
	_part(_box(Vector3(11.0, 0.14, 1.6)), wing_m, Vector3(0, 2.36, -1.3))
	for sx in [-1.0, 1.0]:
		_part(_box(Vector3(0.6, 0.15, 1.62)), _mat(stripe, 0.4), Vector3(sx * 5.25, 2.36, -1.3))

		var a := Vector3(sx * 0.55, 1.0, -1.1)
		var b := Vector3(sx * 2.8, 2.3, -1.2)
		var strut := _part(_box(Vector3(0.08, 0.05, a.distance_to(b))), dark, (a + b) / 2.0)
		strut.look_at_from_position((a + b) / 2.0, b, Vector3.UP)

		_part(_cyl(0.32, 0.18), _mat(Color(0.04, 0.04, 0.045), 0.9), Vector3(sx * 1.15, 0.32, -0.6), Vector3(0, 0, PI / 2))
		_part(_box(Vector3(0.08, 0.7, 0.12)), dark, Vector3(sx * 0.9, 0.7, -0.6), Vector3(0, 0, sx * 0.6))
	_part(_cyl(0.26, 0.14), _mat(Color(0.04, 0.04, 0.045), 0.9), Vector3(0, 0.26, -3.1), Vector3(0, 0, PI / 2)).layers = 4
	_part(_box(Vector3(0.08, 0.8, 0.1)), dark, Vector3(0, 0.75, -3.1)).layers = 4

	_part(_box(Vector3(3.8, 0.1, 1.0)), wing_m, Vector3(0, 1.95, 3.45))
	var fin := _part(_box(Vector3(0.1, 1.5, 1.2)), _mat(navy, 0.35, 0.3), Vector3(0, 2.6, 3.55))
	fin.rotation.x = -0.3

	_prop = Node3D.new()
	_prop.position = Vector3(0, 1.35, -4.12)
	_model.add_child(_prop)
	var sp := SphereMesh.new()
	sp.radius = 0.18
	sp.height = 0.36
	_part(sp, _mat(stripe, 0.3, 0.4), Vector3.ZERO, Vector3.ZERO, _prop)
	_part(_box(Vector3(0.14, 1.95, 0.04)), dark, Vector3.ZERO, Vector3.ZERO, _prop)
	_collider(Vector3(1.3, 2.2, 8.0), Vector3(0, 1.1, 0))
	_collider(Vector3(11.0, 0.25, 1.6), Vector3(0, 2.36, -1.3))


func _build_heli() -> void:
	_paint = _body_mat(Color.WHITE)
	var yellow := Color(0.98, 0.72, 0.1)
	var navy := Color(0.07, 0.1, 0.2)
	var win := Color(0.04, 0.05, 0.07)
	var body := _loft([
		[-2.35, 0.1, 0.12, 1.3], [-2.2, 0.5, 0.55, 1.3], [-1.8, 0.82, 0.85, 1.38], [-1.0, 0.92, 0.98, 1.45],
		[0.4, 0.88, 0.92, 1.5], [1.2, 0.58, 0.62, 1.62], [1.9, 0.28, 0.32, 1.78], [6.2, 0.1, 0.12, 1.95], [6.3, 0.04, 0.05, 1.95]],
		func(z: float, a: float) -> Color:
			var s := sin(a)
			var c := cos(a)
			if z < -0.9 and (s > -0.1 or (z < -1.7 and s > -0.6)):
				return win
			if z < 0.4 and z > -0.9 and s > 0.05 and s < 0.7 and absf(c) > 0.5:
				return win
			if s < -0.55:
				return navy
			return yellow if z < 1.9 else navy)
	_part(body, _paint, Vector3.ZERO).layers = 4
	var dark := _mat(Color(0.1, 0.1, 0.11), 0.6, 0.3)
	var metal := _mat(Color(0.55, 0.56, 0.58), 0.3, 0.8)

	for sx in [-1.0, 1.0]:
		_part(_box(Vector3(0.09, 0.09, 3.7)), metal, Vector3(sx * 1.0, 0.05, -0.25))
		for z in [-1.1, 0.6]:
			_part(_box(Vector3(0.07, 0.6, 0.07)), metal, Vector3(sx * 0.85, 0.35, z), Vector3(0, 0, sx * 0.45))

	_part(_box(Vector3(0.08, 1.2, 0.7)), _mat(navy, 0.35, 0.3), Vector3(0, 2.35, 6.0), Vector3(-0.35, 0, 0))
	_part(_box(Vector3(1.4, 0.06, 0.45)), _mat(navy, 0.35, 0.3), Vector3(0, 1.95, 5.2))
	_tail_rotor = Node3D.new()
	_tail_rotor.position = Vector3(0.18, 2.3, 6.1)
	_model.add_child(_tail_rotor)
	_part(_box(Vector3(0.03, 1.3, 0.1)), dark, Vector3.ZERO, Vector3.ZERO, _tail_rotor)

	_part(_cyl(0.14, 0.45), metal, Vector3(0, 2.55, -0.2))
	_part(_cyl(0.42, 0.35), _mat(navy, 0.4), Vector3(0, 2.38, -0.1))
	_prop = Node3D.new()
	_prop.position = Vector3(0, 2.8, -0.2)
	_model.add_child(_prop)
	_part(_cyl(0.2, 0.16), dark, Vector3.ZERO, Vector3.ZERO, _prop)
	for k in 4:
		var a := k * PI / 2.0
		var d := Vector3(sin(a), 0, cos(a))
		_part(_box(Vector3(0.3, 0.05, 5.0)), dark, d * 2.65, Vector3(0, a, 0), _prop)
	_collider(Vector3(1.9, 2.3, 4.4), Vector3(0, 1.15, -0.3))
	_collider(Vector3(0.5, 0.7, 4.4), Vector3(0, 1.85, 4.0))
