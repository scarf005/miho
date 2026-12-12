extends GutTest
## Casts 들불 (목+불) at a 해태, which takes in the fire, and checks that its one hit gives
## one `resist` event (Spray.reaches, Elements.resisted).

const E := Vector2i(1, 0)
const ME := Vector2i(4, 8)


func test_wildfire_on_a_haetae_tells_one_resist() -> void:
	var w := Arena.hall(ME)
	var foe := FloorGen.spawn(w, &"haetae", ME + E)
	foe.magic.cooldown = 99
	var events := w.act({t = &"cast", spells = [{cards = [Cards.WOOD, Cards.FIRE], dir = E}]})
	var told := events.filter(func(e): return e.t == &"resist" and e.id == foe.id)
	assert_eq(told.size(), 1)
