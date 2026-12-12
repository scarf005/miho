extends GutTest
## Where a storey's creatures stand: never on the stairs, the elixir, a peach, a talisman or a
## plate, and never within FloorGen.START_CLEAR tiles of the start. Builds storeys over a
## range of seeds, and the seeds that broke this before: an event room's 해태 by the start
## (seed 58 storey 3, and seed 124 storey 6 and seed 324 storey 7 of tools/storey_digest.gd).

const SEEDS := 120


func _bad(w: World) -> Array:
	var out := []
	for a: Actor in w.actors:
		if a.is_miho():
			continue
		var on_item := (
			a.pos in [w.stairs, w.elixir]
			or a.pos in w.peaches
			or w.tile(a.pos) == World.TALISMAN
			or w.traps.has(a.pos)
		)
		if on_item or Grid.cheb(a.pos, w.start) <= FloorGen.START_CLEAR:
			out.append("%s at %s, start %s" % [a.kind, a.pos, w.start])
	return out


func _storey(seed_value: int, depth: int) -> World:
	var w := World.create(seed_value)
	w.depth = depth
	FloorGen.storey(w)
	return w


func test_no_creature_stands_on_a_thing_or_by_the_start_over_many_storeys() -> void:
	var bad := []
	for s in SEEDS:
		var depth := s % World.FLOORS + 1
		for line in _bad(_storey(s * World.FLOORS + depth, depth)):
			bad.append("seed %d storey %d: %s" % [s * World.FLOORS + depth, depth, line])
	assert_eq(bad, [])


func test_an_event_room_s_creature_stands_clear_of_the_start() -> void:
	for row in [[58, 3], [124 * World.FLOORS + 6, 6], [324 * World.FLOORS + 7, 7]]:
		assert_eq(_bad(_storey(row[0], row[1])), [], "seed %d storey %d" % row)


func test_the_boss_does_not_stand_on_the_elixir_when_the_tiles_round_it_are_taken() -> void:
	var w := _storey(9, World.FLOORS)
	w.actors.assign([w.player()])
	var below := w.elixir + Vector2i(0, 1)
	for d in Grid.DIRS:
		if below + d != w.elixir:
			w.traps[below + d] = World.TRAP_ALARM
	w.traps[below] = World.TRAP_ALARM
	var boss := FloorGen._place(w, &"cheonnyeon")
	assert_not_null(boss)
	assert_ne(boss.pos, w.elixir)
	assert_false(w.traps.has(boss.pos))


func test_miho_still_arrives_on_the_stairs() -> void:
	var w := _storey(5, 4)
	assert_eq(FloorGen.nearest_free(w, w.stairs), w.stairs)
