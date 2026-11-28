class_name IslandArt
extends RefCounted
## Loads the Blender-rendered island sprites and their walkable outlines
## (assets/islands/islands.json, written by tools/blender/make_islands.py).

const DIR := "res://assets/islands/"

static var _data := {}
static var _tex := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var text := FileAccess.get_file_as_string(DIR + "islands.json")
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Dictionary:
			_data = parsed
	return _data


static func available() -> bool:
	return not data().is_empty()


static func variants(world_id: String) -> Array:
	var out: Array = []
	var worlds: Dictionary = data().get("worlds", {})
	for e in worlds.get(world_id, []):
		if not bool(e["start"]):
			out.append(e)
	return out


static func start(world_id: String) -> Dictionary:
	var worlds: Dictionary = data().get("worlds", {})
	for e in worlds.get(world_id, []):
		if bool(e["start"]):
			return e
	return {}


static func texture(file: String) -> Texture2D:
	if not _tex.has(file):
		_tex[file] = load(DIR + file)
	return _tex[file]
