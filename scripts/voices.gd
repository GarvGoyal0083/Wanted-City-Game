extends Node

## Speech of everybody in the city. All lines are in one file (sounds/voices.bin), made by blender/voices.
## The file also holds the mouth positions, so lips move with the words.

const FILE := "res://sounds/voices.bin"
const DRIVERS := ["businessman", "businesswoman", "builder", "tourist", "nurse", "hipster", "office_worker", "mother"]
const TALKS := 5
const ARGUES := 3
const MAX_PLAYERS := 7
const REACH := 32.0

var game: Node
var _index := {}
var _blob: PackedByteArray
var _players := []                      # [player, node it follows, time left]
var _phone: AudioStreamPlayer           # Rosa's voice when she is not next to you
var _phone_t := 0.0
var _quiet := {}                        # no group is used too often


func _ready() -> void:
	var f := FileAccess.open(FILE, FileAccess.READ)
	if f == null:
		return
	var n := f.get_32()
	_index = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
	_blob = f.get_buffer(f.get_length() - f.get_position())
	for i in MAX_PLAYERS:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 7.0
		p.max_distance = 60.0
		p.attenuation_filter_cutoff_hz = 9000.0
		add_child(p)
		_players.append([p, null, 0.0])
	_phone = AudioStreamPlayer.new()
	_phone.volume_db = -1.0
	add_child(_phone)


func _line(who: String, group: String, i := -1) -> Array:
	var g: Dictionary = _index.get(who, {}).get(group, {})
	if g.is_empty():
		return []
	var key := str(i) if i >= 0 else String(g.keys()[randi() % g.size()])
	return g.get(key, [])


func _stream(l: Array) -> AudioStream:
	return AudioStreamOggVorbis.load_from_buffer(_blob.slice(int(l[0]), int(l[0] + l[1])))


func _mouth(l: Array) -> PackedByteArray:
	return _blob.slice(int(l[2]), int(l[2] + l[3]))


## A person says one line of this group. Gives back how long it takes, or 0 if nobody would hear it.
func say(h: Node3D, group: String, i := -1, wait := 0.0) -> float:
	if h == null or h.mdl.is_empty() or h.is_talking() or not _may(h.global_position, group, wait):
		return 0.0
	var l := _line(String(h.mdl.info.get("base", h.mdl.id)), group, i)
	if l.is_empty() or not _play(l, h.head if h.head else h, h.global_position):
		return 0.0
	h.speak(_mouth(l))
	return l[4]


## The same without a body, for drivers inside their cars.
func say_at(n: Node3D, who: String, group: String) -> float:
	if not _may(n.global_position, group, 3.0):
		return 0.0
	var l := _line(who, group)
	return float(l[4]) if not l.is_empty() and _play(l, n, n.global_position) else 0.0


## "wait" = the shortest time in seconds between two lines of one group.
func _may(pos: Vector3, group: String, wait: float) -> bool:
	if pos.distance_squared_to(game.lod_pos) > REACH * REACH:
		return false
	var now := Time.get_ticks_msec()
	if wait > 0.0 and now < int(_quiet.get(group, 0)):
		return false
	_quiet[group] = now + int(wait * 1000.0)
	return true


func _play(l: Array, follow: Node3D, pos: Vector3) -> bool:
	for p in _players:
		if p[2] <= 0.0:
			p[0].stream = _stream(l)
			p[0].global_position = pos + Vector3.UP * 1.6
			p[0].play()
			p[1] = follow
			p[2] = float(l[4]) + 0.1
			return true
	return false


## Rosa talks to the player. You always hear her, next to you or on the phone.
func rosa(group: String, h: Node3D = null) -> float:
	var l := _line("rosa", group)
	if l.is_empty():
		return 0.0
	_phone.stream = _stream(l)
	_phone.play()
	_phone_t = l[4]
	if h:
		h.speak(_mouth(l))
	return l[4]


func pick_talk(angry: bool) -> Array:
	var set_ := ("argue%d" % (randi() % ARGUES)) if angry else ("talk%d" % (randi() % TALKS))
	var able := _index.keys().filter(func(w): return _index[w].has(set_))
	able.shuffle()
	if able.size() < 2:
		return [set_, "", ""]
	return [set_, able[0], able[1]]


func length_of(who: String, group: String, i: int) -> float:
	var l := _line(who, group, i)
	return float(l[4]) if not l.is_empty() else 1.5


func _process(delta: float) -> void:
	for p in _players:
		if p[2] > 0.0:
			p[2] -= delta
			if is_instance_valid(p[1]):
				p[0].global_position = p[1].global_position
			elif p[1] != null:
				p[0].stop()
				p[2] = 0.0
				p[1] = null
	_phone_t = maxf(0.0, _phone_t - delta)
	game.audio.duck = 1.0 if _phone_t > 0.0 else 0.0
