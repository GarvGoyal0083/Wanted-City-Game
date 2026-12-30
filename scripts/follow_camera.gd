extends Node3D




var target: Node3D
var yaw := 0.0
var pitch := -0.2
var height := 1.6
var mouse_sensitivity := 0.0025
var arm: SpringArm3D
var cam: Camera3D
var _idle := 10.0
var _shake := 0.0
var _noise := FastNoiseLite.new()
var _t := 0.0
var _kick := Vector2.ZERO               # push of the gun, comes back by itself
var _kick_v := Vector2.ZERO
var _pull := 0.0                        # the camera falls back when the car speeds up
var _last_kmh := 0.0
var _dip := 0.0
var _dip_v := 0.0
var _was_floor := true
var _fall := 0.0
var first_person := false
var aiming := false
var locked := false
var look_delta := Vector2.ZERO
var viewmodel: Weapons.Viewmodel
const PLAYER_LAYER := 2


func _ready() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	arm = SpringArm3D.new()
	arm.spring_length = 5.0
	arm.margin = 0.3
	arm.collision_mask = 1
	var s := SphereShape3D.new()
	s.radius = 0.25
	arm.shape = s
	add_child(arm)
	cam = Camera3D.new()
	cam.fov = 65
	cam.near = 0.1
	cam.far = 900
	arm.add_child(cam)
	cam.current = true
	viewmodel = Weapons.Viewmodel.new()
	viewmodel.visible = false
	cam.add_child(viewmodel)


func set_target(t: Node3D, distance: float, h: float) -> void:
	target = t
	height = h
	arm.spring_length = distance
	if t.has_method("get_speed_kmh"):
		yaw = t.rotation.y
		pitch = -0.15


## 0.1 is a small knock, 0.5 a hard crash, 0.8 an explosion next to you.
func shake(amount: float) -> void:
	_shake = maxf(_shake, clampf(sqrt(amount) * 1.05, 0.0, 1.0))


## Recoil of a gun: the view jumps up and comes back.
func kick(up: float, side: float) -> void:
	_kick_v += Vector2(up, side) * 16.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not locked:
		var k := 0.55 if aiming else 1.0
		yaw -= event.relative.x * mouse_sensitivity * k
		var lo := -1.45 if first_person else -1.2
		var hi := 1.35 if first_person else (0.9 if aiming else 0.35)
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity * k, lo, hi)
		look_delta += event.relative
		_idle = 0.0


func _physics_process(delta: float) -> void:
	if not target:
		return
	_idle += delta
	var in_car := target.has_method("get_speed_kmh")
	var kmh: float = target.get_speed_kmh() if in_car else 0.0
	if in_car and _idle > 1.2 and kmh > 7.0:

		var v: Vector3 = target.velocity
		var travel_yaw := atan2(-v.x, -v.z) if target.speed > 0.0 and not first_person else target.rotation.y
		yaw = lerp_angle(yaw, travel_yaw, 3.0 * delta)
		pitch = lerpf(pitch, -0.14, 2.0 * delta)
	var fp := first_person
	var bike: bool = in_car and target.get("is_bike") == true
	var on_foot_fp := fp and not in_car and target.get("model") != null and target.model.head != null
	var goal := target.global_position + Vector3.UP * (height if not aiming else 1.55)
	if on_foot_fp:
		goal = target.model.head.global_position + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.12 + Vector3.UP * 0.03
		global_position = goal
	elif fp and in_car:
		var seat = target.get("fp_seat")
		global_position = target.global_transform * (seat if seat != null else (Vector3(0.0, 1.42, -0.12) if bike else Vector3(-0.36, 1.2, 0.15)))
	else:
		global_position = global_position.lerp(goal, 1.0 - exp(-(20.0 if in_car else 14.0) * delta))
	var flying: bool = target.get("fp_seat") != null
	cam.far = 2600.0 if flying else 900.0
	if fp and flying:

		global_transform.basis = target.global_transform.basis * Basis.from_euler(Vector3(pitch + 0.14, yaw - target.yaw, 0))
	else:
		rotation = Vector3(pitch, yaw, 0)
	var target_fov := 65.0 + clampf(kmh / 150.0, 0.0, 1.0) * 18.0
	if fp:
		target_fov = 72.0 + clampf(kmh / 150.0, 0.0, 1.0) * 10.0
	if aiming:
		target_fov = 52.0 if fp else 50.0
	cam.fov = lerpf(cam.fov, target_fov, (8.0 if aiming else 3.0) * delta)
	if fp:
		arm.spring_length = 0.0
	else:
		var want := ((4.4 if bike else 7.0) + kmh / 60.0) if in_car else (1.9 if aiming else 4.2)
		if flying:
			want = target.cam_distance + kmh / 40.0
		arm.spring_length = lerpf(arm.spring_length, want, (8.0 if aiming else 2.0) * delta)
	var shoulder := 0.8 if aiming and not fp else 0.0
	cam.cull_mask = 1048575 & ~PLAYER_LAYER if on_foot_fp or (fp and bike) else 1048575
	if fp and flying:
		cam.cull_mask = 1048575 & ~4
	viewmodel.visible = on_foot_fp
	viewmodel.aiming = aiming
	if on_foot_fp:
		var spd := Vector2(target.velocity.x, target.velocity.z).length() if "velocity" in target else 0.0
		viewmodel.tick(delta, look_delta, spd)
	look_delta = Vector2.ZERO

	# Landing pushes the view down for a moment.
	if not in_car and target is CharacterBody3D:
		var fl: bool = (target as CharacterBody3D).is_on_floor()
		if fl and not _was_floor and _fall < -3.0:
			_dip_v -= minf(-_fall, 14.0) * 0.10
		_was_floor = fl
		_fall = target.velocity.y
	_dip_v += (-_dip * 160.0 - _dip_v * 18.0) * delta
	_dip += _dip_v * delta
	_kick_v += (-_kick * 260.0 - _kick_v * 24.0) * delta
	_kick += _kick_v * delta
	var acc := (kmh - _last_kmh) / maxf(delta, 0.001)
	_last_kmh = kmh
	_pull = lerpf(_pull, clampf(acc / 40.0, -0.7, 0.9) if in_car and not fp else 0.0, 1.0 - exp(-3.0 * delta))
	# Soft shaking that turns the camera. It feels heavy, not nervous.
	_t += delta
	var buzz := clampf((kmh - 90.0) / 420.0, 0.0, 0.22)
	var s := maxf(_shake, buzz)
	s *= s
	var f := _t * 17.0
	cam.rotation = Vector3(_noise.get_noise_2d(f, 0.0) * 0.085 * s + _kick.x, _noise.get_noise_2d(f, 40.0) * 0.07 * s + _kick.y,
		_noise.get_noise_2d(f, 80.0) * 0.10 * s)
	cam.h_offset = shoulder + _noise.get_noise_2d(f, 120.0) * s * 0.35
	cam.v_offset = _noise.get_noise_2d(f, 160.0) * s * 0.35 + _dip
	cam.position.z = _pull if not fp else 0.0
	_shake = maxf(0.0, _shake - delta * 1.25)
	if "camera_yaw" in target:
		target.camera_yaw = yaw
