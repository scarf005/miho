extends GutTest
## The glyph the map draws for what lies on a tile.

const AT := Vector2i(6, 8)


func test_draws_the_scroll_over_a_peach_and_kimchi_beside_them() -> void:
	var w := World.create(3)
	w.peaches.append(AT)
	w.sites.append({kind = &"scroll", at = AT, card = Cards.FIRE})
	w.sites.append({kind = Jars.KIMCHI, at = AT + Vector2i.RIGHT})
	var items := Palette.items(w)
	assert_eq(items[AT], [Palette.SCROLL, Palette.CARD[Cards.FIRE]])
	assert_eq(items[AT + Vector2i.RIGHT], Palette.KIMCHI)
	assert_false(items.has(AT + Vector2i.DOWN))


func test_draws_the_stairs_where_nothing_lies_on_them() -> void:
	var w := World.create(3)
	assert_eq(Palette.items(w)[w.stairs], Palette.STAIRS)
	w.peaches.append(w.stairs)
	assert_eq(Palette.items(w)[w.stairs], Palette.PEACH)
