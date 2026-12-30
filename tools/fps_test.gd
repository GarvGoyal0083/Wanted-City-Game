extends SceneTree
## Measures the frame rate in four places, with the new 3D buildings and with the old flat ones.
## Start it with "FPS test.bat". The result is saved in tools/fps_result.txt.
const SPOTS := [["Downtown", Vector3(-41.5, 2.2, -70), Vector3(-39, 9, 0)], ["Old Town", Vector3(141.5, 2.0, 66), Vector3(139, 6, -60)],
	["Beach road", Vector3(20, 2.6, 150), Vector3(-6, 3, 128)], ["Tower lobby", Vector3(-33, 2.0, 40), Vector3(-24, 4, 28)]]
const WARM := 45
const COUNT := 150
var game
var cam: Camera3D
var n := 0
var spot := 0
var kit_on := true
var t0 := 0
var lines := PackedStringArray()
var results := {}


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)


func _process(_d: float) -> bool:
	n += 1
	if n < 60:                                  # let everything load first
		return false
	Engine.max_fps = 0
	if cam == null:
		cam = Camera3D.new()
		cam.fov = 65
		cam.far = 1500
		root.add_child(cam)
		lines.append("Wanted City FPS test  " + Time.get_datetime_string_from_system(false, true))
		lines.append("%s  %s  quality %s" % [RenderingServer.get_video_adapter_name(), str(root.size), game.sky.QUALITY_NAMES[game.sky.quality]])
		n = 100
	var s: Array = SPOTS[spot]
	cam.global_position = s[1] + Vector3.UP * game.city.ground_y(s[1].x, s[1].z)
	cam.look_at(s[2])
	cam.current = true
	game.city.dress.kit.root.visible = kit_on
	var k := n - 100
	if k == WARM:
		t0 = Time.get_ticks_usec()
	if k < WARM + COUNT:
		return false
	var fps := COUNT * 1000000.0 / (Time.get_ticks_usec() - t0)
	results["%d%s" % [spot, kit_on]] = fps
	n = 100
	if kit_on:
		kit_on = false
		return false
	kit_on = true
	lines.append("%-12s new buildings %5.1f FPS   old buildings %5.1f FPS" % [s[0], results["%dtrue" % spot], results["%dfalse" % spot]])
	print(lines[-1])
	spot += 1
	if spot < SPOTS.size():
		return false
	lines.append("Pieces loaded: %s" % game.city.dress.kit.ready)
	var f := FileAccess.open("res://tools/fps_result.txt", FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	return true
