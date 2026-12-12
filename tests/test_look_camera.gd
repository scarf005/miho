extends GutTest
## The camera keeps the cursor the keys move in view, in look mode and while a debug
## command waits for a tile, and Miho once it stops.


func before_each() -> void:
	Keys.reset()


## The game on a screen that shows a part of the map round Miho.
func _main() -> Node:
	var m: Node = Built.main()
	add_child_autofree(m)
	m.new_run(3)
	m.state = &"play"
	m.glass.visible = false
	m.term.cols = 20
	m.term.rows = 10
	m.term.show_world(m.world)
	return m


func _key(m: Node, key: String) -> void:
	var e := Keys.event(key)
	e.pressed = true
	m._unhandled_input(e)


## Moves the cursor right as far as it goes, checking it stays on screen.
func _walk_right(m: Node) -> void:
	for i in Grid.W:
		_key(m, "Right")
		assert_true(m.term.in_view(m.look.hover), "the cursor at %s is shown" % m.look.hover)


func test_the_look_cursor_stays_on_screen_and_the_camera_comes_back_to_miho() -> void:
	var m := _main()
	_key(m, "X")
	assert_true(m.look.active)
	_walk_right(m)
	assert_eq(m.look.hover.x, Grid.W - 1, "the cursor went right across the map")
	assert_false(m.term.in_view(m.world.player().pos), "Miho is off the screen")
	_key(m, "Escape")
	assert_true(m.term.in_view(m.world.player().pos), "back on Miho")


func test_the_cursor_of_a_debug_pick_stays_on_screen() -> void:
	var m := _main()
	m.panels.open(&"cheat")
	m.menu.debug.list.selected = DebugMenu.COMMANDS.find(&"teleport")
	_key(m, "Enter")
	assert_true(m.menu.debug.asking())
	_walk_right(m)
	_key(m, "Escape")
	assert_true(m.term.in_view(m.world.player().pos), "back on Miho")
