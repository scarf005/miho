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


## Whether `kind`, in line with Miho seven tiles off, plans its leap with fire where it lands.
func _leaps_into_fire(kind: StringName) -> bool:
	var w := Arena.hall(Vector2i(10, 8))
	var a := FloorGen.spawn(w, kind, Vector2i(17, 8))
	assert_true(a.repertoire().has(Bestiary.LEAP), "%s knows the leap" % kind)
	a.magic.casts = a.repertoire().find(Bestiary.LEAP)
	w.burning[Leap.landing(w, a.pos, W, Spell.make(Bestiary.LEAP).leap())] = World.BURN_ROUNDS
	return Aim.at(w, a, w.player()).any(
		func(plan): return Spell.make(plan.cards).shape == Spell.LEAP
	)


func test_a_fire_creature_leaps_onto_a_burning_tile() -> void:
	assert_true(_leaps_into_fire(&"bujigaengi"))


func test_a_dokkaebi_that_fire_burns_does_not_leap_onto_a_burning_tile() -> void:
	assert_false(_leaps_into_fire(&"dokkaebi"))


## Where `kind` east of a burning tile with Miho's fresh scent on it follows her trail.
func _sniff(kind: StringName) -> Vector2i:
	var w := Arena.from(["@.....#"])
	var a := FloorGen.spawn(w, kind, FIRE_AT - W)
	w.scent.resize(w.tiles.size())
	w.scent[Grid.index(FIRE_AT)] = w.round_no + 1
	w.burning[FIRE_AT] = World.BURN_ROUNDS
	return Scent.next(w, a)


func test_a_fire_creature_follows_a_trail_onto_a_burning_tile() -> void:
	assert_eq(_sniff(&"bulgae"), FIRE_AT)


func test_a_dokkaebi_that_fire_burns_loses_a_trail_at_a_burning_tile() -> void:
	assert_eq(_sniff(&"dokkaebi"), FIRE_AT - W)
