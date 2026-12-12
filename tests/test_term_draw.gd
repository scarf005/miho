extends GutTest
## What the term draws of the game under a panel.


class Spy:
	extends Term
	var games := 0

	func _draw_game() -> void:
		games += 1
		super()


var _t: Spy


func before_each() -> void:
	_t = Spy.new()
	add_child_autofree(_t)
	_t.show_world(World.create(3))


func _drawn_games() -> int:
	_t.games = 0
	_t.queue_redraw()
	await get_tree().process_frame
	return _t.games


func test_draws_no_game_under_a_full_screen_page() -> void:
	_t.panel = {title = "", rows = []}
	assert_eq(await _drawn_games(), 0)


func test_draws_the_game_around_a_panel_in_a_box() -> void:
	_t.panel = {title = "", rows = [], box = Rect2(2, 2, 10, 6)}
	assert_gt(await _drawn_games(), 0)


## Draws a frame, then one more after `change`; whether the map's tiles were drawn again.
func _redrawn_after(change: Callable) -> bool:
	await _drawn_games()
	var shown: Array = _t.layer._shown
	change.call()
	await _drawn_games()
	return not is_same(_t.layer._shown, shown)


func test_keeps_the_map_tiles_while_the_pointer_moves() -> void:
	_t.still = true
	assert_false(await _redrawn_after(func(): _t.cursor = Vector2i(3, 3)))


func test_draws_the_map_tiles_again_for_a_new_tint() -> void:
	_t.still = true
	assert_true(await _redrawn_after(func(): _t.tints[Vector2i(3, 3)] = Color(1, 0, 0, 0.5)))


func test_draws_the_map_tiles_again_for_a_tile_learnt_in_place() -> void:
	_t.still = true
	var w := _t.world
	var unknown := func(k: int) -> bool: return w.known[k] == 0 and _t.in_view(Grid.at(k))
	var i: int = range(w.known.size()).filter(unknown)[0]
	assert_true(await _redrawn_after(func(): w.known[i] = 1))


func test_draws_only_the_tiles_in_a_wavering_light_while_a_lantern_flickers() -> void:
	var w := _t.world
	w.set_tile(w.player().pos + Vector2i.RIGHT, World.LANTERN)
	_t.show_world(w)
	await _drawn_games()
	var shown: Array = _t.layer._shown
	var flames: Array = _t.layer._shown_flames
	_t.sway += 0.1
	await _drawn_games()
	assert_same(_t.layer._shown, shown)
	assert_not_same(_t.layer._shown_flames, flames)


func test_draws_only_the_tiles_in_the_night_light_when_miho_moves() -> void:
	_t.still = true
	await _drawn_games()
	var shown: Array = _t.layer._shown
	var flames: Array = _t.layer._shown_flames
	_t.world.player().pos += Vector2i.RIGHT
	await _drawn_games()
	assert_same(_t.layer._shown, shown)
	assert_not_same(_t.layer._shown_flames, flames)
