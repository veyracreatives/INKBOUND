class_name WorldPlan
extends RefCounted
## Decides which world (and time of day) each stretch of the endless run uses.
## Lap 1 always goes Meadow > Desert > Frost > Lagoon > Ember. Every later lap
## reshuffles the order and moves on to sunset, then night, so the loop never
## feels like the same trip twice.

var seed_value := 0
## Debug/testing: start this many worlds further along the plan.
var offset := 0
## Level mode: every stretch uses this (world, time). x < 0 means not fixed.
var fixed := Vector2i(-1, -1)
var _cache: Array[Vector2i] = []


func reset(s: int, start_offset: int = 0) -> void:
	seed_value = s
	offset = start_offset
	fixed = Vector2i(-1, -1)
	_cache.clear()


func segment_at(meters: float) -> int:
	return int(floorf(maxf(meters, 0.0) / Worlds.WORLD_METERS)) + offset


## (world index, time index) for a segment.
func entry(seg: int) -> Vector2i:
	if fixed.x >= 0:
		return fixed
	while _cache.size() <= seg:
		_extend()
	return _cache[seg]


func at(meters: float) -> Vector2i:
	return entry(segment_at(meters))


## 0..1: how far the sky has faded toward the next world.
func blend(meters: float) -> float:
	if fixed.x >= 0:
		return 0.0
	var into := fposmod(maxf(meters, 0.0), Worlds.WORLD_METERS)
	return smoothstep(Worlds.WORLD_METERS - Worlds.BLEND_METERS, Worlds.WORLD_METERS, into)


func _extend() -> void:
	var count := Worlds.LIST.size()
	var lap := int(_cache.size() / count)
	var order: Array[int] = []
	for i in count:
		order.append(i)
	if lap > 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value * 31 + lap
		for i in range(count - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp := order[i]
			order[i] = order[j]
			order[j] = tmp
		if order[0] == _cache[_cache.size() - 1].x:
			var t2 := order[0]
			order[0] = order[1]
			order[1] = t2
	for w in order:
		_cache.append(Vector2i(w, lap % Worlds.TIMES.size()))
