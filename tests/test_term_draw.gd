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
