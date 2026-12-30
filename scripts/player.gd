extends CharacterBody3D


const Humanoid := preload("res://scripts/humanoid.gd")
const WALK_SPEED := 4.0
const RUN_SPEED := 7.5
const JUMP_VELOCITY := 4.5
const TURN_SPEED := 10.0
const ACCEL := 25.0
const CROUCH_SPEED := 1.8

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var camera_yaw := 0.0
var model: Node3D
var _shape: CollisionShape3D
var crouching := false
var aiming := false
var first_person := false
const AIM_SPEED := 2.4
var _boarding := 0.0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2 | 16 | 32
	floor_max_angle = deg_to_rad(60)
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	_shape.shape = cap
	_shape.position.y = 0.9
	add_child(_shape)
	model = Humanoid.new()
	add_child(model)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	model.build(rng, Color(0.3, 0.17, 0.1), Color(0.12, 0.14, 0.2), true)
	model.set_layer(2)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, camera_yaw)
	if Input.is_action_just_pressed("crouch"):
		crouching = not crouching
	if Input.is_action_pressed("sprint") and input.length() > 0.1:
		crouching = false
	var speed := RUN_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	if crouching:
		speed = CROUCH_SPEED
	elif aiming:
		speed = AIM_SPEED
	var target := dir * speed
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(target, ACCEL * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if aiming or first_person:
		model.rotation.y = lerp_angle(model.rotation.y, camera_yaw, 20.0 * delta)
	elif dir.length() > 0.05:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), TURN_SPEED * delta)
	model.aiming = aiming
	move_and_slide()
	model.crouching = crouching
	model.airborne = not is_on_floor() and velocity.y > -20.0 and _air_time() > 0.15
	model.animate(flat.length(), delta)


func facing() -> Vector3:
	return Vector3(-sin(model.rotation.y), 0, -cos(model.rotation.y))


func play_punch() -> void:
	model.punch()


func set_active(on: bool) -> void:
	visible = on
	_shape.disabled = not on
	set_physics_process(on)
	velocity = Vector3.ZERO


var _air := 0.0


func _air_time() -> float:
	return _air


func _process(delta: float) -> void:
	_air = 0.0 if is_on_floor() else _air + delta
	if _boarding > 0.0:
		_boarding -= delta
		model.animate(0.0, delta)
		if _boarding <= 0.0:
			visible = false



func board(car: Node3D) -> void:
	if car.get("is_bike"):               # the bike shows its own rider
		_boarding = 0.0
		set_active(false)
		return
	var b := car.global_transform.basis
	var door := car.global_position - b.x.normalized() * 1.15 + Vector3.UP * 0.05
	set_active(false)
	visible = true
	global_position = door
	var to := car.global_position - door
	model.rotation.y = atan2(-to.x, -to.z) + 1.2
	model.play_enter_car()
	_boarding = 0.45



func leave_car() -> void:
	_boarding = 0.0
	model.play_exit_car()
