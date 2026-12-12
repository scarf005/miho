extends GutTest
## Calls the board primitives in Rust (Native) with a tile off the board, a rect past its
## edge, a short table or arrays of the wrong length. Checks for a defined answer and no
## engine error. A panic prints an engine error on the desktop and ends the page on the web.

const W := 8
const H := 6
const OFF := Vector2i(W + 3, H + 2)
const PAST := Rect2i(W - 2, H - 2, 5, 5)
const NONE := Vector2i(-1, -1)


func _board(fill := 1) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(W * H)
	out.fill(fill)
	return out


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	return rng


func after_each() -> void:
	assert_engine_error_count(0, "no panic")


func test_two_ways_with_an_end_off_the_board_is_false() -> void:
	var open := _board()
	var none := Rect2i()
	assert_false(Native.two_ways(Vector2i(1, 1), open, OFF, none, none, W))
	assert_false(Native.two_ways(OFF, open, Vector2i(1, 1), none, none, W))
	assert_false(Native.two_ways(Vector2i(1, 1), open, Vector2i(2, 2), none, none, 0))


func test_a_board_wider_than_a_row_of_bits_finds_no_way() -> void:
	var open := PackedByteArray()
	open.resize(70 * 2)
	open.fill(1)
	assert_eq(Native.distance(Vector2i.ZERO, open, Vector2i(69, 1), 70), -1)
	assert_false(Native.whole(Vector2i.ZERO, open, 70))


func test_windows_on_a_board_of_no_width_leaves_the_tiles() -> void:
	var tiles := _board(World.WALL)
	var got := Native.windows(
		tiles, _rng(), World.WALL, World.SKY, World.FLOOR, World.WINDOW, 1.0, 0
	)
	assert_eq(got, tiles)


func test_doorways_with_parts_off_the_board_or_too_few_kinds_cut_nothing_off_it() -> void:
	var tiles := _board(World.WALL)
	var parts: Array[Rect2i] = [PAST, Rect2i(-3, -3, 2, 2)]
	var kinds := PackedByteArray([World.WALL, World.FLOOR, World.DOOR, World.DOOR_OPEN])
	var cut: Array = Native.doorways(parts, tiles, _board(0), [], _rng(), kinds, 1.0, 0.0, W)
	assert_eq(cut[0].size(), W * H)
	var short := PackedByteArray([World.WALL])
	cut = Native.doorways(parts, tiles, _board(0), [], _rng(), short, 1.0, 0.0, W)
	assert_eq(cut[0], tiles, "too few kinds")
	assert_eq(cut[1].size(), 0)


func test_room_tiles_of_a_room_past_the_edge_are_those_on_the_board() -> void:
	var rooms: Array[Rect2i] = [PAST]
	var got := Native.room_tiles(rooms, Rect2i(), _board(), 1, [OFF], W)
	assert_eq(got.size(), 4)
	for i in got:
		assert_between(i, 0, W * H - 1)


func test_spots_with_a_short_walk_take_only_the_tiles_it_reached() -> void:
	var rooms: Array[Rect2i] = [PAST]
	var dist := PackedInt32Array([5, 5, 5])
	assert_eq(Native.spots(rooms, _board(), dist, 0, NONE, -1, NONE, 0, W).size(), 0)
	var one := PackedByteArray([1])
	assert_eq(Native.spots(rooms, one, PackedInt32Array(), -1, NONE, -1, NONE, 0, W).size(), 0)


func test_tearable_with_a_short_walk_table_counts_the_kinds_past_it_shut() -> void:
	var rooms: Array[Rect2i] = [PAST]
	var got := Native.tearable(_board(9), PackedByteArray([0]), rooms, PAST, 9, 2, W)
	for i in got:
		assert_between(i, 0, W * H - 1)


func test_join_with_too_few_kinds_lays_no_bridge() -> void:
	var tiles := _board(World.FLOOR)
	var blocks: Array[Rect2i] = [Rect2i(0, 0, 3, 3), PAST]
	var got: Array = Native.join(blocks, tiles, Tiles.walk, [], _rng(), PackedByteArray(), 1, W)
	assert_eq(got[0], tiles)
	assert_eq(got[1].size(), 0)


func test_fallen_and_lantern_rows_past_the_edge_stay_on_the_board() -> void:
	assert_eq(Native.fallen(_board(2), PAST, 2, 3, W).size(), W * H)
	var sides: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN]
	var rows := Native.lantern_rows(_board(), PAST, OFF, 1, 9, 2, [1], sides, W)
	for i in rows:
		assert_between(i, 0, W * H - 1)


func test_sense_with_masks_shorter_than_the_view_sees_nothing() -> void:
	var short := PackedByteArray([0])
	var got: Array = Native.sense(
		Vector2i(1, 1), 3, false, false, false, _board(), short, short, short, short, 9, 1, W
	)
	assert_eq(got[0].count(1), 0)


func test_gas_with_arrays_shorter_than_the_board_leaves_none() -> void:
	var short := PackedByteArray([1])
	assert_eq(Native.gas(_board(), short, short, _board(), short, short, 1, W).size(), 0)


func test_fit_with_fewer_indents_than_lines_or_no_shrink_still_answers() -> void:
	var widths := PackedFloat64Array([3.0, 4.0, 5.0])
	var none := PackedByteArray()
	assert_gt(Native.fit(widths, none, Vector2(99, 2), 0.5, 0.1, 1.0, Vector2.ZERO).size(), 0)
	assert_eq(Native.fit(widths, none, Vector2(1, 1), 0.5, 0.0, 1.0, Vector2.ZERO).size(), 0)


func test_a_doorway_off_the_board_or_with_too_few_kinds_leaves_the_tiles() -> void:
	var tiles := _board(World.WALL)
	var kinds := PackedByteArray([World.WALL, World.FLOOR, World.DOOR, World.DOOR_OPEN])
	assert_eq(Native.doorway(tiles, W * H, _rng(), kinds, 1.0, 0.0), tiles)
	assert_eq(Native.doorway(tiles, -1, _rng(), kinds, 1.0, 0.0), tiles)
	assert_eq(Native.doorway(tiles, 0, _rng(), PackedByteArray(), 1.0, 0.0), tiles)
	assert_eq(Native.doorway(tiles, 0, _rng(), kinds, 1.0, 0.0)[0], World.DOOR)


func test_walled_counts_the_tiles_off_the_board_as_plain_wall() -> void:
	var tiles := _board(World.WALL)
	assert_true(Native.walled(tiles, {}, Vector2i(0, 0), Vector2i.RIGHT, World.WALL, W))
	assert_true(Native.walled(tiles, {}, OFF, Vector2i.RIGHT, World.WALL, W))
	assert_false(
		Native.walled(tiles, {Vector2i(0, 1): true}, Vector2i.ZERO, Vector2i.RIGHT, World.WALL, W)
	)
	assert_false(Native.walled(tiles, {}, Vector2i.ZERO, Vector2i.RIGHT, World.WALL, 0))


## Floor at (1, 2) and (4, 2) with two walls between: one way east, 2 tiles across.
func test_a_gap_off_the_board_or_with_too_few_kinds_is_none() -> void:
	var tiles := _board(World.WALL)
	tiles[2 * W + 1] = World.FLOOR
	tiles[2 * W + 4] = World.FLOOR
	var kinds := PackedByteArray([World.WALL, World.SKY, World.FLOOR])
	var all := Rect2i(0, 0, W, H)
	assert_eq(Native.gaps(tiles, all, kinds, 7, W), PackedInt32Array([2 * W + 1, 0, 2]))
	assert_eq(Native.gaps(tiles, all, PackedByteArray(), 7, W).size(), 0)
	assert_eq(Native.gaps(tiles, Rect2i(0, 0, 3, H), kinds, 7, W).size(), 0)
	assert_eq(Native.gap(tiles, 2 * W + 1, 0, all, kinds, 7, W), 2)
	assert_eq(Native.gap(tiles, 2 * W + 1, 0, all, kinds, 2, W), 0)
	assert_eq(Native.gap(tiles, W * H, 0, all, kinds, 7, W), 0)
	assert_eq(Native.gap(tiles, -1, 0, all, kinds, 7, W), 0)
	assert_eq(Native.gap(tiles, 2 * W + 1, 2, all, kinds, 7, W), 0)
	assert_eq(Native.gap(tiles, 2 * W + 1, 0, all, kinds, 7, 0), 0)
