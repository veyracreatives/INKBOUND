class_name Island
extends RefCounted
## A floating sketchbook page with a printed (dotted) road from entry to exit.
## Normally drawn from a Blender-rendered sprite; `polygon` is its walkable top.

var id := 0
var world := 0
var center := Vector2.ZERO
var half := Vector2.ZERO
var polygon := PackedVector2Array()
var road := PackedVector2Array()
var connected := false
## Level mode: the finish island, or the boss arena on boss levels.
var goal := false
var arena := false

# Sprite art (Blender render). When texture is null the island is drawn procedurally.
var texture: Texture2D
var sprite_rect := Rect2()
var flip := false

# Procedural fallback look.
var outline := PackedVector2Array()
var inner := PackedVector2Array()
var lines: Array[PackedVector2Array] = []
var margin := PackedVector2Array()
var doodles: Array[Dictionary] = []
var paper := Color("#fffaf0")
var edge := Color("#f0dfbd")


func entry() -> Vector2:
	return road[0]


func exit() -> Vector2:
	return road[road.size() - 1]


func top() -> float:
	if texture != null:
		return sprite_rect.position.y
	return center.y - half.y * 1.08


func bottom() -> float:
	if texture != null:
		return sprite_rect.end.y
	return center.y + half.y * 1.08


func contains(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, polygon)


func nearest_road_index(p: Vector2, radius: float) -> int:
	var best := -1
	var best_d2 := radius * radius
	for k in road.size():
		var d2 := road[k].distance_squared_to(p)
		if d2 < best_d2:
			best_d2 = d2
			best = k
	return best
