class_name HouseArt
extends RefCounted
## Loads the Blender-rendered world houses and the door layout of their cut-aways
## (assets/houses/houses.json, written by tools/blender/make_houses.py).

const DIR := "res://assets/houses/"

static var _data := {}
static var _tex := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "houses.json"))
		if parsed is Dictionary:
			_data = parsed
	return _data


## Entry for one world: {"house": {...}, "inside": {...}, "open": {...}, "boss_open": {...}}.
static func world(world_id: String) -> Dictionary:
	return (data().get("worlds", {}) as Dictionary).get(world_id, {})


static func texture(file: String) -> Texture2D:
	if not _tex.has(file):
		_tex[file] = load(DIR + file)
	return _tex[file]


static func v2(a: Variant) -> Vector2:
	var arr: Array = a
	return Vector2(float(arr[0]), float(arr[1]))
