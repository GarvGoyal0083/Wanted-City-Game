extends CharacterBody3D



enum State { WALK, FLEE, DOWN, FIGHT, SIT, HANDS, WATCH, CHAT, COWER, WAITX, BUS, BUY, LEAN, WINDOW, CAFE, VENDOR, GOTO }

const Humanoid := preload("res://scripts/humanoid.gd")
const RUN_SPEED := 4.5

var game: Node
var state := State.WALK
var p_e := 0
var p_f := true
var p_i := 0
var side := 1.0
var timer := 0.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var model: Node3D
var _shape: CollisionShape3D
var _walk_speed := 1.4
var _dodge_dir := Vector3.ZERO
var _dodge_time := 0.0
var tough := false
var hp := 1
var _swing := 0.0
var _lod_tick := 0
var jogger := false
var _shadow_tick := randi() % 20
var bench := -1
var _phone_t := 0.0
var _stand_t := 0.0
var who := ""                           # a fixed person, "" = anybody
var _partner: Node3D                    # the one this person talks with
var _talk_set := ""
var _first := false
var _line_i := 0
var _line_t := 1.0
var _focus := Vector3.ZERO              # what this person looks at
var _think := randf() * 0.3
var _bump_t := 0.0
var _hello_t := randf_range(0.0, 20.0)
var _flash_t := 2.0
# Daily life: where this person is going and what they do there.
var _goal := Vector3.ZERO
var _goal_yaw := 0.0
var _then := State.WALK
var _seat := -1                         # cafe chair
var _x_node := -1                       # waiting at this crossing
var _x_edge := -1
var _x_green := true                    # wait for green (true) or red (false) of _x_edge
var _idea_t := randf_range(2.0, 6.0)    # time until this person thinks about doing something
var _stall := {}
var vendor := false


func _ready() -> void:
	add_to_group("pedestrian")
	_set_ranges.call_deferred(self)
	collision_layer = 8
	collision_mask = 1 | 2 | 16 | 32
	floor_max_angle = deg_to_rad(60)
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	_shape.shape = cap
	_shape.position.y = 0.875
	add_child(_shape)
	model = Humanoid.new()
	add_child(model)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	jogger = who == "" and rng.randf() < 0.12
	model.build(rng, Color(-1, 0, 0), Color(-1, 0, 0), false, who if who != "" else ("jogger" if jogger else ""))
	_walk_speed = randf_range(2.8, 3.4) if jogger else randf_range(1.1, 1.6)
	tough = not jogger and randf() < 0.25
	hp = 2 if tough else 1
	if who == "" and not jogger and randf() < 0.12:
		_start_call()
	if not jogger:
		_pick_things(rng)


## Some people carry shopping, a briefcase, a handbag or a coffee.
func _pick_things(rng: RandomNumberGenerator) -> void:
	var base := String(model.mdl.info.get("base", model.mdl.id))
	var r := rng.randf()
	if base in ["businessman", "businesswoman", "office_worker"] and r < 0.45:
		model.carry(1, "briefcase")
	elif model.female and r < 0.30:
		model.carry(0, "handbag")
	elif r < 0.45:
		model.carry(rng.randi() % 2, "bag" if rng.randf() < 0.5 else "bag_white")
	if model.props[1] == "" and rng.randf() < 0.10 and model.action != "phone":
		model.carry(1, "cup")


func _start_call() -> void:
	_phone_t = randf_range(8.0, 22.0)
	_stand_t = _phone_t if randf() < 0.5 else 0.0
	model.action = "phone"



func sit_at(idx: int, spot: Dictionary) -> void:
	bench = idx
	state = State.SIT
	timer = randf_range(25.0, 90.0)
	var b := Basis(Vector3.UP, spot.yaw)
	global_position = spot.pos + b.z * 0.1
	model.rotation.y = spot.yaw + PI
	model.action = "sit"
	velocity = Vector3.ZERO



func stand_up() -> void:
	if bench >= 0:
		game.city.bench_taken.erase(bench)
	bench = -1
	model.action = ""
	var r: Dictionary = game.city.nearest_road(global_position, false)
	if r.e >= 0:
		p_e = r.e
		p_f = r.fwd
		side = 1.0
		p_i = clampi(r.i, game.city.start_index(p_e, p_f), game.city.end_index(p_e, p_f))
	state = State.WALK


func setup_path(spot: Dictionary) -> void:
	p_e = spot.e
	p_f = spot.fwd
	p_i = spot.i
	side = 1.0
	global_position = spot.pos + Vector3.UP * 0.4


func _target() -> Vector3:
	var city = game.city
	return city.lane_pt(p_e, p_f, p_i, side * city.walk_offset(p_e))


func _advance() -> void:
	var city = game.city
	p_i += 1
	if p_i <= city.end_index(p_e, p_f):
		return


	var node: int = city.end_node(p_e, p_f)
	var opts := []
	for e in city.adj[node]:
		if e != p_e and city.walkable(e):
			opts.append(e)
	if opts.is_empty():
		p_f = not p_f
		side = -side
		p_i = city.start_index(p_e, p_f)
		return
	var from_e := p_e
	var from_f := p_f
	var here := global_position
	p_e = opts[randi() % opts.size()]
	p_f = city.edges[p_e].a == node
	p_i = city.start_index(p_e, p_f)
	if state == State.WALK and not jogger and not game.is_far(here):
		var across := _target() - here
		across.y = 0.0
		if across.length() > 5.5:
			_wait_cross(node, from_e, city.edge_dir(from_e, from_f, city.end_index(from_e, from_f)), across)


## Before crossing a road: wait for the lights, or look left and right.
func _wait_cross(node: int, e: int, d: Vector3, across: Vector3) -> void:
	var city = game.city
	_x_node = node
	_x_edge = e
	var along := absf(across.normalized().dot(d)) > 0.7
	if city.control_at(node, e) == 1:
		# Walking the same way as the cars on our road: go on their green. Crossing our own road: go on its red.
		_x_green = along
		timer = 45.0
	else:
		_x_node = -1
		timer = randf_range(0.5, 1.3)
	_relax()
	state = State.WAITX
	_focus = global_position + across
	_line_t = randf_range(0.6, 1.4)


func _turn_back() -> void:
	var city = game.city
	var n: int = city.pt_count(p_e)
	p_f = not p_f
	side = -side
	p_i = clampi(n - 1 - p_i + 1, city.start_index(p_e, p_f), city.end_index(p_e, p_f))


func _physics_process(delta: float) -> void:
	_shadow_tick -= 1
	if _shadow_tick <= 0:
		_shadow_tick = 20
		model.set_shadow(global_position.distance_squared_to(game.lod_pos) < 38.0 * 38.0)

	if state == State.GOTO:
		_go(delta)
		return
	if state >= State.HANDS:
		_stand_still(delta)
		return
	_notice(delta)
	if state == State.WALK:
		_ideas(delta)
	var step: int = game.lod_step(global_position)
	if state == State.WALK and _dodge_time <= 0.0 and step > 1:
		_lod_tick += 1
		if _lod_tick % step == 0:
			_far_walk(delta * step)
			model.animate(0.0 if _stand_t > 0.0 else _walk_speed, delta * step)
		return
	if state == State.SIT:
		timer -= delta
		if timer <= 0.0:
			stand_up()
		else:
			_lod_tick += 1
			if _lod_tick % step == 0:
				model.animate(0.0, delta * step)
			return
	if _phone_t <= 0.0 and _stand_t > 0.0:
		_stand_t -= delta
	if _phone_t > 0.0:
		_phone_t -= delta
		_stand_t -= delta
		if _phone_t <= 0.0 or state != State.WALK:
			_phone_t = 0.0
			_stand_t = 0.0
			if model.action == "phone":
				model.action = ""
	if not is_on_floor():
		velocity.y -= gravity * delta

	if _dodge_time > 0.0 and state != State.DOWN:
		_dodge_time -= delta
		velocity.x = _dodge_dir.x * 6.5
		velocity.z = _dodge_dir.z * 6.5
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-_dodge_dir.x, -_dodge_dir.z), 15.0 * delta)
		move_and_slide()
		model.animate(7.0, delta)
		return
	match state:
		State.WALK, State.FLEE:
			var run := state == State.FLEE
			if run:
				timer -= delta
				if timer <= 0.0:
					state = State.WALK
					_relax()
			var target := _target()
			var to := target - global_position
			to.y = 0
			if to.length() < 0.8:
				_advance()
				if not run and randf() < 0.03:
					_turn_back()
			var dir := to.normalized()
			var spd := RUN_SPEED if run else _walk_speed
			if not run and _stand_t > 0.0:
				spd = 0.0
			elif not run and not jogger and _phone_t <= 0.0 and randf() < delta * 0.012:
				_start_call()
			velocity.x = dir.x * spd
			velocity.z = dir.z * spd
			if dir.length() > 0.1:
				model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), 8.0 * delta)
		State.FIGHT:
			timer -= delta
			_swing -= delta
			var target: Vector3 = game.get_chase_target()
			var to := target - global_position
			to.y = 0
			model.mood = "angry"
			if timer <= 0.0 or game.current_car != null or to.length() > 25.0:
				state = State.WALK
				_relax()
			else:
				var dir := to.normalized()
				var spd := 5.0 if to.length() > 1.3 else 0.0
				velocity.x = dir.x * spd
				velocity.z = dir.z * spd
				model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), 10.0 * delta)
				if to.length() < 1.5 and _swing <= 0.0:
					_swing = 1.0
					model.punch()
					game.audio.play_punch()
					game.damage_player(8.0, "Punched")
		State.DOWN:
			velocity.x = move_toward(velocity.x, 0, 8.0 * delta)
			velocity.z = move_toward(velocity.z, 0, 8.0 * delta)
			timer -= delta
			if timer <= 0.0:
				game.on_pedestrian_gone(self)
				queue_free()
				return
	move_and_slide()
	if state != State.DOWN:
		model.animate(Vector2(velocity.x, velocity.z).length(), delta)
	if global_position.y < game.city.WATER_Y - 0.8:
		game.on_pedestrian_gone(self)
		queue_free()


func _far_walk(dt: float) -> void:
	var target := _target()
	var to := target - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.8:
		_advance()
		if randf() < 0.03:
			_turn_back()
		return
	var dir := to / dist
	if _stand_t > 0.0:
		_phone_t -= dt
		_stand_t -= dt
		return
	global_position += dir * minf(_walk_speed * dt, dist)
	global_position.y = target.y + 0.15
	model.rotation.y = atan2(-dir.x, -dir.z)
	velocity = dir * _walk_speed



func knock(push: Vector3, by_player: bool) -> void:
	if state == State.DOWN:
		return
	if state == State.SIT:
		stand_up()
	state = State.DOWN
	_relax()
	model.fall()
	if game.audio and randf() < 0.5:
		game.audio.scream(global_position, model.female)
	if by_player and game and game.has_method("on_takedown"):
		game.on_takedown(self)
	timer = 12.0
	collision_layer = 0
	velocity = push * 0.5 + Vector3.UP * 4.0
	var t := create_tween()
	t.tween_property(model, "rotation:x", -PI / 2, 0.35)
	t.parallel().tween_property(model, "position:y", 0.2, 0.35)
	if game.audio:
		game.audio.play_punch()
	if by_player:
		game.report_crime(1, "Attacked a pedestrian")
		game.panic(global_position)



func hurt_by_punch(push: Vector3) -> void:
	if state == State.SIT:
		stand_up()
	hp -= 1
	if hp <= 0:
		knock(push, true)
	else:
		_relax()
		state = State.FIGHT
		timer = 12.0
		game.voices.say(model, "bump", -1, 1.0)
		velocity += push * 0.3
		game.report_crime(1, "Started a fight")



func dodge(dir: Vector3, from: Vector3) -> void:
	if state == State.DOWN or _dodge_time > 0.0:
		return
	_dodge_dir = dir.normalized()
	_dodge_time = 0.8
	if is_on_floor():
		velocity.y = 2.5
	panic(from)
	if randf() < 0.5:
		game.voices.say(model, "near", -1, 2.0)



func _pull_gun() -> void:
	if state == State.SIT:
		stand_up()
	state = State.DOWN
	game.spawn_gunman(global_position)
	game.on_pedestrian_gone(self)
	queue_free()



func panic(from: Vector3) -> void:
	if state == State.DOWN or state == State.FIGHT:
		return
	if state == State.SIT:
		stand_up()
	if state >= State.HANDS:
		_back_to_road()
	if model.props[1] in ["cup", "hotdog", "icecream", "cigarette", "newspaper"]:
		model.carry(1, "")                      # dropped in fright
	if model.props[0] == "newspaper":
		model.carry(0, "")
	_phone_t = 0.0
	_stand_t = 0.0
	if model.action == "phone":
		model.action = ""
	if tough and game.weapon > 0 and from.distance_to(global_position) < 30.0 and randf() < 0.35:
		_pull_gun()
		return
	if tough and game.current_car == null and from.distance_to(global_position) < 12.0 and randf() < 0.5:
		state = State.FIGHT
		timer = 10.0
		return
	var near := from.distance_to(global_position)
	_relax()
	if near < 16.0 and not jogger and randf() < 0.2:
		# Too scared to run: down on the ground with the hands over the head.
		state = State.COWER
		timer = randf_range(4.0, 8.0)
		_focus = from
		model.gesture = "cower"
		model.mood = "fear"
		return
	var was_running := state == State.FLEE
	state = State.FLEE
	timer = randf_range(6.0, 10.0)
	model.mood = "fear"
	if randf() < 0.35:
		model.gesture = "flail"
	if not was_running:
		if randf() < 0.5:
			game.voices.say(model, "run", -1, 1.3)
		elif randf() < 0.6:
			game.audio.scream(global_position, model.female)
	var ahead := _target()
	if (ahead - global_position).dot(from - global_position) > 0.0:
		_turn_back()



# ---------------------------------------------------------------- things people feel and do

func _relax() -> void:
	if _seat >= 0:
		game.city.cafe_taken.erase(_seat)
		_seat = -1
		model.action = ""
	model.mood = ""
	model.gesture = ""
	model.look_on = false
	model.crouching = false
	_partner = null


## Back to a normal walk on the closest pavement.
func _back_to_road() -> void:
	_relax()
	var r: Dictionary = game.city.nearest_road(global_position, false)
	if r.e >= 0:
		p_e = r.e
		p_f = r.fwd
		side = 1.0
		p_i = clampi(r.i, game.city.start_index(p_e, p_f), game.city.end_index(p_e, p_f))


func calm_down() -> void:
	state = State.WALK
	_back_to_road()


func join_road(pos: Vector3) -> void:
	global_position = pos
	_back_to_road()


## Somebody points a gun at this person.
func threaten(from: Vector3) -> void:
	if state == State.DOWN or state == State.FIGHT or _dodge_time > 0.0:
		return
	if state == State.HANDS:
		timer = 1.1
		_focus = from
		return
	if state == State.SIT:
		stand_up()
	if state == State.FLEE and randf() < 0.9:
		return                                  # already running
	if tough and randf() < 0.3:
		panic(from)
		return
	_relax()
	_stop_call()
	state = State.HANDS
	timer = 1.4
	_focus = from
	_line_t = randf_range(0.2, 0.7)
	model.gesture = "handsup"
	model.mood = "fear"


## A crash or an explosion: stop, look, and some people take out the phone.
func watch(pos: Vector3, strength: float) -> void:
	if state != State.WALK and state != State.CHAT or jogger:
		return
	if randf() > (0.85 if strength > 12.0 else 0.5):
		return
	_relax()
	_stop_call()
	state = State.WATCH
	timer = randf_range(7.0, 15.0)
	_focus = pos
	_line_t = randf_range(0.6, 2.5)
	_flash_t = randf_range(1.5, 4.0)
	if randf() < 0.6:
		model.gesture = "film"
	elif strength > 20.0:
		model.mood = "fear"


func talk_to(other: Node3D, set_: String, first: bool) -> void:
	state = State.CHAT
	timer = randf_range(40.0, 110.0)
	_stop_call()
	_partner = other
	_talk_set = set_
	_first = first
	_line_i = 0
	_line_t = randf_range(0.5, 2.0)
	model.gesture = "argue" if set_.begins_with("argue") else "talk"
	model.mood = "angry" if set_.begins_with("argue") else ("smile" if randf() < 0.5 else "")


## The driver of a car that was just stolen.
func robbed(car_pos: Vector3) -> void:
	_focus = car_pos
	if tough:
		state = State.FIGHT
		timer = 6.0
	else:
		state = State.WATCH
		timer = 5.0
		model.mood = "angry"
	game.voices.say(model, "jack")


func _stop_call() -> void:
	_phone_t = 0.0
	_stand_t = 0.0
	if model.action == "phone":
		model.action = ""


## Everything people do while they stay in one place.
func _stand_still(delta: float) -> void:
	var step: int = game.lod_step(global_position)
	var far := step == 4
	_lod_tick += 1
	if _lod_tick % step != 0:
		return
	var dt := delta * step
	timer -= dt
	_line_t -= dt
	velocity.x = move_toward(velocity.x, 0.0, 12.0 * dt)
	velocity.z = move_toward(velocity.z, 0.0, 12.0 * dt)
	if not far:
		velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * dt
		if velocity.length_squared() > 0.0001 or not is_on_floor():     # nothing to do for people who stand
			move_and_slide()
	match state:
		State.HANDS:
			if _line_t <= 0.0:
				_line_t = maxf(1.2, game.voices.say(model, "beg", -1, 0.6) + randf_range(1.2, 3.0))
			if timer <= 0.0:
				var from := _focus
				_back_to_road()
				state = State.WALK
				panic(from)
				return
		State.WATCH:
			if _line_t <= 0.0:
				_line_t = randf_range(4.0, 8.0) + game.voices.say(model, "crash", -1, 1.6)
			_flash_t -= dt
			if _flash_t <= 0.0 and model.gesture == "film":
				_flash_t = randf_range(2.5, 6.0)
				game.audio.play_camera(global_position)
			if timer <= 0.0:
				calm_down()
				return
		State.COWER:
			model.crouching = true
			if timer <= 0.0:
				calm_down()
				return
		State.WAITX:
			var go := timer <= 0.0
			if _x_node >= 0:
				var light: String = game.city.light_for(_x_node, _x_edge)
				go = (light == "green") == _x_green and light != "yellow" or timer <= 0.0
				if go and _line_t > 0.0:
					go = false                      # a short moment before stepping off
			if _line_t <= 0.0 and not go:
				_line_t = randf_range(0.8, 1.6)
			if go:
				state = State.WALK
				model.look_on = false
				return
			# Look left and right along the road.
			var across := (_focus - global_position) * Vector3(1, 0, 1)
			var lr := Vector3(-across.z, 0, across.x).normalized() * (1.0 if fmod(timer, 2.4) > 1.2 else -1.0)
			model.look_on = true
			model.look_at_pos = global_position + across.normalized() * 3.0 + lr * 6.0 + Vector3.UP * 1.0
			model.animate(0.0, dt)
			_face(_focus, dt)
			return
		State.BUS, State.WINDOW, State.LEAN, State.BUY, State.VENDOR:
			if _line_t <= 0.0:
				_line_t = randf_range(2.5, 6.0)
				_look_somewhere()
			if state == State.BUY and timer <= 1.2 and _stall.has("food") and model.props[1] == "":
				model.carry(1, _stall.food)
			if timer <= 0.0 and state != State.VENDOR:
				calm_down()
				return
			if state == State.VENDOR:
				_serve()
			model.animate(0.0, dt)
			_face(_focus, dt)
			return
		State.CAFE:
			if timer <= 0.0:
				calm_down()
				return
			if _line_t <= 0.0:
				_line_t = randf_range(3.0, 8.0)
				_look_somewhere()
			model.animate(0.0, dt)
			return
		State.CHAT:
			if not is_instance_valid(_partner) or _partner.state != State.CHAT or timer <= 0.0:
				calm_down()
				return
			_focus = _partner.global_position
			if _first and _line_t <= 0.0:
				_next_line()
	var to := _focus - global_position
	if Vector2(to.x, to.z).length() > 0.2:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-7.0 * dt))
	model.look_on = state != State.COWER
	model.look_at_pos = _focus + Vector3.UP * (1.6 if state in [State.HANDS, State.CHAT] else 0.9)
	model.animate(0.0, dt)


func _face(at: Vector3, dt: float) -> void:
	var to := at - global_position
	if Vector2(to.x, to.z).length() > 0.2:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-6.0 * dt))


## Waiting people look around: down the road, at the phone, at people walking past.
func _look_somewhere() -> void:
	var r := randf()
	if r < 0.35:
		model.look_on = false
	elif r < 0.7 and game.player and game.player.global_position.distance_to(global_position) < 12.0:
		model.look_on = true
		model.look_at_pos = game.player.global_position + Vector3.UP * 1.6
	else:
		model.look_on = true
		model.look_at_pos = global_position + Vector3(randf_range(-8, 8), randf_range(0.6, 2.0), randf_range(-8, 8))


# ---------------------------------------------------------------- daily life

## Walks to a place, then does something there.
func go_do(to: Vector3, yaw: float, then: int, secs: float) -> void:
	_relax()
	_stop_call()
	_goal = to
	_goal_yaw = yaw
	_then = then
	timer = secs
	state = State.GOTO


func _go(delta: float) -> void:
	var to := _goal - global_position
	to.y = 0.0
	var far: bool = game.is_far(global_position)
	if to.length() < 0.25 or far:
		if far:
			global_position = Vector3(_goal.x, global_position.y, _goal.z)
		_arrive()
		return
	var dir := to.normalized()
	var spd := minf(_walk_speed, to.length() * 2.0 + 0.3)
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), 8.0 * delta)
	move_and_slide()
	model.animate(Vector2(velocity.x, velocity.z).length(), delta)
	if get_real_velocity().length() < 0.1 and spd > 0.5:
		_stuck += delta
		if _stuck > 2.5:
			_stuck = 0.0
			calm_down()
	else:
		_stuck = 0.0


var _stuck := 0.0


func _arrive() -> void:
	state = _then
	velocity = Vector3.ZERO
	_focus = global_position + Vector3(sin(_goal_yaw), 0, cos(_goal_yaw)) * -3.0
	_line_t = randf_range(0.5, 2.0)
	match state:
		State.CAFE:
			global_position = _goal
			model.rotation.y = _goal_yaw + PI
			model.action = "sit"
			var r := randf()
			if r < 0.4:
				model.carry(1, "cup")
			elif r < 0.6 and model.props[1] == "":
				model.carry(1, "newspaper")
		State.LEAN:
			if randf() < 0.55:
				model.carry(1, "cigarette")
				model.gesture = ""
			else:
				model.gesture = "lean"
		State.WINDOW:
			model.gesture = "behind" if randf() < 0.5 else ""
			model.look_on = true
			model.look_at_pos = _goal - Vector3(sin(_goal_yaw), 0, cos(_goal_yaw)) * 1.5 + Vector3.UP * 1.2
		State.BUS:
			if randf() < 0.4:
				model.gesture = "fold"
			elif randf() < 0.5:
				_phone_t = timer
				model.action = "phone"
		State.BUY:
			model.gesture = "talk"
		State.VENDOR:
			model.gesture = ""


## Now and then a walking person stops: at a shop window, a food stall, a cafe, a bus stop, or by a wall.
func _ideas(delta: float) -> void:
	_idea_t -= delta
	if _idea_t > 0.0 or jogger or game.is_far(global_position) or _phone_t > 0.0 or who != "":
		return
	_idea_t = randf_range(4.0, 9.0)
	var city = game.city
	var me := global_position
	var r := randf()
	if r < 0.30:
		for sp in city.shop_spots:
			if (sp.pos as Vector3).distance_squared_to(me) < 30.0:
				var b := Basis(Vector3.UP, sp.yaw)
				go_do(sp.pos + b.x * randf_range(-1.5, 1.5), sp.yaw, State.WINDOW, randf_range(5.0, 12.0))
				return
	elif r < 0.50:
		for sp in city.stall_spots:
			if (sp.pos as Vector3).distance_squared_to(me) < 144.0:
				var b := Basis(Vector3.UP, sp.yaw)
				_stall = sp.duplicate()
				_stall["food"] = _food(sp.text)
				go_do(sp.pos + b.z * 1.35 + b.x * randf_range(-0.6, 0.6), sp.yaw, State.BUY, randf_range(4.0, 7.0))
				return
	elif r < 0.70:
		for i in city.cafe_seats.size():
			var sp: Dictionary = city.cafe_seats[i]
			if not city.cafe_taken.has(i) and (sp.pos as Vector3).distance_squared_to(me) < 100.0:
				city.cafe_taken[i] = true
				go_do(sp.pos, sp.yaw, State.CAFE, randf_range(30.0, 90.0))
				_seat = i
				return
	elif r < 0.80:
		for sp in city.bus_spots:
			if (sp.pos as Vector3).distance_squared_to(me) < 100.0:
				var b := Basis(Vector3.UP, sp.yaw)
				go_do(sp.pos + b.z * 0.5 + (sp.along as Vector3) * randf_range(-1.6, 1.6), sp.yaw + PI, State.BUS, randf_range(20.0, 60.0))
				return
	elif r < 0.88:
		_find_wall()


static func _food(text: String) -> String:
	if text == "COFFEE":
		return "cup"
	if text == "ICE CREAM":
		return "icecream"
	if text == "COCONUTS":
		return "cup"
	return "hotdog"


## A wall next to the pavement to lean on (and maybe smoke).
func _find_wall() -> void:
	var fwd := -model.global_basis.z
	var side_ := Vector3(-fwd.z, 0, fwd.x)
	var space := get_world_3d().direct_space_state
	for sd in [1.0, -1.0]:
		var a := global_position + Vector3.UP * 1.0
		var q := PhysicsRayQueryParameters3D.create(a, a + side_ * sd * 4.0, 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf(hit.normal.y) > 0.3:
			continue
		var n: Vector3 = hit.normal * Vector3(1, 0, 1)
		go_do(hit.position + n.normalized() * 0.33 - Vector3.UP * 1.0, atan2(n.x, n.z) + PI, State.LEAN, randf_range(15.0, 40.0))
		return


## Somebody who starts in a place (made by the game, not walking there).
func start_at(st: int, pos: Vector3, yaw: float, secs: float) -> void:
	global_position = pos + Vector3.UP * 0.1
	_goal = pos
	_goal_yaw = yaw
	_then = st
	timer = secs
	_arrive()
	model.rotation.y = yaw + PI if st == State.CAFE else model.rotation.y
	if st != State.CAFE:
		_focus = pos + Vector3(sin(yaw), 0, cos(yaw)) * -3.0
		model.rotation.y = atan2(-(_focus - pos).x, -(_focus - pos).z)


## A food stall seller: stands behind the stall and talks to customers.
func make_vendor(sp: Dictionary) -> void:
	vendor = true
	var b := Basis(Vector3.UP, sp.yaw)
	start_at(State.VENDOR, sp.pos - b.z * 1.15, sp.yaw + PI, 9999.0)
	_focus = sp.pos + b.z * 3.0


func _serve() -> void:
	var near: Node3D = null
	for p in game.peds:
		if is_instance_valid(p) and p.state == State.BUY and p.global_position.distance_squared_to(global_position) < 9.0:
			near = p
			break
	model.gesture = "talk" if near != null else ""
	if near:
		_focus = near.global_position
		model.look_on = true
		model.look_at_pos = near.global_position + Vector3.UP * 1.55


## The first person of a pair decides who speaks next.
func _next_line() -> void:
	if _line_i >= 4:
		_line_i = 0
		_line_t = randf_range(5.0, 12.0)
		# After a talk they know a new subject, if both can speak about it.
		return
	var me := _line_i % 2 == 0
	var speaker: Node3D = self if me else _partner
	var t: float = game.voices.say(speaker.model, _talk_set, _line_i)
	if t <= 0.0:
		t = game.voices.length_of(speaker.who, _talk_set, _line_i)
	_line_i += 1
	_line_t = t + randf_range(0.15, 0.5)


## Walking people look at the player, say hello, or complain when they get pushed.
func _notice(delta: float) -> void:
	_think -= delta
	_bump_t -= delta
	_hello_t -= delta
	if _think > 0.0 or state != State.WALK:
		return
	_think = 0.2
	var pl: CharacterBody3D = game.player
	var d: float = INF if game.current_car or game.current_air or game._dead else pl.global_position.distance_to(global_position)
	if d > 7.0:
		model.look_on = false
		if _phone_t > 2.0 and not game.is_far(global_position) and not model.is_talking() and randf() < 0.05:
			game.voices.say(model, "phone", -1, 4.0)
		return
	model.look_on = d < 5.0 and (model.look_on or randf() < 0.25)
	model.look_at_pos = pl.global_position + Vector3.UP * 1.6
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	if d < 0.85 and v > 2.5 and _bump_t <= 0.0:
		_bump_t = 4.0
		model.look_on = true
		model.mood = "angry"
		_stand_t = 1.6
		game.voices.say(model, "bump", -1, 1.0)
		var away := (global_position - pl.global_position) * Vector3(1, 0, 1)
		velocity += away.normalized() * 2.5
		get_tree().create_timer(4.0, false).timeout.connect(_forget)
	elif d < 2.6 and v < 4.5 and _hello_t <= 0.0 and game.weapon == 0 and not jogger and _phone_t <= 0.0:
		_hello_t = randf_range(25.0, 60.0)
		model.look_on = true
		if randf() < 0.6:
			model.mood = "smile"
			game.voices.say(model, "hello", -1, 6.0)
			get_tree().create_timer(4.0, false).timeout.connect(_forget)


func _forget() -> void:
	if state == State.WALK:
		model.mood = ""


func _set_ranges(n: Node) -> void:
	for ch in n.get_children():
		if ch is GeometryInstance3D:
			ch.set_meta("vr", 120.0)
			ch.visibility_range_end = 120.0 * (game.range_scale if game else 1.0)
			ch.visibility_range_end_margin = 10.0
			if ch is MeshInstance3D and ch.get_aabb().get_longest_axis_size() < 0.5:
				ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_set_ranges(ch)
