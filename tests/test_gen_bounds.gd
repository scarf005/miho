extends GutTest
## Draws a skeleton where no try can succeed and checks that the draw still ends.


## A storey already floored all over has no room for any first shape of 어긋난 전각. The draw
## used to try new shapes for ever; it now stops after Askew.TRIES and stands a room anyway.
func test_askew_ends_on_a_storey_with_no_room_for_its_first_shape() -> void:
	var w := World.create(1)
	w.depth = 2
	FloorGen.clear(w, World.FLOOR)
	Askew.draw(w)
	assert_gt(w.rooms.size(), 0)
