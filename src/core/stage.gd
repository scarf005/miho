class_name Stage
extends RefCounted
## A stand-in world to read a rule from: an unlit hall with Miho at ME and room for a feature
## of the floor at AT. The text and the 도감 run the rules on it.

const ME := Vector2i(4, 8)
const AT := Vector2i(5, 8)


## An unlit hall walled all round, Miho at ME, full health.
static func world() -> World:
	var w := World.new()
	w.tiles.resize(Grid.W * Grid.H)
	w.tiles.fill(World.FLOOR)
	for x in Grid.W:
		w.tiles[x] = World.WALL
		w.tiles[Grid.W * (Grid.H - 1) + x] = World.WALL
	for y in Grid.H:
		w.tiles[Grid.W * y] = World.WALL
		w.tiles[Grid.W * y + Grid.W - 1] = World.WALL
	var me := Actor.new()
	me.id = w.new_id()
	me.kind = &"miho"
	me.faction = Actor.FOX
	me.hp = Bestiary.info(&"miho").hp
	me.max_hp = me.hp
	me.pos = ME
	w.actors.append(me)
	w.sense()
	return w
