extends Node3D








## The people of the city. Bodies, clothes and hair are made in Blender (models/people/*.glb).
## All movement is made by code here: every pose is a set of angles, and every person gets
## animations baked for their own body, so short and tall people walk properly.

const DIR := "res://models/people/"
const SKIN_SHADER := preload("res://scripts/person.gdshader")
const HAIR_SHADER := preload("res://scripts/person_hair.gdshader")
const Props := preload("res://scripts/props.gd")
const HERO := "hero"
const POLICE := ["police_officer", "police_woman"]
const GANG := ["gang_member", "gang_boss", "gang_bruiser", "gang_woman"]
const JOGGERS := ["jogger", "runner"]
const CIVILIANS := ["businessman", "businesswoman", "student", "builder", "grandma", "tourist", "nurse", "surfer",
	"summer_girl", "hipster", "old_man", "skater_girl", "office_worker", "mother"]
const HEIGHT := 1.78

const BONES := ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
	"LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
	"RightShoulder", "RightArm", "RightForeArm", "RightHand",
	"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToes",
	"RightUpLeg", "RightLeg", "RightFoot", "RightToes"]
const AX := Vector3(1, 0, 0)
const AY := Vector3(0, 0, -1)
const AZ := Vector3(0, 1, 0)
const ARM_DOWN := 1.48


const WALK_V := 1.4
const JOG_V := 3.6
const SPRINT_V := 7.0
const CROUCH_V := 1.5

static var _info := {}                 # people.json: colours and details of every person
static var _models := {}               # everything that is the same for all copies of one person
static var _fabrics: Texture2DArray
static var _cloth := {}
static var _hip_h := 0.9
static var _bm := Basis(Vector3.UP, PI) # game directions to model directions

var mdl: Dictionary
var skel: Skeleton3D
var body: MeshInstance3D
var head: Node3D
var hand_r: Node3D
var female := false
var crouching := false
var airborne := false
var aiming := false
var aim_pitch := 0.0
var action := ""
var _ap: AnimationPlayer
var _clip := ""
var _special := 0.0
var _punch_t := 0.0
var _shoot_t := 0.0
var _recoil := 0.0
var _aim_w := 0.0
var _phone_w := 0.0
var _phone: MeshInstance3D
var _bone_i := { }
var held := 0
var holster := false
var _gun: MeshInstance3D
# The face and the upper body show what a person feels and says.
static var eye := Vector3.ZERO          # where the camera is. Faces far away do not move.
const FACE := ["blink", "open", "oo", "smile", "fear", "angry"]
const FACE_REACH := 26.0
var mood := ""                          # "", "smile", "fear", "angry"
var look_at_pos := Vector3.ZERO         # a point this person looks at
var look_on := false
var gesture := ""                       # "handsup", "film", "talk", "argue", "cower", "flail", "wave"
var _face_i := {}
var _face_v := {}
var _blink_t := 1.0
var _talk: PackedByteArray              # mouth positions, 30 for every second
var _talk_t := -1.0
var _look := Vector2.ZERO
var _look_w := 0.0
var _gest := ""
var _gest_w := 0.0
var _gest_t := 0.0
var _flash: Node3D
var _flash_t := 0.0
# Fingers: every hand has two bones for every finger. A grip is how much each finger bends.
const SIDES := ["Left", "Right"]
const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
const GRIPS := {                         # thumb 1, thumb 2, fingers 1, fingers 2, index 1, index 2 (radians)
	"rest": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	"open": [-0.30, -0.25, -0.42, -0.32, -0.45, -0.35],
	"loose": [0.15, 0.15, 0.50, 0.40, 0.40, 0.30],
	"fist": [0.55, 0.65, 1.30, 1.10, 1.30, 1.10],
	"gun": [0.45, 0.35, 1.15, 0.95, 0.30, 0.25],
	"support": [0.25, 0.15, 0.80, 0.60, 0.75, 0.55],
	"phone": [0.35, 0.25, 0.75, 0.55, 0.55, 0.35],
	"carry": [0.55, 0.50, 1.20, 1.00, 1.15, 0.95],
	"cup": [0.50, 0.35, 0.95, 0.70, 0.85, 0.60],
	"pinch": [0.45, 0.30, 1.05, 0.85, 0.20, 0.30],
	"point": [0.55, 0.65, 1.30, 1.10, -0.35, -0.25],
}
const PROP_GRIP := { "cup": "cup", "hotdog": "cup", "icecream": "cup", "bag": "carry", "bag_white": "carry",
	"handbag": "carry", "briefcase": "carry", "cigarette": "pinch", "newspaper": "carry" }
const HANGS := ["bag", "bag_white", "handbag", "briefcase"]
static var on_puff: Callable              # smoke out of the mouth after a drag
static var _civ: Array = []
var _fv := [PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0]), PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])]
var _fdirty := [true, true]
var hand_l: Node3D
var props := ["", ""]                   # what is in the left and the right hand
var _pm := [null, null]
var _use_t := 0.0                       # time until the next sip, bite or drag
var _use := 0.0                         # 0..1 while the hand goes to the mouth
var extras: Array[MeshInstance3D] = []




## Loads one person once. Later copies share the mesh, the materials and the animations.
static func _model(id: String) -> Dictionary:
	if _models.has(id):
		return _models[id]
	if _info.is_empty():
		_info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "people.json"))
	var M := { "id": id, "info": _info[id], "scene": load(DIR + id + ".glb"), "idx": {}, "parent": [], "rest": [], "turn": [] }
	var n: Node = M.scene.instantiate()
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	M["path"] = String(n.get_path_to(sk))
	for i in sk.get_bone_count():
		M.idx[sk.get_bone_name(i)] = i
		M.parent.append(sk.get_bone_parent(i))
		M.rest.append(sk.get_bone_global_rest(i))
	n.free()
	# The people were modelled with lowered arms and open legs. "turn" is the rotation that would bring every
	# limb into a straight T pose, because all the angles below are counted from there.
	var at := func(b: String) -> Vector3: return (M.rest[M.idx[b]] as Transform3D).origin
	var turn := {}
	for sd in [["Left", 1.0], ["Right", -1.0]]:
		var S: String = sd[0]
		var out := Vector3(sd[1], 0, 0)
		turn[S + "Arm"] = Quaternion((at.call(S + "ForeArm") - at.call(S + "Arm")).normalized(), out)
		turn[S + "ForeArm"] = Quaternion((at.call(S + "Hand") - at.call(S + "ForeArm")).normalized(), out)
		turn[S + "Hand"] = turn[S + "ForeArm"]
		turn[S + "UpLeg"] = Quaternion((at.call(S + "Leg") - at.call(S + "UpLeg")).normalized(), Vector3.DOWN)
		turn[S + "Leg"] = Quaternion((at.call(S + "Foot") - at.call(S + "Leg")).normalized(), Vector3.DOWN)
	for i in M.rest.size():
		var nm: String = M.idx.find_key(i)
		var q: Quaternion = turn.get(nm, Quaternion.IDENTITY)
		M.turn.append(q * (M.rest[i] as Transform3D).basis.get_rotation_quaternion())
	M["limb"] = turn
	M["fing"] = {}
	for side in SIDES:
		var palm := Vector3.ZERO
		if M.info.has("palm"):
			palm = _v3(M.info.palm[side])
		if palm == Vector3.ZERO or not M.idx.has(side + "Index1"):
			continue
		var list := []
		for f in FINGERS:
			var i1: int = M.idx[side + f + "1"]
			var i2: int = M.idx[side + f + "2"]
			var d: Vector3 = ((M.rest[i2] as Transform3D).origin - (M.rest[i1] as Transform3D).origin).normalized()
			var ax := d.cross(palm).normalized()
			for i in [i1, i2]:
				var g: Transform3D = M.rest[i]
				var local_rest: Quaternion = ((M.rest[M.parent[i]] as Transform3D).affine_inverse() * g).basis.orthonormalized().get_rotation_quaternion()
				list.append([i, local_rest, (g.basis.orthonormalized().inverse() * ax).normalized()])
		M.fing[side] = list
	M["hip_h"] = at.call("Hips").y
	M["head_c"] = Vector3(0.0, float(M.info.eye[2]), at.call("Head").z + 0.02)
	M["mats"] = _materials(M.info)
	M["lib"] = _build_library(M)
	_models[id] = M
	return M


static func _materials(info: Dictionary) -> Array:
	if _fabrics == null:
		var res = load(DIR + "fabrics.png")
		var img: Image = res.duplicate() if res is Image else (res as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_R8)
		var list: Array[Image] = []
		for k in img.get_height() / 512:
			var part := img.get_region(Rect2i(0, k * 512, 512, 512))
			part.generate_mipmaps()
			list.append(part)
		_fabrics = Texture2DArray.new()
		_fabrics.create_from_images(list)
	var skin := ShaderMaterial.new()
	skin.shader = SKIN_SHADER
	skin.set_shader_parameter("face_a", load(DIR + "face_a.png"))
	skin.set_shader_parameter("face_b", load(DIR + "face_b.png"))
	skin.set_shader_parameter("fabrics", _fabrics)
	var pal := PackedVector4Array()
	var prop := PackedVector2Array()
	pal.resize(24)
	prop.resize(24)
	for k in info.pal:
		var p: Array = info.pal[k]
		pal[int(k)] = Vector4(p[0], p[1], p[2], p[3])
		prop[int(k)] = Vector2(p[4], p[5])
	skin.set_shader_parameter("pal", pal)
	skin.set_shader_parameter("prop", prop)
	skin.set_shader_parameter("iris", Vector3(info.iris[0], info.iris[1], info.iris[2]))
	skin.set_shader_parameter("beard", info.beard)
	skin.set_shader_parameter("scalp", info.scalp)
	skin.set_shader_parameter("lipstick", info.lip)
	skin.set_shader_parameter("female", float(info.female))
	var hair := ShaderMaterial.new()
	hair.shader = HAIR_SHADER
	hair.set_shader_parameter("strands", load(DIR + "strands.png"))
	return [skin, hair]


static func _local_rot(M: Dictionary, bone: String, d: Quaternion) -> Quaternion:
	var i: int = M.idx[bone]
	var p: int = M.parent[i]
	var rp: Quaternion = M.turn[p] if p >= 0 else Quaternion.IDENTITY
	return (rp.inverse() * d * (M.turn[i] as Quaternion)).normalized()


static func _hips_pos(M: Dictionary, drop: float, fwd: float) -> Vector3:
	var i: int = M.idx["Hips"]
	var target: Vector3 = (M.rest[i] as Transform3D).origin + _bm * Vector3(0, -drop, -fwd)
	var p: int = M.parent[i]
	return target if p < 0 else (M.rest[p] as Transform3D).affine_inverse() * target


const DEF := { "drop": 0.0, "fwd": 0.0, "twist": 0.0, "lean": 0.0, "ctw": 0.0, "head": 0.0, "head_yaw": 0.0,
	"thighL": 0.0, "thighR": 0.0, "kneeL": 0.0, "kneeR": 0.0, "footL": 0.0, "footR": 0.0,
	"spreadL": 0.03, "spreadR": 0.03, "armL": 0.0, "armR": 0.0, "outL": 0.1, "outR": 0.1,
	"inL": 0.0, "inR": 0.0, "elbowL": 0.2, "elbowR": 0.2, "shrug": 0.0 }


## These angles put the hands on the grips and the feet on the pegs of models/cars/ninja_h2r.glb.
const RIDE := { "lean": 1.04, "head": -0.3, "armL": 1.60, "armR": 1.60, "outL": 0.06, "outR": 0.06, "inL": -0.13, "inR": -0.13,
	"elbowL": 0.59, "elbowR": 0.59, "thighL": 1.05, "thighR": 1.05, "kneeL": 2.09, "kneeR": 2.09,
	"spreadL": 0.39, "spreadR": 0.39, "footL": -0.12, "footR": -0.12 }
const RIDE_STOP := { "thighL": 0.25, "kneeL": 0.22, "spreadL": 0.27, "footL": 0.0 }


static func _arm(s: float, fwd: float, out: float, inw: float, elbow: float) -> Array:
	return [Quaternion(AZ, -s * inw) * Quaternion(AX, -fwd) * Quaternion(AY, s * (ARM_DOWN - out)),
		Quaternion(AZ, -s * elbow)]




static func _body(params: Dictionary) -> Dictionary:
	var p := DEF.duplicate()
	p.merge(params, true)
	var d := { }
	d["Hips"] = Quaternion(AZ, p.twist)
	d["Spine"] = Quaternion(AX, p.lean * 0.45) * Quaternion(AZ, p.ctw * 0.3)
	d["Chest"] = Quaternion(AX, p.lean * 0.3) * Quaternion(AZ, p.ctw * 0.35)
	d["UpperChest"] = Quaternion(AX, p.lean * 0.25) * Quaternion(AZ, p.ctw * 0.35)
	d["Neck"] = Quaternion(AX, -p.lean * 0.4 + p.head * 0.4) * Quaternion(AZ, -(p.ctw + p.twist) * 0.5 + p.head_yaw * 0.5)
	d["Head"] = Quaternion(AX, -p.lean * 0.35 + p.head * 0.6) * Quaternion(AZ, -(p.ctw + p.twist) * 0.4 + p.head_yaw * 0.5)
	for sd in [["Left", 1.0, "L"], ["Right", -1.0, "R"]]:
		var nm: String = sd[0]
		var s: float = sd[1]
		var k: String = sd[2]
		var th: float = p["thigh" + k]
		var kn: float = p["knee" + k]
		d[nm + "UpLeg"] = Quaternion(AZ, -p.twist) * Quaternion(AX, -th) * Quaternion(AY, -s * p["spread" + k])
		d[nm + "Leg"] = Quaternion(AX, kn)
		d[nm + "Foot"] = Quaternion(AX, th - kn - p["foot" + k])
		d[nm + "Shoulder"] = Quaternion(AY, -s * p.shrug)
		var a := _arm(s, p["arm" + k], p["out" + k], p["in" + k], p["elbow" + k])
		d[nm + "Arm"] = a[0]
		d[nm + "ForeArm"] = a[1]
	return d


static func _params(clip: String, u: float) -> Dictionary:
	var ph := u * TAU
	var sn := sin(ph)
	var cs := cos(ph)
	match clip:
		"idle":
			var br := sin(ph) * 0.5 + 0.5
			return { "drop": 0.004 * br, "lean": 0.02 + 0.015 * br, "thighL": 0.03, "thighR": -0.02,
				"kneeL": 0.06, "kneeR": 0.03, "spreadL": 0.06, "spreadR": 0.07, "armL": 0.03, "armR": 0.02,
				"outL": 0.12 + 0.02 * br, "outR": 0.12 + 0.02 * br, "elbowL": 0.25, "elbowR": 0.3,
				"head": 0.03 * sin(ph * 2.0 + 1.0), "head_yaw": 0.12 * sin(ph + 0.5), "twist": 0.03 * sn }
		"walk":
			return { "drop": 0.015 - 0.015 * cos(2.0 * ph), "lean": 0.05, "twist": -0.09 * sn, "ctw": 0.14 * sn,
				"thighL": 0.4 * sn, "thighR": -0.4 * sn,
				"kneeL": 0.06 + 0.75 * pow(maxf(0.0, cs), 2.0), "kneeR": 0.06 + 0.75 * pow(maxf(0.0, -cs), 2.0),
				"footL": 0.15 * maxf(0.0, cs) - 0.25 * maxf(0.0, -sn) * maxf(0.0, -cs),
				"footR": 0.15 * maxf(0.0, -cs) - 0.25 * maxf(0.0, sn) * maxf(0.0, cs),
				"armL": -0.32 * sn, "armR": 0.32 * sn, "elbowL": 0.25 + 0.2 * maxf(0.0, -sn), "elbowR": 0.25 + 0.2 * maxf(0.0, sn) }
		"jog":
			return { "drop": 0.05 + 0.03 * cos(2.0 * ph), "lean": 0.16, "twist": -0.12 * sn, "ctw": 0.2 * sn,
				"thighL": 0.12 + 0.6 * sn, "thighR": 0.12 - 0.6 * sn,
				"kneeL": 0.3 + 1.15 * pow(maxf(0.0, cs), 1.5), "kneeR": 0.3 + 1.15 * pow(maxf(0.0, -cs), 1.5),
				"footL": 0.1 * cs, "footR": -0.1 * cs,
				"armL": -0.5 * sn, "armR": 0.5 * sn, "outL": 0.18, "outR": 0.18, "elbowL": 1.45, "elbowR": 1.45, "inL": 0.2, "inR": 0.2 }
		"sprint":
			return { "drop": 0.07 + 0.035 * cos(2.0 * ph), "lean": 0.32, "twist": -0.15 * sn, "ctw": 0.22 * sn,
				"thighL": 0.3 + 0.8 * sn, "thighR": 0.3 - 0.8 * sn,
				"kneeL": 0.4 + 1.55 * pow(maxf(0.0, cs), 1.2), "kneeR": 0.4 + 1.55 * pow(maxf(0.0, -cs), 1.2),
				"footL": 0.15 * cs, "footR": -0.15 * cs, "head": 0.15,
				"armL": 0.15 - 0.85 * sn, "armR": 0.15 + 0.85 * sn, "outL": 0.2, "outR": 0.2,
				"elbowL": 1.5, "elbowR": 1.5, "inL": 0.25, "inR": 0.25 }
		"crouch":
			var br := sin(ph) * 0.5 + 0.5
			return { "drop": 0.36 + 0.005 * br, "lean": 0.5, "fwd": -0.05, "thighL": 1.25, "thighR": 1.0,
				"kneeL": 2.05, "kneeR": 1.85, "spreadL": 0.15, "spreadR": 0.15, "head": 0.2,
				"armL": 0.6, "armR": 0.55, "elbowL": 1.1, "elbowR": 1.0, "inL": 0.3, "inR": 0.3 }
		"crouch_walk":
			return { "drop": 0.34 + 0.02 * cos(2.0 * ph), "lean": 0.5, "fwd": -0.05, "twist": -0.06 * sn,
				"thighL": 1.0 + 0.35 * sn, "thighR": 1.0 - 0.35 * sn,
				"kneeL": 1.75 + 0.3 * maxf(0.0, cs), "kneeR": 1.75 + 0.3 * maxf(0.0, -cs),
				"spreadL": 0.12, "spreadR": 0.12, "head": 0.25,
				"armL": 0.6 - 0.15 * sn, "armR": 0.55 + 0.15 * sn, "elbowL": 1.1, "elbowR": 1.0, "inL": 0.3, "inR": 0.3 }
		"air":
			return { "drop": 0.05, "lean": 0.08, "thighL": 0.7, "thighR": 0.15, "kneeL": 1.2, "kneeR": 0.7,
				"footL": -0.2, "footR": -0.3, "armL": 0.4, "armR": -0.2, "outL": 0.6, "outR": 0.55,
				"elbowL": 0.7, "elbowR": 0.5, "head": -0.05 }
		"sit":
			var br := sin(ph) * 0.5 + 0.5
			return { "drop": _hip_h - 0.5, "fwd": -0.08, "lean": -0.12 + 0.01 * br, "thighL": 1.5, "thighR": 1.45,
				"kneeL": 1.25, "kneeR": 1.35, "spreadL": 0.12, "spreadR": 0.1, "footL": 0.2, "footR": 0.2,
				"armL": 0.5, "armR": 0.45, "outL": 0.15, "outR": 0.15, "elbowL": 1.0, "elbowR": 1.05, "inL": 0.35, "inR": 0.35,
				"head": 0.05, "head_yaw": 0.25 * sin(ph) }
		"ride", "ride_stop":                 # on the motorbike: hands on the grips, feet on the pegs
			var p := RIDE.duplicate()
			if clip == "ride_stop":              # waiting: the left foot is on the ground
				p.merge(RIDE_STOP, true)
			return p
		"car_enter":

			var t := u
			var k := smoothstep(0.0, 0.6, t)
			return { "drop": 0.22 * k, "lean": 0.55 * k, "thighR": 0.95 * smoothstep(0.2, 0.8, t), "kneeR": 1.2 * smoothstep(0.2, 0.8, t),
				"thighL": 0.2 * k, "kneeL": 0.5 * k, "armL": 0.9 * k, "outL": 0.3, "elbowL": 0.6, "armR": 0.4 * k, "elbowR": 0.5,
				"head": 0.25 * k, "ctw": 0.3 * k }
		"down":
			return { "armL": 0.2, "armR": 0.4, "outL": 1.0, "outR": 0.85, "elbowL": 0.5, "elbowR": 0.3,
				"thighL": 0.25, "thighR": -0.05, "kneeL": 0.5, "kneeR": 0.15, "spreadL": 0.2, "spreadR": 0.25, "head": -0.2, "head_yaw": 0.6 }
	return { }


## Height of the lowest shoe above the ground, if the hips stayed at their normal height.
static func _lowest_foot(M: Dictionary, d: Dictionary) -> float:
	var low := INF
	var R: Array = M.rest
	var I: Dictionary = M.idx
	for S in ["Left", "Right"]:
		var hip: Vector3 = R[I["Hips"]].origin
		var q: Quaternion = d["Hips"]
		var leg: Vector3 = R[I[S + "UpLeg"]].origin
		var knee: Vector3 = R[I[S + "Leg"]].origin
		var foot: Vector3 = R[I[S + "Foot"]].origin
		var up: Quaternion = M.limb[S + "UpLeg"]
		var lo: Quaternion = M.limb[S + "Leg"]
		var p: Vector3 = hip + q * (leg - hip)
		q = q * (d[S + "UpLeg"] as Quaternion)
		p += q * (up * (knee - leg))
		q = q * (d[S + "Leg"] as Quaternion)
		p += q * (lo * (foot - knee))
		q = q * (d[S + "Foot"] as Quaternion)
		var ankle: Vector3 = foot
		var ball: Vector3 = R[I[S + "Toes"]].origin
		var heel := Vector3(0, -ankle.y, -0.055)
		var sole := Vector3(ball.x - ankle.x, -ankle.y, ball.z - ankle.z)
		for s: Vector3 in [heel, sole, sole + Vector3(0, 0.012, 0.075)]:
			low = minf(low, (p + q * s).y)
	return low


static func _bake(M: Dictionary, clip: String, length: float, samples: int, loop: bool) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	_hip_h = M.hip_h
	var tr := { }
	for b in BONES:
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, M.path + ":" + b)
		tr[b] = t
	var tp := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(tp, M.path + ":Hips")
	var n := samples if loop else samples + 1
	var drops := PackedFloat32Array()
	var fwds := PackedFloat32Array()
	for k in n:
		var u := float(k) / samples
		var prm := _params(clip, u)
		var d := _body(prm)
		for b in BONES:
			a.rotation_track_insert_key(tr[b], length * u, _local_rot(M, b, d.get(b, Quaternion.IDENTITY)))
		drops.append(_lowest_foot(M, d) if clip in GROUNDED else prm.get("drop", 0.0))
		fwds.append(prm.get("fwd", 0.0))
	if clip in GROUNDED and n > 2:
		# The hips move softly, and the lower foot always stands on the ground instead of in it.
		var soft := PackedFloat32Array()
		for k in n:
			var s := 0.0
			for j in range(-2, 3):
				s += drops[posmod(k + j, n)] * float([0.4, 0.25, 0.05][absi(j)])
			soft.append(s)
		var high := INF
		for k in n:
			drops[k] = minf(soft[k], drops[k])
			high = minf(high, drops[k])
		# When running, both feet leave the ground for a moment instead of the hips sinking down.
		var bounce: float = { "walk": 0.045, "jog": 0.06, "sprint": 0.07 }.get(clip, 1.0)
		for k in n:
			drops[k] = minf(drops[k], high + bounce)
	for k in n:
		a.position_track_insert_key(tp, length * float(k) / samples, _hips_pos(M, drops[k], fwds[k]))
	return a


const GROUNDED := ["idle", "walk", "jog", "sprint", "crouch", "crouch_walk"]


static func _build_library(M: Dictionary) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	for c in [["idle", 4.0, 16, true], ["walk", 1.05, 16, true], ["jog", 0.72, 16, true], ["sprint", 0.56, 16, true],
			["crouch", 3.0, 8, true], ["crouch_walk", 1.2, 16, true], ["air", 1.0, 1, true], ["sit", 6.0, 12, true],
			["car_enter", 0.5, 8, false], ["down", 1.0, 1, true], ["ride", 1.0, 1, true], ["ride_stop", 1.0, 1, true]]:
		lib.add_animation(c[0], _bake(M, c[0], c[1], c[2], c[3]))
	return lib


## Puts a person together. The player has a jacket, police have a fixed shirt colour, everybody else is random.
func build(rng: RandomNumberGenerator, top := Color(-1, 0, 0), _bottom := Color(-1, 0, 0), jacket := false, style := "") -> void:
	var id: String
	if jacket:
		id = HERO
	elif top.r >= 0.0:
		id = POLICE[rng.randi() % POLICE.size()]
	elif style == "gang":
		id = GANG[rng.randi() % GANG.size()]
	elif style == "jogger":
		id = JOGGERS[rng.randi() % JOGGERS.size()]
	elif style != "" and _has(style):
		id = style
	else:
		var civ := civilians()
		id = civ[rng.randi() % civ.size()]
	mdl = _model(id)
	var info: Dictionary = mdl.info
	female = int(info.female) == 1
	var fixed := id == HERO or id in POLICE
	if id == HERO:
		scale = Vector3.ONE
	elif fixed:
		scale = Vector3.ONE * rng.randf_range(0.97, 1.03)
	else:
		# Taller, shorter, slimmer and heavier people from the same body.
		var h := rng.randf_range(0.95, 1.05)
		var w := rng.randf_range(0.93, 1.09)
		scale = Vector3(w * h, h, w * h)
	var inst: Node3D = mdl.scene.instantiate()
	inst.basis = _bm
	add_child(inst)
	skel = inst.find_children("*", "Skeleton3D", true, false)[0]
	for b in BONES:
		_bone_i[b] = skel.find_bone(b)
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		if mi.name.begins_with("x_"):
			extras.append(mi)
		elif body == null or mi.name == "Body":
			body = mi
	for mi: MeshInstance3D in [body] + extras:
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			mi.set_surface_override_material(s, mdl.mats[1 if m and m.resource_name == "Hair" else 0])
	for f in FACE:
		_face_i[f] = body.find_blend_shape_by_name(f)
		_face_v[f] = 0.0
	_blink_t = rng.randf_range(0.2, 4.0)
	_gest_t = rng.randf() * 20.0
	var skin := _v3(info.skin)
	var hair := _v3(info.hair)
	if not fixed:
		skin *= rng.randf_range(0.78, 1.18)
		hair = hair.lerp(_v3([0.03, 0.02, 0.015]) if hair.x < 0.2 else hair * 0.7, rng.randf())
	var params := { "c_skin": Vector4(skin.x, skin.y, skin.z, 1), "c_hair": Vector4(hair.x, hair.y, hair.z, 1) }
	var slot := { "3": "c_top", "4": "c_shirt", "5": "c_bottom", "6": "c_shoes", "9": "c_extra", "15": "c_extra", "16": "c_extra" }
	for k in info.vary:
		var list: Array = info.vary[k]
		var c: Array = list[rng.randi() % list.size()]
		var f := rng.randf_range(0.85, 1.12)
		params[slot[k]] = Vector4(c[0] * f, c[1] * f, c[2] * f, 1)
	# Some people wear glasses, a cap or a backpack. Every person has these ready, made to fit.
	var on := {}
	if not fixed and id != "rosa":
		if rng.randf() < 0.14:
			on["glasses"] = true
		elif rng.randf() < 0.12:
			on["shades"] = true
		var r := rng.randf()
		if r < (0.16 if not female else 0.08):
			on["cap"] = true
		elif r < (0.22 if not female else 0.13):
			on["beanie"] = true
		if rng.randf() < 0.16:
			on["backpack"] = true
	for x in extras:
		var key := String(x.name).substr(2)
		x.visible = on.has(key)
		if not x.visible:
			x.queue_free()
	extras = extras.filter(func(x): return x.visible)
	if on.has("cap") and extras.any(func(x): return x.name == "x_cap") or on.has("beanie") and extras.any(func(x): return x.name == "x_beanie"):
		params["no_hair"] = 1.0
	for mi: MeshInstance3D in [body] + extras:
		for k in params:
			if k != "no_hair" or mi == body:
				mi.set_instance_shader_parameter(k, params[k])
	head = _attach("Head", mdl.head_c, Quaternion.IDENTITY)
	var hand: Vector3 = mdl.rest[mdl.idx["RightHand"]].origin
	var along: Vector3 = (hand - mdl.rest[mdl.idx["RightForeArm"]].origin).normalized()
	hand_r = _attach("RightHand", hand + along * 0.075, mdl.limb["RightHand"])
	var lh: Vector3 = mdl.rest[mdl.idx["LeftHand"]].origin
	hand_l = _attach("LeftHand", lh + (lh - mdl.rest[mdl.idx["LeftForeArm"]].origin).normalized() * 0.075, mdl.limb["LeftHand"])
	_phone = MeshInstance3D.new()
	_phone.mesh = Props.mesh("phone")
	_phone.rotation.y = PI / 2
	_phone.position = Vector3(0.02, 0.0, -0.02)
	_phone.visible = false
	hand_r.add_child(_phone)
	_ap = AnimationPlayer.new()
	inst.add_child(_ap)
	_ap.root_node = NodePath("..")
	_ap.add_animation_library("", mdl.lib)
	_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_clip = "idle"
	_ap.play("idle")
	_ap.seek(rng.randf() * 3.0, true)
	for v in find_children("*", "GeometryInstance3D", true, false):
		v.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


static func _has(id: String) -> bool:
	return id == HERO or id in POLICE or id in GANG or id in JOGGERS or id in civilians() or id == "rosa"


## Everybody who just lives in the city: the first people and the ones who wear their clothes.
static func civilians() -> Array:
	if _civ.is_empty():
		if _info.is_empty():
			_info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "people.json"))
		for id in _info:
			if id in CIVILIANS or String(_info[id].get("base", "")) in CIVILIANS:
				_civ.append(id)
	return _civ


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## A point that follows a bone. "turn" is the limb's rotation into the T pose, so the point keeps the game's directions.
func _attach(bone: String, at: Vector3, turn: Quaternion) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skel.add_child(ba)
	var n := Node3D.new()
	n.transform = (mdl.rest[mdl.idx[bone]] as Transform3D).affine_inverse() * Transform3D(Basis(turn.inverse()) * _bm, at)
	ba.add_child(n)
	return n


static func _cloth_mat(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if _cloth.has(key):
		return _cloth[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	_cloth[key] = m
	return m


func animate(speed: float, delta: float) -> void:
	var clip := ""
	var rate := 1.0
	if _special > 0.0:
		_special -= delta
		clip = _clip
	elif action == "sit":
		clip = "sit"
	elif action == "down":
		clip = "down"
	elif action == "ride" or action == "ride_stop":
		clip = action
	elif airborne:
		clip = "air"
	elif crouching:
		clip = "crouch_walk" if speed > 0.3 else "crouch"
		rate = clampf(speed / CROUCH_V, 0.6, 1.5)
	elif speed < 0.25:
		clip = "idle"
	elif speed < 2.4:
		clip = "walk"
		rate = clampf(speed / WALK_V, 0.5, 1.6)
	elif speed < 5.6:
		clip = "jog"
		rate = clampf(speed / JOG_V, 0.7, 1.4)
	else:
		clip = "sprint"
		rate = clampf(speed / SPRINT_V, 0.8, 1.3)
	if clip != _clip:
		_ap.play(clip, 0.2 if clip != "air" else 0.12)
		_clip = clip
	if clip == "idle" or clip == "sit" or clip == "down" or _special > 0.0:
		rate = 1.0
	_ap.speed_scale = rate
	_ap.advance(delta)
	_layers(delta)


func _layers(delta: float) -> void:
	_punch_t = maxf(0.0, _punch_t - delta)
	_shoot_t = maxf(0.0, _shoot_t - delta)
	_recoil = maxf(0.0, _recoil - delta * 9.0)
	var aim_on := aiming or _shoot_t > 0.0
	_aim_w = move_toward(_aim_w, 1.0 if aim_on else 0.0, delta * 7.0)
	var phone_on := action == "phone"
	_phone_w = move_toward(_phone_w, 1.0 if phone_on else 0.0, delta * 3.0)
	_phone.visible = _phone_w > 0.6 or (_gest == "film" and _gest_w > 0.5)
	if _aim_w > 0.0:
		var p := aim_pitch + (0.45 if crouching else 0.0)
		var k := _recoil
		_blend({ "Right": [1.45 + p + 0.18 * k, 0.05, 0.1, 0.12 + 0.3 * k], "Left": [1.35 + p + 0.12 * k, 0.05, 0.5, 0.55 + 0.2 * k] },
			_aim_w, { "Neck": Quaternion(AX, aim_pitch * 0.3), "Head": Quaternion(AX, aim_pitch * 0.4) })
	if _phone_w > 0.0 and _aim_w < 0.5:
		_blend({ "Right": [0.25, 0.45, -0.25, 2.45] }, _phone_w * (1.0 - _aim_w), { "Head": Quaternion(AY, -0.12) })
	_prop_arms(delta)
	_act(delta)
	_look_around(delta)
	_place_gun(delta)
	_face(delta)
	_hands(delta)
	_place_props()
	if _punch_t > 0.0:
		var u := 1.0 - _punch_t / 0.32
		var w := sin(clampf(u, 0.0, 1.0) * PI)
		_blend({ "Right": [1.5, 0.15, 0.25, 0.05] }, w, { "UpperChest": Quaternion(AZ, 0.25), "Chest": Quaternion(AZ, 0.2) })



# ---------------------------------------------------------------- hands, fingers and things in the hands

## Puts something in a hand (0 = left, 1 = right). "" empties the hand.
func carry(side: int, what: String) -> void:
	props[side] = what
	if _pm[side]:
		(_pm[side] as Node).queue_free()
		_pm[side] = null
	if what != "" and Props.mesh(what) != null:
		_pm[side] = Props.make(what)
		add_child(_pm[side])
		_use_t = randf_range(3.0, 9.0)


func _grip_for(side: int) -> String:
	var g := _gest if _gest_w > 0.4 else ""
	if side == 1:
		if _aim_w > 0.3 or (_gun != null and _gun.visible):
			return "gun"
		if _phone.visible:
			return "phone"
		if _punch_t > 0.0:
			return "fist"
	elif _aim_w > 0.3:
		return "support"
	if props[side] != "":
		return PROP_GRIP.get(props[side], "carry")
	if g in ["handsup", "flail", "wave", "cower"]:
		return "open"
	if g == "talk" or g == "argue":
		return "open" if is_talking() and sin(_gest_t * (2.1 + side)) > 0.2 else "rest"
	if g == "fold":
		return "loose"
	if _clip == "ride" or _clip == "ride_stop":
		return "carry"
	if _clip == "sprint" or _clip == "jog":
		return "loose"
	if mood == "angry":
		return "fist"
	return "rest"


func _hands(delta: float) -> void:
	if mdl.fing.size() < 2 or global_position.distance_squared_to(eye) > 22.0 * 22.0:
		return
	for s in 2:
		var spec: Array = GRIPS[_grip_for(s)]
		var cur: PackedFloat32Array = _fv[s]
		var moved := false
		for k in 10:
			var f := k / 2                          # 0 thumb, 1 index, 2 middle, 3 ring, 4 pinky
			var t: float = spec[k % 2] if f == 0 else (spec[4 + k % 2] if f == 1 else spec[2 + k % 2] + (0.08 if f == 4 else 0.0))
			var v := move_toward(cur[k], t, delta * 7.0)
			if v != cur[k]:
				cur[k] = v
				moved = true
		_fv[s] = cur
		if moved or _fdirty[s]:
			_fdirty[s] = false
			var list: Array = mdl.fing[SIDES[s]]
			for k in 10:
				var e: Array = list[k]
				skel.set_bone_pose_rotation(e[0], (e[1] as Quaternion) * Quaternion(e[2], cur[k]))


## Arms of people who hold a cup, food, a cigarette or a newspaper. Now and then it goes to the mouth.
func _prop_arms(delta: float) -> void:
	var r: String = props[1]
	if r == "" or _aim_w > 0.3 or _gest_w > 0.5:
		_use = 0.0
		return
	_use_t -= delta
	if _use_t <= 0.0 and r in ["cup", "hotdog", "icecream", "cigarette"]:
		_use = minf(1.0, _use + delta / 1.9)
		if _use >= 1.0:
			_use = 0.0
			_use_t = randf_range(6.0, 13.0)
			if r == "cigarette" and on_puff.is_valid() and head:
				on_puff.call(head.global_position - global_basis.z * 0.15, -global_basis.z)
	var lift := sin(_use * PI)
	match r:
		"cup", "hotdog", "icecream":
			_blend({ "Right": [lerpf(0.30, 0.55, lift), 0.12, lerpf(0.30, 0.62, lift), lerpf(1.30, 2.30, lift)] }, 0.9,
				{ "Head": Quaternion(AX, -0.12 * lift) })
		"cigarette":
			_blend({ "Right": [lerpf(0.10, 0.45, lift), 0.18, lerpf(0.25, 0.62, lift), lerpf(1.05, 2.40, lift)] }, 0.9, {})
		"newspaper":
			_blend({ "Right": [0.85, 0.06, 0.38, 1.35], "Left": [0.85, 0.06, 0.38, 1.35] }, 1.0, { "Head": Quaternion(AX, 0.22) })


func _place_props() -> void:
	if _pm[0] == null and _pm[1] == null:
		return
	if global_position.distance_squared_to(eye) > 45.0 * 45.0:
		return
	var yaw := Basis(Vector3.UP, global_rotation.y)       # the person's direction, always upright
	for s in 2:
		var mi: MeshInstance3D = _pm[s]
		if mi == null:
			continue
		var hand: Node3D = hand_l if s == 0 else hand_r
		var at := hand.global_position
		var what: String = props[s]
		if what in HANGS:
			mi.global_transform = Transform3D(yaw * Basis(Vector3.UP, PI / 2), at + Vector3.DOWN * 0.02)
		elif what == "cigarette":
			mi.global_transform = Transform3D(yaw * Basis(Vector3.UP, PI * 0.25), at - yaw.z * 0.02)
		elif what == "newspaper":
			mi.global_transform = Transform3D(yaw * Basis(Vector3.UP, PI), (hand_l.global_position + hand_r.global_position) * 0.5 + Vector3.UP * 0.06)
		else:
			mi.global_transform = Transform3D(yaw, at + Vector3.UP * 0.02 - yaw.z * 0.02)


## What the arms do while somebody talks, gives up, films or panics.
func _act(delta: float) -> void:
	_gest_t += delta
	if gesture != _gest:
		_gest_w = move_toward(_gest_w, 0.0, delta * 5.0)
		if _gest_w <= 0.0:
			_gest = gesture
	elif _gest != "":
		_gest_w = move_toward(_gest_w, 1.0, delta * 4.0)
	if _gest == "" or _gest_w <= 0.0 or _aim_w > 0.5:
		return
	var w := _gest_w * _gest_w * (3.0 - 2.0 * _gest_w)
	var t := _gest_t
	match _gest:
		"handsup":
			var sh := 0.05 * sin(t * 17.0)
			_blend({ "Right": [1.55 + sh, 1.42, 0.0, 1.55], "Left": [1.55 - sh, 1.42, 0.0, 1.6] }, w, { "UpperChest": Quaternion(AX, -0.08) })
		"film":
			var sw := 0.03 * sin(t * 1.7)
			_blend({ "Right": [1.0 + sw, 0.10, 0.22, 1.02], "Left": [1.0 + sw, 0.12, 0.30, 1.08] }, w, {})
			_phone.global_transform = Transform3D(global_basis.orthonormalized() * Basis(Vector3(0, 0, 1), PI * 0.5), (hand_r.global_position) + global_basis.orthonormalized() * Vector3(-0.05, 0.05, -0.03)) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
		"talk":
			# Hands move more while the mouth moves.
			var live := 1.0 if _talk_t >= 0.0 else 0.25
			var a := sin(t * 2.3) * 0.5 + sin(t * 3.7 + 1.0) * 0.5
			var b := sin(t * 1.9 + 2.0) * 0.5 + sin(t * 4.1) * 0.5
			_blend({ "Right": [0.28 + 0.32 * live + 0.22 * a * live, 0.22, 0.10 + 0.22 * b * live, 1.15 + 0.35 * a * live] },
				w * lerpf(0.35, 0.95, live), {})
			_blend({ "Left": [0.22 + 0.25 * live + 0.2 * b * live, 0.2, 0.15 - 0.2 * a * live, 1.05 + 0.3 * b * live] }, w * lerpf(0.2, 0.8, live), {})
		"argue":
			var live := 1.0 if _talk_t >= 0.0 else 0.0
			var jab := sin(t * 7.5) * live
			if live > 0.5:
				_blend({ "Right": [1.15 + 0.22 * jab, 0.12, 0.1, 0.75 - 0.35 * jab], "Left": [0.5, 0.45, -0.1, 1.1 + 0.3 * jab] }, w,
					{ "UpperChest": Quaternion(AX, 0.10 + 0.06 * jab) })
			else:                                    # arms crossed, waiting
				_blend({ "Right": [0.12, 0.14, 0.50, 1.62], "Left": [0.24, 0.14, 0.50, 1.70] }, w, {})
		"cower":
			_blend({ "Right": [1.75, 0.55, -0.1, 2.35], "Left": [1.75, 0.55, -0.1, 2.35] }, w,
				{ "Head": Quaternion(AX, 0.45), "Neck": Quaternion(AX, 0.3) })
		"flail":
			_blend({ "Right": [2.45 + 0.35 * sin(t * 13.0), 0.35, 0.0, 0.7 + 0.3 * sin(t * 11.0)],
				"Left": [2.45 - 0.35 * sin(t * 13.0), 0.35, 0.0, 0.7 - 0.3 * sin(t * 11.0)] }, w, {})
		"wave":
			_blend({ "Right": [1.6, 1.05, 0.0, 1.3 + 0.35 * sin(t * 9.0)] }, w, {})
		"fold", "lean":                              # arms crossed; leaning back on a wall
			_blend({ "Right": [0.12, 0.14, 0.50, 1.62], "Left": [0.24, 0.14, 0.50, 1.70] }, w,
				{ "UpperChest": Quaternion(AX, -0.10 if _gest == "lean" else 0.0), "Spine": Quaternion(AX, -0.06 if _gest == "lean" else 0.0) })
		"behind":                                    # hands behind the back, looking at a shop window
			_blend({ "Right": [-0.45, 0.20, 0.42, 1.25], "Left": [-0.45, 0.20, 0.42, 1.25] }, w, {})


## Turns the head (and a little of the neck) to something interesting.
func _look_around(delta: float) -> void:
	var on := look_on and action != "down" and _aim_w < 0.3 and _gest != "cower"
	var want := Vector2.ZERO
	if on:
		var l: Vector3 = global_transform.affine_inverse() * look_at_pos - Vector3(0, float(mdl.head_c.y), 0)
		want = Vector2(atan2(-l.x, -l.z), atan2(l.y, Vector2(l.x, l.z).length()))
		if absf(want.x) > 1.9:
			on = false
		want = Vector2(clampf(want.x, -1.15, 1.15), clampf(want.y, -0.6, 0.6))
	if on:
		_look = _look.lerp(want, 1.0 - exp(-7.0 * delta)) if _look_w > 0.05 else want
	_look_w = move_toward(_look_w, 1.0 if on else 0.0, delta * 2.5)
	var nod := 0.0
	if _talk_t >= 0.0:
		nod = 0.05 * sin(_gest_t * 5.3) + 0.03 * sin(_gest_t * 8.1)
	if _look_w > 0.0:
		_setb("Neck", _local_rot(mdl, "Neck", Quaternion(AZ, _look.x * 0.4) * Quaternion(AX, -_look.y * 0.35)), _look_w)
		_setb("Head", _local_rot(mdl, "Head", Quaternion(AZ, _look.x * 0.6) * Quaternion(AX, -_look.y * 0.65 + nod)), _look_w)


## Starts moving the lips. "shape" has two numbers for every moment: how open, how round.
func speak(shape: PackedByteArray) -> void:
	_talk = shape
	_talk_t = 0.0


func is_talking() -> bool:
	return _talk_t >= 0.0


func _face(delta: float) -> void:
	if _talk_t >= 0.0:
		_talk_t += delta
		if _talk_t * 30.0 >= _talk.size() / 2 - 1:
			_talk_t = -1.0
	if _face_i.blink < 0 or global_position.distance_squared_to(eye) > FACE_REACH * FACE_REACH:
		return
	var open := 0.0
	var oo := 0.0
	if _talk_t >= 0.0:
		var p := _talk_t * 30.0
		var i := int(p)
		var f := p - i
		open = lerpf(_talk[i * 2], _talk[i * 2 + 2], f) / 255.0
		oo = lerpf(_talk[i * 2 + 1], _talk[i * 2 + 3], f) / 255.0
	elif mood == "fear":
		open = 0.16
	if _gest == "flail":
		open = maxf(open, 0.55 + 0.2 * sin(_gest_t * 6.0))
	_blink_t -= delta
	var blink := 0.0
	if action == "down":
		blink = 1.0
	elif _blink_t < 0.0:
		blink = sin(clampf(-_blink_t / 0.16, 0.0, 1.0) * PI)
		if _blink_t < -0.16:
			# Sometimes people blink twice.
			_blink_t = 0.12 if randf() < 0.15 else randf_range(1.6, 5.5) * (0.5 if mood == "fear" else 1.0)
	var k := 1.0 - exp(-9.0 * delta)
	_shape("blink", blink)
	_shape("open", open)
	_shape("oo", oo)
	_shape("smile", lerpf(_face_v.smile, 0.75 if mood == "smile" else 0.0, k))
	_shape("fear", lerpf(_face_v.fear, 1.0 if mood == "fear" else 0.0, k))
	_shape("angry", lerpf(_face_v.angry, 1.0 if mood == "angry" else 0.0, k))


func _shape(f: String, v: float) -> void:
	if absf(v - float(_face_v[f])) > 0.004 or (v == 0.0 and _face_v[f] != 0.0):
		_face_v[f] = v
		body.set_blend_shape_value(_face_i[f], v)


func _blend(arms: Dictionary, w: float, extra: Dictionary) -> void:
	for side in arms:
		var v: Array = arms[side]
		var s := 1.0 if side == "Left" else -1.0
		var a := _arm(s, v[0], v[1], v[2], v[3])
		_setb(side + "Arm", _local_rot(mdl, side + "Arm", a[0]), w)
		_setb(side + "ForeArm", _local_rot(mdl, side + "ForeArm", a[1]), w)
	for b in extra:
		_setb(b, _local_rot(mdl, b, extra[b]), w)


func _setb(bone: String, q: Quaternion, w: float) -> void:
	var i: int = _bone_i[bone]
	var cur := skel.get_bone_pose_rotation(i)
	skel.set_bone_pose_rotation(i, cur.slerp(q, clampf(w, 0.0, 1.0)))


func punch() -> void:
	_punch_t = 0.32



func hold(k: int) -> void:
	held = k
	if k > 0 and _gun == null:
		_gun = MeshInstance3D.new()
		_gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_gun.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(_gun)
		_flash = Weapons.make_flash()
		_gun.add_child(_flash)
	if _gun:
		_gun.mesh = Weapons.gun_mesh(k) if k > 0 else null
		_gun.visible = k > 0
		if k > 0:
			_flash.position = Weapons.muzzle(k) + Vector3(0, 0, -0.08)


func aim_weight() -> float:
	return _aim_w


func muzzle_global() -> Vector3:
	if _gun and _gun.visible:
		return _gun.global_transform * Weapons.muzzle(held)
	return hand_r.global_position if hand_r else global_position + Vector3.UP * 1.3


func _place_gun(delta: float) -> void:
	if _gun == null:
		return
	_flash_t -= delta
	_flash.visible = _flash_t > 0.0
	_gun.visible = held > 0 and (not holster or _aim_w > 0.3) and action != "phone" and action != "sit"
	if not _gun.visible:
		return

	var pitch := lerpf(-1.05, aim_pitch, _aim_w)
	var b := Basis(Vector3.RIGHT, pitch)
	var p := hand_r.global_position
	_gun.global_transform = Transform3D(global_basis.orthonormalized() * b, p) * Transform3D(Basis(), Vector3(0, 0.03, 0.02))



func set_layer(mask: int) -> void:
	_layer_rec(self, mask)


func _layer_rec(n: Node, mask: int) -> void:
	for ch in n.get_children():
		if ch is VisualInstance3D:
			(ch as VisualInstance3D).layers = mask
		_layer_rec(ch, mask)



func shoot() -> void:
	_shoot_t = 0.7
	_recoil = 1.0
	_flash_t = 0.05
	if _flash:
		_flash.rotation.z = randf() * TAU


func play_enter_car() -> void:
	_special = 0.5
	_clip = "car_enter"
	_ap.play("car_enter", 0.1)


func play_exit_car() -> void:
	_special = 0.5
	_clip = "car_enter"
	_ap.play_backwards("car_enter", 0.0)



func set_shadow(on: bool) -> void:
	if body and (body.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF) != on:
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF



func fall() -> void:
	action = "down"
	_ap.play("down", 0.15)
	_clip = "down"
	_ap.advance(0.15)
