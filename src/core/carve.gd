class_name Carve
extends RefCounted
## The cuts every storey shape is made with: rooms, walls, doorways and planks laid on the
## tiles of a World. FloorGen and the skeletons (Skeletons, Labyrinth, Keep, Cave and the
## others) call it; it knows none of them.

## A room is at least ROOM_LEAST tiles across; one that fits in ROOM_MOST stays
## whole at the chance WHOLE, and is cut again otherwise.
const ROOM_LEAST := 3
const ROOM_MOST := Vector2i(12, 8)
const WHOLE := 0.4
## The most doorways opened beyond those that join every room, and the least walk
## between the two sides of one, or of a bridge beyond the first of a pair; the share
## of doorways that hold a sliding door.
const LOOPS := 6
const APART := 14
const DOORS := 0.6
## The share of doors that start open.
const OPEN_DOORS := 0.3

## The tile kinds Native.doorways and Native.doorway deal in.
static var _door_kinds := PackedByteArray([World.WALL, World.FLOOR, World.DOOR, World.DOOR_OPEN])


## The middle tile of `r`.
static func centre(r: Rect2i) -> Vector2i:
	return r.position + r.size / 2


## Cuts the floor `r` into rooms with walls one tile thick: across its longer
## side (measured against `most`) while each part keeps ROOM_LEAST, until a
## part fits in `most` and stays whole at the chance WHOLE. A `gallery` cut
## is two walls with a hall one tile wide between them.
static func split(
	w: World, r: Rect2i, galleries: Array[Rect2i], gallery := false, most := ROOM_MOST
) -> void:
	var wide := r.size.x * most.y >= r.size.y * most.x
	var span := r.size.x if wide else r.size.y
	var fits := r.size.x <= most.x and r.size.y <= most.y
	gallery = gallery and span >= 2 * ROOM_LEAST + 3
	var cut := 3 if gallery else 1
	if span < 2 * ROOM_LEAST + cut or (fits and w.rng.randf() < WHOLE):
		w.rooms.append(r)
		return
	var at := w.rng.randi_range(ROOM_LEAST, span - ROOM_LEAST - cut)
	var axis := Vector2i(1, 0) if wide else Vector2i(0, 1)
	var across := Vector2i.ONE - axis
	var wall := Rect2i(r.position + axis * at, axis * cut + across * r.size)
	fill(w, wall, World.WALL)
	if gallery:
		var hall := Rect2i(wall.position + axis, axis + across * r.size)
		fill(w, hall, World.FLOOR)
		galleries.append(hall)
	split(w, Rect2i(r.position, r.size - axis * (span - at)), galleries, false, most)
	split(
		w,
		Rect2i(r.position + axis * (at + cut), r.size - axis * (at + cut)),
		galleries,
		false,
		most
	)


## Doorways in the walls between rooms and galleries. Parts a walk already joins count
## as one. In a random order, a
## wall tile with two different parts on opposite sides and wall on the other two
## opens when it joins parts not yet joined, until all are one. DOORS of them hold a
## sliding door, OPEN_DOORS of those open. Returns the tiles left that could still
## have been doorways: [tile, across, part, part], where parts below w.rooms.size()
## are rooms.
static func doorways(w: World, galleries: Array[Rect2i]) -> Array:
	var parts := w.rooms.duplicate()
	parts.append_array(galleries)
	var cut := Native.doorways(
		parts,
		w.tiles,
		Masks.floor_of(w),
		w.secrets.keys(),
		w.rng,
		_door_kinds,
		DOORS,
		OPEN_DOORS,
		Grid.W
	)
	w.tiles = cut[0]
	var spots: PackedInt32Array = cut[1]
	var left := []
	for i in range(0, spots.size(), 4):
		var across := Vector2i.DOWN if spots[i + 1] == 1 else Vector2i.RIGHT
		left.append([Grid.at(spots[i]), across, spots[i + 2], spots[i + 3]])
	return left


## Up to `most` more doorways on `spots` (from doorways), each only where the walk
## between its two sides is at least APART steps, so that a hunted fox has somewhere
## to slip away. Each joins `links`. Returns the spots left.
static func loops(w: World, spots: Array, links: Array, most := LOOPS) -> Array:
	var open := Masks.floor_of(w)
	var cut := 0
	var left := []
	for s: Array in spots:
		var p: Vector2i = s[0]
		var d: Vector2i = s[1]
		if cut < most and walled(w, p, d) and Grid.distance(p - d, open, p + d) >= APART:
			doorway(w, p)
			open[Grid.index(p)] = 1
			links.append({at = p, a = p - d, b = p + d})
			cut += 1
		else:
			left.append(s)
	return left


## A doorway at p: a sliding door at the chance DOORS (open at OPEN_DOORS), else bare.
static func doorway(w: World, p: Vector2i) -> void:
	w.tiles = Native.doorway(w.tiles, Grid.index(p), w.rng, _door_kinds, DOORS, OPEN_DOORS)


## p is a wall with wall on both sides across `across`, and no hidden door there.
static func walled(w: World, p: Vector2i, across: Vector2i) -> bool:
	return Native.walled(w.tiles, w.secrets, p, across, World.WALL, Grid.W)


## A plank across the sky on row y from `west` to `east`, through an opening
## in each of their outer walls.
static func bridge(w: World, west: Rect2i, east: Rect2i, y: int) -> void:
	for x in range(west.end.x, east.position.x):
		w.tiles[Grid.index(Vector2i(x, y))] = World.BRIDGE
	w.tiles[Grid.index(Vector2i(west.end.x - 1, y))] = World.FLOOR
	w.tiles[Grid.index(Vector2i(east.position.x, y))] = World.FLOOR


## Lays `t` on every tile of `r` that lies on the board.
static func fill(w: World, r: Rect2i, t: int) -> void:
	w.tiles = Native.fill(w.tiles, r, t, Grid.W)
