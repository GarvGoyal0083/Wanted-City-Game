extends RefCounted

## Things people carry (cups, bags, food, newspapers) and cafe furniture. Made in Blender: blender/make_props.py

const FILE := "res://models/props/props.glb"

static var _meshes := {}


static func mesh(name: String) -> Mesh:
	if _meshes.is_empty():
		var n: Node = (load(FILE) as PackedScene).instantiate()
		for m in n.find_children("*", "MeshInstance3D", true, false):
			_meshes[m.name] = (m as MeshInstance3D).mesh
		n.free()
	return _meshes.get(name)


## A new object to put in a hand.
static func make(name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(name)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visibility_range_end = 45.0
	return mi
