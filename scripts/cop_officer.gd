extends CharacterBody3D




const Humanoid := preload("res://scripts/humanoid.gd")
const RUN_SPEED := 6.3

var game: Node
var car: CharacterBody3D
var health := 100.0
var dead := false
var model: Node3D
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _shoot_time := 1.5
var _rng := RandomNumberGenerator.new()
var _flash: OmniLight3D
var gang := false
var life := 45.0
var _cover := Vector3.ZERO
var _has_cover := false
var _cover_t := 0.0
var _peek := false
var _phase := 0.0
var _say_t := randf_range(0.1, 1.2)


func _ready() -> void:
	add_to_group("officer")
	collision_layer = 8
	collision_mask = 1 | 2 | 16 | 32
	floor_max_angle = deg_to_rad(60)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	_rng.randomize()
	model = Humanoid.new()
	add_child(model)
	if gang:
		model.build(_rng, Color(-1, 0, 0), Color(-1, 0, 0), false, "gang")
		model.hold(1)
	else:
		model.build(_rng, Color(0.12, 0.17, 0.35), Color(0.07, 0.08, 0.15), false)
		model.hold(1)
		model.holster = true
	if gang:
		_flash = OmniLight3D.new()
		_flash.visible = false
		add_child(_flash)
		return

	_flash = OmniLight3D.new()
	_flash.position = Vector3(0.3, 1.4, -0.5)
	_flash.light_color = Color(1, 0.8, 0.4)
	_flash.omni_range = 5.0
	_flash.light_energy = 0.0
	_flash.visible = false
	add_child(_flash)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	if _flash.visible:
		_flash.light_energy = maxf(0.0, _flash.light_energy - delta * 40.0)
		_flash.visible = _flash.light_energy > 0.0
	if dead:
		velocity.x = 0
		velocity.z = 0
		move_and_slide()
		return
	var target: Vector3 = game.get_chase_target()
	var to := target - global_position
	to.y = 0
	var dist := to.length()
	var dir := to.normalized()
	var armed: bool = gang or game.wanted >= 2
	_shoot_time -= delta
	_cover_t -= delta
	if gang:
		life -= delta
		if life <= 0.0 or dist > 90.0:
			game.gunmen.erase(self)
			queue_free()
			return
	var move := Vector3.ZERO
	var face := dir
	model.crouching = false
	model.aiming = false
	model.mood = "angry"
	_say_t -= delta
	if _say_t <= 0.0 and dist < 30.0:
		_say_t = randf_range(3.5, 8.0)
		var fighting: bool = gang or game.wanted >= 2
		game.voices.say(model, "shots" if fighting and randf() < 0.5 else ("freeze" if gang or dist < 14.0 else "chase"), -1, 1.5)
	if armed and dist > 5.0 and dist < 34.0:
		if _cover_t <= 0.0:
			_cover_t = 6.0
			_has_cover = _find_cover(target)
		var tc := _cover - global_position
		tc.y = 0.0
		if _has_cover and tc.length() > 0.7:
			move = tc.normalized() * RUN_SPEED * 0.85
			face = tc.normalized()
		elif _has_cover:

			_phase -= delta
			if _phase <= 0.0:
				_peek = not _peek
				_phase = _rng.randf_range(1.0, 1.7) if _peek else _rng.randf_range(1.2, 2.4)
			model.crouching = not _peek
			model.aiming = _peek
			if _peek and _shoot_time <= 0.0:
				_fire(target, dist)
		else:
			if dist > 13.0:
				move = dir * RUN_SPEED
			else:
				model.aiming = true
				if _shoot_time <= 0.0:
					_fire(target, dist)
	elif armed and dist >= 34.0:
		move = dir * RUN_SPEED
	elif not gang or dist <= 5.0:
		var spd := RUN_SPEED if dist > 3.0 else 1.5
		if dist < 1.2:
			spd = 0.0
		move = dir * spd

		if dist < 1.6 and _shoot_time <= 0.0 and game.current_car == null:
			_shoot_time = 1.1
			if gang:
				_fire(target, dist)
			else:
				model.punch()
				game.audio.play_punch()
				game.damage_player(6.0, "Baton")
	velocity.x = move.x
	velocity.z = move.z
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-face.x, -face.z), 10.0 * delta)
	move_and_slide()
	model.animate(Vector2(velocity.x, velocity.z).length(), delta)


func _fire(target: Vector3, dist: float) -> void:
	_shoot_time = _rng.randf_range(0.6, 1.2)
	model.aim_pitch = 0.0
	if not _clear_shot(target):
		return
	_flash.light_energy = 4.0
	_flash.visible = true
	model.shoot()
	game.audio.play_gunshot(global_position)
	var aim_at := target + Vector3.UP * 1.1
	var hit := false
	var chance := 0.4 if dist < 12.0 else 0.22
	if game.player.crouching:
		chance *= 0.7
	hit = _rng.randf() < chance
	var past: Vector3 = (aim_at - model.muzzle_global()).normalized()
	game.fx.trail(model.muzzle_global(), aim_at if hit else aim_at + past * 25.0 + Vector3(_rng.randf_range(-1.5, 1.5), _rng.randf_range(0.2, 1.2), _rng.randf_range(-1.5, 1.5)))
	if not hit:
		game.audio.play_whiz()
	if hit:
		if game.current_car:
			game.current_car.damage(3.0)
		else:
			game.damage_player(7.0, "Shot")



func _find_cover(target: Vector3) -> bool:
	var best := INF
	for v in game.vehicles:
		if not is_instance_valid(v) or v.sinking:
			continue
		var vp: Vector3 = v.global_position
		if vp.distance_to(global_position) > 16.0:
			continue
		var away := (vp - target) * Vector3(1, 0, 1)
		if away.length() < 4.0:
			continue
		var c := vp + away.normalized() * 1.8
		var d := c.distance_to(global_position)
		if d < best:
			best = d
			_cover = c
	return best < INF


func _clear_shot(target: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5, target + Vector3.UP * 1.0, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()



func hurt(amount: float, push := Vector3.ZERO) -> void:
	if dead:
		return
	health -= amount
	if health <= 0.0:
		dead = true
		collision_layer = 0
		if game and game.has_method("on_takedown"):
			game.on_takedown(self)
		velocity = push * 0.4 + Vector3.UP * 3.0
		var t := create_tween()
		t.tween_property(model, "rotation:x", -PI / 2, 0.35)
		t.parallel().tween_property(model, "position:y", 0.2, 0.35)
		model.fall()
		if gang:
			game.panic(global_position)
			game.gunmen.erase(self)
			get_tree().create_timer(15.0).timeout.connect(queue_free)
		else:
			game.on_officer_down(self)



func knock(push: Vector3, by_player: bool) -> void:
	hurt(100.0, push)
