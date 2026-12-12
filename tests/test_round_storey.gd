extends GutTest
## Leaves the storey by a leap onto the stairs or a fall through a burnt plank, and checks
## that the round stops there: the clock of the storey she comes to stays as it was (Round.run).

const LEAP := [Cards.WATER, Cards.WOOD, Cards.FIRE]
const E := Vector2i(1, 0)
const ME := Vector2i(4, 8)


func _world() -> World:
	var w := Arena.hall(ME)
	w.rng.seed = 7
	w.tails = 7
	return w


func _leap(more := []) -> Dictionary:
	return {t = &"cast", spells = [{cards = LEAP, dir = E}] + more}


func test_a_leap_onto_the_stairs_ends_the_round_as_a_step_onto_them_does() -> void:
	var walked := _world()
	walked.stairs = ME + E
	walked.act({t = &"move", dir = E})
	var leapt := _world()
	leapt.stairs = ME + E * 3
	leapt.act(_leap())
	assert_eq(leapt.depth, walked.depth)
	assert_eq(leapt.round_no, walked.round_no, "the new storey's clock")
	assert_eq(leapt.rounds, walked.rounds)


func test_a_fall_through_a_burnt_plank_ends_the_round_on_the_storey_below() -> void:
	var w := _world()
	var below := w.clone()
	below.depth = 4
	Storeys.leave(below)
	w.storeys = below.storeys
	w.set_tile(ME, World.BOARD)
	w.set_tile(ME + Vector2i.UP, World.SKY)
	w.set_tile(ME + Vector2i.DOWN, World.SKY)
	w.burning[ME] = 1
	var rounds := w.rounds
	w.act({t = &"wait"})
	assert_eq(w.depth, 4)
	assert_eq(w.round_no, below.round_no, "storey 4's clock does not run")
	assert_eq(w.rounds, rounds)


func test_casts_no_spell_and_spends_no_tail_after_a_leap_onto_the_stairs() -> void:
	var w := _world()
	w.stairs = ME + E * 3
	var events := w.act(_leap([{cards = [Cards.FOX], dir = Vector2i.UP}]))
	assert_eq(w.depth, 6)
	assert_false(events.any(func(e): return e.t == &"spawn"), "no wisp on the new storey")
	assert_eq(w.tails, w.max_tails())


func test_a_forecast_onto_the_stairs_tells_the_climb_and_builds_no_storey() -> void:
	var w := _world()
	w.stairs = ME + E
	var f := Forecast.of(w, {t = &"move", dir = E})
	assert_eq(f.after.depth, w.depth + 1)
	assert_eq(f.after.tiles, w.tiles, "the storey above stays unseen")
	assert_eq(w.depth, 5)
	assert_false(w.storeys.has(6))
