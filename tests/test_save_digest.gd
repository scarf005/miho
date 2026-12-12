extends GutTest
## A saved run whose replay leaves another world than the one saved, as after a change of the
## rules with no new SaveGame.VERSION, goes on from the last state it wrote.

const PATH := "user://test_save_digest.cfg"
const SEED := 7
const ROUNDS := SaveGame.STATE_EVERY + 4


func after_each() -> void:
	SaveGame.new(PATH).erase()


## A step round the compass where one is allowed, else a wait.
func _action(w: World, i: int) -> Dictionary:
	var step := {t = &"move", dir = Grid.DIRS[i % 8]}
	var out: bool = w.player().pos + step.dir == w.gate
	return step if w.can(step) and not out else {t = &"wait"}


func _world_after(n: int) -> World:
	var w := World.create(SEED)
	for i in n:
		w.act(_action(w, i))
	return w


## Plays ROUNDS rounds, saving each with the world and its log as the game does.
func _play() -> void:
	var run := SaveGame.new(PATH, SEED)
	var w := World.create(SEED)
	var log := Messages.new()
	for i in ROUNDS:
		var action := _action(w, i)
		var before := w.clone()
		var events := w.act(action)
		run.record(action, 0, w.outcome != &"")
		log.add_round(before, w, events)
		run.keep(w, log)
	run.flush()


## Puts in place of the last saved action another one the rules allow, which leaves another
## world: what a change of the rules does to the replay of the same action.
func _swap_last_action() -> void:
	var c := ConfigFile.new()
	assert_eq(c.load(PATH), OK)
	var actions: Array = c.get_value("run", "actions")
	var w := _world_after(ROUNDS - 1)
	var other := {t = &"wait"}
	if actions[-1].t == &"wait":
		for d in Grid.DIRS:
			if w.can({t = &"move", dir = d}):
				other = {t = &"move", dir = d}
	assert_ne(other, actions[-1])
	actions[-1] = other
	c.set_value("run", "actions", actions)
	c.save(PATH)


func test_a_replay_that_leaves_the_saved_world_plays_every_action() -> void:
	_play()
	var back := SaveGame.load_from(PATH)
	assert_true(back.replay())
	assert_eq(back.actions.size(), ROUNDS)
	assert_eq(SaveGame.digest(back.world), SaveGame.digest(_world_after(ROUNDS)))


func test_a_replay_that_leaves_another_world_goes_on_from_the_last_state() -> void:
	_play()
	_swap_last_action()
	var back := SaveGame.load_from(PATH)
	assert_true(back.replay())
	assert_true(back.actions.is_empty())
	var last := _world_after(SaveGame.STATE_EVERY)
	assert_eq(back.world.round_no, last.round_no)
	assert_eq(back.world.player().pos, last.player().pos)
	assert_string_contains(back.messages.lines[-1].text, SaveGame.ROLLED_BACK)
	var again := SaveGame.load_from(PATH)
	assert_true(again.replay(), "the run left on disk loads")
	assert_eq(again.world.round_no, last.round_no)
