extends Node3D



const SECONDS_PER_HOUR := 30.0

var game: Node
var hour := 17.0
var night := 0.0
var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var quality := 1
const QUALITY_NAMES := ["Low", "Medium", "High", "Ultra"]
const WEATHER_NAMES := ["Clear", "Cloudy", "Rain", "Fog"]

const WEATHER_MIX := [[0.0, 0.0, 0.0], [1.0, 0.0, 0.15], [1.0, 1.0, 0.35], [0.6, 0.0, 1.0]]
var weather := 0
var clouds := 0.0
var rain := 0.0
var fog := 0.0
var wet := 0.0
var _weather_hours := 5.0
var _rain_fx: GPUParticles3D
var _rng := RandomNumberGenerator.new()


const KEYS := [
	[0.0, Color(0.01, 0.015, 0.04), Color(0.04, 0.05, 0.09), Color(0.6, 0.7, 1.0), 0.0],
	[5.0, Color(0.02, 0.03, 0.08), Color(0.12, 0.1, 0.14), Color(1.0, 0.5, 0.3), 0.0],
	[6.5, Color(0.2, 0.3, 0.55), Color(0.95, 0.55, 0.35), Color(1.0, 0.62, 0.38), 1.0],
	[9.0, Color(0.26, 0.48, 0.84), Color(0.8, 0.86, 0.92), Color(1.0, 0.96, 0.89), 1.9],
	[16.0, Color(0.26, 0.48, 0.84), Color(0.84, 0.85, 0.88), Color(1.0, 0.92, 0.8), 1.85],
	[18.5, Color(0.2, 0.32, 0.5), Color(1.0, 0.63, 0.34), Color(1.0, 0.62, 0.35), 1.35],
	[19.2, Color(0.11, 0.14, 0.3), Color(0.72, 0.36, 0.28), Color(1.0, 0.42, 0.25), 0.25],
	[20.0, Color(0.04, 0.05, 0.14), Color(0.25, 0.15, 0.2), Color(1.0, 0.4, 0.3), 0.0],
	[24.0, Color(0.01, 0.015, 0.04), Color(0.04, 0.05, 0.09), Color(0.6, 0.7, 1.0), 0.0],
]


func _ready() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sun_angle_max = 20.0
	sky_mat.sun_curve = 0.1

	var clouds := NoiseTexture2D.new()
	clouds.width = 1024
	clouds.height = 512
	clouds.seamless = true
	var n := FastNoiseLite.new()
	n.frequency = 0.006
	n.fractal_octaves = 5
	clouds.noise = n
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0, 0, 0, 0))
	ramp.set_offset(0, 0.5)
	ramp.set_color(1, Color(1, 1, 1, 1))
	ramp.set_offset(1, 0.85)
	clouds.color_ramp = ramp
	sky_mat.sky_cover = clouds
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_density = 0.0025
	env.fog_aerial_perspective = 0.6
	env.fog_sky_affect = 0.3
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12


	var grade := Gradient.new()
	grade.set_color(0, Color(0.015, 0.01, 0.0))
	grade.set_color(1, Color(1.0, 0.98, 0.94))
	grade.add_point(0.5, Color(0.53, 0.5, 0.47))
	var gt := GradientTexture1D.new()
	gt.gradient = grade
	gt.width = 256
	env.adjustment_color_correction = gt
	env.ambient_light_color = Color(0.78, 0.72, 0.64)
	env.ambient_light_sky_contribution = 0.55
	env.fog_sun_scatter = 0.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_blur = 1.5
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.light_energy = 0.18
	moon.shadow_enabled = false
	moon.rotation_degrees = Vector3(-60, 140, 0)
	add_child(moon)
	_rain_fx = GPUParticles3D.new()
	_rain_fx.amount = 3000
	_rain_fx.lifetime = 0.9
	_rain_fx.local_coords = false
	_rain_fx.emitting = false
	_rain_fx.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(28, 1, 28)
	pm.direction = Vector3(0.05, -1, 0)
	pm.spread = 2.0
	pm.initial_velocity_min = 24.0
	pm.initial_velocity_max = 30.0
	pm.gravity = Vector3(0, -12, 0)
	_rain_fx.process_material = pm
	var drop := BoxMesh.new()
	drop.size = Vector3(0.015, 0.55, 0.015)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.75, 0.8, 0.9, 0.35)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = dm
	_rain_fx.draw_pass_1 = drop
	add_child(_rain_fx)
	_rng.randomize()
	apply_quality(quality)
	get_window().size_changed.connect(_restart_fit)
	_update(0.0)



func cycle_weather() -> String:
	set_weather((weather + 1) % WEATHER_NAMES.size())
	return WEATHER_NAMES[weather]


func set_weather(w: int) -> void:
	weather = w
	_weather_hours = _rng.randf_range(4.0, 8.0)


func _update_weather(delta: float) -> void:
	_weather_hours -= delta / SECONDS_PER_HOUR
	if _weather_hours <= 0.0:
		var r := _rng.randf()
		set_weather(0 if r < 0.5 else (1 if r < 0.75 else (2 if r < 0.9 else 3)))
	var mix: Array = WEATHER_MIX[weather]
	var k := 1.0 - exp(-0.35 * delta)
	clouds = lerpf(clouds, mix[0], k)
	rain = lerpf(rain, mix[1], k)
	fog = lerpf(fog, mix[2], k)
	if rain > 0.3:
		wet = minf(1.0, wet + delta * 0.12)
	else:
		wet = maxf(0.0, wet - delta * 0.015)


var _acc := 0.0


func _process(delta: float) -> void:
	_watch_fps()
	_acc += delta
	if _acc >= 0.2:
		_update(_acc)
		_acc = 0.0
	if game and game.camera:
		_rain_fx.global_position = game.camera.global_position + Vector3(0, 16, 0)


func skip_hours(h: float) -> void:
	hour = fmod(hour + h, 24.0)


func time_text() -> String:
	return "%02d:%02d" % [int(hour), int(fmod(hour, 1.0) * 60.0)]


func _update(delta: float) -> void:
	hour = fmod(hour + delta / SECONDS_PER_HOUR, 24.0)
	_update_weather(delta)
	var a: Array = KEYS[0]
	var b: Array = KEYS[1]
	for i in KEYS.size() - 1:
		if hour >= KEYS[i][0] and hour <= KEYS[i + 1][0]:
			a = KEYS[i]
			b = KEYS[i + 1]
	var t := inverse_lerp(a[0], b[0], hour)
	var top: Color = a[1].lerp(b[1], t)
	var horizon: Color = a[2].lerp(b[2], t)
	var grey := Color(0.42, 0.44, 0.47) * (top.v + horizon.v + 0.15)
	top = top.lerp(grey, clouds * 0.75)
	horizon = horizon.lerp(grey * 1.2, clouds * 0.6 + fog * 0.3)
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_horizon_color = horizon
	sky_mat.ground_bottom_color = top * 0.4
	sky_mat.sky_cover_modulate = Color(horizon.lerp(Color.WHITE, 0.5), 0.9)


	var day_t := clampf(inverse_lerp(6.0, 19.0, hour), 0.0, 1.0)
	var elevation := sin(day_t * PI) * 70.0
	sun.rotation_degrees = Vector3(-maxf(elevation, 2.0), lerpf(-100.0, 100.0, day_t), 0)
	sun.light_color = a[3].lerp(b[3], t)
	sun.light_energy = lerpf(a[4], b[4], t)
	sun.visible = sun.light_energy > 0.01

	night = clampf(1.0 - sun.light_energy / 0.6, 0.0, 1.0)
	sun.light_energy *= 1.0 - 0.65 * clouds
	sky_mat.sky_cover_modulate.a = 0.9 + 0.1 * clouds
	moon.visible = night > 0.3
	# 0 with the sun high, 1 when it is near the horizon: longer, warmer light and cooler shade.
	var dusk := (1.0 - clampf(elevation / 35.0, 0.0, 1.0)) * (1.0 - night)
	env.ambient_light_energy = lerpf(0.9, 0.4, night)
	env.background_energy_multiplier = lerpf(1.0, 0.6, night)
	env.fog_light_color = horizon
	env.fog_density = 0.0014 + 0.006 * rain + 0.02 * fog
	env.fog_aerial_perspective = lerpf(0.6, 0.1, fog)
	env.ambient_light_energy *= 1.0 - 0.15 * clouds
	var shade := Color(0.7, 0.72, 0.77).lerp(Color(0.64, 0.66, 0.72), dusk)
	env.ambient_light_color = shade.lerp(Color(0.42, 0.47, 0.6), maxf(night, clouds * 0.7))
	env.fog_sun_scatter = lerpf(0.05, 0.3, dusk)
	env.glow_intensity = lerpf(0.5, 0.85, night)
	_update_haze()
	env.ambient_light_sky_contribution = lerpf(0.55, 0.9, night)
	if game:
		var cam_pos: Vector3 = game.camera.global_position if game.camera else Vector3.ZERO
		_rain_fx.global_position = cam_pos + Vector3(0, 16, 0)
		_rain_fx.emitting = rain > 0.35
		_rain_fx.amount_ratio = clampf(rain, 0.0, 1.0)
		game.mats.set_wet(wet)
		game.city.set_wet(wet)
		if game.audio:
			game.audio.rain_amount = rain
	env.tonemap_exposure = lerpf(1.3 + 0.2 * dusk, 1.65, night)
	if game:
		game.mats.set_night(night)
		get_tree().call_group("night_lights", "set_night", night)


func cycle_quality() -> String:
	apply_quality((quality + 1) % QUALITY_NAMES.size())
	return QUALITY_NAMES[quality]




func apply_quality(q: int) -> void:
	quality = q
	var ultra := q >= 3
	env.ssao_enabled = q >= 2
	env.ssao_radius = 1.5
	env.ssao_intensity = 1.8 if ultra else 1.5
	env.ssr_enabled = q >= 2
	env.ssr_max_steps = 56 if ultra else 28
	env.ssil_enabled = q >= 2
	env.glow_enabled = q >= 1
	if q >= 2:
		RenderingServer.environment_set_ssao_quality(
				RenderingServer.ENV_SSAO_QUALITY_MEDIUM if ultra else RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_ssil_quality(
				RenderingServer.ENV_SSIL_QUALITY_MEDIUM if ultra else RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 4 if ultra else 2, 50.0, 300.0)
		RenderingServer.environment_set_ssr_half_size(not ultra)

	# Global illumination is the most expensive effect, so only Ultra gets it.
	env.sdfgi_enabled = ultra
	if ultra:
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = 0.4
		env.sdfgi_use_occlusion = false
		env.sdfgi_read_sky_light = true
		env.sdfgi_bounce_feedback = 0.4
		RenderingServer.gi_set_use_half_resolution(true)
		RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_8)
		RenderingServer.environment_set_sdfgi_frames_to_update_light(RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_8_FRAMES)

	# The sky only changes a few times per second, so its reflections are rebuilt over several
	# frames. Realtime mode rebuilt all of them in one frame, which caused stutter on High.
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky.radiance_size = [Sky.RADIANCE_SIZE_64, Sky.RADIANCE_SIZE_128, Sky.RADIANCE_SIZE_128, Sky.RADIANCE_SIZE_256][q]

	sun.shadow_enabled = q >= 1
	sun.directional_shadow_max_distance = [40.0, 70.0, 150.0, 250.0][q]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# Ultra reaches further with the same atlas, so its near splits are tighter to stay sharp.
	sun.directional_shadow_split_1 = 0.06 if ultra else 0.1
	sun.directional_shadow_split_2 = 0.17 if ultra else 0.2
	sun.directional_shadow_split_3 = 0.45 if ultra else 0.5
	RenderingServer.directional_shadow_atlas_set_size(4096 if q >= 2 else 2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
			RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if ultra else RenderingServer.SHADOW_QUALITY_SOFT_LOW)

	ease_step = 0
	_restart_fit()
	_update_haze()
	if game and game.has_method("on_quality_changed"):
		game.on_quality_changed(q)


# ---------------------------------------------------------------- full screen without lag
# A big window has many more pixels than a small one. The 3D picture is drawn with a limited number
# of pixels and then enlarged, so full screen stays about as fast as a window. Text stays sharp.
# If the game is still slow, it finds out why. A busy graphics card: heavy effects go first and sharpness
# goes last. A busy processor: fewer cars and people. Everything is written to user://perf_log.txt.
const SCALE := [0.75, 1.0, 0.67, 0.77]                  # the most for every quality level
const PIXELS := [0.8e6, 1.3e6, 1.0e6, 1.4e6]
const FEWEST_PIXELS := 0.7e6
const MIN_FPS := 52.0
const EASE_MAX := 4      # 1: no reflections and bounce light, 2: no haze, simpler shadows and materials, 3 and 4: fewer pixels
var ease_step := 0
var _fit_t := 0
var _fit_frames := 0
var _fit_gpu := 0.0
var _fit_slow := 0
var _log: FileAccess


func _restart_fit() -> void:
	_fit_t = Time.get_ticks_msec() + 5000               # wait until everything is loaded
	_fit_slow = 0
	_fit_screen()


func _fit_screen() -> void:
	var vp := get_viewport()
	var size := Vector2(get_window().size)
	var px := size.x * size.y
	if px < 1000.0:                                     # minimised
		return
	var budget: float = PIXELS[quality] * [1.0, 1.0, 1.0, 0.8, 0.65][ease_step]
	var want: float = minf(SCALE[quality], sqrt(maxf(budget, FEWEST_PIXELS) / px))
	# FSR 2 upscales and removes jagged edges by itself, so FXAA stays off with it. Its cost grows with
	# the size of the screen, so very big screens and slow graphics cards use the cheaper FSR 1.
	var fsr2: bool = quality >= 2 and px < 4.2e6 and ease_step < 2
	var mode := Viewport.SCALING_3D_MODE_BILINEAR if want > 0.99 else Viewport.SCALING_3D_MODE_FSR
	if fsr2:
		mode = Viewport.SCALING_3D_MODE_FSR2
	if vp.scaling_3d_mode != mode:
		vp.scaling_3d_mode = mode
	if absf(vp.scaling_3d_scale - want) > 0.005:
		vp.scaling_3d_scale = want
	vp.fsr_sharpness = 0.4 if quality >= 2 else 0.2
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if fsr2 else Viewport.SCREEN_SPACE_AA_FXAA


func _ease() -> void:
	if ease_step >= 1:
		env.ssr_enabled = false
		env.ssil_enabled = false
		env.sdfgi_enabled = false
	if ease_step >= 2:
		env.ssao_enabled = false
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = minf(sun.directional_shadow_max_distance, 70.0)
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
		if game:
			game.mats.set_surface_detail(false)
		_update_haze()
	_fit_screen()


## Every two seconds: is the game fast enough, and if not, what is slowing it down?
func _watch_fps() -> void:
	var now := Time.get_ticks_msec()
	if now < _fit_t:
		_fit_frames = 0
		_fit_gpu = 0.0
		return
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	_fit_frames += 1
	_fit_gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	if now - _fit_t < 2000:
		return
	var frame := float(now - _fit_t) / _fit_frames
	var gpu := _fit_gpu / _fit_frames
	_fit_t = now
	_fit_frames = 0
	_fit_gpu = 0.0
	if get_window().has_focus() and gpu > 0.0 and frame < 600.0:       # loading pauses do not count
		_judge(1000.0 / frame, gpu, RenderingServer.viewport_get_measured_render_time_cpu(rid))


func _judge(fps: float, gpu: float, draw_cpu: float) -> void:
	var did := ""
	_fit_slow = _fit_slow + 1 if fps < MIN_FPS else 0
	if _fit_slow >= 2:                                  # slow for four seconds, not just one hiccup
		_fit_slow = 0
		if gpu > 0.7 * 1000.0 / fps:
			if ease_step < EASE_MAX:
				ease_step = 3 if quality < 2 and ease_step < 3 else ease_step + 1
				_ease()
				did = "graphics step %d" % ease_step
		elif game and game.crowd > 0.45:
			game.set_crowd(game.crowd - 0.2)
			did = "crowd %.1f" % game.crowd
		if did != "":
			_fit_t += 700                               # the change itself takes a moment
	if _log == null:
		_log = FileAccess.open("user://perf_log.txt", FileAccess.WRITE)
		if _log:
			_log.store_line("%s, screen %s at %.0f Hz" % [RenderingServer.get_video_adapter_name(), DisplayServer.screen_get_size(), DisplayServer.screen_get_refresh_rate()])
	if _log and _log.get_length() < 200000:
		_log.store_line("%4ds  fps %3.0f  gpu %4.1f ms  draw cpu %4.1f ms  logic max %4.1f + %4.1f ms  calls %d  tris %dk  window %s  scale %.2f  %s  ease %d  crowd %.1f  %s" % [
			Time.get_ticks_msec() / 1000, fps, gpu, draw_cpu, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, get_window().size, get_viewport().scaling_3d_scale,
			QUALITY_NAMES[quality], ease_step, game.crowd if game else 1.0, did])
		_log.flush()


# Volumetric haze makes light beams visible. It is switched off whenever the air is clear
# (a dry day), where it costs time without being noticeable.
func _update_haze() -> void:
	var low_sun := clampf(1.0 - sun.light_energy / 1.6, 0.0, 1.0)
	var density := 0.002 * maxf(low_sun, night) + 0.007 * rain + 0.011 * fog
	env.volumetric_fog_enabled = quality >= 2 and ease_step < 2 and density > 0.0004
	env.volumetric_fog_density = density
	env.volumetric_fog_anisotropy = 0.5
	env.volumetric_fog_ambient_inject = lerpf(0.6, 0.2, night)
