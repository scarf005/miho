class_name Entity
extends RefCounted
## Whatever stands on a tile: a creature (Actor) or a projectile (Shot). A rule
## about anything that enters a tile takes an Entity. Faction FOX is Miho and her
## allies (Mind.enlist); HEAVEN is everything else.

const FOX := 0
const HEAVEN := 1

## How many times an entity that gives light (`shines`) moved, or one started or stopped
## giving light, in any world. World.light is built again when this number changes.
static var lights := 0

var id := 0
var faction := HEAVEN:
	set(v):
		if v == faction:
			return
		var was := shines()
		faction = v
		shone(was)
var pos := Vector2i.ZERO:
	set(v):
		if v != pos and shines():
			lights += 1
		pos = v


## Whether it is a light now (Light.sources).
func shines() -> bool:
	return false


## Adds one to `lights` when a change made it a light or put its light out. `was` is
## whether it shone before the change.
func shone(was: bool) -> void:
	if was != shines():
		lights += 1
