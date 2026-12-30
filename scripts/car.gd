extends CharacterBody3D





enum Mode { PARKED, PLAYER, TRAFFIC, POLICE, WRECK, FLEE }

const CarModel := preload("res://scripts/car_model.gd")
const Effects := preload("res://scripts/effects.gd")
const ENGINE_OF := ["i4", "i4", "diesel", "v8", "v8", "diesel", "diesel", "i4", "i4"]   # one for every Kind
const ENGINE_FORCE := 9.0
const BRAKE := 22.0
const DRAG := 0.0045
const ROLLING := 1.2
const HANDBRAKE := 7.0
const WHEELBASE := 2.7
const WHEEL_RADIUS := 0.34
const TRAFFIC_SPEED := 11.0

var game: Node
var mode := Mode.PARKED
var is_police := false
var color := Color(0.8, 0.1, 0.1)
var kind := -1
var max_speed := 42.0
var max_reverse := 8.0
var speed := 0.0
var lateral := 0.0
var steer := 0.0
var throttle_in := 0.0
var braking := false
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var last_impact := 0.0
var health := 100.0
var officer_out := false
var flee_from: Node3D
var chase: Node3D
var flee_speed := 22.0
var ram := false
var _damage_smoke: CPUParticles3D
var _fire: CPUParticles3D
var _fire_light: OmniLight3D
var _burn_time := 0.0
var cracked := false
var flat_tyres := 0
var _pull := 0.0
static var _crack_mat: StandardMaterial3D



var r_e := -1
var r_f := true
var r_i := 0
var r_ne := -1
var r_nf := true
var lane := 0
var _need_route := true
var _sign_ok := -1
var _sign_wait := 0.0
var _turn_slow := 0.0
var sinking := false
var _sink_time := 0.0
var _slope_p := 0.0
var _slope_r := 0.0
var stuck_time := 0.0
var reverse_time := 0.0
var blocked_time := 0.0
var ignore_block_time := 0.0
var ram_cooldown := 0.0

var _model: Dictionary
var _body: Node3D
var _roll := 0.0
var _pitch := 0.0
var _flash := 0.0
var _wall_time := 0.0
var _lights: Array[SpotLight3D] = []
var lights_wanted := false
var _lod_tick := 0
var _rest := 0.0
var _smoke: Array[CPUParticles3D] = []
var slip := 0.0                        # 0 = tyres grip, 1 = tyres slide and scream
var engine_kind := "i4"
var _skid_at := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _skid_on := [false, false, false, false]
var _bounce := 0.0                     # the body swings on its springs after a hit or a jump
var _bounce_v := 0.0
var _tilt := Vector2.ZERO
var _tilt_v := Vector2.ZERO
var _fall_speed := 0.0
var _horn_t := 2.0
var _body_y := 0.0
# Crashes between cars: the car that is hit slides and spins.
const MASS := [1.35, 1.1, 1.8, 1.25, 1.3, 2.1, 1.75, 1.35, 0.35]      # tonnes, one for every Kind
var mass := 1.35
var half := Vector2(0.975, 2.2)        # half width and half length
var _spin := 0.0                       # extra turning from a hit, in radians per second
var _knock_t := 0.0                    # tyres slide while this is above 0
var _dazed_t := 0.0                    # the driver stops for a moment after a crash
static var _pair_t := {}               # the same two cars are not handled twice in one moment
var siren_player: AudioStreamPlayer3D
# Motorbike: it leans into corners and you can see the rider.
const Humanoid := preload("res://scripts/humanoid.gd")
const BIKE_HIPS := Vector3(0.0, 0.93, 0.33)      # where the rider's hips are
var is_bike := false
var engine_force := ENGINE_FORCE
var _seat: Node3D
var _rider: Node3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 2 | 4 | 8 | 32
	add_to_group("night_lights")
	_set_ranges.call_deferred(self)
	if kind < 0:

		var mix := [0, 0, 0, 1, 1, 2, 2, 3, 4, 5, 6, 6, 7]
		kind = mix[randi() % mix.size()]
	if is_police:
		kind = CarModel.Kind.SEDAN
	if kind == CarModel.Kind.BIKE and not CarModel.CarGlb.has_bike():
		kind = CarModel.Kind.SPORTS
	is_bike = kind == CarModel.Kind.BIKE
	if is_bike:
		max_speed = 58.0
		max_reverse = 2.5
		engine_force = 13.0


	var length := CarModel.length(kind) - 0.2
	half = Vector2(0.35 if is_bike else 0.975, length * 0.5)
	var under := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3 if is_bike else 0.6
	cap.height = length - 0.1
	under.shape = cap
	under.rotation.x = PI / 2
	under.position.y = cap.radius
	add_child(under)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half.x * 2.0, 0.85, length)
	shape.shape = box
	shape.position.y = 0.9
	add_child(shape)
	_model = CarModel.build(self, kind, color, is_police, WHEEL_RADIUS)
	_body = _model.body
	_body_y = _body.position.y
	engine_kind = ENGINE_OF[kind] if not is_police else "v8"
	mass = MASS[kind] if kind >= 0 and kind < MASS.size() else 1.35

	# The first light covers both lamps on Low and Medium. The other two are a real pair of
	# beams for High and Ultra.
	for side in [0.0, -0.62, 0.62]:
		var l := SpotLight3D.new()
		var pair: bool = side != 0.0
		l.position = Vector3(side * 0.1, 0.78, -1.05) if is_bike else Vector3(side, 0.75, -2.2)
		l.spot_range = 45.0 if pair else 35.0
		l.spot_angle = 27.0 if pair else 34.0
		l.spot_attenuation = 0.8
		l.light_energy = 3.4 if pair else 4.0
		l.light_volumetric_fog_energy = 4.0
		l.light_bake_mode = Light3D.BAKE_DISABLED
		l.visible = false
		l.shadow_enabled = false
		l.light_color = Color(1, 0.95, 0.85)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 50.0
		l.distance_fade_length = 20.0
		l.rotation.x = -0.08
		_body.add_child(l)
		_lights.append(l)

	_fire_light = OmniLight3D.new()
	_fire_light.position = Vector3(0, 1.6, -1.5)
	_fire_light.light_color = Color(1.0, 0.55, 0.2)
	_fire_light.omni_range = 9.0
	_fire_light.light_energy = 0.0
	_fire_light.visible = false
	add_child(_fire_light)
	if is_police and game and game.audio:
		siren_player = game.audio.make_siren_player()
		add_child(siren_player)


## Smoke and fire are only made when this car needs them for the first time.
func _tyre_smoke(on: bool) -> void:
	if on and _smoke.is_empty():
		for side in [-0.8, 0.8]:
			var p := Effects.cloud("smoke", 26, 1.7, 0.5, 2.7, Color(0.95, 0.95, 0.96, 0.42))
			p.position = Vector3(side * 0.05, 0.15, 0.8) if is_bike else Vector3(side, 0.2, 1.4)
			p.direction = Vector3(0, 0.6, 1)
			p.spread = 35.0
			p.initial_velocity_min = 0.4
			p.initial_velocity_max = 1.8
			p.damping_min = 0.6
			p.damping_max = 1.2
			add_child(p)
			_smoke.append(p)
	for p in _smoke:
		if p.emitting != on:
			p.emitting = on


func _burn(smoke: bool, fire: bool) -> void:
	if smoke and _damage_smoke == null:
		_damage_smoke = Effects.cloud("smoke", 30, 2.6, 0.5, 3.0, Color(0.2, 0.19, 0.19, 0.6))
		_damage_smoke.position = Vector3(0, 0.6, -0.1) if is_bike else Vector3(0, 0.95, -1.6)
		_damage_smoke.spread = 14.0
		_damage_smoke.initial_velocity_min = 1.2
		_damage_smoke.initial_velocity_max = 2.6
		_damage_smoke.gravity = Vector3(0.3, 1.0, 0.1)
		add_child(_damage_smoke)
	if fire and _fire == null:
		_fire = Effects.cloud("fire", 26, 0.75, 0.9, 1.5, Color(1, 1, 1, 0.9))
		_fire.position = Vector3(0, 0.5, -0.1) if is_bike else Vector3(0, 0.85, -1.45)
		_fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_fire.emission_box_extents = Vector3(0.15 if is_bike else 0.5, 0.05, 0.4)
		_fire.spread = 12.0
		_fire.initial_velocity_min = 1.0
		_fire.initial_velocity_max = 2.4
		_fire.gravity = Vector3(0, 2.0, 0)
		add_child(_fire)
	if _damage_smoke:
		_damage_smoke.emitting = smoke
	if _fire:
		_fire.emitting = fire


func on_fire() -> bool:
	return _fire != null and _fire.emitting


## True when the engine makes a sound that people around can hear.
func engine_runs() -> bool:
	return mode != Mode.PARKED and mode != Mode.WRECK and not sinking


func damage(amount: float, by_player := false) -> void:
	if mode == Mode.WRECK:
		return
	health -= amount
	_burn(health < 40.0, health < 20.0)
	if health < 20.0 and not _fire_light.visible:
		_fire_light.light_energy = 3.0
		_fire_light.visible = true
	if health <= 0.0:
		explode(by_player)



func bullet_hit(world_pos: Vector3) -> void:
	if mode == Mode.WRECK:
		return
	var lp := global_transform.affine_inverse() * world_pos
	for sp in _model.spinners:
		var pv: Node3D = (sp as Node3D).get_parent()
		if pv.scale.y > 0.9 and lp.distance_to(pv.position) < 0.5:
			pv.scale = Vector3(1.0, 0.7, 1.0)
			pv.position.y -= 0.07
			flat_tyres += 1
			_pull += signf(pv.position.x) * 0.14
			if game and game.audio:
				game.audio.play_bullet(world_pos, false)
			return
	if not cracked and lp.y > 0.95 and not is_bike:
		cracked = true
		if game and game.audio:
			game.audio.play_glass(world_pos)
			game.fx.burst("glass", world_pos, (world_pos - global_position).normalized())
		var g: Material = _model.get("glass")
		for mi in _body.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = (mi as MeshInstance3D).mesh
			if m == null:
				continue
			for s in m.get_surface_count():
				if m.surface_get_material(s) == g or (mi as MeshInstance3D).material_override == g:
					(mi as MeshInstance3D).set_surface_override_material(s, _cracked_glass())


static func _cracked_glass() -> StandardMaterial3D:
	if _crack_mat:
		return _crack_mat
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.07, 0.09, 0.11))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for c in 3:
		var o := Vector2(rng.randf_range(40, 216), rng.randf_range(40, 216))
		for k in 14:
			var a := rng.randf() * TAU
			var p := o
			for step in 60:
				a += rng.randf_range(-0.25, 0.25)
				p += Vector2(cos(a), sin(a)) * 2.0
				var x := int(fposmod(p.x, S))
				var y := int(fposmod(p.y, S))
				img.set_pixel(x, y, Color(0.75, 0.8, 0.85))
		for r in [10.0, 22.0, 38.0]:
			for t in 90:
				if rng.randf() < 0.55:
					var q: Vector2 = o + Vector2(cos(t * TAU / 90.0), sin(t * TAU / 90.0)) * r * rng.randf_range(0.85, 1.15)
					img.set_pixel(int(fposmod(q.x, S)), int(fposmod(q.y, S)), Color(0.6, 0.65, 0.7))
	img.generate_mipmaps()
	_crack_mat = StandardMaterial3D.new()
	_crack_mat.albedo_texture = ImageTexture.create_from_image(img)
	_crack_mat.uv1_triplanar = true
	_crack_mat.uv1_world_triplanar = false
	_crack_mat.uv1_scale = Vector3(0.9, 0.9, 0.9)
	_crack_mat.metallic = 0.6
	_crack_mat.roughness = 0.2
	return _crack_mat


func repair() -> void:
	health = 100.0
	if cracked:
		cracked = false
		for mi in _body.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = (mi as MeshInstance3D).mesh
			if m:
				for s in m.get_surface_count():
					(mi as MeshInstance3D).set_surface_override_material(s, null)
	if flat_tyres > 0:
		for sp in _model.spinners:
			var pv: Node3D = (sp as Node3D).get_parent()
			if pv.scale.y < 0.9:
				pv.scale = Vector3.ONE
				pv.position.y += 0.07
		flat_tyres = 0
		_pull = 0.0
	_burn_time = 0.0
	_burn(false, false)
	_fire_light.light_energy = 0.0
	_fire_light.visible = false


func repaint(c: Color) -> void:
	color = c
	var paint: StandardMaterial3D = _model.get("paint")
	if paint:
		paint.albedo_color = c


func explode(by_player := false) -> void:
	if mode == Mode.WRECK:
		return
	var was := mode
	mode = Mode.WRECK
	health = 0.0
	_show_rider(0.0)
	_burn(true, true)
	_tyre_smoke(false)
	_fire_light.light_energy = 2.0
	_fire_light.visible = true
	velocity += Vector3(0, 5.0, 0)
	lights_wanted = false
	set_headlights(false)

	var burnt := StandardMaterial3D.new()
	burnt.albedo_color = Color(0.06, 0.05, 0.05)
	burnt.roughness = 1.0
	for n in _body.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = burnt
	if siren_player:
		siren_player.stop()
	if game:
		game.on_car_exploded(self, was, by_player)

	get_tree().create_timer(12.0).timeout.connect(_end_fire)


func _end_fire() -> void:
	_burn(true, false)
	get_tree().create_timer(10.0).timeout.connect(_burn.bind(false, false))
	_fire_light.light_energy = 0.0
	_fire_light.visible = false


func get_speed_kmh() -> float:
	return absf(speed) * 3.6


func set_night(n: float) -> void:
	var on := n > 0.35 and mode != Mode.PARKED and mode != Mode.WRECK and not sinking
	lights_wanted = on
	if not on:
		set_headlights(false)
	_model.head.emission_energy_multiplier = 7.0 if on else 0.3



func set_headlights(on: bool) -> void:
	var pair: bool = game != null and game.sky != null and game.sky.quality >= 2
	for i in _lights.size():
		var want := on and (i > 0) == pair
		if _lights[i].visible != want:
			_lights[i].visible = want




func _physics_process(delta: float) -> void:
	if sinking:
		_sink(delta)
		return
	if game and global_position.y < game.city.WATER_Y - 0.35:
		_start_sink()
		return

	if (mode == Mode.PARKED and health >= 20.0) or (mode == Mode.WRECK and not on_fire()):
		if is_on_floor() and velocity.length_squared() < 0.0025:
			_rest += delta
			if _rest > 1.0:
				return
		else:
			_rest = 0.0
	else:
		_rest = 0.0

	if mode == Mode.TRAFFIC and game and game.is_far(global_position):
		_lod_tick += 1
		if _lod_tick % 4 == 0:
			_far_drive(delta * 4.0)
		return
	# A little nearer: cars follow their lane without the expensive collision checks.
	if mode == Mode.TRAFFIC and game and _knock_t <= 0.0 and _dazed_t <= 0.0 and reverse_time <= 0.0 \
			and game.lod_step(global_position) == 2:
		_far_drive(delta)
		for s in _model.spinners:
			s.rotate_x(-speed / WHEEL_RADIUS * delta)
		return
	var throttle := 0.0
	var steer_in := 0.0
	var handbrake := false
	match mode:
		Mode.PLAYER:
			throttle = Input.get_axis("move_back", "move_forward")
			steer_in = Input.get_axis("move_right", "move_left")
			handbrake = Input.is_action_pressed("jump")
		Mode.TRAFFIC:
			var c := _traffic_ai(delta)
			throttle = c.x
			steer_in = c.y
		Mode.POLICE:
			var c := _police_ai()
			throttle = c.x
			steer_in = c.y
		Mode.FLEE:
			var c := _flee_ai()
			throttle = c.x
			steer_in = c.y
		Mode.WRECK:
			throttle = 0.0
	if _dazed_t > 0.0 and mode != Mode.PLAYER:
		_dazed_t -= delta
		throttle = -1.0 if speed > 0.5 and _knock_t <= 0.0 else 0.0
		steer_in = 0.0


	if mode != Mode.WRECK and health < 20.0:
		_burn_time += delta
		damage(4.0 * delta)

	if mode == Mode.TRAFFIC or mode == Mode.POLICE or mode == Mode.FLEE:
		if reverse_time > 0.0:
			reverse_time -= delta
			throttle = -1.0
			steer_in = -steer_in
		elif throttle > 0.0 and absf(speed) < 1.0:
			stuck_time += delta
			if stuck_time > 1.5:
				stuck_time = 0.0
				reverse_time = 1.2
		else:
			stuck_time = 0.0

	_drive(throttle, steer_in, handbrake, delta)
	if mode == Mode.TRAFFIC and blocked_time > 2.0:
		_honk(delta)

	if is_police:
		var chasing := mode == Mode.POLICE and not officer_out
		_flash += delta
		var on := int(_flash * 5.0) % 2 == 0
		_model.siren[0].visible = chasing and on
		_model.siren[1].visible = chasing and not on
		if siren_player:
			if chasing and not siren_player.playing:
				siren_player.play()
			elif not chasing and siren_player.playing:
				siren_player.stop()
	ram_cooldown = maxf(0.0, ram_cooldown - delta)


func _drive(throttle: float, steer_in: float, handbrake: bool, delta: float) -> void:
	throttle_in = throttle
	if flat_tyres > 0:
		steer_in = clampf(steer_in + _pull * clampf(absf(speed) / 12.0, 0.0, 1.0), -1.0, 1.0)
		throttle *= 0.8
	var fwd := -global_transform.basis.z
	var right := global_transform.basis.x
	var before := Vector3(velocity.x, 0, velocity.z)
	speed = before.dot(fwd)
	lateral = before.dot(right)


	braking = false
	if throttle > 0.0:
		if speed < -0.5:
			speed = move_toward(speed, 0.0, BRAKE * delta)
			braking = true
		else:
			var power := 1.0 - clampf(speed / max_speed, 0.0, 1.0)
			speed += engine_force * throttle * (0.35 + 0.65 * power) * delta
	elif throttle < 0.0:
		if speed > 0.5:
			speed = move_toward(speed, 0.0, BRAKE * delta)
			braking = true
		else:
			speed = maxf(speed - ENGINE_FORCE * 0.6 * delta, -max_reverse)
	speed -= signf(speed) * (DRAG * speed * speed + ROLLING) * delta * (1.0 if throttle == 0.0 else 0.3)
	if mode == Mode.PARKED or mode == Mode.WRECK:
		speed = move_toward(speed, 0.0, (5.0 if _knock_t > 0.0 else 9.0) * delta)
	if absf(speed) < 0.05 and throttle == 0.0:
		speed = 0.0
	if handbrake:
		# With the gas pressed the car keeps sliding, so you can drift around corners.
		speed = move_toward(speed, 0.0, HANDBRAKE * (0.45 if throttle > 0.0 else 1.0) * delta)
		braking = true


	var sliding := clampf((absf(lateral) - 1.2) / 6.0, 0.0, 1.0)
	if handbrake and absf(speed) > 6.0:
		sliding = maxf(sliding, 0.7)
	elif handbrake and throttle > 0.0:
		sliding = maxf(sliding, 0.85)                       # burnout
	elif braking and absf(speed) > 9.0 and not mode == Mode.TRAFFIC:
		sliding = maxf(sliding, 0.45)
	elif mode == Mode.PLAYER and throttle > 0.0 and speed > 0.2 and speed < 5.0 and engine_kind == "v8":
		sliding = maxf(sliding, 0.4)
	if _knock_t > 0.0:
		_knock_t -= delta
		sliding = maxf(sliding, clampf((absf(lateral) + absf(_spin) * 2.0) / 5.0, 0.0, 1.0))
	slip = move_toward(slip, sliding if is_on_floor() else 0.0, 5.0 * delta)
	_fall_speed = velocity.y
	var was_air := not is_on_floor()
	var grip := 2.2 if handbrake else (9.0 if absf(lateral) < 6.0 else 5.0)
	if _knock_t > 0.0:
		grip = 1.6
	lateral *= exp(-grip * delta)


	steer = move_toward(steer, steer_in, (3.0 if mode == Mode.PLAYER else 4.0) * delta)
	var lock := lerpf(0.55, 0.12, clampf(absf(speed) / 35.0, 0.0, 1.0))
	var yaw_rate := speed * tan(steer * lock) / WHEELBASE
	if handbrake and absf(speed) > 5.0:
		yaw_rate *= 1.5
	yaw_rate += _spin
	_spin *= exp(-(1.6 if _knock_t > 0.0 else 7.0) * delta)
	if absf(_spin) < 0.01:
		_spin = 0.0


	_wall_time = maxf(0.0, _wall_time - delta)
	if _wall_time > 0.0 and absf(speed) < 4.0 and steer_in != 0.0:
		var pivot := steer_in * 1.2 * (1.0 if throttle >= 0.0 else -1.0)
		var turned := global_transform.rotated_local(Vector3.UP, pivot * delta)
		if not test_move(turned, Vector3(0, 0.001, 0)):
			yaw_rate += pivot
	var horizontal := fwd * speed + right * lateral
	rotate_y(yaw_rate * delta)

	var vy := 0.0 if is_on_floor() else velocity.y - gravity * delta
	velocity = Vector3(horizontal.x, vy, horizontal.z)
	move_and_slide()
	if was_air and is_on_floor() and _fall_speed < -3.0:
		_land(-_fall_speed)

	var hit_wall := false
	var hit_pos := global_position
	var wall_n := Vector3.ZERO
	var hit_car: Object = null
	var hit_cars := {}
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var other := col.get_collider()
		if other and (other.is_in_group("pedestrian") or other.is_in_group("officer")):
			if absf(speed) > 4.0:
				other.knock(fwd * speed, mode == Mode.PLAYER)
		elif other and game and other == game.player and absf(speed) > 4.0:
			game.hit_player_with_car(self, fwd * speed)
		elif absf(col.get_normal().y) < 0.5:
			hit_wall = true
			var n := col.get_normal()
			n.y = 0
			wall_n += n
			hit_pos = col.get_position()
			if other and other.has_method("car_push") and other != self:
				hit_car = other
				wall_n -= n
				if not hit_cars.has(other):
					hit_cars[other] = [n, col.get_position()]
				continue
	for other in hit_cars:
		_hit_car(other, hit_cars[other][0], hit_cars[other][1], before)
	if hit_car != null and wall_n.length() < 0.01:
		hit_wall = false
	hit_car = null
	if hit_wall and wall_n.length() > 0.01:
		wall_n = wall_n.normalized()
		var into := before.dot(wall_n)
		var impact := -into
		if into < -2.5:

			var bounced := before - wall_n * into * 1.3
			var along := bounced - wall_n * bounced.dot(wall_n)
			bounced = along * 0.7 + wall_n * maxf(bounced.dot(wall_n), 1.5)
			velocity = Vector3(bounced.x, velocity.y, bounced.z)
			global_position += wall_n * 0.05
		else:

			var slide := get_real_velocity()
			velocity = Vector3(slide.x, velocity.y, slide.z) + wall_n * 0.3
		_wall_time = 0.5
		if impact > 4.0:
			last_impact = impact
			var dmg := maxf(0.0, impact - 5.0) * 1.5

			var ramming: bool = hit_car != null and wall_n.dot(fwd * signf(speed)) < -0.5
			damage(dmg * (0.5 if ramming else 1.0), mode == Mode.PLAYER)
			if hit_car and hit_car.has_method("damage"):
				hit_car.damage(dmg, mode == Mode.PLAYER)
			if game and not game.is_far(global_position) and impact > 4.5:
				var pc: Color = color if not is_police else Color(0.05, 0.06, 0.08)
				game.fx.crash(hit_pos, wall_n, impact, pc, before * 0.5)
				var ln := global_transform.basis.inverse() * wall_n
				_tilt_v += Vector2(-ln.z, ln.x) * minf(impact, 18.0) * 0.10
				_bounce_v += minf(impact, 16.0) * 0.05
			if mode != Mode.PLAYER and game and impact > 6.0 and not game.is_far(global_position):
				game.audio.play_crash_at(global_position, impact)
			if mode == Mode.PLAYER and game:
				game.on_player_crash(impact, global_position)
				if hit_car and ram_cooldown <= 0.0 and impact > 6.0:
					ram_cooldown = 2.0
					if hit_car.mode == Mode.TRAFFIC:
						hit_car.shout(hit_pos)
					if hit_car.get("is_police") and hit_car.mode == Mode.POLICE:
						game.report_crime(1, "Rammed a police car")
					else:
						game.report_crime(1, "Reckless driving")
		elif mode == Mode.PLAYER and game and absf(speed) > 5.0:
			# Sliding along a wall: sparks and the sound of metal.
			game.audio.scraping(clampf(absf(speed) / 22.0, 0.25, 1.0))
			if randf() < delta * 14.0:
				game.fx.burst("scrape", hit_pos, (wall_n * 0.5 + fwd * signf(speed)).normalized())
	speed = Vector3(velocity.x, 0, velocity.z).dot(-global_transform.basis.z)

	_animate(delta, yaw_rate, throttle)


## Two cars hit each other. Both get a push that depends on their weight and speed,
## and a spin that depends on where they were hit (a hit at the back turns a car around).
func _hit_car(other: Node, n: Vector3, at: Vector3, before: Vector3) -> void:
	n.y = 0.0
	if n.length_squared() < 0.0001:
		return
	n = n.normalized()                               # points from the other car to this one
	if other.mode == Mode.TRAFFIC and game and game.is_far(other.global_position):
		return
	var vb: Vector3 = other.velocity * Vector3(1, 0, 1)
	var va := before
	var rel := va - vb
	var closing := -rel.dot(n)
	if closing <= 0.05:
		return
	var key := Vector2i(mini(get_instance_id(), other.get_instance_id()) % 100000000, maxi(get_instance_id(), other.get_instance_id()) % 100000000)
	var now := Time.get_ticks_msec()
	var hard := closing > 3.0
	if hard and now - int(_pair_t.get(key, -1000)) < 250:
		return
	if hard:
		_pair_t[key] = now
		if _pair_t.size() > 200:
			_pair_t.clear()
	var ma := mass
	var mb: float = other.mass
	var inv := 1.0 / ma + 1.0 / mb
	var bounce := 0.25 if hard else 0.0
	var j := (1.0 + bounce) * closing / inv
	# Rubbing sides: the cars pull each other along a little.
	var tang := rel + n * closing
	var tl := tang.length()
	var jt := 0.0
	var t := Vector3.ZERO
	if tl > 0.01:
		t = tang / tl
		jt = minf(0.35 * j, tl / inv) * 0.6
	var push_a := n * j - t * jt
	var push_b := -push_a
	velocity = Vector3(va.x + push_a.x / ma, velocity.y, va.z + push_a.z / ma)
	global_position += n * 0.02
	at = _contact(other, n, at)
	var ra := (at - global_position) * Vector3(1, 0, 1)
	var rb: Vector3 = (at - other.global_position) * Vector3(1, 0, 1)
	var spin_a := ra.cross(push_a).y / (ma * 1.9) * 0.7
	var spin_b := rb.cross(push_b).y / (mb * 1.9) * 0.7
	other.car_push(push_b / mb, spin_b, closing)
	if hard:
		_spin = clampf(_spin + spin_a, -4.0, 4.0)
		_knock_t = maxf(_knock_t, clampf(closing / 12.0, 0.25, 1.3))
		if mode != Mode.PLAYER:
			_dazed_t = maxf(_dazed_t, clampf(closing / 5.0, 0.8, 3.0) * (0.5 if mode == Mode.POLICE else 1.0))
	if closing < 4.0:
		return
	# Damage: the lighter car gets more of it. A car that drives into another nose first takes less.
	var fwd := -global_transform.basis.z
	var dmg := maxf(0.0, closing - 5.0) * 1.5
	var ramming := n.dot(fwd * signf(speed)) < -0.5
	damage(dmg * 2.0 * mb / (ma + mb) * (0.5 if ramming else 1.0), mode == Mode.PLAYER)
	other.damage(dmg * 2.0 * ma / (ma + mb), mode == Mode.PLAYER)
	last_impact = closing
	if game == null:
		return
	var near: bool = not game.is_far(global_position)
	if near and closing > 4.5:
		var pc: Color = color if not is_police else Color(0.05, 0.06, 0.08)
		game.fx.crash(at, n, closing, pc, before * 0.5)
		var ln := global_transform.basis.inverse() * n
		_tilt_v += Vector2(-ln.z, ln.x) * minf(closing, 18.0) * 0.10
		_bounce_v += minf(closing, 16.0) * 0.05
	if mode != Mode.PLAYER and other.mode != Mode.PLAYER and near and closing > 6.0:
		game.audio.play_crash_at(at, closing)
		game.witness(at, closing, 6.0)
	if mode == Mode.PLAYER:
		game.on_player_crash(closing, at)
	elif other.mode == Mode.PLAYER:
		game.on_player_crash(closing * 0.8, at)
	var by_player := mode == Mode.PLAYER
	var driver: Node = self if by_player else other
	var victim: Node = other if by_player else self
	if (by_player or other.mode == Mode.PLAYER) and driver.ram_cooldown <= 0.0 and closing > 6.0:
		driver.ram_cooldown = 2.0
		if victim.mode == Mode.TRAFFIC:
			victim.shout(at)
		if by_player:
			if victim.is_police and victim.mode == Mode.POLICE:
				game.report_crime(1, "Rammed a police car")
			else:
				game.report_crime(1, "Reckless driving")


## Where the two cars touch: the middle of the part where their sides meet.
func _contact(other: Node, n: Vector3, at: Vector3) -> Vector3:
	var t := Vector3(-n.z, 0.0, n.x)
	var a := _extent(self, t)
	var b := _extent(other, t)
	var lo := maxf(a.x, b.x)
	var hi := minf(a.y, b.y)
	if lo > hi:
		return at
	var flat := at * Vector3(1, 0, 1)
	return flat - t * flat.dot(t) + t * (lo + hi) * 0.5 + Vector3.UP * at.y


static func _extent(c: Node3D, t: Vector3) -> Vector2:
	var b := c.global_transform.basis
	var h: Vector2 = c.half
	var r := absf(b.x.dot(t)) * h.x + absf(b.z.dot(t)) * h.y
	var m := c.global_position.dot(t)
	return Vector2(m - r, m + r)


## Another car hit this one.
func car_push(dv: Vector3, spin: float, closing: float) -> void:
	velocity += Vector3(dv.x, 0.0, dv.z)
	_rest = 0.0
	if closing <= 3.0:
		return
	_spin = clampf(_spin + spin, -4.0, 4.0)
	_knock_t = maxf(_knock_t, clampf(closing / 10.0, 0.35, 1.6))
	if mode != Mode.PLAYER:
		_dazed_t = maxf(_dazed_t, clampf(closing / 4.0, 1.0, 3.5) * (0.5 if mode == Mode.POLICE else 1.0))
	var ln := global_transform.basis.inverse() * dv.normalized()
	_tilt_v += Vector2(-ln.z, ln.x) * minf(closing, 18.0) * 0.12
	_bounce_v += minf(closing, 16.0) * 0.04


func _animate(delta: float, yaw_rate: float, throttle: float) -> void:

	var target_roll := clampf(-yaw_rate * speed * 0.012, -0.07, 0.07)
	var target_pitch := 0.0
	if braking and absf(speed) > 1.0:
		target_pitch = -0.035 * signf(speed)
	elif throttle > 0.0 and speed < max_speed * 0.6:
		target_pitch = 0.025
	_roll = lerpf(_roll, target_roll, 1.0 - exp(-6.0 * delta))
	_pitch = lerpf(_pitch, target_pitch, 1.0 - exp(-6.0 * delta))
	if is_bike:
		# A bike leans to the inside of the corner. A parked bike rests on its side stand.
		var lean := clampf(atan(yaw_rate * speed / 9.8), -0.75, 0.75)
		if mode == Mode.PARKED or mode == Mode.WRECK:
			lean = 0.16
		elif absf(speed) < 1.2:
			lean = 0.07
		_roll = lerpf(_roll, lean, 1.0 - exp(-7.0 * delta))
		_pitch *= 0.6

	var ln := Vector3.UP
	if is_on_floor():
		ln = global_transform.basis.inverse() * get_floor_normal()
	_slope_p = lerpf(_slope_p, atan2(ln.z, ln.y), 1.0 - exp(-8.0 * delta))
	_slope_r = lerpf(_slope_r, -atan2(ln.x, ln.y), 1.0 - exp(-8.0 * delta))
	_body.rotation = Vector3(-_pitch + _slope_p, 0, _roll + _slope_r)

	for p in _model.pivots:
		if is_bike:
			var turn := steer * lerpf(0.42, 0.06, clampf(absf(speed) / 16.0, 0.0, 1.0))
			p.quaternion = Quaternion(Vector3(0.0, cos(CarModel.CarGlb.RAKE), sin(CarModel.CarGlb.RAKE)), turn)
		else:
			p.rotation.y = steer * 0.5
	for s in _model.spinners:
		s.rotate_x(-speed / WHEEL_RADIUS * delta)
	_model.brake.emission_energy_multiplier = 4.0 if braking else (1.2 if mode != Mode.PARKED else 0.2)
	# Springs of the body.
	_bounce_v += (-_bounce * 190.0 - _bounce_v * 11.0) * delta
	_bounce += _bounce_v * delta
	_tilt_v += (-_tilt * 170.0 - _tilt_v * 10.0) * delta
	_tilt += _tilt_v * delta
	_body.position.y = _body_y + (0.0 if is_bike else clampf(_bounce, -0.12, 0.12))
	_body.rotation += Vector3(clampf(_tilt.x, -0.12, 0.12), 0, clampf(_tilt.y, -0.12, 0.12))
	_show_rider(delta)
	var near: bool = game != null and not game.is_far(global_position)
	_tyre_smoke(slip > 0.35 and is_on_floor() and near and global_position.y > -0.2)
	_marks(near)


## The player sits on the bike while riding it. The rider leans together with the bike.
func _show_rider(delta: float) -> void:
	if not is_bike:
		return
	var on := mode == Mode.PLAYER and not sinking
	if on and _rider == null:
		_seat = Node3D.new()
		add_child(_seat)
		_rider = Humanoid.new()
		_seat.add_child(_rider)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		_rider.build(rng, Color(0.3, 0.17, 0.1), Color(0.12, 0.14, 0.2), true)
		_rider.set_layer(2)
		_rider.position = BIKE_HIPS - Vector3(0.0, _rider.mdl.hip_h, 0.0)
	if _rider == null:
		return
	_seat.visible = on
	if on:
		_seat.transform = _body.transform
		_rider.action = "ride_stop" if absf(speed) < 1.2 else "ride"
		_rider.animate(0.0, delta)


func _land(hit: float) -> void:
	_bounce_v -= minf(hit, 12.0) * 0.16
	if game == null or game.is_far(global_position) or hit < 4.0:
		return
	game.audio.play_crash_at(global_position, hit * 0.7)
	for z in ([-0.7, 0.7] if is_bike else [-1.3, 1.3]):
		game.fx.burst("dust", global_transform * Vector3(0.0, 0.1, z))
	if mode == Mode.PLAYER:
		game.camera.shake(clampf(hit / 30.0, 0.08, 0.35))


## Tyre marks on the road, one line for every wheel that slides.
func _marks(near: bool) -> void:
	var n := get_floor_normal() if is_on_floor() else Vector3.UP
	var all := braking and not absf(lateral) > 4.0
	for w in 4:
		var rear := w >= 2
		if is_bike and w % 2 == 1:
			continue
		if not near or slip < 0.22 or not is_on_floor() or (not rear and not all and slip < 0.6):
			_skid_on[w] = false
			continue
		var at := Vector3(-0.8 if w % 2 == 0 else 0.8, 0.0, 1.38 if rear else -1.38)
		if is_bike:
			at = Vector3(0.0, 0.0, 0.725 if rear else -0.725)
		var p: Vector3 = global_position + global_transform.basis * at
		p -= n * (p - global_position).dot(n)
		if not _skid_on[w]:
			_skid_on[w] = true
			_skid_at[w] = p
		elif _skid_at[w].distance_squared_to(p) > 0.16:
			game.fx.skid(_skid_at[w], p, n, (slip - 0.1) * 1.2)
			_skid_at[w] = p


func _honk(delta: float) -> void:
	_horn_t -= delta
	if _horn_t <= 0.0 and game:
		_horn_t = randf_range(2.5, 7.0)
		if global_position.distance_to(game.get_chase_target()) < 14.0:
			game.audio.play_horn(global_position, get_instance_id() % 4)
			if randf() < 0.35:
				shout(global_position)


## The driver shouts out of the window.
func shout(_pos: Vector3) -> void:
	if game and game.voices:
		var who: Array = game.voices.DRIVERS
		game.voices.say_at(self, who[get_instance_id() % who.size()], "horn" if randf() < 0.5 else "near")






func _start_sink() -> void:
	sinking = true
	_show_rider(0.0)
	_sink_time = 0.0
	lights_wanted = false
	set_headlights(false)
	_tyre_smoke(false)
	if siren_player:
		siren_player.stop()
	if game:
		game.on_car_splash(self)


func _sink(delta: float) -> void:
	_sink_time += delta
	velocity = velocity.lerp(Vector3(0, -1.0, 0), 1.0 - exp(-2.0 * delta))
	global_position += velocity * delta
	_body.rotation.x = lerpf(_body.rotation.x, 0.35, delta)
	if _sink_time > 2.5 and mode != Mode.WRECK:
		var was := mode
		mode = Mode.WRECK
		if game:
			game.on_car_sunk(self, was)
	if _sink_time > 8.0:
		set_physics_process(false)
		visible = false




func _steer_to(point: Vector3) -> float:
	var to := point - global_position
	var desired := atan2(-to.x, -to.z)
	var diff := wrapf(desired - rotation.y, -PI, PI)
	return clampf(diff * 2.0, -1.0, 1.0)


func _throttle_for(target_speed: float) -> float:
	if speed < target_speed - 0.5:
		return 1.0
	if speed > target_speed + 1.5:
		return -1.0
	return 0.0



func _obstacle_ahead() -> float:
	var fwd := -global_transform.basis.z
	var from := global_position + Vector3.UP * 0.8 + fwd * 2.3
	var reach := 6.0 + maxf(speed, 0.0) * 1.2
	var to := from + fwd * reach
	var q := PhysicsRayQueryParameters3D.create(from, to, 2 | 4 | 8, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return INF
	return from.distance_to(hit.position)


func _line_clear(to: Vector3) -> bool:
	var from := global_position + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(from, to + Vector3.UP * 1.0, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _flat(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()



func start_traffic_at(spot: Dictionary) -> void:
	mode = Mode.TRAFFIC
	r_e = spot.e
	r_f = spot.fwd
	r_i = spot.i
	lane = spot.get("lane", 0)
	global_position = spot.pos + Vector3.UP * 0.3
	rotation = Vector3(0, spot.yaw, 0)
	speed = 6.0
	velocity = -global_transform.basis.z * 6.0
	_need_route = false
	_choose_next()



func resume_traffic() -> void:
	mode = Mode.TRAFFIC
	lane = 0
	_acquire_route()


func start_police() -> void:
	mode = Mode.POLICE
	_need_route = true


func start_flee(from: Node3D, top_speed := 22.0) -> void:
	mode = Mode.FLEE
	flee_from = from
	max_speed = top_speed + 4.0
	flee_speed = top_speed
	_acquire_route()


func _acquire_route() -> void:
	var city = game.city
	var near: Dictionary = city.nearest_road(global_position, mode == Mode.TRAFFIC, -global_transform.basis.z)
	if near.e < 0:
		return
	r_e = near.e
	r_f = near.fwd
	r_i = near.i
	_need_route = false
	_sign_ok = -1
	_choose_next()


func _choose_next() -> void:
	var city = game.city
	var node: int = city.end_node(r_e, r_f)
	var nx: Array = []
	match mode:
		Mode.POLICE:
			nx = city.flow_next(node, r_e)
		Mode.FLEE:
			nx = _flee_pick(node)
		_:
			nx = city.pick_next(node, r_e, r_f)
	if nx.is_empty():
		nx = [r_e, not r_f]
	r_ne = nx[0]
	r_nf = nx[1]


func _flee_pick(node: int) -> Array:
	var city = game.city
	var threat: Vector3 = game.get_chase_target()
	var best := []
	var best_d := -INF
	for o in city.next_options(node, r_e, true):
		var far: Vector3 = city.nodes[city.end_node(o[0], o[1])]
		var dd: float = far.distance_to(threat) + randf() * 25.0
		if (far - global_position).normalized().dot((threat - global_position).normalized()) > 0.7 \
				and global_position.distance_to(threat) < 60.0:
			dd -= 100.0
		if dd > best_d:
			best_d = dd
			best = o
	return best


func _lane_off() -> float:
	var offs: Array = game.city.lane_offsets(r_e)
	if mode != Mode.TRAFFIC:
		return offs[0]
	return offs[mini(lane, offs.size() - 1)]



func _follow(look: float) -> Vector3:
	var city = game.city
	var endi: int = city.end_index(r_e, r_f)
	var off := _lane_off()
	while r_i < endi and _flat(city.lane_pt(r_e, r_f, r_i, off)) < look:
		r_i += 1
	return city.lane_pt(r_e, r_f, r_i, off)


func _switch_edge() -> void:
	var city = game.city
	var din: Vector3 = city.edge_dir(r_e, r_f, city.end_index(r_e, r_f))
	r_e = r_ne
	r_f = r_nf
	r_i = city.start_index(r_e, r_f)
	var dout: Vector3 = city.edge_dir(r_e, r_f, r_i)
	_turn_slow = 1.6 if din.dot(dout) < 0.85 else 0.0
	_sign_ok = -1
	_sign_wait = 0.0
	if mode == Mode.TRAFFIC:
		var offs: Array = city.lane_offsets(r_e)
		if lane >= offs.size():
			lane = 0
	_choose_next()



func _curve_speed(base: float) -> float:
	var city = game.city
	var endi: int = city.end_index(r_e, r_f)
	var a: Vector3 = city.edge_dir(r_e, r_f, r_i)
	var b: Vector3 = city.edge_dir(r_e, r_f, mini(r_i + 3, endi))
	var ang := acos(clampf(a.dot(b), -1.0, 1.0))
	return lerpf(base, 7.0, clampf(ang / 0.9, 0.0, 1.0))


func _traffic_ai(delta: float) -> Vector2:
	var city = game.city
	if r_e < 0:
		_acquire_route()
		if r_e < 0:
			return Vector2.ZERO
	var look := 6.0 + absf(speed) * 0.35
	var target := _follow(look)
	var endi: int = city.end_index(r_e, r_f)
	var node: int = city.end_node(r_e, r_f)
	var d_node := _flat(city.nodes[node])
	var rr: float = city.node_r[node]
	var target_speed := _curve_speed(city.edges[r_e].speed)
	_turn_slow = maxf(0.0, _turn_slow - delta)
	if _turn_slow > 0.0:
		target_speed = minf(target_speed, 7.0)

	var dnext: Vector3 = city.edge_dir(r_ne, r_nf, city.start_index(r_ne, r_nf))
	if d_node < rr + 18.0 and city.edge_dir(r_e, r_f, endi).dot(dnext) < 0.85:
		target_speed = minf(target_speed, 7.0)

	var allowed := true
	var stop_line := rr + 1.5
	var ctl: int = city.control_at(node, r_e)
	if d_node > stop_line - 1.0:
		if ctl == 1:
			var st: String = city.light_for(node, r_e)
			if st == "red" or (st == "yellow" and d_node > stop_line + 7.0):
				allowed = false
		elif ctl == 2 and _sign_ok != node:
			allowed = false
			if d_node - stop_line < 4.0 and absf(speed) < 1.2:
				_sign_wait += delta
				if _sign_wait > 0.8:
					_sign_ok = node
					allowed = true
			else:
				_sign_wait = 0.0
	if not allowed and d_node < stop_line + 40.0:
		var sd := d_node - stop_line
		target_speed = minf(target_speed, maxf(0.0, sd * 0.7))
		if sd < 0.8:
			return Vector2(-1.0 if speed > 0.3 else 0.0, _steer_to(target))
	if allowed and r_i >= endi and (d_node < rr + 2.0 or _flat(target) < look * 0.7):
		_switch_edge()
		target = _follow(look)

	ignore_block_time = maxf(0.0, ignore_block_time - delta)
	var gap := _obstacle_ahead() if ignore_block_time <= 0.0 else INF
	if gap < INF:

		target_speed = minf(target_speed, maxf(0.0, (gap - 2.5) * 0.9))
		if gap < 2.5:
			blocked_time += delta
			if blocked_time > 14.0:
				blocked_time = 0.0
				ignore_block_time = 1.5
			return Vector2(-1.0 if speed > 0.3 else 0.0, _steer_to(target))
	else:
		blocked_time = 0.0
	return Vector2(_throttle_for(target_speed), _steer_to(target))



func _route_drive(base_speed: float) -> Vector2:
	var city = game.city
	if _need_route or r_e < 0:
		_acquire_route()
		if r_e < 0:
			return Vector2.ZERO
	var look := 7.0 + absf(speed) * 0.4
	var target := _follow(look)
	var endi: int = city.end_index(r_e, r_f)
	var node: int = city.end_node(r_e, r_f)
	var d_node := _flat(city.nodes[node])
	var rr: float = city.node_r[node]
	if mode == Mode.POLICE and r_i >= endi - 2:
		_choose_next()
	if r_i >= endi and (d_node < rr + 2.0 or _flat(target) < look * 0.7):
		_switch_edge()
		target = _follow(look)
	var target_speed := _curve_speed(base_speed)
	var dnext: Vector3 = city.edge_dir(r_ne, r_nf, city.start_index(r_ne, r_nf))
	var turn: float = city.edge_dir(r_e, r_f, endi).dot(dnext)
	if d_node < rr + 25.0 and turn < 0.85:
		target_speed = minf(target_speed, lerpf(8.0, 16.0, clampf(turn, 0.0, 1.0)))
	_turn_slow = maxf(0.0, _turn_slow - get_physics_process_delta_time())
	if _turn_slow > 0.0:
		target_speed = minf(target_speed, 10.0)
	var to_t := target - global_position
	var diff := absf(wrapf(atan2(-to_t.x, -to_t.z) - rotation.y, -PI, PI))
	target_speed = minf(target_speed, lerpf(base_speed, 8.0, clampf(diff / 1.0, 0.0, 1.0)))
	return Vector2(_throttle_for(target_speed), _steer_to(target))


func _flee_ai() -> Vector2:
	return _route_drive(flee_speed)


func _police_ai() -> Vector2:
	if officer_out:
		return Vector2(_throttle_for(0.0), 0.0)
	var tp: Vector3 = chase.global_position if is_instance_valid(chase) else game.get_chase_target()
	var dist := global_position.distance_to(tp)
	var direct := dist < 30.0 or (dist < 120.0 and _line_clear(tp))
	if not direct:
		return _route_drive(32.0)
	_need_route = true
	var to_t := tp - global_position
	var diff := absf(wrapf(atan2(-to_t.x, -to_t.z) - rotation.y, -PI, PI))
	var target_speed := lerpf(32.0, 9.0, clampf(diff / 1.0, 0.0, 1.0))
	if dist < 20.0 and not ram:
		target_speed = clampf(dist - 5.0, 0.0, 20.0)
	return Vector2(_throttle_for(target_speed), _steer_to(tp))



func _far_drive(dt: float) -> void:
	var c := _traffic_ai(dt)
	if r_e < 0:
		return
	var top: float = game.city.edges[r_e].speed
	if c.x > 0.0:
		speed = minf(speed + ENGINE_FORCE * 0.6 * dt, maxf(top, 6.0))
	elif c.x < 0.0:
		speed = maxf(0.0, speed - BRAKE * dt)
	var target := _follow(6.0 + absf(speed) * 0.35)
	var to := target - global_position
	to.y = 0.0
	var dist := to.length()
	if dist > 0.2:
		var dir := to / dist
		rotation = Vector3(0.0, atan2(-dir.x, -dir.z), 0.0)
		var step := minf(speed * dt, dist)
		global_position += dir * step
	global_position.y = target.y
	velocity = -global_transform.basis.z * speed
	lateral = 0.0
	stuck_time = 0.0
	reverse_time = 0.0



func _set_ranges(n: Node) -> void:
	for ch in n.get_children():
		if ch is GeometryInstance3D:
			var k: float = game.range_scale if game else 1.0
			var base := 60.0 if ch is Label3D else 240.0
			ch.set_meta("vr", base)
			ch.visibility_range_end = base * k
			ch.visibility_range_end_margin = 20.0
			ch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			if ch is Label3D:
				pass
			elif ch is MeshInstance3D and ch.get_aabb().get_longest_axis_size() < 0.8:
				ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_set_ranges(ch)
