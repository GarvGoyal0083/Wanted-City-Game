extends Node3D



const CityScript := preload("res://scripts/city.gd")
const PlayerScript := preload("res://scripts/player.gd")
const CarScript := preload("res://scripts/car.gd")
const PedScript := preload("res://scripts/pedestrian.gd")
const CameraScript := preload("res://scripts/follow_camera.gd")
const HudScript := preload("res://scripts/hud.gd")
const MissionsScript := preload("res://scripts/missions.gd")
const MaterialsScript := preload("res://scripts/materials.gd")
const DayNightScript := preload("res://scripts/day_night.gd")
const AudioScript := preload("res://scripts/audio.gd")
const EffectsScript := preload("res://scripts/effects.gd")
const VoicesScript := preload("res://scripts/voices.gd")
const Humanoid := preload("res://scripts/humanoid.gd")
const OfficerScript := preload("res://scripts/cop_officer.gd")
const AirfieldScript := preload("res://scripts/airfield.gd")
const SAVE_PATH := "user://port_verano_save.json"

const ENTER_DISTANCE := 4.0

# One entry per DayNightScript.QUALITY_NAMES level.
const TRAFFIC_COUNTS := [20, 26, 26, 30]
const PED_COUNTS := [25, 35, 45, 55]
const LOD_NEAR := 80.0
const LOD_MID := 45.0
const LOD_RECYCLE := 150.0
const MAX_HEADLIGHTS := 6
const COP_SIGHT := 90.0
const MAX_COPS := 5

var city: Node3D
var mats: RefCounted
var fps_limit := true
var sky: Node3D
var audio: Node
var fx: Node3D                          # smoke, sparks, skid marks
var voices: Node                        # everything people say
var player: CharacterBody3D
var camera: Node3D
var hud: CanvasLayer
var missions: Node
var vehicles: Array = []
var cops: Array = []
var peds: Array = []
var officers: Array = []
var gunmen: Array = []
var current_car: CharacterBody3D = null
var aircraft: Array = []
var current_air: CharacterBody3D = null
var airfield: Node3D

var money := 0
var wanted := 0
var evade_time := 0.0
var cop_spawn_time := 0.0
var busted_time := 0.0
var health := 100.0
var armour := 0.0
const ARMOUR_PRICE := 250
var _attack_name := "Fists"
var _attack_time := -10.0
var last_hurt := 0.0

const WEAPONS := [
	{ "name": "Fists" },
	{ "name": "Pistol", "price": 300, "ammo_price": 60, "pack": 36, "rate": 0.25, "car": 12.0, "cop": 50.0,
		"pellets": 1, "spread": 0.0, "auto": false, "range": 150.0, "mag": 12, "reload": 1.2 },
	{ "name": "SMG", "price": 900, "ammo_price": 120, "pack": 120, "rate": 0.085, "car": 6.0, "cop": 25.0,
		"pellets": 1, "spread": 0.03, "auto": true, "range": 110.0, "mag": 30, "reload": 1.6 },
	{ "name": "Shotgun", "price": 1200, "ammo_price": 100, "pack": 20, "rate": 0.85, "car": 8.0, "cop": 30.0,
		"pellets": 8, "spread": 0.045, "auto": false, "range": 45.0, "mag": 6, "reload": 2.4 },
	{ "name": "Rifle", "price": 2200, "ammo_price": 150, "pack": 90, "rate": 0.11, "car": 10.0, "cop": 40.0,
		"pellets": 1, "spread": 0.016, "auto": true, "range": 180.0, "mag": 30, "reload": 2.0 },
]
var owned := [true, false, false, false, false]
var ammo := [0, 0, 0, 0, 0]
var clip := [0, 0, 0, 0, 0]
var _reload_t := 0.0
var _held := -1
var _holes: Array = []
var weapon := 0
var pickups: Array = []
var _pickup_tick := 0.0
var prompt_text := ""
var _shot_cooldown := 0.0
var _crime_cooldown := 0.0
var _threat_t := 0.0
var _vendor_t := 0.0
var vendors := {}                       # food stall number -> its seller
var _dead := false
var last_safe_pos := Vector3.ZERO
var district := -1
var _slow_tick := 0.0
var _flow_tick := 0.0
var _light_tick := 0.0
var range_scale := 1.0
var lod_pos := Vector3.ZERO
var crowd := 1.0
var traffic_target := 20
var ped_target := 25
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("game")
	rng.randomize()
	_setup_input()
	set_fps_limit(bool(_read_save().get("fps_limit", true)))
	# Without this one late picture makes the FPS fall from 60 to 30, and slow frames get even slower.
	if DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ADAPTIVE)
	Engine.max_physics_steps_per_frame = 2
	mats = MaterialsScript.new()
	audio = AudioScript.new()
	audio.game = self
	add_child(audio)
	fx = EffectsScript.new()
	fx.game = self
	add_child(fx)
	Humanoid.on_puff = func(pos: Vector3, dir: Vector3): fx.burst("puff", pos, dir)
	voices = VoicesScript.new()
	voices.game = self
	add_child(voices)

	city = CityScript.new()
	city.mats = mats
	add_child(city)
	city.build()

	sky = DayNightScript.new()
	sky.game = self
	sky.quality = _pick_quality()
	add_child(sky)

	player = PlayerScript.new()
	add_child(player)
	player.global_position = city.spawn_pos

	airfield = AirfieldScript.new()
	add_child(airfield)
	airfield.build(self)
	mats.track_surfaces(city, [airfield])
	_spawn_parked_cars()
	_spawn_pickups()
	for i in traffic_target:
		_spawn_traffic()
	for i in ped_target:
		_spawn_ped(false)
	city.set_prop_shadows(sky.quality >= 2)
	if range_scale != 1.0:
		CityScript.scale_ranges(city, range_scale)

	camera = CameraScript.new()
	add_child(camera)
	camera.global_position = player.global_position + Vector3.UP * 1.6
	camera.set_target(player, 5.0, 1.6)
	camera.cam.doppler_tracking = Camera3D.DOPPLER_TRACKING_PHYSICS_STEP

	missions = MissionsScript.new()
	missions.game = self
	add_child(missions)
	for n in [missions, camera] + pickups.map(func(pk): return pk[0]):
		CityScript.exclude_from_gi(n)


	for shop in [[city.spray_pos, Color(0.3, 1.0, 0.6), "Spray Shack", 3.0], [city.guns_pos, Color(1.0, 0.4, 0.3), "Bullseye Arms", 1.2],
			[city.safehouse_pos, Color(0.6, 0.9, 1.0), "Safehouse (save)", 1.2]]:
		var m: Node3D = missions._make_marker(shop[1], shop[2], shop[3])
		m.position = Vector3(shop[0].x, city.ground_y(shop[0].x, shop[0].z), shop[0].z)
		CityScript.exclude_from_gi(m)
		add_child(m)

	hud = HudScript.new()
	hud.game = self
	add_child(hud)
	if load_game():
		hud.big("PORT VERANO", "Save loaded. Welcome back to the safehouse.", Color(1, 0.85, 0.3))
	else:
		hud.big("PORT VERANO", "Rosa has work for you. Find the yellow R marker in Plaza Verano.", Color(1, 0.85, 0.3))
	last_safe_pos = player.global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED




func _setup_input() -> void:
	_action("move_forward", [KEY_W, KEY_UP])
	_action("move_back", [KEY_S, KEY_DOWN])
	_action("move_left", [KEY_A, KEY_LEFT])
	_action("move_right", [KEY_D, KEY_RIGHT])
	_action("jump", [KEY_SPACE])
	_action("sprint", [KEY_SHIFT])
	_action("crouch", [KEY_C, KEY_CTRL])
	_action("interact", [KEY_E, KEY_F])
	_action("horn", [KEY_H])
	_action("graphics", [KEY_F1])
	_action("skip_time", [KEY_T])
	_action("switch_weapon", [KEY_Q])
	_action("slot1", [KEY_1])
	_action("slot2", [KEY_2])
	_action("slot3", [KEY_3])
	_action("slot4", [KEY_4])
	_action("slot5", [KEY_5])
	_action("help", [KEY_F4])
	_action("radio", [KEY_N])
	_action("reload", [KEY_R])
	_action("camera_view", [KEY_V])
	_action("weapon_wheel", [KEY_TAB])
	_action("weather", [KEY_F2])
	_action("fps", [KEY_F3])
	_action("fps_limit", [KEY_F5])
	if not InputMap.has_action("aim"):
		InputMap.add_action("aim")
		var rb := InputEventMouseButton.new()
		rb.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("aim", rb)
	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack", mb)


func _action(action_name: String, keys: Array) -> void:
	if InputMap.has_action(action_name):
		return
	InputMap.add_action(action_name)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action_name, ev)


func _unhandled_input(event: InputEvent) -> void:
	if hud.wheel_open:
		if event is InputEventMouseMotion:
			hud.wheel_move(event.relative)
		elif event.is_action_released("weapon_wheel"):
			_close_wheel()
		return
	if event.is_action_pressed("weapon_wheel") and not _dead:
		hud.open_wheel()
		camera.locked = true
		Engine.time_scale = 0.3
	elif event.is_action_pressed("reload"):
		reload()
	elif event.is_action_pressed("camera_view"):
		camera.first_person = not camera.first_person
		hud.toast("First person" if camera.first_person else "Third person")
	elif event.is_action_pressed("interact"):
		if not _use_shop():
			toggle_car()
	elif event.is_action_pressed("switch_weapon"):
		_next_weapon()
	elif event.is_action_pressed("slot5"):
		if at_gun_shop():
			buy_armour()
	elif event.is_action_pressed("help"):
		hud.toggle_help()
	elif event.is_action_pressed("slot1") or event.is_action_pressed("slot2") or event.is_action_pressed("slot3") or event.is_action_pressed("slot4"):
		var k := 1 if event.is_action_pressed("slot1") else (2 if event.is_action_pressed("slot2") else (3 if event.is_action_pressed("slot3") else 4))
		if at_gun_shop():
			buy_weapon(k)
		elif owned[k]:
			weapon = k
			hud.toast(WEAPONS[k].name)
		else:
			hud.notify("No %s yet" % WEAPONS[k].name, "Buy one at Bullseye Arms in Old Town (red gun dot on the map).", Color(1, 0.35, 0.3))
			hud.minimap.ping_shop = 15.0
	elif event.is_action_pressed("radio"):
		if current_car:
			hud.toast(audio.next_station())
	elif event.is_action_pressed("graphics"):
		hud.toast("Graphics: " + sky.cycle_quality())
	elif event.is_action_pressed("fps"):
		hud.toggle_fps()
	elif event.is_action_pressed("fps_limit"):
		set_fps_limit(not fps_limit)
		_save_setting("fps_limit", fps_limit)
		hud.toast("FPS limit: " + ("60" if fps_limit else "Off"))
	elif event.is_action_pressed("weather"):
		hud.toast("Weather: " + sky.cycle_weather())
	elif event.is_action_pressed("skip_time"):
		sky.skip_hours(3.0)
		hud.toast("Time: " + sky.time_text())
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("attack") and not _dead and current_air == null:
		if weapon > 0:
			shoot()
		elif current_car == null and current_air == null:
			punch()




func toggle_car() -> void:
	if current_air:
		_leave_aircraft(false)
		return
	if current_car == null:
		var air := _nearest_aircraft()
		if air:
			_board_aircraft(air)
			return
	if current_car:
		var exit_pos := _free_exit_spot(current_car)
		current_car.mode = CarScript.Mode.PARKED
		player.global_position = exit_pos
		player.set_active(true)
		player.leave_car()
		camera.set_target(player, 5.0, 1.6)
		current_car = null
		return
	var car := _nearest_car()
	if car == null:
		return
	if car.mode == CarScript.Mode.FLEE:
		return
	if car.mode == CarScript.Mode.TRAFFIC:
		report_crime(1, "Carjacking")
		_throw_out_driver(car)
		panic(car.global_position)
	elif car.mode == CarScript.Mode.POLICE:
		cops.erase(car)
		report_crime(2, "Stole a police car")
	current_car = car
	car.mode = CarScript.Mode.PLAYER
	player.board(car)
	camera.set_target(car, 7.0, 1.7)


## The driver of a stolen car lands on the street and shouts at you.
func _throw_out_driver(car: CharacterBody3D) -> void:
	var p := PedScript.new()
	p.game = self
	add_child(p)
	var spot: Vector3 = car.global_transform * Vector3(2.3, 0.2, 0.2)
	p.global_position = spot
	p.join_road(spot)
	peds.append(p)
	p.robbed(car.global_position)


func _nearest_aircraft() -> CharacterBody3D:
	var best: CharacterBody3D = null
	var best_d := 6.5
	for a in aircraft:
		if a.wrecked:
			continue
		var d: float = a.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = a
	return best


func _board_aircraft(a: CharacterBody3D) -> void:
	current_air = a
	a.piloted = true
	player.set_active(false)
	player.visible = false
	camera.set_target(a, a.cam_distance, 2.4)
	hud.big("VERANO AIRFIELD", a.controls_text(), Color(0.6, 0.85, 1.0))



func _leave_aircraft(force: bool) -> void:
	var a := current_air
	if not force and (not a.is_on_floor() or a.velocity.length() > 4.0):
		hud.toast("Land and stop before getting out")
		return
	a.piloted = false
	current_air = null
	var p: Vector3 = a.global_transform * Vector3(-3.2, 0, 0)
	p.y = maxf(a.global_position.y, city.world_height(p.x, p.z)) + 0.3
	if force and a.wrecked:
		p = Vector3(a.global_position.x, maxf(city.world_height(a.global_position.x, a.global_position.z), 0.0) + 0.5, a.global_position.z)
		if city.is_water(p.x, p.z) and absf(p.x) < 262.0 and absf(p.z) < 262.0:
			p = last_safe_pos
	player.global_position = p
	player.set_active(true)
	camera.set_target(player, 5.0, 1.6)


func on_aircraft_crash(a: Node, in_water: bool) -> void:
	var pos: Vector3 = a.global_position
	if in_water:
		audio.play_splash(pos)
	else:
		audio.play_explosion(pos)
		_explosion_effect(pos)
	camera.shake(clampf(1.0 - camera.global_position.distance_to(pos) / 80.0, 0.0, 0.9))
	if a == current_air:
		_leave_aircraft(true)
		if in_water:
			_washed_up("You crashed into the sea and swam back to shore.")
		else:
			damage_player(200.0, "Crashed")
	elif player.global_position.distance_to(pos) < 10.0:
		damage_player(90.0, "Explosion")



func _free_exit_spot(car: CharacterBody3D) -> Vector3:
	var space := get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1 | 2
	q.exclude = [car.get_rid()]
	for local in [Vector3(-2.3, 0, 0), Vector3(2.3, 0, 0), Vector3(-2.3, 0, 1.2), Vector3(2.3, 0, 1.2),
			Vector3(0, 0, 3.4), Vector3(0, 0, -3.4)]:
		var p: Vector3 = car.global_transform * local
		p.y = car.global_position.y + 0.3
		q.transform = Transform3D(Basis(), p + Vector3(0, 0.95, 0))
		if space.intersect_shape(q, 1).is_empty():
			return p
	return car.global_position + Vector3(0, 2.0, 0)


func _close_wheel() -> void:
	var k: int = hud.close_wheel()
	camera.locked = false
	Engine.time_scale = 1.0
	if k >= 0 and owned[k]:
		weapon = k
		hud.toast(WEAPONS[k].name)



func reload() -> void:
	if weapon == 0 or _reload_t > 0.0:
		return
	var w: Dictionary = WEAPONS[weapon]
	if clip[weapon] >= mini(int(w.mag), ammo[weapon]):
		return
	_reload_t = w.reload
	audio.play_click()
	camera.viewmodel.reload(w.reload)


func is_reloading() -> bool:
	return _reload_t > 0.0


func punch() -> void:
	_attack_name = "Fists"
	_attack_time = Time.get_ticks_msec() / 1000.0
	player.play_punch()
	if camera.first_person:
		camera.viewmodel.punch()
	audio.play_punch()
	var fwd: Vector3 = player.facing()
	for p in peds + officers + gunmen:
		if not is_instance_valid(p):
			continue
		var to: Vector3 = p.global_position - player.global_position
		to.y = 0
		if to.length() < 1.8 and to.normalized().dot(fwd) > 0.3:
			if p.is_in_group("officer"):
				p.hurt(25.0, fwd * 4.0)
			else:
				p.hurt_by_punch(fwd * 8.0)


func shoot() -> void:
	if _shot_cooldown > 0.0 or weapon == 0 or _reload_t > 0.0 or current_air:
		return
	var w: Dictionary = WEAPONS[weapon]
	if ammo[weapon] <= 0:
		_shot_cooldown = 0.4
		audio.play_click()
		hud.toast("Out of %s ammo" % w.name)
		return
	if clip[weapon] <= 0:
		reload()
		return
	_shot_cooldown = w.rate
	_attack_name = w.name
	_attack_time = Time.get_ticks_msec() / 1000.0
	ammo[weapon] -= 1
	clip[weapon] -= 1
	var shooter: Node3D = current_car if current_car else player
	if current_car == null:
		player.model.shoot()
		if camera.first_person:
			camera.viewmodel.fire()
	camera.shake([0.0, 0.03, 0.02, 0.14, 0.035][weapon])
	camera.kick([0.0, 0.035, 0.014, 0.085, 0.020][weapon] * (0.7 if player.aiming else 1.0), rng.randf_range(-0.010, 0.010))
	audio.play_gunshot(shooter.global_position, weapon)
	var cam: Camera3D = camera.cam
	var center := get_viewport().get_visible_rect().size / 2.0
	var from := cam.project_ray_origin(center)
	var aim := cam.project_ray_normal(center)
	if current_car == null:
		player.model.rotation.y = atan2(-aim.x, -aim.z)
		player.model.aim_pitch = asin(clampf(aim.y, -0.9, 0.9))
	var exclude := [player.get_rid()]
	if current_car:
		exclude.append(current_car.get_rid())

	var start := from + aim * maxf(2.0, (shooter.global_position - from).dot(aim))
	panic(shooter.global_position)
	if _crime_cooldown <= 0.0 and _anyone_near(shooter.global_position, 30.0):
		_crime_cooldown = 6.0
		report_crime(1, "Shots fired")
	var space := get_world_3d().direct_space_state
	var spread: float = w.spread * (0.45 if player.aiming else 1.0)
	var hit_any := false
	var tip: Vector3 = shooter.global_position + Vector3.UP * 1.1 + aim * 1.5
	if current_car == null:
		tip = camera.viewmodel.muzzle_global() if camera.first_person else player.model.muzzle_global()
	for k in int(w.pellets):
		var dir := aim
		if spread > 0.0:
			dir = (aim + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * spread).normalized()
		var q := PhysicsRayQueryParameters3D.create(start, start + dir * w.range, 1 | 2 | 8, exclude)
		var hit := space.intersect_ray(q)
		if k < 4:
			fx.trail(tip, hit.position if not hit.is_empty() else start + dir * w.range)
		if hit.is_empty():
			continue
		var other: Object = hit.collider
		var metal := other.has_method("bullet_hit")
		if other.is_in_group("pedestrian"):
			other.knock(dir * 6.0, true)
			hit_any = true
		elif other.is_in_group("officer"):
			other.hurt(w.cop, dir * 6.0)
			hit_any = true
		elif other.has_method("damage"):
			other.damage(w.car, true)
			if other.has_method("bullet_hit"):
				other.bullet_hit(hit.position)
			hit_any = true
		else:
			_bullet_hole(hit.position, hit.normal)
		if not (other.is_in_group("pedestrian") or other.is_in_group("officer")):
			fx.bullet_hit(hit.position, hit.normal, metal)
			if k == 0:
				audio.play_bullet(hit.position, metal)
	if hit_any:
		hud.hit_marker()
	if clip[weapon] == 0 and ammo[weapon] > 0:
		reload()


func _bullet_hole(p: Vector3, n: Vector3) -> void:
	var mi: MeshInstance3D
	if _holes.size() >= 40:
		mi = _holes.pop_front()
	else:
		mi = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.11, 0.11)
		mi.mesh = qm
		mi.material_override = Weapons.hole_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_holes.append(mi)
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(-n, up).rotated(n, rng.randf() * TAU), p + n * 0.012)


func _next_weapon() -> void:
	for k in range(1, WEAPONS.size() + 1):
		var n := (weapon + k) % WEAPONS.size()
		if owned[n]:
			weapon = n
			hud.toast(WEAPONS[n].name)
			return


func at_gun_shop() -> bool:
	return current_car == null and _flat(get_chase_target(), city.guns_pos) < 2.5



func buy_weapon(k: int) -> void:
	var w: Dictionary = WEAPONS[k]
	if not owned[k]:
		if money < w.price:
			hud.toast("The %s costs $%d." % [w.name, w.price])
			return
		money -= w.price
		hud.notify("Bullseye Arms", "Bought a %s. -$%d" % [w.name, w.price], Color(1, 0.4, 0.3))
		owned[k] = true
		ammo[k] += w.pack
		weapon = k
		hud.big(w.name.to_upper(), "%d rounds. Q switches weapon, left click shoots (from cars too)." % w.pack, Color(1, 0.4, 0.3))
	elif money < w.ammo_price:
		hud.toast("%s ammo costs $%d." % [w.name, w.ammo_price])
	else:
		money -= w.ammo_price
		ammo[k] += w.pack
		hud.toast("+%d %s rounds" % [w.pack, w.name])


func buy_armour() -> void:
	if armour >= 99.0:
		hud.toast("You're already wearing full armour.")
	elif money < ARMOUR_PRICE:
		hud.toast("Body armour costs $%d." % ARMOUR_PRICE)
	else:
		money -= ARMOUR_PRICE
		armour = 100.0
		hud.notify("Bullseye Arms", "Body armour on. -$%d" % ARMOUR_PRICE, Color(0.35, 0.65, 1.0))



func on_takedown(target: Node) -> void:
	var how := _attack_name
	if Time.get_ticks_msec() / 1000.0 - _attack_time > 0.6:
		how = "Car" if current_car else "Fists"
	var who := "Pedestrian"
	if target.is_in_group("officer"):
		who = "Gang member" if target.get("gang") else "Officer"
	hud.takedown(how, who)



func give_weapon(k: int, rounds: int) -> void:
	owned[k] = true
	ammo[k] += rounds
	weapon = k




func _spawn_pickups() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 909
	var spots := []
	for attempt in 400:
		if spots.size() >= 14:
			break
		var p := Vector3(r.randf_range(-215, 215), 0, r.randf_range(-215, 150))
		var s: Dictionary = city.random_sidewalk_spot(p, 0.0, 30.0)
		if s.is_empty():
			continue
		var ok := true
		for q in spots:
			if q.distance_to(s.pos) < 60.0:
				ok = false
		if ok:
			spots.append(s.pos)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.6, 0.25)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 1.0, 0.4)
	mat.emission_energy_multiplier = 1.5
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 0.4, 0.4)
	for p in spots:
		var n := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = box
		mi.material_override = mat
		mi.position.y = 0.6
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 120.0
		n.add_child(mi)
		var l := Label3D.new()
		l.text = "AMMO"
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 40
		l.pixel_size = 0.01
		l.outline_size = 8
		l.modulate = Color(0.5, 1.0, 0.5)
		l.position.y = 1.3
		l.visibility_range_end = 50.0
		n.add_child(l)
		add_child(n)
		n.global_position = p
		pickups.append([n, 0.0])


func _update_pickups(dt: float) -> void:
	var me := get_chase_target()
	var reach := 3.5 if current_car else 1.6
	for pk in pickups:
		var n: Node3D = pk[0]
		if pk[1] > 0.0:
			pk[1] -= dt
			if pk[1] <= 0.0:
				n.visible = true
			continue
		n.get_child(0).rotation.y += dt * 2.0
		if _flat(me, n.global_position) < reach and absf(me.y - n.global_position.y) < 3.0:
			n.visible = false
			pk[1] = 90.0
			var got := []
			for k in range(1, WEAPONS.size()):
				if owned[k]:
					var add := int(WEAPONS[k].pack / 2)
					ammo[k] += add
					got.append("+%d %s" % [add, WEAPONS[k].name])
			if got.is_empty():
				ammo[1] += 18
				got.append("+18 pistol rounds (buy a pistol to use them)")
			audio.play_pickup()
			hud.toast("Ammo: " + ", ".join(got))


func _anyone_near(pos: Vector3, r: float) -> bool:
	for p in peds + officers + gunmen:
		if is_instance_valid(p) and p.global_position.distance_to(pos) < r:
			return true
	return false



func _nearest_car() -> CharacterBody3D:
	var best: CharacterBody3D = null
	var best_d := ENTER_DISTANCE
	for c in vehicles:
		if not is_instance_valid(c) or c.mode == CarScript.Mode.WRECK:
			continue
		var d: float = c.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = c
	return best


func get_chase_target() -> Vector3:
	if current_air:
		return current_air.global_position
	return current_car.global_position if current_car else player.global_position


func on_player_crash(impact: float, pos: Vector3) -> void:
	audio.play_crash(impact)
	if impact > 16.0:
		audio.play_glass(pos)
	if impact > 9.0:
		damage_player((impact - 9.0) * 1.5, "Crash")
	camera.shake(clampf(impact / 25.0, 0.1, 0.6))
	if impact > 15.0:
		fx.slow_motion(0.3, 0.16)
	witness(pos, impact, 9.0 if impact > 9.0 else 5.0)


## Something loud happened. People very close run away, others stop, look and film it with their phones.
func witness(pos: Vector3, strength: float, run_radius: float) -> void:
	if strength < 6.0:
		return
	for p in peds:
		if not is_instance_valid(p):
			continue
		var d: float = p.global_position.distance_to(pos)
		if d < run_radius:
			p.panic(pos)
		elif d < 38.0:
			p.watch(pos, strength)




func damage_player(amount: float, _reason: String) -> void:
	if _dead:
		return
	if armour > 0.0:
		var soak := minf(armour, amount * 0.7)
		armour -= soak
		amount -= soak
		if armour <= 0.0:
			hud.notify("Armour", "Your body armour is gone.", Color(0.35, 0.65, 1.0))
	health -= amount
	last_hurt = 0.0
	camera.shake(clampf(amount / 30.0, 0.1, 0.5))
	hud.flash_damage()
	if health <= 0.0:
		_wasted()


func hit_player_with_car(car: Node, push: Vector3) -> void:
	if current_car or _dead:
		return
	var spd := push.length()
	damage_player(spd * 3.0, "Hit by a car")
	player.velocity = push * 0.6 + Vector3.UP * 4.0


func _wasted() -> void:
	_dead = true
	var fee := mini(money, 100)
	money -= fee
	missions.fail("You died.")
	hud.big("WASTED", "Hospital bill: $%d" % fee, Color(1, 0.25, 0.2))
	get_tree().create_timer(2.5).timeout.connect(_respawn_at_hospital)


func _respawn_at_hospital() -> void:
	if current_car:
		toggle_car()
	if current_air:
		_leave_aircraft(true)
	_clear_wanted()
	player.set_active(true)
	player.global_position = city.hospital_pos
	player.velocity = Vector3.ZERO
	camera.set_target(player, 5.0, 1.6)
	health = 100.0
	armour = 0.0
	_dead = false



func on_car_exploded(car: Node, was_mode: int, by_player: bool) -> void:
	var pos: Vector3 = car.global_position
	audio.play_explosion(pos)
	camera.shake(clampf(1.0 - camera.global_position.distance_to(pos) / 60.0, 0.0, 0.8))
	_explosion_effect(pos)
	witness(pos, 30.0, 16.0)
	if car == current_car:
		damage_player(200.0, "Exploded")
	elif not current_car and player.global_position.distance_to(pos) < 8.0:
		damage_player(90.0 * (1.0 - player.global_position.distance_to(pos) / 8.0), "Explosion")
	for p in peds + officers + gunmen:
		if is_instance_valid(p) and p.global_position.distance_to(pos) < 7.0:
			p.knock((p.global_position - pos).normalized() * 10.0, false)
	for v in vehicles:
		if is_instance_valid(v) and v != car and v.global_position.distance_to(pos) < 9.0:
			v.damage(35.0 * (1.0 - v.global_position.distance_to(pos) / 9.0), by_player)
	if was_mode == CarScript.Mode.POLICE and by_player:
		report_crime(1, "Destroyed a police car")
	cops.erase(car)
	if was_mode == CarScript.Mode.TRAFFIC:
		get_tree().create_timer(5.0).timeout.connect(_spawn_traffic)
	missions.on_car_exploded(car)

	get_tree().create_timer(45.0).timeout.connect(_remove_wreck.bind(car))


func _remove_wreck(car) -> void:
	if not is_instance_valid(car):
		return
	if car.global_position.distance_to(get_chase_target()) < 60.0:
		get_tree().create_timer(20.0).timeout.connect(_remove_wreck.bind(car))
		return
	vehicles.erase(car)
	car.queue_free()


func _explosion_effect(pos: Vector3) -> void:
	fx.explosion(pos)
	if pos.distance_to(get_chase_target()) < 45.0:
		fx.slow_motion(0.35, 0.28)




func _use_shop() -> bool:
	var me := get_chase_target()
	if current_car and _flat(me, city.spray_pos) < 5.0:
		if money < 100:
			hud.toast("A respray costs $100.")
			return true
		money -= 100
		var c := Color.from_hsv(rng.randf(), rng.randf_range(0.4, 0.9), rng.randf_range(0.3, 0.95))
		current_car.repaint(c)
		current_car.repair()
		var had := wanted > 0
		_clear_wanted()
		hud.big("RESPRAYED", "New paint, repaired engine." + (" The cops lost you." if had else ""), Color(0.3, 1.0, 0.6))
		return true
	if current_car:
		return false
	if at_gun_shop():
		hud.toast("Press 1-4 to buy a gun or ammo, 5 for body armour.")
		return true
	if _flat(me, city.safehouse_pos) < 2.5:
		if wanted > 0:
			hud.toast("You can't save while the cops are after you.")
			return true
		health = 100.0
		save_game()
		hud.big("GAME SAVED", "Health restored.", Color(0.6, 0.9, 1.0))
		return true
	return false


func _update_prompt() -> void:
	var me := get_chase_target()
	prompt_text = ""
	if current_car:
		if _flat(me, city.spray_pos) < 5.0:
			prompt_text = "E  Respray and repair ($100)"
		return
	if _flat(me, city.guns_pos) < 2.5:
		var opts := []
		for k in range(1, WEAPONS.size()):
			var w: Dictionary = WEAPONS[k]
			opts.append("%d  %s $%d" % [k, w.name if not owned[k] else w.name + " ammo", w.price if not owned[k] else w.ammo_price])
		opts.append("5  Armour $%d" % ARMOUR_PRICE)
		prompt_text = "    ".join(opts)
	elif _flat(me, city.safehouse_pos) < 2.5:
		prompt_text = "E  Save game"
	elif current_air:
		return
	elif _nearest_aircraft() != null:
		prompt_text = "E  Fly the %s" % ("plane" if _nearest_aircraft().kind == 0 else "helicopter")
	elif _nearest_car() != null:
		prompt_text = "E  Get on the bike" if _nearest_car().is_bike else "E  Get in"


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return { }
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return { }
	var data = JSON.parse_string(f.get_as_text())
	return data if typeof(data) == TYPE_DICTIONARY else { }



func _pick_quality() -> int:
	var data := _read_save()
	if data.has("quality"):
		return clampi(int(data.quality), 0, DayNightScript.QUALITY_NAMES.size() - 1)
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	if gpu.contains("nvidia"):
		return 2 if gpu.contains("rtx") else 1          # High is too heavy for small laptop cards
	if gpu.contains("intel"):
		return 0
	return 1



# Keeps the GPU cooler by not drawing more frames than needed. F5 turns it off.
func set_fps_limit(on: bool) -> void:
	fps_limit = on
	# A 60 Hz screen already limits the game to 60. A second limit at the same number makes it stutter.
	var hz := DisplayServer.screen_get_refresh_rate()
	Engine.max_fps = (75 if hz > 0.0 and hz < 62.0 else 60) if on else 0


func _save_setting(key: String, value: Variant) -> void:
	var data := _read_save()
	data[key] = value
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))



func on_quality_changed(q: int) -> void:
	range_scale = 0.6 if q == 0 else 1.0
	if mats:
		mats.set_quality(q)
	traffic_target = roundi(TRAFFIC_COUNTS[q] * crowd)
	ped_target = roundi(PED_COUNTS[q] * crowd)
	city.set_light_quality(q)
	if player == null:
		return
	_save_setting("quality", q)
	city.set_prop_shadows(q >= 2)
	CityScript.scale_ranges(self, range_scale)
	_balance_population()



func _balance_population() -> void:
	var me := get_chase_target()
	var traffic := vehicles.filter(func(v): return is_instance_valid(v) and v.mode == CarScript.Mode.TRAFFIC and not v.sinking \
			and v != missions.job_car)
	traffic.sort_custom(func(a, b): return a.global_position.distance_squared_to(me) > b.global_position.distance_squared_to(me))
	var extra := traffic.size() - traffic_target
	for i in maxi(extra, 0):
		vehicles.erase(traffic[i])
		traffic[i].queue_free()
	for i in maxi(-extra, 0):
		_spawn_traffic()
	peds = peds.filter(func(p): return is_instance_valid(p))
	var walkers := peds.filter(func(p): return p.state == PedScript.State.WALK)
	walkers.sort_custom(func(a, b): return a.global_position.distance_squared_to(me) > b.global_position.distance_squared_to(me))
	var extra_p := peds.size() - ped_target
	for i in mini(maxi(extra_p, 0), walkers.size()):
		peds.erase(walkers[i])
		walkers[i].queue_free()
	for i in maxi(-extra_p, 0):
		_spawn_ped(true)


## Fewer cars and people when the processor is too slow.
func set_crowd(k: float) -> void:
	crowd = clampf(k, 0.4, 1.0)
	traffic_target = roundi(TRAFFIC_COUNTS[sky.quality] * crowd)
	ped_target = roundi(PED_COUNTS[sky.quality] * crowd)
	_balance_population()


## How often things are updated: 1 = every tick (near), 2 = every second tick, 4 = far away.
func lod_step(p: Vector3) -> int:
	var d := p.distance_squared_to(lod_pos)
	return 1 if d < LOD_MID * LOD_MID else (2 if d < LOD_NEAR * LOD_NEAR else 4)


func is_far(p: Vector3) -> bool:
	return p.distance_squared_to(lod_pos) > LOD_NEAR * LOD_NEAR



func _update_headlights() -> void:
	var lit := []
	for v in vehicles:
		if is_instance_valid(v) and v.lights_wanted:
			lit.append([v.global_position.distance_squared_to(lod_pos), v])
		elif is_instance_valid(v):
			v.set_headlights(false)
	lit.sort_custom(func(a, b): return a[0] < b[0])
	for i in lit.size():
		lit[i][1].set_headlights(i < MAX_HEADLIGHTS)


func save_game() -> void:
	var data := { "money": money, "job": missions.index, "all_done": missions.all_done,
		"owned": owned, "ammo": ammo, "hour": sky.hour, "quality": sky.quality, "weapon": weapon,
		"armour": armour, "fps_limit": fps_limit }
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or not data.has("money"):
		return false
	money = int(data.get("money", 0))
	missions.index = int(data.get("job", 0))
	missions.all_done = bool(data.get("all_done", false))
	while owned.size() < WEAPONS.size():
		owned.append(false)
	while ammo.size() < WEAPONS.size():
		ammo.append(0)
	if data.has("owned"):
		for k in mini(data.owned.size(), WEAPONS.size()):
			owned[k] = bool(data.owned[k])
			ammo[k] = int(data.ammo[k]) if k < data.ammo.size() else 0
		weapon = clampi(int(data.get("weapon", 0)), 0, WEAPONS.size() - 1)
		if not owned[weapon]:
			weapon = 0
		clip = [0, 0, 0, 0, 0]
		_held = -1
	else:

		owned[1] = bool(data.get("pistol", false))
		ammo[1] = int(data.get("ammo", 0))
	owned[0] = true
	sky.hour = float(data.get("hour", 17.0))
	armour = float(data.get("armour", 0.0))
	player.global_position = city.safehouse_pos
	return true




func report_crime(stars: int, reason: String) -> void:
	var before := wanted
	wanted = mini(5, wanted + stars)
	evade_time = 0.0
	if wanted > before:
		hud.notify("Wanted level %d" % wanted, reason, Color(1, 0.3, 0.25))
	else:
		hud.toast(reason)


func set_wanted_at_least(stars: int, reason: String) -> void:
	if wanted < stars:
		wanted = stars
	evade_time = 0.0
	hud.toast(reason)



func panic(pos: Vector3) -> void:
	for p in peds:
		if is_instance_valid(p) and p.global_position.distance_to(pos) < 25.0:
			p.panic(pos)


func _process(delta: float) -> void:
	if camera and camera.cam:
		lod_pos = camera.cam.global_position
	_light_tick -= delta
	if _light_tick <= 0.0:
		_light_tick = 0.25
		_update_headlights()
	_pickup_tick -= delta
	if _pickup_tick <= 0.0:
		_update_pickups(0.1 - _pickup_tick)
		_pickup_tick = 0.1
	if weapon > 0 and WEAPONS[weapon].auto and Input.is_action_pressed("attack") \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _dead and not hud.wheel_open:
		shoot()
	_update_weapon(delta)
	audio.horn(current_car != null and Input.is_action_pressed("horn"))
	_shot_cooldown = maxf(0.0, _shot_cooldown - delta)
	_crime_cooldown = maxf(0.0, _crime_cooldown - delta)
	last_hurt += delta
	if last_hurt > 5.0 and health < 60.0 and not _dead:
		health = minf(60.0, health + 2.0 * delta)
	_update_prompt()
	Humanoid.eye = lod_pos
	_vendor_t -= delta
	if _vendor_t <= 0.0:
		_vendor_t = 1.0
		_update_vendors()
	_threat_t -= delta
	if _threat_t <= 0.0:
		_threat_t = 0.15
		_threaten()
	var me := get_chase_target()
	_slow_tick -= delta
	if _slow_tick <= 0.0:
		_slow_tick = 0.5
		var d: int = city.district_at(me)
		if d != district:
			if district >= 0:
				hud.district_toast(city.district_name(me))
			district = d
		var on_land: bool = city.height(me.x, me.z) > -0.3 and me.y > -0.3
		if on_land and current_air == null and (current_car == null and player.is_on_floor() or current_car and current_car.is_on_floor()):
			last_safe_pos = me + Vector3.UP * 0.5
		_recycle_far()
	if current_car == null and not _dead and player.global_position.y < city.WATER_Y - 0.6:
		_washed_up("You fell in the water and swam back to shore.")
	if wanted > 0:
		_flow_tick -= delta
		if _flow_tick <= 0.0:
			_flow_tick = 1.0
			city.update_flow(me)


## Every food stall near the player has somebody selling.
func _update_vendors() -> void:
	var me := lod_pos
	for i in city.stall_spots.size():
		var sp: Dictionary = city.stall_spots[i]
		var d: float = (sp.pos as Vector3).distance_to(me)
		var v = vendors.get(i)
		if v != null and (not is_instance_valid(v) or v.state != PedScript.State.VENDOR):
			vendors.erase(i)
			v = null
		if v == null and d < 75.0 and d > 3.0:
			var p := PedScript.new()
			p.game = self
			add_child(p)
			p.make_vendor(sp)
			peds.append(p)
			vendors[i] = p
		elif v != null and d > 120.0:
			peds.erase(v)
			v.queue_free()
			vendors.erase(i)


## People you point a gun at put their hands up.
func _threaten() -> void:
	if not player.aiming or weapon == 0 or _dead or current_car or current_air:
		return
	var from: Vector3 = camera.cam.global_position
	var dir: Vector3 = -camera.cam.global_basis.z
	for p in peds:
		if not is_instance_valid(p):
			continue
		var to: Vector3 = p.global_position + Vector3.UP * 1.1 - from
		var d := to.length()
		if d > 20.0 or d < 0.5:
			continue
		# Close people notice the gun even when it does not point exactly at them.
		if to.dot(dir) / d > (0.94 if d < 9.0 else 0.985) and _sees(p):
			p.threaten(player.global_position)


func _sees(p: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 1.5, p.global_position + Vector3.UP * 1.4, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func on_officer_down(o: Node) -> void:
	report_crime(2, "Officer down")
	panic(o.global_position)
	get_tree().create_timer(15.0).timeout.connect(_remove_officer.bind(o))


func _remove_officer(o) -> void:
	officers.erase(o)
	if is_instance_valid(o):
		o.queue_free()



func _update_officers() -> void:
	officers = officers.filter(func(o): return is_instance_valid(o))
	var me := get_chase_target()
	var player_slow := current_car == null or absf(current_car.speed) < 3.0
	for c in cops:
		if c.officer_out:
			continue
		var d: float = c.global_position.distance_to(me)
		var stuck_near: bool = d < 60.0 and absf(c.speed) < 1.0 and c.stuck_time > 0.0
		if player_slow and absf(c.speed) < 7.0 and (d < 30.0 or stuck_near):
			var o := OfficerScript.new()
			o.game = self
			o.car = c
			add_child(o)
			o.global_position = c.global_transform * Vector3(-2.2, 0.3, 0)
			officers.append(o)
			c.officer_out = true

	for o in officers.duplicate():
		if o.dead:
			continue
		if current_car and absf(current_car.speed) > 8.0 and o.global_position.distance_to(me) > 30.0:
			if is_instance_valid(o.car) and o.car.mode == CarScript.Mode.POLICE:
				o.car.officer_out = false
			officers.erase(o)
			o.queue_free()



func _physics_process(delta: float) -> void:
	cops = cops.filter(func(c): return is_instance_valid(c) and c.mode == CarScript.Mode.POLICE)
	var me := get_chase_target()
	_warn_pedestrians()

	if wanted == 0:
		busted_time = 0.0
		for o in officers:
			if is_instance_valid(o) and not o.dead:
				o.queue_free()
		officers = officers.filter(func(o): return is_instance_valid(o) and o.dead)
		return
	_update_officers()


	cop_spawn_time -= delta
	if cops.size() < mini(wanted, MAX_COPS) and cop_spawn_time <= 0.0:
		_spawn_cop()
		cop_spawn_time = 2.5

	var nearest := INF
	var nearest_cop: CharacterBody3D = null
	for c in cops + officers:
		if not is_instance_valid(c) or c.get("dead"):
			continue
		var d: float = c.global_position.distance_to(me)
		if d < nearest:
			nearest = d
			nearest_cop = c


	if nearest < COP_SIGHT:
		evade_time = 0.0
	else:
		evade_time += delta
		if evade_time > 10.0 + wanted * 3.0:
			_clear_wanted()
			hud.notify("Wanted level cleared", "You lost the cops.", Color(0.4, 1.0, 0.5))
			return


	var caught := false
	if nearest_cop:
		if current_car:
			caught = absf(current_car.speed) < 2.0 and nearest < 8.0
		else:
			caught = nearest < 6.0
	busted_time = busted_time + delta if caught else maxf(0.0, busted_time - delta)
	if busted_time > (3.0 if current_car else 1.5) and not _dead:
		_busted()



func _warn_pedestrians() -> void:
	for car in vehicles:
		if not is_instance_valid(car) or absf(car.speed) < 5.0:
			continue
		if car.mode != CarScript.Mode.PLAYER and car.mode != CarScript.Mode.POLICE:
			continue
		var fwd: Vector3 = -car.global_transform.basis.z * signf(car.speed)
		var right := Vector3(-fwd.z, 0, fwd.x)
		var look := 6.0 + absf(car.speed) * 0.9
		for p in peds:
			if not is_instance_valid(p):
				continue
			var rel: Vector3 = p.global_position - car.global_position
			var ahead := rel.dot(fwd)
			var side := rel.dot(right)
			if ahead > 0.0 and ahead < look and absf(side) < 3.0:
				p.dodge(right * (1.0 if side >= 0.0 else -1.0), car.global_position)


func _spawn_cop() -> void:
	var me := get_chase_target()
	var spot := { }
	for attempt in 6:
		var sp: Dictionary = city.random_traffic_spot(me, 45.0, 110.0)
		if not sp.is_empty() and _spot_free(sp.pos, 6.0):
			spot = sp
			break
	if spot.is_empty():
		return
	var car := CarScript.new()
	car.game = self
	car.is_police = true
	car.max_speed = 38.0
	vehicles.append(car)
	add_child(car)
	car.global_position = spot.pos + Vector3.UP * 0.3
	car.rotation.y = spot.yaw
	city.update_flow(me)
	car.start_police()
	cops.append(car)


func _clear_wanted() -> void:
	wanted = 0
	evade_time = 0.0
	busted_time = 0.0
	for c in cops:
		c.officer_out = false
		c.resume_traffic()
	cops.clear()
	for o in officers:
		if is_instance_valid(o) and not o.dead:
			o.queue_free()
	officers = officers.filter(func(o): return is_instance_valid(o) and o.dead)


func _busted() -> void:
	var fine := mini(money, 100)
	money -= fine
	if current_car:
		toggle_car()
	if current_air:
		_leave_aircraft(true)
	_clear_wanted()
	player.global_position = city.station_pos
	player.velocity = Vector3.ZERO
	if ammo.any(func(a): return a > 0):
		ammo = [0, 0, 0, 0, 0]
		clip = [0, 0, 0, 0, 0]
		hud.toast("The police took your ammo.")
	missions.fail("You got busted.")
	hud.big("BUSTED", "Fined $%d. Released outside the police station." % fine, Color(0.4, 0.6, 1))




func _spawn_parked_cars() -> void:
	var palette := [Color(0.8, 0.12, 0.1), Color(0.1, 0.35, 0.8), Color(0.95, 0.75, 0.1), Color(0.15, 0.6, 0.3),
		Color(0.9, 0.9, 0.92), Color(0.5, 0.2, 0.6), Color(0.15, 0.15, 0.17), Color(0.6, 0.6, 0.62)]
	var k := 0
	# The three parking spots nearest the start get the BMW, the Ninja H2R and the Sports Lite
	# (if their models are on this PC).
	var order := range(city.parking_spots.size())
	order.sort_custom(func(a, b): return (city.parking_spots[a][0] as Vector3).distance_squared_to(city.spawn_pos) \
		< (city.parking_spots[b][0] as Vector3).distance_squared_to(city.spawn_pos))
	var idx := -1
	for s in city.parking_spots:
		idx += 1
		var car := CarScript.new()
		car.game = self
		var place := order.find(idx)
		if place == 0 and ResourceLoader.exists("res://models/cars/bmw_x4.glb"):
			car.kind = CarScript.CarModel.Kind.SUV
			CarScript.CarModel.CarGlb.force_extra = true
		car.color = palette[k % palette.size()]
		k += 1
		if place == 1 and CarScript.CarModel.CarGlb.has_bike():
			car.kind = CarScript.CarModel.Kind.BIKE
			car.color = Color(0.05, 0.05, 0.06)
		elif place == 2 and ResourceLoader.exists("res://models/cars/sports_lite.glb"):
			car.kind = CarScript.CarModel.Kind.SPORTS
			CarScript.CarModel.CarGlb.force_extra = true
			car.color = Color(0.85, 0.02, 0.02)
		vehicles.append(car)
		add_child(car)
		car.global_position = s[0]
		car.rotation.y = s[1]


func _spot_free(pos: Vector3, r: float) -> bool:
	for v in vehicles:
		if is_instance_valid(v) and v.global_position.distance_to(pos) < r:
			return false
	return true


func _spawn_traffic() -> void:
	var palette := [Color(0.8, 0.12, 0.1), Color(0.1, 0.35, 0.8), Color(0.95, 0.75, 0.1),
		Color(0.15, 0.6, 0.3), Color(0.9, 0.9, 0.92), Color(0.15, 0.15, 0.17), Color(0.6, 0.6, 0.62), Color(0.5, 0.2, 0.6)]
	for attempt in 10:
		var spot: Dictionary = city.random_traffic_spot(get_chase_target(), 25.0, 140.0)
		if spot.is_empty() or not _spot_free(spot.pos, 9.0):
			continue
		var car := CarScript.new()
		car.game = self
		car.color = palette[rng.randi() % palette.size()]
		vehicles.append(car)
		add_child(car)
		car.start_traffic_at(spot)
		return


func _spawn_ped(far_from_player: bool) -> void:
	# Some people are already busy somewhere: at a cafe, a bus stop, or leaning on a wall.
	var r := randf()
	var me := get_chase_target()
	var lo := 50.0 if far_from_player else 8.0
	if r < 0.10:
		var free := []
		for i in city.cafe_seats.size():
			var d: float = (city.cafe_seats[i].pos as Vector3).distance_to(me)
			if not city.cafe_taken.has(i) and d > lo and d < 110.0:
				free.append(i)
		if not free.is_empty():
			var i: int = free[randi() % free.size()]
			var p := PedScript.new()
			p.game = self
			add_child(p)
			city.cafe_taken[i] = true
			p._seat = i
			p.start_at(PedScript.State.CAFE, city.cafe_seats[i].pos, city.cafe_seats[i].yaw, randf_range(30.0, 120.0))
			p.global_position = city.cafe_seats[i].pos
			peds.append(p)
			return
	elif r < 0.16:
		var stops: Array = city.bus_spots.filter(func(sp): return (sp.pos as Vector3).distance_to(me) > lo and (sp.pos as Vector3).distance_to(me) < 110.0)
		if not stops.is_empty():
			var sp: Dictionary = stops[randi() % stops.size()]
			var b := Basis(Vector3.UP, sp.yaw)
			var p := PedScript.new()
			p.game = self
			add_child(p)
			p.start_at(PedScript.State.BUS, sp.pos + b.z * 0.5 + (sp.along as Vector3) * randf_range(-1.6, 1.6), sp.yaw + PI, randf_range(20.0, 70.0))
			peds.append(p)
			return

	if randf() < 0.2:
		var bi: int = city.free_bench(get_chase_target(), 50.0 if far_from_player else 6.0, 110.0)
		if bi >= 0:
			var sitter := PedScript.new()
			sitter.game = self
			add_child(sitter)
			city.bench_taken[bi] = true
			sitter.sit_at(bi, city.bench_spots[bi])
			peds.append(sitter)
			return
	var spot: Dictionary = city.random_sidewalk_spot(get_chase_target(), 60.0 if far_from_player else 4.0, 140.0)
	if spot.is_empty():
		return
	var talking := peds.filter(func(p): return is_instance_valid(p) and p.state == PedScript.State.CHAT).size()
	if randf() < 0.3 and talking < 8 and peds.size() + 2 <= ped_target:
		_spawn_pair(spot)
		return
	var ped := PedScript.new()
	ped.game = self
	add_child(ped)
	ped.setup_path(spot)
	peds.append(ped)


## Two people who stand on the pavement and talk. Some pairs have an argument.
func _spawn_pair(spot: Dictionary) -> void:
	var set_: Array = voices.pick_talk(randf() < 0.3)
	var yaw := randf() * TAU
	var two := []
	for i in 2:
		var p := PedScript.new()
		p.game = self
		p.who = set_[1 + i]
		add_child(p)
		p.setup_path(spot)
		p.global_position += Vector3(sin(yaw), 0, cos(yaw)) * (0.55 if i == 0 else -0.55)
		peds.append(p)
		two.append(p)
	two[0].talk_to(two[1], set_[0], true)
	two[1].talk_to(two[0], set_[0], false)


func on_pedestrian_gone(ped: Node) -> void:
	peds.erase(ped)
	_spawn_ped.call_deferred(true)



func _recycle_far() -> void:
	var me := get_chase_target()
	for v in vehicles:
		if not is_instance_valid(v) or v.mode != CarScript.Mode.TRAFFIC or v.sinking or v == missions.job_car:
			continue
		if v.global_position.distance_to(me) > LOD_RECYCLE and v.global_position.distance_to(lod_pos) > LOD_RECYCLE:
			var spot: Dictionary = city.random_traffic_spot(me, 90.0, 140.0)
			if not spot.is_empty() and _spot_free(spot.pos, 9.0):
				v.start_traffic_at(spot)
	for p in peds:
		if is_instance_valid(p) and p.state == PedScript.State.SIT and p.global_position.distance_to(me) > LOD_RECYCLE:
			p.stand_up()
		if is_instance_valid(p) and p.state in [PedScript.State.CHAT, PedScript.State.WATCH, PedScript.State.CAFE, PedScript.State.BUS, PedScript.State.LEAN, PedScript.State.WINDOW, PedScript.State.BUY, PedScript.State.WAITX, PedScript.State.GOTO] and p.global_position.distance_to(me) > LOD_RECYCLE:
			p.calm_down()
		if is_instance_valid(p) and p.state == PedScript.State.WALK and p.global_position.distance_to(me) > LOD_RECYCLE:
			var spot: Dictionary = city.random_sidewalk_spot(me, 60.0, 140.0)
			if not spot.is_empty():
				p.setup_path(spot)




func on_car_splash(car: Node) -> void:
	audio.play_splash(car.global_position)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 40
	p.lifetime = 1.2
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -9, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.92, 1.0, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = m
	p.mesh = sm
	add_child(p)
	p.global_position = Vector3(car.global_position.x, city.WATER_Y, car.global_position.z)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)
	if car == current_car:
		hud.toast("SPLASH!")



func on_car_sunk(car: Node, was_mode: int) -> void:
	cops.erase(car)
	if car == current_car:
		current_car = null
		_washed_up("Your car sank. You swam back to shore.")
	if was_mode == CarScript.Mode.TRAFFIC:
		get_tree().create_timer(4.0).timeout.connect(_spawn_traffic)
	missions.on_car_exploded(car)
	get_tree().create_timer(10.0).timeout.connect(_remove_sunk.bind(car))


func _remove_sunk(car) -> void:
	vehicles.erase(car)
	if is_instance_valid(car):
		car.queue_free()


func _washed_up(msg: String) -> void:
	player.set_active(true)
	player.global_position = last_safe_pos
	player.velocity = Vector3.ZERO
	camera.set_target(player, 5.0, 1.6)
	damage_player(10.0, "Water")
	hud.big("SPLASH", msg, Color(0.5, 0.8, 1.0))



func _update_weapon(delta: float) -> void:
	if weapon != _held:
		_held = weapon
		_reload_t = 0.0
		if weapon > 0 and clip[weapon] <= 0:
			clip[weapon] = mini(int(WEAPONS[weapon].mag), ammo[weapon])
		player.model.hold(weapon)
		player.model.set_layer(2)
		camera.viewmodel.set_weapon(weapon)
	if weapon > 0:
		clip[weapon] = mini(clip[weapon], ammo[weapon])
	if _reload_t > 0.0:
		_reload_t -= delta
		if _reload_t <= 0.0 and weapon > 0:
			clip[weapon] = mini(int(WEAPONS[weapon].mag), ammo[weapon])
	var aim_on: bool = Input.is_action_pressed("aim") and current_car == null and current_air == null and not _dead \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not hud.wheel_open
	player.aiming = aim_on
	player.first_person = camera.first_person
	camera.aiming = aim_on
	if aim_on or camera.first_person:
		player.model.aim_pitch = camera.pitch



func spawn_gunman(pos: Vector3) -> void:
	if gunmen.size() >= 4:
		return
	var o := OfficerScript.new()
	o.game = self
	o.gang = true
	add_child(o)
	o.global_position = pos
	gunmen.append(o)
