extends GutTest
## A leap that lands short, before a creature or a pond it cannot stand on, still runs
## into the wall past them: the wall takes the tiles of the leap left from it (Fall.slam),
## and the creature it cleared and the leaper take nothing.

const LEAP := [Cards.WATER, Cards.WOOD, Cards.FIRE]
const E := Vector2i(1, 0)
const ME := Vector2i(1, 1)


## A corridor with a wall on the last tile the leap reaches and `blocker` on the tile before
## it: Miho can land only on the tile next to her.
func _world(blocker: String) -> World:
	var reach := Spell.make(LEAP).leap()
	var w := Arena.from(["@" + ".".repeat(reach - 2) + blocker + "#"])
	w.tails = 5
	return w


func _leap(w: World) -> void:
	w.act({t = &"cast", spells = [{cards = LEAP, dir = E}]})


func test_a_leap_over_a_creature_into_a_wall_cracks_the_wall() -> void:
	var w := _world(".")
	var wall := ME + E * Spell.make(LEAP).leap()
	var foe := FloorGen.spawn(w, &"jangseung", wall - E)
	foe.ailments.stunned = 9
	var hp := foe.hp
	_leap(w)
	assert_eq(w.player().pos, wall - E * 2, "lands short of the creature")
	assert_eq(w.tile(wall), World.WALL_CRACKED, "the last tile of the leap left: one harm")
	assert_eq(foe.hp, hp, "the creature is leapt over")
	assert_eq(w.player().hp, 3)


func test_a_leap_over_a_pond_into_a_wall_cracks_the_wall() -> void:
	var w := _world("~")
	var wall := ME + E * Spell.make(LEAP).leap()
	_leap(w)
	assert_eq(w.player().pos, wall - E * 2)
	assert_eq(w.tile(wall), World.WALL_CRACKED)
	assert_eq(w.player().hp, 3)
