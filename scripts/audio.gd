extends Node




const RATE := 22050

var game: Node
var siren_stream: AudioStreamWAV
var engine_player: AudioStreamPlayer
var engine_playback: AudioStreamGeneratorPlayback
var ambience: AudioStreamPlayer
var horn_player: AudioStreamPlayer
var splash_stream: AudioStreamWAV
var click_stream: AudioStreamWAV
var pickup_stream: AudioStreamWAV
var step_streams := []
var screech_player: AudioStreamPlayer
var radio_player: AudioStreamPlayer
var station := -1
var _last_station := -1
var _step_time := 0.0
const STATIONS := [
	["Verano FM 88.1", "res://music/verano_fm.ogg"],
	["Harbor Beats 94.5", "res://music/harbor_beats.ogg"],
	["Radio Calle 101.3", "res://music/radio_calle.ogg"],
]
var _station_streams := []
var amb := { }
var rain_amount := 0.0

const MIX := {
	"traffic": [-14.0, -20.0, -28.0, -30.0, -34.0, -26.0],
	"gulls": [-60.0, -60.0, -15.0, -24.0, -60.0, -40.0],
	"waves": [-60.0, -60.0, -24.0, -13.0, -60.0, -34.0],
	"birds": [-60.0, -32.0, -60.0, -60.0, -17.0, -24.0],
}

const ENGINES := ["i4", "v8", "diesel"]
const ENGINE_RPM := [900, 2000, 3600, 5600]
const ENGINE_OFF := [2000, 4200]
const NEAR_ENGINES := 4
var _sounds := {}
var _engines := {}
var _near := []                         # sound of the closest traffic cars
var _near_t := 0.0
var _scrape_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var _tyre_player: AudioStreamPlayer
var _scrape := 0.0
var _gear := 1
var _shift_t := 0.0
var _load := 0.0
var _engine_on := false
var _scream_t := 0.0
var duck := 0.0                         # the radio gets quiet while Rosa talks

var _phase := 0.0
var _phase2 := 0.0
var _rpm := 900.0
var _noise := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	# Loud moments are held just below the maximum, so explosions do not crackle.
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.8
		AudioServer.add_bus_effect(0, lim)
	siren_stream = _siren()
	click_stream = _click()
	pickup_stream = _pickup()
	step_streams = [_step(false), _step(true)]
	screech_player = _loop_player("skid")
	_scrape_player = _loop_player("scrape")
	_wind_player = _loop_player("wind")
	_tyre_player = _loop_player("tyres")
	for kind in ENGINES:
		var set_ := { "on": [], "off": [] }
		for r in ENGINE_RPM:
			set_.on.append([r, _loop_player("engine_%s_%d" % [kind, r])])
		for r in ENGINE_OFF:
			set_.off.append([r, _loop_player("engine_%s_off_%d" % [kind, r])])
		_engines[kind] = set_
	for i in NEAR_ENGINES:
		var ep := AudioStreamPlayer3D.new()
		ep.unit_size = 4.5
		ep.max_distance = 70.0
		ep.volume_db = -8.0
		ep.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
		add_child(ep)
		_near.append([ep, null])
	radio_player = AudioStreamPlayer.new()
	radio_player.volume_db = -9.0
	add_child(radio_player)
	for st in STATIONS:
		var music: AudioStream = load(st[1]) if ResourceLoader.exists(st[1]) else null
		if music is AudioStreamOggVorbis:
			(music as AudioStreamOggVorbis).loop = true
		_station_streams.append(music)

	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.1
	engine_player = AudioStreamPlayer.new()
	engine_player.stream = gen
	engine_player.volume_db = -9.0
	add_child(engine_player)

	ambience = AudioStreamPlayer.new()
	ambience.stream = _ambience()
	ambience.volume_db = -20.0
	add_child(ambience)
	ambience.play()
	amb["traffic"] = ambience
	splash_stream = _splash()
	for key in ["gulls", "waves", "birds", "rain"]:
		var p := AudioStreamPlayer.new()
		p.stream = { "gulls": _gulls(), "waves": _waves(), "birds": _birds(), "rain": _rain() }[key]
		p.volume_db = -60.0
		add_child(p)
		p.play()
		amb[key] = p

	horn_player = AudioStreamPlayer.new()
	horn_player.stream = _loop(sound("horn_1"))
	horn_player.volume_db = -8.0
	add_child(horn_player)


func make_siren_player() -> AudioStreamPlayer3D:

	var p := AudioStreamPlayer3D.new()
	p.stream = siren_stream
	p.unit_size = 7.0
	p.max_distance = 320.0
	p.volume_db = 0.0
	p.max_db = 4.0
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	p.position.y = 1.6
	return p

# ---------------------------------------------------------------- sound files (made by tools in the blender folder)

func sound(key: String) -> AudioStream:
	if not _sounds.has(key):
		_sounds[key] = load("res://sounds/%s.wav" % key)
	return _sounds[key]


static func _loop(st: AudioStream) -> AudioStream:
	var w := st as AudioStreamWAV
	if w:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(round(w.get_length() * w.mix_rate))
	return st


func _loop_player(key: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = _loop(sound(key))
	p.volume_db = -60.0
	add_child(p)
	return p


## Moves a loop softly to a new volume and stops it when it is silent.
func _level(p: AudioStreamPlayer, db: float, pitch: float, quick := 0.35) -> void:
	p.volume_db = lerpf(p.volume_db, db, quick)
	p.pitch_scale = maxf(0.1, pitch)
	if p.volume_db > -48.0 and not p.playing:
		p.play(randf() * 0.8)
	elif p.volume_db <= -50.0 and p.playing:
		p.stop()


func any(key: String, n: int) -> AudioStream:
	return sound("%s_%d" % [key, _rng.randi() % n])


func play_crash(strength: float) -> void:
	var heavy := strength > 9.0
	_play_flat(any("crash_heavy" if heavy else "crash_light", 3), linear_to_db(clampf(strength / 18.0, 0.2, 1.0)) + 1.0,
		_rng.randf_range(0.88, 1.12))


func play_punch() -> void:
	_play_flat(any("punch", 3), -5.0, _rng.randf_range(0.9, 1.15))


func play_gunshot(pos: Vector3, kind := 1) -> void:
	var k := clampi(kind - 1, 0, 3)
	var mine: bool = pos.distance_squared_to(game.get_chase_target()) < 9.0
	var key: String = ["gun_pistol", "gun_smg", "gun_shotgun", "gun_rifle"][k]
	if mine:
		# Your own gun is in the middle of your ears, and the empty shell falls next to you.
		_play_flat(any(key, 3), [-4.0, -6.0, -2.0, -4.0][k], _rng.randf_range(0.96, 1.04))
		_later(any("casing", 3), _rng.randf_range(0.35, 0.5), -20.0)
		if k == 2:
			_later(sound("gun_pump"), 0.36, -9.0)
	else:
		_play_at(any(key, 3), pos, [3.0, 1.0, 6.0, 4.0][k], _rng.randf_range(0.94, 1.06))


func _later(stream: AudioStream, wait: float, db: float) -> void:
	get_tree().create_timer(wait, false).timeout.connect(_play_flat.bind(stream, db, _rng.randf_range(0.94, 1.06)))


func play_crash_at(pos: Vector3, strength: float) -> void:
	_play_at(any("crash_heavy" if strength > 10.0 else "crash_light", 3), pos,
		linear_to_db(clampf(strength / 16.0, 0.2, 1.0)) + 4.0, _rng.randf_range(0.88, 1.12))


func play_glass(pos: Vector3) -> void:
	_play_at(sound("glass"), pos, 0.0, _rng.randf_range(0.9, 1.1))


func play_bullet(pos: Vector3, metal: bool) -> void:
	_play_at(any("hit_metal" if metal else "hit_stone", 3), pos, -2.0, _rng.randf_range(0.9, 1.15))


func play_whiz() -> void:
	_play_flat(any("whiz", 3), -8.0, _rng.randf_range(0.9, 1.15))


func play_explosion(pos: Vector3) -> void:
	_play_at(sound("explosion"), pos, 4.0, _rng.randf_range(0.9, 1.06), 400.0)


func play_horn(pos: Vector3, id: int) -> void:
	_play_at(sound("horn_%d" % (id % 4)), pos, -3.0, 1.0, 90.0, _rng.randf_range(0.25, 0.8))


func play_camera(pos: Vector3) -> void:
	_play_at(sound("camera"), pos, -4.0, 1.0, 25.0)


## Never more than a few screams at the same time.
func scream(pos: Vector3, female: bool) -> void:
	if _scream_t > 0.0:
		return
	_scream_t = _rng.randf_range(0.5, 1.1)
	_play_at(any("scream_f", 4) if female else any("scream_m", 3), pos, -5.0, _rng.randf_range(0.92, 1.1), 110.0)


## A car slides along a wall. Called every moment while it happens.
func scraping(strength: float) -> void:
	_scrape = maxf(_scrape, strength)


func horn(on: bool) -> void:
	if on and not horn_player.playing:
		horn_player.play()
	elif not on and horn_player.playing:
		horn_player.stop()


func _play_at(stream: AudioStream, pos: Vector3, db: float, pitch: float, reach := 250.0, cut := 0.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = 15.0
	p.max_distance = reach
	add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)
	if cut > 0.0:
		get_tree().create_timer(cut, false).timeout.connect(p.queue_free)


func play_click() -> void:
	_play_flat(click_stream, -6.0, 1.0)


func play_pickup() -> void:
	_play_flat(pickup_stream, -6.0, 1.0)


func _play_flat(stream: AudioStream, db: float, pitch: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)





func next_station() -> String:
	var s := station + 1
	if s >= STATIONS.size():
		s = -1
	_tune(s)
	return "Radio off" if s < 0 else STATIONS[s][0]


func station_name() -> String:
	return "" if station < 0 else "♪ " + STATIONS[station][0]


func _tune(s: int) -> void:
	station = s
	if s < 0 or _station_streams[s] == null:
		radio_player.stop()
		return
	_last_station = s
	var music: AudioStream = _station_streams[s]
	radio_player.stream = music

	var live := fmod(Time.get_ticks_msec() / 1000.0 + s * 37.0, music.get_length())
	radio_player.play(live)


func _update_radio(in_car: bool) -> void:
	if in_car and station < 0 and _last_station == -1:
		_tune(_rng.randi_range(0, STATIONS.size() - 1))
	elif in_car and not radio_player.playing and station >= 0:
		_tune(station)
	elif not in_car and radio_player.playing:
		radio_player.stop()


func play_splash(pos: Vector3) -> void:
	_play_at(splash_stream, pos, 4.0, _rng.randf_range(0.8, 1.0))





func _process(_delta: float) -> void:
	if game and game.city:
		var d: int = game.city.district_at(game.get_chase_target())
		for key in MIX:
			var p: AudioStreamPlayer = amb[key]
			p.volume_db = lerpf(p.volume_db, MIX[key][d], 1.0 - exp(-1.5 * _delta))
		var rp: AudioStreamPlayer = amb["rain"]
		rp.volume_db = lerpf(-60.0, -11.0, sqrt(rain_amount))
	var car = game.current_car if game else null
	var air = game.current_air if game else null
	_update_radio((car != null or air != null) and not game._dead)
	_update_footsteps(_delta)
	_scream_t = maxf(0.0, _scream_t - _delta)
	radio_player.volume_db = lerpf(radio_player.volume_db, lerpf(-9.0, -22.0, duck), 0.1)
	_update_near(_delta, car)
	_scrape = maxf(0.0, _scrape - _delta * 5.0)
	_level(_scrape_player, -60.0 if _scrape < 0.05 else lerpf(-20.0, -7.0, _scrape), 0.9 + 0.2 * _scrape)
	if air != null:
		_level(screech_player, -60.0, 1.0)
		_level(_tyre_player, -60.0, 1.0)
		_level(_wind_player, lerpf(-40.0, -10.0, clampf(air.velocity.length() / 60.0, 0.0, 1.0)), 1.0)
		_car_engine(null, _delta)
		_aircraft_engine(air)
		return
	if engine_player.playing:
		engine_player.stop()
	_car_engine(car, _delta)
	if car == null:
		for p: AudioStreamPlayer in [screech_player, _wind_player, _tyre_player]:
			_level(p, -60.0, 1.0)
		return
	var spd := absf(car.speed)
	var fast := clampf((spd - 12.0) / 30.0, 0.0, 1.0)
	_level(_wind_player, -60.0 if fast <= 0.0 else lerpf(-32.0, -13.0, fast), 0.8 + 0.5 * fast, 0.1)
	_level(_tyre_player, -60.0 if spd < 3.0 or not car.is_on_floor() else lerpf(-34.0, -17.0, clampf(spd / 30.0, 0.0, 1.0)), 0.7 + spd / 45.0, 0.2)
	var slip: float = car.slip
	_level(screech_player, -60.0 if slip < 0.12 else lerpf(-22.0, -6.0, slip), 0.86 + 0.22 * slip + 0.004 * spd)


## The car you drive. Four recordings of the engine at different speeds are mixed together.
func _car_engine(car, delta: float) -> void:
	var kind := ""
	if car != null:
		kind = car.engine_kind
	for k in _engines:
		if k != kind:
			for e in _engines[k].on + _engines[k].off:
				if e[1].playing:
					_level(e[1], -60.0, e[1].pitch_scale, 0.25)
	if car == null or car.health <= 0.0:
		if _engine_on:
			_engine_on = false
			for k in _engines:
				for e in _engines[k].on + _engines[k].off:
					e[1].stop()
		return
	if not _engine_on:
		_engine_on = true
		_rpm = 2600.0                        # the engine starts with a short roar
		_gear = 1
	var top := { "i4": 6100.0, "v8": 6600.0, "diesel": 4200.0 }[kind] as float
	var spd := absf(car.speed)
	var gears := [0.0, 11.0, 18.0, 26.0, 35.0, 50.0]
	_shift_t -= delta
	if _shift_t <= 0.0:
		if _gear < 5 and spd > gears[_gear] * 0.97:
			_gear += 1
			_shift_t = 0.22
		elif _gear > 1 and spd < gears[_gear - 1] * 0.72:
			_gear -= 1
			_shift_t = 0.12
	var gas: float = absf(car.throttle_in)
	var target := maxf(900.0, top * spd / gears[_gear])
	if gas > 0.0 and spd < 4.0:
		target = lerpf(2300.0, target, spd / 4.0)
	if car.slip > 0.4 and gas > 0.0:
		target = maxf(target, top * 0.75)
	if _shift_t > 0.0 and gas > 0.0:
		gas = 0.15
	_rpm = lerpf(_rpm, minf(target, top), 1.0 - exp(-(9.0 if target < _rpm else 12.0) * delta))
	_load = lerpf(_load, gas, 1.0 - exp(-14.0 * delta))
	var base := -10.0 if kind != "v8" else -8.5
	_mix(_engines[kind].on, _rpm, lerpf(0.30, 1.0, _load), base)
	_mix(_engines[kind].off, _rpm, (1.0 - _load) * 0.8 * clampf((_rpm - 1100.0) / 900.0, 0.0, 1.0), base)


func _mix(list: Array, rpm: float, vol: float, base: float) -> void:
	for i in list.size():
		var r: float = list[i][0]
		var w := 1.0
		if i > 0 and rpm < r:
			w = clampf(inverse_lerp(list[i - 1][0], r, rpm), 0.0, 1.0)
		elif i < list.size() - 1 and rpm > r:
			w = clampf(1.0 - inverse_lerp(r, list[i + 1][0], rpm), 0.0, 1.0)
		w = sqrt(w) * vol
		_level(list[i][1], -60.0 if w < 0.01 else linear_to_db(w) + base, rpm / r, 0.5)


## The closest traffic and police cars can be heard driving past.
func _update_near(delta: float, mine) -> void:
	_near_t -= delta
	if _near_t <= 0.0:
		_near_t = 0.35
		var ear: Vector3 = game.lod_pos
		var list := []
		for v in game.vehicles:
			if is_instance_valid(v) and v != mine and v.engine_runs():
				var d: float = v.global_position.distance_squared_to(ear)
				if d < 65.0 * 65.0:
					list.append([d, v])
		list.sort_custom(func(a, b): return a[0] < b[0])
		var want := list.slice(0, NEAR_ENGINES).map(func(e): return e[1])
		for n in _near:
			if n[1] != null and (not is_instance_valid(n[1]) or not n[1] in want):
				n[1] = null
				n[0].stop()
			elif n[1] != null:
				want.erase(n[1])
		for n in _near:
			if n[1] == null and not want.is_empty():
				n[1] = want.pop_front()
				n[0].stream = _loop(sound("engine_%s_2000" % n[1].engine_kind))
				n[0].global_position = n[1].global_position
				n[0].play(randf() * 0.8)
	for n in _near:
		if n[1] != null and is_instance_valid(n[1]):
			n[0].global_position = n[1].global_position + Vector3.UP * 0.6
			var s := absf(n[1].speed)
			n[0].pitch_scale = lerpf(n[0].pitch_scale, 0.5 + 0.9 * fposmod(s, 12.0) / 12.0 + s * 0.012, 0.12)
			n[0].volume_db = lerpf(n[0].volume_db, -13.0 if s < 1.0 else -6.0, 0.1)


func _aircraft_engine(air) -> void:
	if not engine_player.playing:
		engine_player.play()
		engine_playback = engine_player.get_stream_playback()
	if engine_playback == null:
		return
	var heli: bool = air.kind == 1
	var spin: float = air.rotor
	_rpm = lerpf(_rpm, (900.0 + 1700.0 * spin) if not heli else 300.0 * spin, 0.1)
	var frames := engine_playback.get_frames_available()
	for i in frames:
		_noise = lerpf(_noise, _rng.randf_range(-1.0, 1.0), 0.35)
		var v := 0.0
		if heli:
			_phase = fmod(_phase + (_rpm / 60.0) / RATE, 1.0)
			var slap := exp(-fmod(_phase * 4.0, 1.0) * 9.0)
			_phase2 = fmod(_phase2 + (1800.0 + 2400.0 * spin) / RATE, 1.0)
			v = _noise * slap * 1.4 * spin + sin(_phase2 * TAU) * 0.06 * spin + _noise * 0.08 * spin
		else:
			_phase = fmod(_phase + (_rpm / 60.0 * 3.0) / RATE, 1.0)
			var p := _phase * TAU
			v = (sin(p) * 0.5 + sin(p * 2.0) * 0.3 + signf(sin(p)) * 0.15) * (0.4 + 0.6 * spin) + _noise * 0.15 * spin
		engine_playback.push_frame(Vector2(v, v) * 0.32)


func _update_footsteps(delta: float) -> void:
	if game == null or game.current_car != null or game.player == null:
		return
	var pl: CharacterBody3D = game.player
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	if not pl.is_on_floor() or v < 1.0:
		_step_time = 0.1
		return
	_step_time -= delta
	if _step_time <= 0.0:
		_step_time = clampf(2.2 / v, 0.28, 0.6)
		var on_sand: bool = game.city.district_at(pl.global_position) == 3 and pl.global_position.z > 150.0
		_play_flat(step_streams[1 if on_sand else 0], -14.0 if v < 5.0 else -10.0, _rng.randf_range(0.85, 1.15))




func _wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


func _siren() -> AudioStreamWAV:

	var n := RATE * 3
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		var f := 650.0 + 550.0 * (0.5 - 0.5 * cos(t * TAU))
		ph += f / RATE
		var v := sin(ph * TAU) * 0.6 + sin(ph * TAU * 2.0) * 0.2
		s[i] = v * 0.7
	return _wav(s, true)







func _ambience() -> AudioStreamWAV:

	var n := RATE * 6
	var s := PackedFloat32Array()
	s.resize(n)
	var low := 0.0
	var lower := 0.0
	for i in n:
		var t := float(i) / n
		low = lerpf(low, _rng.randf_range(-1.0, 1.0), 0.02)
		lower = lerpf(lower, low, 0.05)
		var swell := 0.7 + 0.3 * sin(t * TAU * 2.0)
		s[i] = lower * 6.0 * swell
	return _wav(s, true)


func _gulls() -> AudioStreamWAV:

	var n := RATE * 9
	var s := PackedFloat32Array()
	s.resize(n)
	var wind := 0.0
	for i in n:
		wind = lerpf(wind, _rng.randf_range(-1.0, 1.0), 0.01)
		s[i] = wind * 0.6
	for call in 5:
		var start := _rng.randi_range(0, n - RATE)
		var calls := _rng.randi_range(2, 4)
		var base := _rng.randf_range(0.85, 1.15)
		var ph := 0.0
		for k in calls:
			var len := int(RATE * _rng.randf_range(0.18, 0.3))
			var off := start + k * int(RATE * 0.32)
			for j in len:
				if off + j >= n:
					break
				var t := float(j) / len
				var f := lerpf(1600.0, 750.0, t) * base * (1.0 + 0.04 * sin(t * 60.0))
				ph += f / RATE
				var env := sin(t * PI) * (0.35 if k == 0 else 0.25)
				s[off + j] += (sin(ph * TAU) + 0.4 * sin(ph * TAU * 2.0) + 0.2 * sin(ph * TAU * 3.0)) * env
	return _wav(s, true)


func _waves() -> AudioStreamWAV:

	var n := RATE * 8
	var s := PackedFloat32Array()
	s.resize(n)
	var a := 0.0
	var b := 0.0
	for i in n:
		var t := float(i) / n
		a = lerpf(a, _rng.randf_range(-1.0, 1.0), 0.08)
		b = lerpf(b, a, 0.15)
		var swell := pow(0.5 + 0.5 * sin(t * TAU * 2.0 - PI / 2), 2.0)
		s[i] = b * (0.25 + 1.6 * swell)
	return _wav(s, true)


func _birds() -> AudioStreamWAV:

	var n := RATE * 7
	var s := PackedFloat32Array()
	s.resize(n)
	for trill in 9:
		var start := _rng.randi_range(0, n - RATE / 2)
		var notes := _rng.randi_range(2, 6)
		var f0 := _rng.randf_range(2600.0, 4200.0)
		var ph := 0.0
		for k in notes:
			var len := int(RATE * _rng.randf_range(0.04, 0.08))
			var off := start + k * int(RATE * 0.09)
			for j in len:
				if off + j >= n:
					break
				var t := float(j) / len
				ph += (f0 + 1200.0 * t) / RATE
				s[off + j] += sin(ph * TAU) * sin(t * PI) * 0.3
	return _wav(s, true)


func _rain() -> AudioStreamWAV:
	var n := RATE * 4
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var w := _rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, 0.35)
		s[i] = (w - lp) * 0.5 + lp * 0.3
		if _rng.randf() < 0.002:
			s[i] += _rng.randf_range(-0.6, 0.6)
	return _wav(s, true)


func _splash() -> AudioStreamWAV:
	var n := int(RATE * 1.2)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), lerpf(0.6, 0.05, t))
		s[i] = lp * exp(-t * 4.0) * 1.6
	return _wav(s, false)




func _click() -> AudioStreamWAV:
	var n := int(RATE * 0.05)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(t * TAU * 2400.0) * 0.5 + _rng.randf_range(-0.4, 0.4)) * exp(-t * 300.0)
	return _wav(s, false)


func _pickup() -> AudioStreamWAV:
	var n := int(RATE * 0.35)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var f := 880.0 if t < 0.1 else 1320.0
		s[i] = (sin(t * TAU * f) + 0.3 * sin(t * TAU * f * 2.0)) * exp(-fmod(t, 0.1) * 8.0) * exp(-t * 4.0) * 0.4
	return _wav(s, false)



func _step(sand: bool) -> AudioStreamWAV:
	var n := int(RATE * 0.12)
	var s := PackedFloat32Array()
	s.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var white := _rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.08 if not sand else 0.3)
		var thump := sin(t * TAU * 90.0) * exp(-t * 60.0) * (0.8 if not sand else 0.3)
		s[i] = (low * (1.4 if not sand else 0.8) + thump) * exp(-t * (40.0 if not sand else 25.0))
	return _wav(s, false)
