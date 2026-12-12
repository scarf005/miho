extends GutTest
## A creature keeps off burning tiles unless fire on the ground cannot harm it
## (Bestiary.fireproof): then it walks through them.

const W := Vector2i(-1, 0)
const FIRE_AT := Vector2i(5, 1)


## A corridor one tile wide, Miho at its west end, `kind` hunting her from the east end
## with a burning tile in front of it.
func _hunt(kind: StringName) -> Actor:
	var w := Arena.from(["@.....#"])
	var a := FloorGen.spawn(w, kind, FIRE_AT - W)
	a.magic.cooldown = 99
	a.brain.alert = Actor.HUNT
	a.brain.target = w.player().pos
	w.burning[FIRE_AT] = World.BURN_ROUNDS
	w.act({t = &"wait"})
	return a


func test_a_fire_creature_walks_onto_a_burning_tile() -> void:
	assert_true(Bestiary.fireproof(&"bulgae"))
	assert_eq(_hunt(&"bulgae").pos, FIRE_AT)


func test_a_dokkaebi_that_fire_burns_keeps_off_a_burning_tile() -> void:
	assert_false(Bestiary.fireproof(&"dokkaebi"))
	assert_eq(_hunt(&"dokkaebi").pos, FIRE_AT - W)
