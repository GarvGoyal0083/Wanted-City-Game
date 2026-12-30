extends CanvasLayer




const Layout := preload("res://scripts/city_layout.gd")

var game: Node
var money_label: Label
var stars: StarBar
var objective_label: Label
var timer_label: Label
var prompt_label: Label
var speed_label: Label
var big_title: Label
var big_sub: Label
var toast_label: Label
var minimap: Minimap
var health_bar: ProgressBar
var armour_bar: ProgressBar
var weapon_label: Label
var weapon_panel: WeaponPanel
var feed: KillFeed
var notes: Notifications
var map_frame: Panel
var map_overlay: MapOverlay
var help_label: Label
var _help_time := 30.0
var crosshair: Crosshair
var wheel: WeaponWheel
var wheel_open := false
var damage_flash: TextureRect
var district_label: Label
var _district_time := 0.0
var _big_time := 0.0
var _toast_time := 0.0
var fps_label: Label
var _fps_time := 0.0


func _ready() -> void:
	help_label = _label(14, Vector2.ZERO)
	help_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	help_label.offset_left = -330
	help_label.offset_right = 470
	help_label.offset_top = -48
	help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_label.text = "WASD move  Mouse look  Shift sprint  Space jump/handbrake  C crouch  E car/shop  Click shoot  Right-click aim  R reload  V first person  Tab/Q/1-4 weapon  N radio  T time  F1 graphics  F2 weather  F3 FPS  F4 help  F5 FPS limit"
	help_label.modulate = Color(1, 1, 1, 0.8)

	money_label = _label(30, Vector2.ZERO)
	money_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	money_label.offset_left = -320
	money_label.offset_top = 10
	money_label.offset_right = -20
	money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money_label.add_theme_color_override("font_color", Color(0.5, 1.0, 0.5))

	stars = StarBar.new()
	stars.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stars.offset_left = -200
	stars.offset_top = 52
	stars.offset_right = -20
	stars.offset_bottom = 84
	add_child(stars)

	objective_label = _label(20, Vector2.ZERO)
	objective_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	objective_label.offset_left = -290
	objective_label.offset_right = 290
	objective_label.offset_top = 18
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_color_override("font_color", Color(1, 0.9, 0.5))

	timer_label = _label(30, Vector2.ZERO)
	timer_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	timer_label.offset_left = -100
	timer_label.offset_right = 100
	timer_label.offset_top = 74
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	big_title = _label(56, Vector2.ZERO)
	big_title.set_anchors_preset(Control.PRESET_CENTER)
	big_title.offset_left = -500
	big_title.offset_right = 500
	big_title.offset_top = -140
	big_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_sub = _label(22, Vector2.ZERO)
	big_sub.set_anchors_preset(Control.PRESET_CENTER)
	big_sub.offset_left = -500
	big_sub.offset_right = 500
	big_sub.offset_top = -65
	big_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	toast_label = _label(24, Vector2.ZERO)
	toast_label.set_anchors_preset(Control.PRESET_CENTER)
	toast_label.offset_left = -400
	toast_label.offset_right = 400
	toast_label.offset_top = 60
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	prompt_label = _label(24, Vector2.ZERO)
	prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.offset_left = -300
	prompt_label.offset_right = 300
	prompt_label.offset_top = -80
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	speed_label = _label(32, Vector2.ZERO)
	speed_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	speed_label.offset_left = -520
	speed_label.offset_right = -24
	speed_label.offset_top = -64
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	# Red at the edges of the screen, so you still see the road after a hit.
	damage_flash = TextureRect.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(0.8, 0, 0, 0.05), Color(0.8, 0, 0, 0.22), Color(0.7, 0, 0, 1.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.95)
	damage_flash.texture = gt
	damage_flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	damage_flash.modulate.a = 0.0
	damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(damage_flash)

	health_bar = _bar(Color(0.36, 0.86, 0.42), 20, 156)
	armour_bar = _bar(Color(0.35, 0.65, 1.0), 162, 270)

	weapon_panel = WeaponPanel.new()
	weapon_panel.game = game
	weapon_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	weapon_panel.offset_left = -300
	weapon_panel.offset_right = -20
	weapon_panel.offset_top = 92
	weapon_panel.offset_bottom = 162
	weapon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(weapon_panel)

	weapon_label = _label(18, Vector2.ZERO)
	weapon_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	weapon_label.offset_left = -320
	weapon_label.offset_right = -24
	weapon_label.offset_top = 166
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	feed = KillFeed.new()
	feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	feed.offset_left = -420
	feed.offset_right = -20
	feed.offset_top = 196
	feed.offset_bottom = 360
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(feed)
	notes = Notifications.new()
	notes.position = Vector2(20, 16)
	notes.size = Vector2(300, 260)
	notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(notes)

	crosshair = Crosshair.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(crosshair)
	wheel = WeaponWheel.new()
	wheel.game = game
	wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
	wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel.visible = false
	add_child(wheel)

	district_label = _label(40, Vector2.ZERO)
	district_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	district_label.offset_left = -520
	district_label.offset_right = -24
	district_label.offset_top = -130
	district_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	district_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
	district_label.add_theme_constant_override("outline_size", 10)
	district_label.modulate.a = 0.0

	fps_label = _label(20, Vector2.ZERO)
	fps_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	fps_label.offset_left = -300
	fps_label.offset_right = 300
	fps_label.offset_top = 104
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fps_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	fps_label.visible = false


	map_frame = Panel.new()
	map_frame.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	map_frame.offset_left = 20
	map_frame.offset_right = 270
	map_frame.offset_top = -296
	map_frame.offset_bottom = -46
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0.2, 0.27, 0.2, 0.92)
	fs.set_corner_radius_all(34)
	fs.anti_aliasing = true
	map_frame.add_theme_stylebox_override("panel", fs)
	map_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	map_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_frame)
	minimap = Minimap.new()
	minimap.game = game
	minimap.set_anchors_preset(Control.PRESET_FULL_RECT)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_frame.add_child(minimap)
	map_overlay = MapOverlay.new()
	map_overlay.map = minimap
	map_overlay.game = game
	map_overlay.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	map_overlay.offset_left = 20
	map_overlay.offset_right = 270
	map_overlay.offset_top = -296
	map_overlay.offset_bottom = -46
	map_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_overlay)


func _process(delta: float) -> void:
	money_label.text = "%s   $%d" % [game.sky.time_text(), game.money]
	stars.count = game.wanted
	stars.evading = game.wanted > 0 and game.evade_time > 1.0
	stars.queue_redraw()
	objective_label.text = game.missions.objective_text()
	var t: float = game.missions.timer
	timer_label.text = "%d:%02d" % [int(t) / 60, int(t) % 60] if t >= 0.0 else ""
	if game.current_air:
		speed_label.text = "%d km/h   ALT %d m" % [roundi(game.current_air.get_speed_kmh()), roundi(game.current_air.altitude())]
	elif game.current_car:
		speed_label.text = "%d km/h" % roundi(game.current_car.get_speed_kmh())
	else:
		speed_label.text = ""
	health_bar.value = game.health
	armour_bar.value = game.armour
	var fill: StyleBoxFlat = health_bar.get_theme_stylebox("fill")
	var low: bool = game.health <= 35.0 and int(Time.get_ticks_msec() / 300) % 2 == 0
	fill.bg_color = Color(0.36, 0.86, 0.42) if game.health > 35.0 else (Color(1.0, 0.3, 0.25) if low else Color(0.8, 0.2, 0.18))
	weapon_panel.queue_redraw()
	weapon_label.text = ""
	if game.weapon > 0 and game.is_reloading():
		weapon_label.text = "RELOADING"
	if (game.current_car or game.current_air) and game.audio.station >= 0:
		weapon_label.text = game.audio.station_name()
	_help_time -= delta
	help_label.modulate.a = clampf(_help_time, 0.0, 0.8)
	weapon_panel.visible = game.current_air == null
	crosshair.visible = (game.weapon > 0 or (game.camera.first_person and game.current_car == null)) and game.current_air == null
	crosshair.spread = 0.0 if game.weapon == 0 else float(game.WEAPONS[game.weapon].spread) * (0.45 if game.player.aiming else 1.0)
	crosshair.queue_redraw()
	prompt_label.text = game.prompt_text
	damage_flash.modulate.a = maxf(0.0, damage_flash.modulate.a - delta * 1.6)
	_big_time -= delta
	var a := clampf(_big_time, 0.0, 1.0)
	big_title.modulate.a = a
	big_sub.modulate.a = a
	_toast_time -= delta
	toast_label.modulate.a = clampf(_toast_time, 0.0, 1.0)
	_district_time -= delta
	district_label.modulate.a = clampf(_district_time, 0.0, 1.0)
	if fps_label.visible:
		_fps_time -= delta
		if _fps_time <= 0.0:
			_fps_time = 0.25
			var pic := Vector2(get_window().size) * get_viewport().scaling_3d_scale
			fps_label.text = "3D %d x %d   %s\n" % [pic.x, pic.y, RenderingServer.get_video_adapter_name()]
			fps_label.text += "%d FPS  (%.1f ms)  %s" % [Engine.get_frames_per_second(),
				1000.0 / maxf(1.0, Engine.get_frames_per_second()), game.sky.QUALITY_NAMES[game.sky.quality]]



func toggle_help() -> void:
	_help_time = 9999.0 if _help_time <= 0.0 else 0.0
	help_label.modulate.a = 0.8 if _help_time > 0.0 else 0.0



func notify(title: String, text: String, c: Color) -> void:
	notes.add(title, text, c)



func takedown(weapon_name: String, target: String) -> void:
	feed.add(weapon_name, target)


func _bar(c: Color, x0: float, x1: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 100
	b.show_percentage = false
	b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	b.offset_left = x0
	b.offset_right = x1
	b.offset_top = -38
	b.offset_bottom = -28
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(5)
	var fg := StyleBoxFlat.new()
	fg.bg_color = c
	fg.set_corner_radius_all(5)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(b)
	return b



func toggle_fps() -> void:
	fps_label.visible = not fps_label.visible
	_fps_time = 0.0



func district_toast(name: String) -> void:
	district_label.text = name.to_upper()
	_district_time = 3.5


func big(title: String, sub: String, c: Color) -> void:
	big_title.text = title
	big_title.add_theme_color_override("font_color", c)
	big_sub.text = sub
	_big_time = 4.5


## Keeps the big text on the screen while somebody is still speaking.
func hold_big(seconds: float) -> void:
	_big_time = maxf(_big_time, seconds)


func flash_damage() -> void:
	damage_flash.modulate.a = 0.75


func toast(text: String) -> void:
	toast_label.text = text
	_toast_time = 2.5


func _label(font_size: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	add_child(l)
	return l


class StarBar extends Control:
	var count := 0
	var evading := false

	func _draw() -> void:
		var t := Time.get_ticks_msec() / 1000.0
		for i in 5:
			var c := Color(1, 1, 1, 0.25)
			if i < count:
				c = Color(1, 0.85, 0.2)
				if evading and int(t * 3.0) % 2 == 0:
					c = Color(1, 1, 1, 0.6)
			var center := Vector2(size.x - 18 - (4 - i) * 36, 16)
			var pts := PackedVector2Array()
			for k in 10:
				var r := 15.0 if k % 2 == 0 else 6.5
				var ang := -PI / 2 + k * PI / 5
				pts.append(center + Vector2(cos(ang), sin(ang)) * r)
			draw_colored_polygon(pts, c)


class Minimap extends Control:
	var game: Node
	var scale_px := 0.75
	var rot := 0.0
	var ping_shop := 0.0
	var _roads := []

	var _redraw := 0.0

	func _process(d: float) -> void:
		var want := 0.75
		if game.current_air:
			want = 0.28
		elif game.current_car:
			want = lerpf(0.75, 0.5, clampf(game.current_car.get_speed_kmh() / 120.0, 0.0, 1.0))
		scale_px = lerpf(scale_px, want, 1.0 - exp(-2.0 * d))
		rot = game.camera.yaw if game.camera else 0.0
		ping_shop = maxf(0.0, ping_shop - d)

		_redraw -= d
		if _redraw <= 0.0:
			_redraw = 0.05
			queue_redraw()

	func _cache() -> void:
		for r in game.city.map_roads:
			var pts: PackedVector2Array = r[0]
			var rect := Rect2(pts[0], Vector2.ZERO)
			for p in pts:
				rect = rect.expand(p)
			_roads.append([pts, r[1], r[2], rect.grow(r[1])])

	func to_map(p: Vector3) -> Vector2:
		var me: Vector3 = game.get_chase_target()
		return size / 2.0 + (Vector2(p.x - me.x, p.z - me.z) * scale_px).rotated(rot)

	func _draw() -> void:
		var city = game.city
		if _roads.is_empty():
			_cache()
		var c := size / 2.0
		var me: Vector3 = game.get_chase_target()
		var me2 := Vector2(me.x, me.z)
		var S := scale_px
		var reach := size.length() / S / 2.0 + 20.0
		var view := Rect2(me2 - Vector2(reach, reach), Vector2(reach, reach) * 2.0)
		draw_set_transform(c - (me2 * S).rotated(rot), rot, Vector2(S, S))

		draw_rect(Rect2(-1400, -1400, 2800, 2800), Color(0.27, 0.34, 0.22))
		draw_rect(Rect2(-1400, Layout.coast_z(-260.0), 1140, 1400), Color(0.16, 0.36, 0.56))
		draw_rect(Rect2(260, Layout.QUAY_Z, 1140, 1400), Color(0.16, 0.36, 0.56))
		draw_rect(Rect2(-260, -260, 520, 520), Color(0.25, 0.32, 0.22))
		if game.airfield:
			var af = game.airfield
			draw_rect(af.APRON, Color(0.42, 0.42, 0.42))
			draw_rect(af.TAXI, Color(0.15, 0.15, 0.17))
			draw_rect(af.ROAD, Color(0.15, 0.15, 0.17))
			draw_rect(af.RUNWAY, Color(0.12, 0.12, 0.14))
			draw_line(Vector2(af.RUNWAY.position.x + 20, af.RUNWAY.get_center().y), Vector2(af.RUNWAY.end.x - 20, af.RUNWAY.get_center().y), Color(1, 1, 1, 0.7), 1.5)
		for poly in city.map_water:
			draw_colored_polygon(poly, Color(0.16, 0.36, 0.56))
		for poly in city.map_parks:
			if poly.size() >= 3:
				draw_colored_polygon(poly, Color(0.3, 0.55, 0.3))
		if S > 0.4:
			for b in city.map_buildings:
				var pts: PackedVector2Array = b[0]
				if view.has_point(pts[0]):
					draw_colored_polygon(pts, (b[1] as Color).darkened(0.25))
		for r in _roads:
			if view.intersects(r[3]):
				draw_polyline(r[0], r[2], maxf(r[1], 2.0 / S))
		for i in city.nodes.size():
			var n: Vector3 = city.nodes[i]
			if city.node_r[i] > 0.0 and view.has_point(Vector2(n.x, n.z)):
				draw_circle(Vector2(n.x, n.z), city.node_r[i], Color(0.12, 0.12, 0.14))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		var font := ThemeDB.fallback_font
		var L = city.Layout
		var names := []
		for i in L.DISTRICT_CENTERS.size():
			names.append([L.DISTRICT_CENTERS[i], L.DISTRICT_NAMES[i]])
		names.append([Vector2(-520, -60), "Airfield"])
		for nm in names:
			var dc: Vector2 = nm[0]
			var mp: Vector2 = to_map(Vector3(dc.x, 0, dc.y))
			if Rect2(Vector2.ZERO, size).grow(-24).has_point(mp):
				var t: String = nm[1].to_upper()
				draw_string_outline(font, mp - Vector2(t.length() * 3.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.8))
				draw_string(font, mp - Vector2(t.length() * 3.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.85))

		for spot in [[city.station_pos, Color(0.3, 0.5, 1)], [city.garage_pos, Color(1, 0.6, 0.2)],
				[city.spray_pos, Color(0.3, 1.0, 0.6)], [city.guns_pos, Color(1.0, 0.35, 0.3)],
				[city.safehouse_pos, Color(0.6, 0.9, 1.0)], [city.hospital_pos, Color(1, 1, 1)], [city.bank_pos, Color(1, 0.85, 0.4)]]:
			var sp: Vector2 = to_map(spot[0])
			draw_circle(sp, 5, Color(0, 0, 0, 0.6))
			draw_circle(sp, 4, spot[1])

		var gp: Vector2 = to_map(city.guns_pos)
		if ping_shop > 0.0:
			var k := fmod(Time.get_ticks_msec() / 1000.0, 1.0)
			draw_arc(gp, 6.0 + k * 16.0, 0, TAU, 24, Color(1, 0.35, 0.3, 1.0 - k), 2.5)
			var lim := size / 2.0 - Vector2(12, 12)
			var dv := gp - c
			if absf(dv.x) > lim.x or absf(dv.y) > lim.y:
				gp = c + dv * minf(lim.x / maxf(absf(dv.x), 0.01), lim.y / maxf(absf(dv.y), 0.01))
				draw_circle(gp, 6, Color(1, 0.35, 0.3))
		draw_string_outline(font, gp + Vector2(7, 4), "GUNS", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.8))
		draw_string(font, gp + Vector2(7, 4), "GUNS", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.6, 0.55))
		for a in game.aircraft:
			if is_instance_valid(a) and a != game.current_air and not a.wrecked:
				var ap: Vector2 = to_map(a.global_position)
				draw_circle(ap, 5, Color(0, 0, 0, 0.6))
				draw_circle(ap, 4, Color(0.75, 0.9, 1.0))

		for v in game.vehicles:
			if not is_instance_valid(v) or v == game.current_car or v in game.cops:
				continue
			if v.mode == 4:
				continue
			var moving: bool = v.mode == 2
			draw_rect(Rect2(to_map(v.global_position) - Vector2(2.5, 2.5), Vector2(5, 5)),
				Color(0.95, 0.95, 0.95) if moving else Color(0.6, 0.6, 0.65))
		for p in game.peds:
			if is_instance_valid(p):
				draw_circle(to_map(p.global_position), 1.2, Color(0.9, 0.8, 0.5, 0.8))
		for o in game.gunmen:
			if is_instance_valid(o) and not o.dead:
				draw_circle(to_map(o.global_position), 3, Color(1, 0.3, 0.25))

		var flash := int(Time.get_ticks_msec() / 250) % 2 == 0
		for o in game.officers:
			if is_instance_valid(o) and not o.dead:
				draw_circle(to_map(o.global_position), 2.5, Color(0.4, 0.5, 1))
		for cop in game.cops:
			if is_instance_valid(cop):
				draw_circle(to_map(cop.global_position), 4, Color(1, 0.2, 0.2) if flash else Color(0.3, 0.4, 1))

		var yaw: float = game.current_car.rotation.y if game.current_car else game.player.model.rotation.y
		if game.current_air:
			yaw = game.current_air.yaw
		var f := Vector2(-sin(yaw), -cos(yaw)).rotated(rot)
		var r := Vector2(-f.y, f.x)
		var arrow := PackedVector2Array([c + f * 10, c - f * 7 + r * 7, c - f * 3, c - f * 7 - r * 7])
		draw_colored_polygon(arrow, Color.WHITE)
		arrow.append(arrow[0])
		draw_polyline(arrow, Color(0, 0, 0, 0.7), 1.5)




class MapOverlay extends Control:
	var map: Minimap
	var game: Node

	func _process(_d: float) -> void:
		queue_redraw()


	func _rim(d: Vector2, inset: float) -> Vector2:
		var h := size / 2.0 - Vector2(inset, inset)
		var k := minf(h.x / maxf(absf(d.x), 0.001), h.y / maxf(absf(d.y), 0.001))
		var p := d * k

		var corner := absf(d.x) > 0.45 and absf(d.y) > 0.45
		return size / 2.0 + (p * 0.86 if corner else p)

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var c := size / 2.0
		var box := StyleBoxFlat.new()
		box.draw_center = false
		box.set_border_width_all(3)
		box.border_color = Color(0, 0, 0, 0.75)
		box.set_corner_radius_all(34)
		box.anti_aliasing = true
		draw_style_box(box, Rect2(Vector2.ZERO, size))

		if game.missions.has_objective:
			var op: Vector2 = map.to_map(game.missions.objective_pos)
			var d := op - c
			var lim := size / 2.0 - Vector2(14, 14)
			if absf(d.x) > lim.x or absf(d.y) > lim.y:
				op = _rim(d.normalized(), 14.0)
			draw_circle(op, 7, Color(1, 0.85, 0.1))
			draw_arc(op, 8, 0, TAU, 16, Color.BLACK, 1.5)

		var north := Vector2(0, -1).rotated(map.rot)
		var np := _rim(north, 4.0)
		draw_circle(np, 11, Color(0.08, 0.08, 0.1, 0.92))
		draw_arc(np, 11, 0, TAU, 20, Color(1, 1, 1, 0.8), 1.5)
		draw_string(font, np + Vector2(-5, 5.5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1))
		var tip := np + north * 15.0
		var side := Vector2(-north.y, north.x)
		draw_colored_polygon(PackedVector2Array([tip, np + north * 10.0 + side * 4.0, np + north * 10.0 - side * 4.0]), Color(1, 0.3, 0.25))

		var here: String = "VERANO AIRFIELD" if game.get_chase_target().x < -252.0 else game.city.district_name(game.get_chase_target()).to_upper()
		var w := here.length() * 8.5 + 24.0
		var tab := Rect2(c.x - w / 2.0, size.y - 22.0, w, 20.0)
		var tb := StyleBoxFlat.new()
		tb.bg_color = Color(0, 0, 0, 0.6)
		tb.set_corner_radius_all(10)
		draw_style_box(tb, tab)
		draw_string(font, Vector2(tab.position.x, tab.position.y + 15.0), here, HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color(1, 0.92, 0.7))




class WeaponPanel extends Control:
	var game: Node

	func _draw() -> void:
		var k: int = game.weapon
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.45)
		bg.set_corner_radius_all(12)
		draw_style_box(bg, Rect2(Vector2.ZERO, size))
		var font := ThemeDB.fallback_font
		_icon(k, Rect2(12, 10, 120, size.y - 20))
		var name: String = game.WEAPONS[k].name.to_upper()
		if k == 0:
			draw_string(font, Vector2(140, 44), name, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 154, 24, Color(1, 1, 1))
			var hint := "Q / TAB to switch" if game.owned.count(true) > 1 else "Buy guns at Bullseye Arms"
			draw_string(font, Vector2(140, 62), hint, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 154, 12, Color(1, 1, 1, 0.6))
			return
		var clip_n: int = game.clip[k]
		var reserve: int = game.ammo[k] - clip_n
		var cc := Color(1, 1, 1) if clip_n > int(game.WEAPONS[k].mag) / 4 else Color(1, 0.45, 0.35)
		draw_string(font, Vector2(140, 26), name, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 154, 14, Color(1, 1, 1, 0.75))
		var rtxt := " / %d" % reserve
		var rw := font.get_string_size(rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(font, Vector2(size.x - 14 - rw, 58), rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.7))
		var ctxt := "%d" % clip_n
		var cw := font.get_string_size(ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		draw_string_outline(font, Vector2(size.x - 14 - rw - cw, 58), ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 4, Color(0, 0, 0, 0.6))
		draw_string(font, Vector2(size.x - 14 - rw - cw, 58), ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, cc)
		if game.is_reloading():
			var t: float = 1.0 - game._reload_t / float(game.WEAPONS[k].reload)
			draw_rect(Rect2(12, size.y - 7, (size.x - 24) * t, 3), Color(1, 0.8, 0.3))


	func _icon(k: int, r: Rect2) -> void:
		var c := Color(1, 1, 1, 0.92)
		var o := r.position
		var sx := r.size.x / 120.0
		var sy := r.size.y / 50.0
		var P := func(pts: Array) -> void:
			var pp := PackedVector2Array()
			for q in pts:
				pp.append(o + Vector2(q.x * sx, q.y * sy))
			draw_colored_polygon(pp, c)
		match k:
			0:
				P.call([Vector2(40, 18), Vector2(78, 18), Vector2(82, 24), Vector2(82, 40), Vector2(70, 46), Vector2(44, 46), Vector2(38, 38)])
				for i in 4:
					draw_circle(o + Vector2((46 + i * 9) * sx, 16 * sy), 5.0 * sx, c)
			1:
				P.call([Vector2(28, 12), Vector2(92, 12), Vector2(92, 22), Vector2(56, 22), Vector2(52, 44), Vector2(38, 44), Vector2(40, 22), Vector2(28, 22)])
			2:
				P.call([Vector2(10, 14), Vector2(100, 14), Vector2(100, 22), Vector2(112, 22), Vector2(112, 26), Vector2(70, 26), Vector2(66, 46), Vector2(56, 46), Vector2(58, 26), Vector2(44, 26), Vector2(40, 36), Vector2(30, 36), Vector2(26, 24), Vector2(10, 24)])
			3:
				P.call([Vector2(2, 20), Vector2(30, 16), Vector2(116, 16), Vector2(116, 22), Vector2(62, 22), Vector2(62, 27), Vector2(40, 27), Vector2(34, 34), Vector2(4, 34)])
				P.call([Vector2(66, 23), Vector2(92, 23), Vector2(92, 28), Vector2(66, 28)])
			4:
				P.call([Vector2(2, 18), Vector2(26, 14), Vector2(34, 14), Vector2(36, 18), Vector2(110, 18), Vector2(110, 22), Vector2(118, 22), Vector2(118, 25), Vector2(80, 25), Vector2(76, 28), Vector2(58, 28), Vector2(56, 34), Vector2(48, 34), Vector2(44, 28), Vector2(4, 30)])
				P.call([Vector2(60, 27), Vector2(70, 27), Vector2(74, 44), Vector2(66, 46)])
				P.call([Vector2(50, 10), Vector2(70, 10), Vector2(70, 14), Vector2(50, 14)])



class KillFeed extends Control:
	var lines := []

	func add(weapon: String, target: String) -> void:
		lines.push_front([weapon, target, 0.0])
		if lines.size() > 5:
			lines.pop_back()

	func _process(d: float) -> void:
		for l in lines:
			l[2] += d
		lines = lines.filter(func(l): return l[2] < 6.0)
		queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var y := 0.0
		for l in lines:
			var a := clampf(6.0 - l[2], 0.0, 1.0)
			var parts := [["YOU", Color(0.55, 0.85, 1.0, a)], ["  " + str(l[0]).to_upper() + "  ", Color(1, 1, 1, a * 0.85)], [l[1], Color(1, 0.55, 0.45, a)]]
			var w := 16.0
			for p in parts:
				w += font.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var x := size.x - w
			var bg := StyleBoxFlat.new()
			bg.bg_color = Color(0, 0, 0, 0.5 * a)
			bg.set_corner_radius_all(6)
			draw_style_box(bg, Rect2(x, y, w, 24))
			x += 8.0
			for p in parts:
				draw_string(font, Vector2(x, y + 17), p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, p[1])
				x += font.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			y += 28.0



class Notifications extends Control:
	var cards := []
	const LIFE := 5.0

	func add(title: String, text: String, c: Color) -> void:
		if not cards.is_empty() and cards[0][0] == title and cards[0][1] == text:
			cards[0][3] = 0.3
			return
		cards.push_front([title, text, c, 0.0])
		if cards.size() > 3:
			cards.pop_back()

	func _process(d: float) -> void:
		for cd in cards:
			cd[3] += d
		cards = cards.filter(func(cd): return cd[3] < LIFE)
		queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var y := 0.0
		for cd in cards:
			var age: float = cd[3]
			var a := clampf(LIFE - age, 0.0, 1.0)
			var slide := (1.0 - clampf(age * 5.0, 0.0, 1.0)) * -60.0
			var r := Rect2(slide, y, size.x, 58)
			var bg := StyleBoxFlat.new()
			bg.bg_color = Color(0.05, 0.06, 0.08, 0.78 * a)
			bg.set_corner_radius_all(10)
			draw_style_box(bg, r)
			var accent: Color = cd[2]
			accent.a = a
			draw_rect(Rect2(r.position + Vector2(0, 10), Vector2(4, 38)), accent)
			draw_string(font, r.position + Vector2(16, 22), str(cd[0]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 15, accent)
			draw_string(font, r.position + Vector2(16, 44), cd[1], HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 15, Color(1, 1, 1, a * 0.92))
			y += 64.0


func hit_marker() -> void:
	crosshair.hit = 0.25


func open_wheel() -> void:
	wheel_open = true
	wheel.sel = game.weapon
	wheel.pointer = Vector2.ZERO
	wheel.visible = true
	wheel.queue_redraw()


func wheel_move(rel: Vector2) -> void:
	wheel.pointer = (wheel.pointer + rel).limit_length(120.0)
	if wheel.pointer.length() > 30.0:
		var n: int = game.WEAPONS.size()
		var a := fposmod(atan2(wheel.pointer.x, -wheel.pointer.y) + PI / n, TAU)
		wheel.sel = int(a / (TAU / n)) % n
	wheel.queue_redraw()



func close_wheel() -> int:
	wheel_open = false
	wheel.visible = false
	return wheel.sel


class Crosshair extends Control:
	var spread := 0.0
	var hit := 0.0

	func _process(d: float) -> void:
		if hit > 0.0:
			hit -= d
			queue_redraw()

	func _draw() -> void:
		var gap := 5.0 + spread * 300.0
		var c := Color(1, 1, 1, 0.9)
		var sh := Color(0, 0, 0, 0.5)
		for dv in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw_line(dv * gap + Vector2(1, 1), dv * (gap + 8.0) + Vector2(1, 1), sh, 2.0)
			draw_line(dv * gap, dv * (gap + 8.0), c, 2.0)
		draw_circle(Vector2.ZERO, 1.5, c)
		if hit > 0.0:
			var hc := Color(1, 0.25, 0.2, clampf(hit * 4.0, 0.0, 1.0))
			for dv in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_line(dv * 6.0, dv * 13.0, hc, 2.5)


class WeaponWheel extends Control:
	var game: Node
	var sel := 0
	var pointer := Vector2.ZERO

	func _draw() -> void:
		var c := size / 2.0
		var n: int = game.WEAPONS.size()
		draw_circle(c, 190.0, Color(0, 0, 0, 0.45))
		var font := get_theme_default_font()
		for k in n:
			var a0 := -PI / 2.0 + (k - 0.5) * TAU / n
			var a1 := a0 + TAU / n
			var mid := (a0 + a1) / 2.0
			var col := Color(1, 0.55, 0.2, 0.75) if k == sel else Color(1, 1, 1, 0.12)
			var pts := PackedVector2Array()
			for i in 13:
				var a := lerpf(a0, a1, i / 12.0)
				pts.append(c + Vector2(cos(a), sin(a)) * 180.0)
			for i in 13:
				var a := lerpf(a1, a0, i / 12.0)
				pts.append(c + Vector2(cos(a), sin(a)) * 70.0)
			draw_colored_polygon(pts, col)
			var p := c + Vector2(cos(mid), sin(mid)) * 125.0
			var owned: bool = game.owned[k]
			var name: String = game.WEAPONS[k].name.to_upper()
			var tc := Color(1, 1, 1) if owned else Color(1, 1, 1, 0.35)
			draw_string(font, p + Vector2(-60, 0), name, HORIZONTAL_ALIGNMENT_CENTER, 120, 20, tc)
			if k > 0:
				var info: String = ("%d" % game.ammo[k]) if owned else "$%d" % game.WEAPONS[k].price
				draw_string(font, p + Vector2(-60, 22), info, HORIZONTAL_ALIGNMENT_CENTER, 120, 16, tc)
		draw_string(font, c + Vector2(-80, 6), "TAB: pick weapon", HORIZONTAL_ALIGNMENT_CENTER, 160, 14, Color(1, 1, 1, 0.7))
