extends Node




const Humanoid := preload("res://scripts/humanoid.gd")
const CarScript := preload("res://scripts/car.gd")

const JOBS := [
	{ "title": "First Wheels", "reward": 250,
		"intro": "Rosa: \"My tow truck died. Grab me any car off the street and bring it to the garage.\"" },
	{ "title": "Hot Package", "reward": 500,
		"intro": "Rosa: \"A crate is waiting at the docks. The harbour cops watch it, so expect company.\"" },
	{ "title": "Harbour Run", "reward": 400,
		"intro": "Rosa: \"Let's see if you can drive. Hit every checkpoint before the clock runs out.\"" },
	{ "title": "Fragile Cargo", "reward": 600,
		"intro": "Rosa: \"A client's van is at my garage, full of glass. Docks, 90 seconds, and don't you dare scratch it.\"" },
	{ "title": "Bank Job", "reward": 1200,
		"intro": "Rosa: \"My cousin's crew needs a getaway driver at Verano Savings. Wait outside, then lose the heat.\"" },
	{ "title": "The Snitch", "reward": 1500,
		"intro": "Rosa: \"Someone's been talking to the cops. He's driving a green SUV. Wreck it before he gets away.\"" },
	{ "title": "Getaway", "reward": 800,
		"intro": "Rosa: \"Two friends are 'shopping' at Oro Fino Jewellers in Old Town. Pick them up and get them to the hilltop.\"" },
	{ "title": "Fresh Catch", "reward": 900,
		"intro": "Rosa: \"Chef Lupe needs today's catch from Pier 9 at the Old Town market, over the river. It won't stay fresh long.\"" },
	{ "title": "Drive-By", "reward": 1500,
		"intro": "Rosa: \"The Serpientes have been tagging my garage. Their purple car is cruising the city. Take this SMG and end it.\"" },
	{ "title": "The Big Score", "reward": 5000,
		"intro": "Rosa: \"This is it. Crew at the docks, Verano Savings, then the boat at Pier 9. Don't let me down.\"" },
]
const RACE := 2
const RACE_TIME := 120.0
const CARGO_TIME := 90.0
const BANK_WAIT := 6.0
const SNITCH_TIME := 180.0
const GETAWAY_WAIT := 4.0
const CATCH_TIME := 60.0
const DRIVEBY_TIME := 200.0
const HEIST_WAIT := 10.0
const GETAWAY := 6
const CATCH := 7
const DRIVEBY := 8
const HEIST := 9

var game: Node
var index := 0
var all_done := false
var active := false
var step := 0
var timer := -1.0
var wait := 0.0
var checkpoint := 0
var objective_pos := Vector3.ZERO
var has_objective := false
var job_car: CharacterBody3D
var giver: Node3D
var rosa: Node3D                        # Rosa waits next to her job marker
var marker: Node3D
var _need_leave := false
var jewel_pos: Vector3
var pier_pos: Vector3
var market_pos: Vector3
var warehouse_pos: Vector3
var hideout_pos: Vector3
var _sign_nodes := []
var _rosa_t := 0.0                     # Rosa calls to you when you walk past


func _ready() -> void:
	giver = _make_marker(Color(1.0, 0.8, 0.1), "R  Rosa's jobs", 1.2)
	giver.position = game.city.giver_pos
	add_child(giver)
	rosa = Humanoid.new()
	add_child(rosa)
	var rr := RandomNumberGenerator.new()
	rr.seed = 3
	rosa.build(rr, Color(-1, 0, 0), Color(-1, 0, 0), false, "rosa")
	rosa.position = giver.position + Vector3(0, 0, -1.9)
	rosa.rotation.y = PI
	marker = _make_marker(Color(1.0, 0.85, 0.2), "", 2.0)
	add_child(marker)
	marker.visible = false
	var c = game.city
	jewel_pos = c.road_point(178.0, -40.0)
	pier_pos = c.road_point(-60.0, 143.0)
	market_pos = c.road_point(178.0, -128.0)
	warehouse_pos = c.road_point(150.0, 138.0)
	hideout_pos = c.road_point(c.lookout_pos.x, c.lookout_pos.z)


func objective_text() -> String:
	if not active:
		if game.wanted > 0:
			return "Lose the cops, then visit Rosa (yellow R marker in Plaza Verano)."
		var t: String = JOBS[index].title
		return ("Replay the race" if all_done else "Next job: " + t) + ". Walk into the yellow R marker in Plaza Verano."
	match index:
		0:
			return ["Get in any car.", "Bring the car to Rosa's Garage (yellow marker)."][step]
		1:
			return ["Pick up the crate at the docks.", "Lose the cops!", "Bring the crate to Rosa's Garage."][step]
		2:
			if step == 0:
				return "Get in a car to start the race."
			return "Checkpoint %d of %d" % [checkpoint + 1, game.city.race_points.size()]
		3:
			if step == 0:
				return "Get in the client's van outside Rosa's Garage."
			return "Deliver the van to the docks. Van condition: %d%%" % int(job_car.health if is_instance_valid(job_car) else 0)
		4:
			return ["Get a car.", "Drive to Verano Savings Bank.", "Wait for the crew... %d" % ceili(BANK_WAIT - wait),
				"Alarm! Lose the cops!", "Drop the crew at Rosa's Garage."][step]
		5:
			return "Wreck the snitch's green SUV before time runs out!"
		GETAWAY:
			return ["Get a car.", "Pick up the crew at Oro Fino Jewellers in Old Town.",
				"Wait for the crew... %d" % ceili(GETAWAY_WAIT - wait), "Alarm! Lose the cops!",
				"Take the crew up to the hideout by the hilltop lookout."][step]
		CATCH:
			return ["Get a car.", "Pick up the fish cooler at Pier 9 (beach).",
				"Get the fish to the Old Town market, across the river!"][step]
		DRIVEBY:
			if step == 0:
				return "Find the Serpientes' purple car (marker) and destroy it. Shoot from your car!"
			return "They spotted you! Destroy the purple car before it gets away!"
		HEIST:
			return ["Get a fast car.", "Pick up the crew at the docks warehouse.", "Drive to Verano Savings Bank.",
				"The crew is inside... %d" % ceili(HEIST_WAIT - wait), "Four stars! Lose the cops, over the river if you can!",
				"Meet the boat at Pier 9."][step]
	return ""


func _process(delta: float) -> void:
	var p: Vector3 = game.get_chase_target()
	var car: CharacterBody3D = game.current_car
	var in_car := car != null
	giver.visible = not active
	var to_me := p - rosa.global_position
	to_me.y = 0.0
	rosa.visible = to_me.length() < 120.0
	if to_me.length() < 60.0:
		if to_me.length() < 14.0 and to_me.length() > 0.5:
			rosa.rotation.y = lerp_angle(rosa.rotation.y, atan2(-to_me.x, -to_me.z), 3.0 * delta)
		rosa.look_on = to_me.length() < 14.0
		rosa.look_at_pos = p + Vector3.UP * (1.6 if not in_car else 1.0)
		rosa.gesture = "talk" if rosa.is_talking() else ""
		rosa.mood = "smile" if to_me.length() < 14.0 and not active else ""
		rosa.animate(0.0, delta)
		_rosa_t -= delta
		if not active and _rosa_t <= 0.0 and to_me.length() < 13.0 and to_me.length() > 3.5 and not in_car and not _need_leave:
			_rosa_t = 40.0
			game.voices.rosa("cops" if game.wanted > 0 else "hello", rosa)
	has_objective = false

	if not active:
		has_objective = true
		objective_pos = giver.position
		var d := _flat(p, giver.position)
		if d > 4.0:
			_need_leave = false
		if d < 2.5 and not in_car and game.wanted == 0 and not _need_leave:
			_start()
		return

	match index:
		0:
			if step == 0 and in_car:
				step = 1
			if step == 1:
				_point_at(game.city.garage_pos, 4.0)
				if not in_car:
					step = 0
					marker.visible = false
				elif _flat(p, game.city.garage_pos) < 4.0:
					_pass()
		1:
			if step == 0:
				_point_at(game.city.docks_pos, 2.0)
				if _flat(p, game.city.docks_pos) < 2.5:
					step = 1
					marker.visible = false
					game.set_wanted_at_least(2, "The harbour police spotted you!")
			elif step == 1:
				if game.wanted == 0:
					step = 2
			elif step == 2:
				_point_at(game.city.garage_pos, 4.0)
				if _flat(p, game.city.garage_pos) < 4.0:
					_pass()
		RACE:
			if step == 0:
				marker.visible = false
				if in_car:
					step = 1
					checkpoint = 0
					timer = RACE_TIME
			else:
				timer -= delta
				var cp: Vector3 = game.city.race_points[checkpoint]
				_point_at(cp, 6.0)
				if _flat(p, cp) < 7.0:
					checkpoint += 1
					game.hud.toast("Checkpoint!")
					if checkpoint >= game.city.race_points.size():
						_pass()
				elif timer <= 0.0:
					fail("Out of time.")
		3:
			if not is_instance_valid(job_car) or job_car.mode == CarScript.Mode.WRECK:
				fail("The van was destroyed.")
				return
			if step == 0:
				_point_at(job_car.global_position, 2.5)
				if car == job_car:
					step = 1
					timer = CARGO_TIME
			else:
				timer -= delta
				_point_at(game.city.docks_pos, 4.0)
				if job_car.health < 50.0:
					fail("The glass is smashed. Too many hits.")
				elif timer <= 0.0:
					fail("Too slow.")
				elif car == job_car and _flat(p, game.city.docks_pos) < 5.0:
					_pass()
		4:
			if step == 0:
				marker.visible = false
				if in_car:
					step = 1
			elif step == 1:
				_point_at(game.city.bank_pos, 4.0)
				if in_car and _flat(p, game.city.bank_pos) < 4.0:
					step = 2
					wait = 0.0
			elif step == 2:
				_point_at(game.city.bank_pos, 4.0)
				if in_car and _flat(p, game.city.bank_pos) < 5.0:
					wait += delta
				else:
					wait = 0.0
				if wait >= BANK_WAIT:
					step = 3
					marker.visible = false
					game.set_wanted_at_least(3, "The crew is in. Alarm! Go, go, go!")
			elif step == 3:
				if game.wanted == 0:
					step = 4
			elif step == 4:
				_point_at(game.city.garage_pos, 4.0)
				if in_car and _flat(p, game.city.garage_pos) < 4.0:
					_pass()
		5:
			timer -= delta
			if is_instance_valid(job_car):
				_point_at(job_car.global_position, 2.5)
			if timer <= 0.0:
				fail("The snitch got away.")
		GETAWAY:
			if step == 0:
				marker.visible = false
				if in_car:
					step = 1
			elif step == 1:
				_point_at(jewel_pos, 4.0)
				if in_car and _flat(p, jewel_pos) < 4.5:
					step = 2
					wait = 0.0
			elif step == 2:
				_point_at(jewel_pos, 4.0)
				wait = wait + delta if in_car and _flat(p, jewel_pos) < 6.0 else 0.0
				if wait >= GETAWAY_WAIT:
					step = 3
					marker.visible = false
					game.set_wanted_at_least(3, "The jewellery alarm went off! Go!")
			elif step == 3:
				if game.wanted == 0:
					step = 4
			elif step == 4:
				_point_at(hideout_pos, 5.0)
				if in_car and _flat(p, hideout_pos) < 6.0:
					_pass()
		CATCH:
			if step == 0:
				marker.visible = false
				if in_car:
					step = 1
			elif step == 1:
				_point_at(pier_pos, 4.0)
				if in_car and _flat(p, pier_pos) < 4.5:
					step = 2
					timer = CATCH_TIME
					game.hud.toast("Fish loaded. Go, go, go!")
			elif step == 2:
				timer -= delta
				_point_at(market_pos, 5.0)
				if in_car and _flat(p, market_pos) < 6.0:
					_pass()
				elif timer <= 0.0:
					fail("The fish spoiled.")
		DRIVEBY:
			timer -= delta
			if not is_instance_valid(job_car):
				fail("The purple car is gone.")
				return
			_point_at(job_car.global_position, 2.5)
			if step == 0 and (_flat(p, job_car.global_position) < 35.0 or job_car.health < 150.0):
				step = 1
				job_car.start_flee(game.player, 24.0)
				game.hud.toast("They spotted you!")
			if timer <= 0.0:
				fail("The Serpientes got away.")
		HEIST:
			if step == 0:
				marker.visible = false
				if in_car:
					step = 1
			elif step == 1:
				_point_at(warehouse_pos, 4.0)
				if in_car and _flat(p, warehouse_pos) < 4.5:
					step = 2
					game.hud.toast("The crew is in. Next stop: the bank.")
			elif step == 2:
				_point_at(game.city.bank_pos, 4.0)
				if in_car and _flat(p, game.city.bank_pos) < 4.5:
					step = 3
					wait = 0.0
			elif step == 3:
				_point_at(game.city.bank_pos, 4.0)
				wait = wait + delta if in_car and _flat(p, game.city.bank_pos) < 6.0 else 0.0
				if wait >= HEIST_WAIT:
					step = 4
					marker.visible = false
					game.set_wanted_at_least(4, "They're out with the money! Every cop in Port Verano is coming!")
			elif step == 4:
				if game.wanted == 0:
					step = 5
			elif step == 5:
				_point_at(pier_pos, 5.0)
				if in_car and _flat(p, pier_pos) < 6.0:
					_pass()


func _start() -> void:
	active = true
	step = 0
	timer = -1.0
	wait = 0.0
	game.hud.big(JOBS[index].title.to_upper(), JOBS[index].intro, Color(1, 0.85, 0.3))
	game.hud.hold_big(game.voices.rosa("job%d" % index, rosa) + 0.6)
	if index == 3:
		job_car = _spawn_job_car(game.city.van_spot[0], game.city.van_spot[1], Color(0.85, 0.85, 0.8), 5)
		job_car.mode = CarScript.Mode.PARKED
	elif index == 5:
		var spot: Dictionary = game.city.random_traffic_spot(game.get_chase_target(), 80.0, 140.0, ["avenue", "road"])
		if spot.is_empty():
			spot = game.city.random_traffic_spot(game.get_chase_target(), 60.0, 220.0)
		job_car = _spawn_job_car(spot.pos + Vector3.UP * 0.3, spot.yaw, Color(0.15, 0.55, 0.2), 2)
		job_car.health = 80.0
		job_car.start_flee(game.player, 21.0)
		timer = SNITCH_TIME
	elif index == DRIVEBY:
		if not game.owned[2]:
			game.give_weapon(2, 150)
			game.hud.toast("Rosa gave you an SMG with 150 rounds.")
		elif game.ammo[2] < 90:
			game.ammo[2] += 90
		var spot: Dictionary = game.city.random_traffic_spot(game.get_chase_target(), 100.0, 145.0, ["avenue", "road"])
		if spot.is_empty():
			spot = game.city.random_traffic_spot(game.get_chase_target(), 60.0, 145.0)
		job_car = _spawn_job_car(spot.pos + Vector3.UP * 0.3, spot.yaw, Color(0.45, 0.12, 0.6), 0)
		job_car.health = 150.0
		job_car.start_traffic_at(spot)
		timer = DRIVEBY_TIME


func _spawn_job_car(pos: Vector3, yaw: float, col: Color, kind: int) -> CharacterBody3D:
	var c := CarScript.new()
	c.game = game
	c.color = col
	c.kind = kind
	game.vehicles.append(c)
	game.add_child(c)
	c.global_position = pos
	c.rotation.y = yaw
	return c



func on_car_exploded(car: Node) -> void:
	if active and (index == 5 or index == DRIVEBY) and car == job_car:
		_pass()


func _pass() -> void:
	var job: Dictionary = JOBS[index]
	game.money += job.reward
	game.hud.big("JOB DONE", "+$%d" % job.reward, Color(0.4, 1.0, 0.4))
	game.hud.notify("Rosa", "Nice work. $%d sent to you." % job.reward, Color(1, 0.85, 0.3))
	game.voices.rosa("pass")
	active = false
	_need_leave = true
	timer = -1.0
	marker.visible = false
	job_car = null
	if index == JOBS.size() - 1 or all_done:
		all_done = true
		index = RACE
	else:
		index += 1


func fail(reason: String) -> void:
	if not active:
		return
	game.hud.big("JOB FAILED", reason, Color(1, 0.3, 0.3))
	game.voices.rosa("fail")
	active = false
	_need_leave = true
	timer = -1.0
	marker.visible = false
	if (index == 5 or index == DRIVEBY) and is_instance_valid(job_car) and job_car.mode == CarScript.Mode.FLEE:
		job_car.resume_traffic()
	job_car = null


func _point_at(pos: Vector3, radius: float) -> void:
	marker.visible = true
	marker.position = Vector3(pos.x, game.city.ground_y(pos.x, pos.z), pos.z)
	marker.scale = Vector3(radius / 2.0, 1, radius / 2.0)
	objective_pos = pos
	has_objective = true


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _make_marker(c: Color, text: String, radius: float) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 3.0
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	mi.position.y = 1.5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	n.add_child(mi)
	if text != "":
		var l := Label3D.new()
		l.text = text
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 64
		l.pixel_size = 0.01
		l.outline_size = 12
		l.modulate = c
		l.position.y = 3.6
		n.add_child(l)
	return n
