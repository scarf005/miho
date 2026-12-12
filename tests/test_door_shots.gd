extends GutTest
## A closed door stops every projectile and every line as a wall does: an orb smashes it,
## a wisp or a bullet lands short of it, a spray ends before it. An open door lets them all
## through. The forecast shows what the round does.

const E := Vector2i(1, 0)
const DOOR_AT := Vector2i(3, 1)
const FOE_AT := Vector2i(4, 1)
const WISP := [Cards.FOX, Cards.FOX]
const BULLET := [Cards.FOX, Cards.METAL]
const PISTOL := [Cards.METAL]


## A corridor, Miho at its west end, a door of `door` two tiles east of her and a 장승 right
## behind it.
func _world(door: int) -> World:
	var w := Arena.from(["@.+..."])
	w.tiles[Grid.index(DOOR_AT)] = door
	var a := FloorGen.spawn(w, &"jangseung", FOE_AT)
	a.hp = 3
	a.magic.cooldown = 99
	return w


func _cast(cards: Array) -> Dictionary:
	return {t = &"cast", spells = [{cards = cards, dir = E}]}


## The harm the 장승 takes from `cards` cast east, the forecast's and the round's.
func _harm(w: World, cards: Array) -> Array:
	var foe := w.actor_at(FOE_AT)
	var told: int = Forecast.of(w, _cast(cards)).harm.get(foe.id, 0)
	w.act(_cast(cards))
	for i in 3:
		w.act({t = &"wait"})
	return [told, 3 - foe.hp]


func test_a_closed_door_stops_a_wisp_a_bullet_and_a_spray() -> void:
	for cards: Array in [WISP, BULLET, PISTOL]:
		var w := _world(World.DOOR)
		assert_eq(_harm(w, cards), [0, 0], str(cards))
		assert_eq(w.tile(DOOR_AT), World.DOOR, "%s leaves the door shut" % [cards])


func test_an_orb_smashes_a_closed_door_and_stops_there() -> void:
	var w := _world(World.DOOR)
	assert_eq(_harm(w, [Cards.ORB]), [0, 0])
	assert_ne(w.tile(DOOR_AT), World.DOOR)


func test_an_open_door_lets_every_shot_through() -> void:
	for cards: Array in [WISP, BULLET, PISTOL, [Cards.ORB]]:
		var harm := _harm(_world(World.DOOR_OPEN), cards)
		assert_gt(harm[1], 0, str(cards))
		assert_eq(harm[0], harm[1], "the forecast of %s" % [cards])


func test_the_preview_ray_ends_before_a_closed_door_and_runs_through_an_open_one() -> void:
	var from := Vector2i(1, 1)
	assert_eq(Forecast.ray(_world(World.DOOR), from, E), [Vector2i(2, 1)] as Array[Vector2i])
	assert_eq(Forecast.ray(_world(World.DOOR_OPEN), from, E).size(), 5)


func test_a_creature_sends_no_wisp_into_a_closed_door_beside_it() -> void:
	for door in [World.DOOR, World.DOOR_OPEN]:
		var w := Arena.from(["@.+..."])
		w.tiles[Grid.index(DOOR_AT)] = door
		var a := FloorGen.spawn(w, &"dokkaebi", FOE_AT)
		assert_eq(Aim.at(w, a, w.player()).is_empty(), door == World.DOOR, "door %d" % door)


func test_fire_that_stops_at_a_closed_door_sets_it_alight() -> void:
	var w := _world(World.DOOR)
	assert_eq(_harm(w, [Cards.FOX, Cards.FIRE])[1], 0)
	assert_true(w.burning.has(DOOR_AT) or w.tile(DOOR_AT) == World.ASH)
