extends SceneTree
## Takes the pictures for the README. Start it with "Take screenshots.bat".
## The pictures are saved in docs/screenshots. Your saved game is not changed.
const OUT := "res://docs/screenshots/"
const SAVE := "user://port_verano_save.json"
const CarModel := preload("res://scripts/car_model.gd")
# name, hour, weather (0 clear, 1 cloudy, 2 rain, 3 fog), seconds to play before the picture, show the HUD
const SHOTS := [
	["street", 10.5, 0, 6.0, false], ["old_town", 15.5, 0, 6.0, false], ["bike", 16.5, 0, 3.0, false],
	["sunset", 18.2, 0, 3.0, false], ["chase", 14.0, 0, 2.0, false], ["gameplay", 16.0, 0, 5.0, true], ["night", 22.0, 2, 5.0, false],
	["plane", 9.5, 0, 2.0, false], ["beach", 12.0, 0, 5.0, false], ["city", 11.5, 0, 1.0, false],
]
var game
var cam: Camera3D
var shot := -1
var t := 0.0
var frames := 0
var settle := 0
var save_data := PackedByteArray()
var had_save := false
var only := PackedStringArray()
var level := 3


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("quality="):
			level = int(a.get_slice("=", 1))
		else:
			only.append(a)
	had_save = FileAccess.file_exists(SAVE)
	if had_save:
		save_data = FileAccess.get_file_as_bytes(SAVE)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	seed(7)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)


func _restore_save() -> void:
	if had_save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(save_data)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _process(delta: float) -> bool:
	frames += 1
	if frames < 20:
		return false
	if cam == null:
		cam = Camera3D.new()
		cam.far = 2200
		root.add_child(cam)
		game.sky.apply_quality(level)
		_restore_save()
		game.sky._fit_t = 1 << 60                    # no automatic slowdown protection for pictures
		root.scaling_3d_scale = 1.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_next()
		return false
	if shot >= SHOTS.size():
		_restore_save()
		print("Done. The pictures are in docs/screenshots.")
		return true
	t += delta
	game.health = 100.0
	game.sky.hour = SHOTS[shot][1]
	_play()
	if t < SHOTS[shot][3]:
		return false
	settle += 1
	if settle < 2:
		return false
	root.get_texture().get_image().save_png(OUT + SHOTS[shot][0] + ".png")
	print("Saved ", SHOTS[shot][0], ".png")
	_next()
	return false


func _next() -> void:
	for a in ["move_forward", "sprint"]:
		Input.action_release(a)
	game.wanted = 0
	game._clear_wanted()
	if game.current_car:
		game.current_car.speed = 0.0
		game.toggle_car()
	if game.current_air:
		game._leave_aircraft(true)
	shot += 1
	while shot < SHOTS.size() and not only.is_empty() and not SHOTS[shot][0] in only:
		shot += 1
	t = 0.0
	settle = 0
	if shot >= SHOTS.size():
		return
	var s: Array = SHOTS[shot]
	var sky = game.sky
	sky.hour = s[1]
	sky.set_weather(s[2])
	var mix: Array = sky.WEATHER_MIX[s[2]]
	sky.clouds = mix[0]
	sky.rain = mix[1]
	sky.fog = mix[2]
	sky.wet = mix[1]
	sky._update(0.0)
	game.hud.visible = s[4]
	game.hud._help_time = 0.0
	game.hud._big_time = 0.0
	cam.fov = 60
	match s[0]:
		"street": _stand(Vector3(-41.5, 0, -70), Vector3(-41.5, 2.4, -78), Vector3(-39, 8, 0))
		"old_town": _stand(Vector3(141.5, 0, 50), Vector3(141.5, 2.2, 62), Vector3(139, 6, -40))
		"night": _stand(Vector3(-41, 0, 25), Vector3(-37, 2.0, 38), Vector3(-42, 7, -50))
		"beach": _stand(Vector3(-20, 0, 150), Vector3(12, 4.5, 158), Vector3(-60, 2, 166))
		"city": _stand(Vector3(-40, 0, 5), Vector3(70, 95, 190), Vector3(-45, 0, -10))
		"bike": _drive(CarModel.Kind.BIKE, Vector3(-85, 0, 141), Vector3(1, 0, 0.0), 14.0)
		"sunset": _drive(CarModel.Kind.SPORTS, Vector3(-135, 0, 141.5), Vector3(1, 0, 0.0), 15.0)
		"chase":
			_drive(CarModel.Kind.SPORTS, Vector3(-37.5, 0, 55), Vector3(0, 0, -1), 17.0, true)
			game.set_wanted_at_least(4, "")
			for i in 12:
				if game.cops.size() < 3:
					game._spawn_cop()
		"gameplay": _drive(CarModel.Kind.SPORTS, Vector3(-37.5, 0, 100), Vector3(0, 0, -1), 14.0, true)
		"plane":
			var a = game.airfield.plane
			_put_player(Vector3(-40, 0, 5))
			game._board_aircraft(a)
			a.global_position = Vector3(40, 62, 215)
			a.yaw = 0.45
			a.roll = 0.22
			a.pitch = 0.02
			a.speed = 46.0
			a.throttle = 0.8
			a.rotor = 1.0
			a._apply_basis()


func _put_player(p: Vector3) -> void:
	game.player.global_position = p + Vector3.UP * (game.city.ground_y(p.x, p.z) + 0.3)
	game.camera.global_position = game.player.global_position
	game.last_safe_pos = game.player.global_position


func _stand(player_at: Vector3, from: Vector3, to: Vector3) -> void:
	_put_player(player_at)
	game.player.visible = false
	cam.global_position = from + Vector3.UP * game.city.ground_y(from.x, from.z)
	cam.look_at(to)


## Puts the player in a car that is already moving, on an empty piece of road.
func _drive(kind: int, p: Vector3, dir: Vector3, speed: float, red := false) -> void:
	var car = null
	for v in game.vehicles.duplicate():
		if not is_instance_valid(v):
			continue
		if car == null and v.kind == kind and v.mode == 0 and not v.is_police and (not red or v.color.g < 0.1):
			car = v
		elif v.mode == 2 and v.global_position.distance_to(p) < 70.0:
			game.vehicles.erase(v)
			v.queue_free()
	if car == null:
		push_error("No vehicle of kind %d" % kind)
		return
	car.global_position = p + Vector3.UP * (game.city.ground_y(p.x, p.z) + 0.2)
	car.rotation.y = atan2(-dir.x, -dir.z)
	game.player.global_position = car.global_position + Vector3(1.5, 0.3, 0)
	game.current_car = car
	car.mode = 1
	game.player.board(car)
	game.camera.set_target(car, 7.0, 1.7)
	car.speed = speed


## Moves the camera with the thing in the picture.
func _play() -> void:
	cam.current = true
	var car = game.current_car
	match SHOTS[shot][0]:
		"bike":
			_ride(car, Vector3(2.3, 1.15, -3.6), Vector3(0, 0.75, 0.1), 45.0)
		"sunset":
			_ride(car, Vector3(-2.6, 1.5, 6.6), Vector3(0.6, 0.9, -4.0), 55.0)
		"chase":
			_ride(car, Vector3(3.1, 1.7, -6.4), Vector3(-0.9, 0.9, 5.0), 55.0)
			# The police cars stay close behind, side by side.
			for i in mini(game.cops.size(), 3):
				var c = game.cops[i]
				if car and is_instance_valid(c):
					var b := Basis(Vector3.UP, car.rotation.y)
					var at: Vector3 = car.global_position + b * [Vector3(-0.9, 0, 8.0), Vector3(-4.3, 0, 12.5), Vector3(0.6, 0, 17.0)][i]
					at.y = game.city.ground_y(at.x, at.z) + 0.1
					c.global_position = at
					c.rotation.y = car.rotation.y
					c.speed = car.speed
		"gameplay":
			Input.action_press("move_forward", 0.5)
			game.camera.cam.current = true
		"plane":
			var a = game.current_air
			if a:
				a.roll = 0.22
				a.pitch = 0.02
				cam.fov = 60
				cam.global_position = a.global_position + Basis(Vector3.UP, a.yaw) * Vector3(7.5, 4.0, 11.0)
				cam.look_at(a.global_position + Basis(Vector3.UP, a.yaw) * Vector3(0, -1.5, -8.0))


func _ride(car, from: Vector3, to: Vector3, fov: float) -> void:
	if car == null:
		return
	Input.action_press("move_forward", 0.55)
	cam.fov = fov
	var b := Basis(Vector3.UP, car.rotation.y)
	cam.global_position = car.global_position + b * from
	cam.look_at(car.global_position + b * to)
