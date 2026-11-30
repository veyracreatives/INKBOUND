class_name Track
extends RefCounted
## The single road Inky follows: printed island roads joined by the player's ink.
## Distances are absolute (they survive pruning of old points behind Inky).

## FLY: the path Inky flies along under a propeller cap (not drawn, can't be cut).
enum Kind { ROAD, INK, FLY }

var points := PackedVector2Array()
var dist := PackedFloat32Array()
var kinds := PackedByteArray()
## Island id for ROAD points, -1 for ink.
var owners := PackedInt32Array()


func clear() -> void:
	points = PackedVector2Array()
	dist = PackedFloat32Array()
	kinds = PackedByteArray()
	owners = PackedInt32Array()


func size() -> int:
	return points.size()


func length() -> float:
	return dist[dist.size() - 1] if dist.size() > 0 else 0.0


func end_point() -> Vector2:
	return points[points.size() - 1]


## Appends a point. Returns the length added.
func add(p: Vector2, kind: int, owner: int = -1) -> float:
	var added := 0.0
	if points.size() > 0:
		added = points[points.size() - 1].distance_to(p)
		if added < 0.5:
			return 0.0
		dist.append(dist[dist.size() - 1] + added)
	else:
		dist.append(0.0)
	points.append(p)
	kinds.append(kind)
	owners.append(owner)
	return added


## Index of the segment start at distance d.
func index_at(d: float) -> int:
	if dist.size() < 2:
		return 0
	return clampi(dist.bsearch(d, false) - 1, 0, dist.size() - 2)


func sample(d: float) -> Vector2:
	var n := points.size()
	if n == 0:
		return Vector2.ZERO
	if n == 1 or d <= dist[0]:
		return points[0]
	if d >= dist[n - 1]:
		return points[n - 1]
	var i := index_at(d)
	var seg := dist[i + 1] - dist[i]
	var t := 0.0 if seg <= 0.0 else (d - dist[i]) / seg
	return points[i].lerp(points[i + 1], t)


## Keeps points 0..keep_index. Returns {"ink": removed ink length, "owners": removed island ids}.
func truncate(keep_index: int) -> Dictionary:
	var removed_ink := 0.0
	var removed_owners: Array[int] = []
	for j in range(keep_index + 1, points.size()):
		if kinds[j] == Kind.INK:
			removed_ink += dist[j] - dist[j - 1]
		var o := owners[j]
		if o >= 0 and not removed_owners.has(o):
			removed_owners.append(o)
	points = points.slice(0, keep_index + 1)
	dist = dist.slice(0, keep_index + 1)
	kinds = kinds.slice(0, keep_index + 1)
	owners = owners.slice(0, keep_index + 1)
	return {"ink": removed_ink, "owners": removed_owners}


## Nearest ink point to p that lies at least min_d along the track, or -1.
func nearest_ink_index(p: Vector2, min_d: float, radius: float) -> int:
	var best := -1
	var best_d2 := radius * radius
	for j in range(points.size()):
		if kinds[j] != Kind.INK or dist[j] < min_d:
			continue
		var d2 := points[j].distance_squared_to(p)
		if d2 < best_d2:
			best_d2 = d2
			best = j
	return best


func last_road_owner() -> int:
	for j in range(owners.size() - 1, -1, -1):
		if owners[j] >= 0:
			return owners[j]
	return -1


## Drops points far behind distance d to keep the track small.
func prune_before(d: float) -> void:
	var k := 0
	while k + 2 < points.size() and dist[k + 1] < d:
		k += 1
	if k > 0:
		points = points.slice(k)
		dist = dist.slice(k)
		kinds = kinds.slice(k)
		owners = owners.slice(k)
