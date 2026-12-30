extends Node3D

## Everything that makes actions feel strong: smoke, fire, sparks, skid marks, broken parts, bullet
## trails, and a short slow motion on big hits. Nodes are kept and used again, so it stays fast.

const SKIDS := 1400
const BITS := 22
const SMOKE := preload("res://textures/fx/smoke.png")
const FIRE := preload("res://textures/fx/fire.png")
const SKID := preload("res://textures/fx/skid.png")

static var _mats := {}

var game: Node
var _skids: MultiMesh
var _skid_i := 0
var _pools := {}
var _bits: Array[RigidBody3D] = []
var _bit_i := 0
var _bit_mats := {}
var _trails: Array = []
var _slow_until := 0
var _slow := 1.0
var _light: OmniLight3D
var _light_fall := 1.0


## Smoke and fire pictures that always look at the camera. "soft" fades where the smoke touches a wall.
static func puff_material(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.particles_anim_h_frames = 4
	m.particles_anim_v_frames = 4
	m.particles_anim_loop = false
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 0.5
	m.disable_receive_shadows = true
	if kind == "fire":
		m.albedo_texture = FIRE
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.emission_enabled = false
		m.albedo_color = Color(0.95, 0.80, 0.66)
	else:
		m.albedo_texture = SMOKE
	_mats[kind] = m
	return m


## One particle cloud. c0 is the colour, alpha is how thick it is.
static func cloud(kind: String, amount: int, life: float, size0: float, size1: float, c: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.direction = Vector3.UP
	p.gravity = Vector3(0, 0.5, 0)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -25.0
	p.angular_velocity_max = 25.0
	p.anim_offset_min = 0.0
	p.anim_offset_max = 1.0
	p.scale_amount_min = size1 * 0.75
	p.scale_amount_max = size1 * 1.25
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, clampf(size0 / size1, 0.05, 1.0)))
	sc.add_point(Vector2(0.35, 0.65 if size0 < size1 else 0.9))
	sc.add_point(Vector2(1.0, 1.0 if size0 < size1 else 0.4))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.45, 1.0])
	g.colors = PackedColorArray([Color(c, 0.0), c, Color(c, c.a * 0.6), Color(c, 0.0)])
	p.color_ramp = g
	var q := QuadMesh.new()
	q.material = puff_material(kind)
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return p


## Short bright lines that fly away.
static func spark_cloud(amount: int, life: float, speed: float, length := 0.22) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.spread = 55.0
	p.initial_velocity_min = speed * 0.25
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.0, 0)
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1))
	sc.add_point(Vector2(1, 0.1))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.95, 0.75), Color(1.0, 0.62, 0.2), Color(0.8, 0.16, 0.02)])
	p.color_ramp = g
	var b := BoxMesh.new()
	b.size = Vector3(0.014, length, 0.014)
	if not _mats.has("spark"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color(4.0, 3.6, 3.0)
		_mats["spark"] = m
	b.material = _mats["spark"]
	p.mesh = b
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return p


func _ready() -> void:
	_skids = MultiMesh.new()
	_skids.transform_format = MultiMesh.TRANSFORM_3D
	_skids.use_colors = true
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.albedo_texture = SKID
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.75
	m.texture_repeat = false
	m.render_priority = -1
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 110.0
	m.distance_fade_max_distance = 70.0
	q.material = m
	_skids.mesh = q
	_skids.instance_count = SKIDS
	for i in SKIDS:
		_skids.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
		_skids.set_instance_color(i, Color(1, 1, 1, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _skids
	mi.custom_aabb = AABB(Vector3(-600, -60, -600), Vector3(1200, 200, 1200))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)

	_pool("sparks", 5, func(): return spark_cloud(34, 0.55, 9.0))
	_pool("scrape", 3, func(): return spark_cloud(12, 0.4, 7.0, 0.16))
	_pool("bullet", 6, func(): return spark_cloud(10, 0.3, 6.0, 0.1))
	_pool("dust", 6, func(): return _burst(cloud("smoke", 9, 0.9, 0.15, 0.9, Color(0.62, 0.58, 0.52, 0.55)), 1.6, 60.0))
	_pool("hitdust", 4, func(): return _burst(cloud("smoke", 16, 1.5, 0.5, 2.4, Color(0.6, 0.58, 0.55, 0.4)), 2.6, 80.0))
	_pool("fireball", 3, func(): return _burst(cloud("fire", 26, 0.95, 1.2, 5.2, Color(1, 1, 1, 0.95)), 7.5, 75.0))
	_pool("blast", 3, func(): return _burst(cloud("smoke", 30, 4.2, 1.6, 7.5, Color(0.13, 0.12, 0.12, 0.8)), 6.0, 60.0))
	_pool("embers", 3, func(): return spark_cloud(60, 1.5, 17.0, 0.3))
	_pool("glass", 3, func(): return _shards())
	_pool("puff", 4, func(): return _burst(cloud("smoke", 7, 2.2, 0.06, 0.55, Color(0.85, 0.85, 0.86, 0.35)), 0.6, 25.0))

	_light = OmniLight3D.new()
	_light.omni_range = 30.0
	_light.light_color = Color(1.0, 0.62, 0.28)
	_light.visible = false
	add_child(_light)


static func _burst(p: CPUParticles3D, speed: float, spread: float) -> CPUParticles3D:
	p.one_shot = true
	p.explosiveness = 0.9
	p.spread = spread
	p.initial_velocity_min = speed * 0.2
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.5
	p.damping_max = speed * 0.9
	return p


static func _shards() -> CPUParticles3D:
	var p := spark_cloud(26, 0.8, 6.5, 0.03)
	p.particle_flag_align_y = false
	p.angle_max = 360.0
	p.angular_velocity_max = 600.0
	p.color_ramp = null
	var b := PrismMesh.new()
	b.size = Vector3(0.045, 0.045, 0.006)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.88, 0.9)
	m.metallic = 0.5
	m.roughness = 0.08
	b.material = m
	p.mesh = b
	return p


func _pool(key: String, n: int, make: Callable) -> void:
	var list := []
	for i in n:
		var p: Node = make.call()
		add_child(p)
		list.append(p)
	_pools[key] = [0, list]


## Starts the next free cloud of this kind.
func burst(key: String, pos: Vector3, dir := Vector3.UP) -> void:
	if pos.distance_squared_to(game.lod_pos) > 130.0 * 130.0:
		return
	var pool: Array = _pools[key]
	var p: CPUParticles3D = pool[1][pool[0]]
	pool[0] = (int(pool[0]) + 1) % pool[1].size()
	p.global_position = pos
	p.direction = dir
	p.restart()
	p.emitting = true


# ---------------------------------------------------------------- skid marks

## One short piece of tyre mark from a to b. "n" is the way the road points up.
func skid(a: Vector3, b: Vector3, n: Vector3, strength: float, width := 0.23) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.02 or l > 3.0:
		return
	d /= l
	var x := n.cross(d).normalized()
	var basis_ := Basis(x * width, n, x.cross(n) * (l + 0.05))
	_skids.set_instance_transform(_skid_i, Transform3D(basis_, (a + b) * 0.5 + n * 0.022))
	_skids.set_instance_color(_skid_i, Color(1, 1, 1, clampf(strength, 0.0, 1.0) * 0.8))
	# The oldest marks fade away before their place is used again.
	var old := (_skid_i + 60) % SKIDS
	_skids.set_instance_color(old, Color(1, 1, 1, _skids.get_instance_color(old).a * 0.45))
	_skids.set_instance_color((_skid_i + 1) % SKIDS, Color(1, 1, 1, 0))
	_skid_i = (_skid_i + 1) % SKIDS


# ---------------------------------------------------------------- crashes

## Called for every crash near the player. "n" points away from the wall or the other car.
func crash(pos: Vector3, n: Vector3, impact: float, paint: Color, push: Vector3) -> void:
	if pos.distance_squared_to(game.lod_pos) > 100.0 * 100.0:
		return
	var dir := (n + Vector3.UP * 0.5).normalized()
	burst("sparks", pos, dir)
	if impact > 7.0:
		burst("hitdust", pos, dir)
	if impact > 11.0:
		burst("glass", pos + Vector3.UP * 0.4, dir)
	for i in clampi(int((impact - 6.0) / 2.2), 0, 7):
		_bit(pos + Vector3(randf_range(-0.4, 0.4), randf_range(0.0, 0.4), randf_range(-0.4, 0.4)),
			n * randf_range(1.0, 3.5) + push * randf_range(0.2, 0.6) + Vector3(randf_range(-2, 2), randf_range(1.5, 4.5), randf_range(-2, 2)), paint)


## A piece of the car that falls on the road and rolls away.
func _bit(pos: Vector3, v: Vector3, paint: Color) -> void:
	var b: RigidBody3D
	if _bits.size() < BITS:
		b = RigidBody3D.new()
		b.collision_layer = 0
		b.collision_mask = 1
		b.mass = 1.5
		b.continuous_cd = true
		b.angular_damp = 1.5
		var size: Vector3 = [Vector3(0.55, 0.035, 0.14), Vector3(0.2, 0.12, 0.05), Vector3(0.3, 0.02, 0.26),
			Vector3(0.12, 0.03, 0.09), Vector3(0.7, 0.05, 0.06)][_bits.size() % 5] * randf_range(0.7, 1.15)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		var pm: PrimitiveMesh
		if _bits.size() % 5 in [1, 3]:
			pm = PrismMesh.new()
			(pm as PrismMesh).left_to_right = 0.2
			(pm as PrismMesh).size = size
		else:
			pm = BoxMesh.new()
			(pm as BoxMesh).size = size
		mi.mesh = pm
		mi.name = "M"
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_end = 60.0
		b.add_child(mi)
		b.set_meta("k", _bits.size())
		add_child(b)
		_bits.append(b)
	else:
		b = _bits[_bit_i]
		_bit_i = (_bit_i + 1) % BITS
	var k: int = b.get_meta("k")
	(b.get_node("M") as MeshInstance3D).material_override = _bit_mat(paint if k % 3 != 1 else Color(0.03, 0.03, 0.035))
	b.freeze = false
	b.visible = true
	b.global_transform = Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, 0)), pos)
	b.linear_velocity = v
	b.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
	b.set_meta("t", Time.get_ticks_msec() + 14000)


func _bit_mat(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _bit_mats.has(key):
		if _bit_mats.size() > 40:
			_bit_mats.clear()
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.35
		m.metallic = 0.3
		_bit_mats[key] = m
	return _bit_mats[key]


func explosion(pos: Vector3) -> void:
	burst("fireball", pos + Vector3.UP * 0.8)
	burst("blast", pos + Vector3.UP * 1.2)
	burst("embers", pos + Vector3.UP * 0.8)
	burst("glass", pos + Vector3.UP)
	for i in 8:
		_bit(pos + Vector3.UP, Vector3(randf_range(-9, 9), randf_range(5, 12), randf_range(-9, 9)), Color(0.05, 0.045, 0.04))
	_light.global_position = pos + Vector3.UP * 2.0
	_light.light_energy = 14.0
	_light_fall = 14.0
	_light.visible = true


# ---------------------------------------------------------------- bullets

func bullet_hit(pos: Vector3, n: Vector3, metal: bool) -> void:
	burst("bullet" if metal else "dust", pos + n * 0.03, n)


## A bright line that shows for a moment where the bullet went.
func trail(from: Vector3, to: Vector3) -> void:
	var d := to - from
	var l := d.length()
	if l < 3.0:
		return
	var t: Array
	for e in _trails:
		if e[1] <= 0.0:
			t = e
			break
	if t.is_empty():
		if _trails.size() >= 12:
			return
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.018, 0.018, 1.0)
		mi.mesh = b
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(2.4, 1.9, 1.1, 0.55)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(mi)
		t = [mi, 0.0, Vector3.ZERO, Vector3.ZERO, 0.0]
		_trails.append(t)
	t[1] = 1.0
	t[2] = from
	t[3] = d / l
	t[4] = l
	t[0].visible = true
	_move_trail(t, 0.0)


func _move_trail(t: Array, delta: float) -> void:
	# The streak is 7 m long and flies 320 m in a second.
	var gone: float = (1.0 - float(t[1])) * 1000.0 + delta * 320.0
	t[1] = 1.0 - gone / 1000.0
	var a := minf(gone, t[4])
	var b := minf(gone + 7.0, t[4])
	if b - a < 0.05:
		t[1] = 0.0
		t[0].visible = false
		return
	var dir: Vector3 = t[3]
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	(t[0] as Node3D).global_transform = Transform3D(Basis.looking_at(dir, up).scaled_local(Vector3(1, 1, b - a)), t[2] + dir * (a + b) * 0.5)


# ---------------------------------------------------------------- slow motion

## Time runs slower for a short moment, so a big hit is easy to see and feel.
func slow_motion(speed: float, seconds: float) -> void:
	if game.hud and game.hud.wheel_open:
		return
	_slow = speed
	_slow_until = Time.get_ticks_msec() + int(seconds * 1000.0)
	Engine.time_scale = speed


func _process(delta: float) -> void:
	if _slow_until > 0:
		if game.hud.wheel_open:
			_slow_until = 0
		elif Time.get_ticks_msec() >= _slow_until:
			Engine.time_scale = minf(1.0, Engine.time_scale + 0.12)
			if Engine.time_scale >= 1.0:
				_slow_until = 0
	if _light.visible:
		_light.light_energy -= _light_fall * delta
		if _light.light_energy <= 0.0:
			_light.visible = false
	for t in _trails:
		if t[1] > 0.0:
			_move_trail(t, delta)
	# Smoke is bright in the day and dark at night.
	var day: float = 1.0 - (game.sky.night if game.sky else 0.0)
	var c := lerpf(0.16, 0.92, day)
	puff_material("smoke").albedo_color = Color(c, c, c * 1.02)
	var now := Time.get_ticks_msec()
	for b in _bits:
		if b.visible and now > int(b.get_meta("t")):
			b.visible = false
			b.freeze = true
