extends GutTest
## A copy of the world holds all the world does, and a storey starts with no light of the last.

## What a copy starts without: the events of the round, and that it is a forecast. Its dice are
## an object of its own.
const LEFT_OUT := ["events", "forecast", "rng"]
const OTHER := Vector2i(5, 5)


## Every field of `w` a copy takes: its script variables but the caches.
func _fields(w: World) -> Array:
	return (
		w
		. get_property_list()
		. filter(func(p): return p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE)
		. map(func(p): return p.name)
		. filter(func(n): return not n.begins_with("_") and not LEFT_OUT.has(n))
	)


## Gives the field `n` a value a new world does not have.
func _change(w: World, n: String) -> void:
	var v: Variant = w.get(n)
	match typeof(v):
		TYPE_INT:
			w.set(n, v + 7)
		TYPE_BOOL:
			w.set(n, not v)
		TYPE_VECTOR2I:
			w.set(n, v + OTHER)
		TYPE_STRING_NAME:
			w.set(n, &"won")
		TYPE_DICTIONARY:
			v[OTHER] = 1
		TYPE_ARRAY:
			match v.get_typed_builtin():
				TYPE_VECTOR2I:
					v.append(OTHER)
				TYPE_RECT2I:
					v.append(Rect2i(OTHER, OTHER))
				TYPE_STRING_NAME:
					v.append(Cards.FIRE)
				TYPE_DICTIONARY:
					v.append({at = OTHER})
				TYPE_OBJECT:
					v.append(Shot.new() if n == "shots" else Actor.new())
		_:
			v.append(1)
			w.set(n, v)


func _told(v: Variant) -> String:
	if v is Array and v.get_typed_builtin() == TYPE_OBJECT:
		return str(v.map(func(o): return [o.id, o.pos]))
	return str(v)


func test_a_clone_holds_every_field_and_shares_none() -> void:
	for n: String in _fields(World.new()):
		var w := World.new()
		var blank := _told(w.get(n))
		_change(w, n)
		var changed := _told(w.get(n))
		assert_ne(changed, blank, "%s was changed" % n)
		var c := w.clone()
		assert_eq(_told(c.get(n)), changed, "%s is copied" % n)
		_change(c, n)
		assert_eq(_told(w.get(n)), changed, "%s of the world stays" % n)


func test_a_muzzle_flash_stays_on_the_storey_it_was_fired_on() -> void:
	var w := World.create(1)
	w.cards.assign([Cards.METAL, Cards.WATER, Cards.WOOD, Cards.FIRE])
	w.tail_bonus = 9
	w.tails = 9
	var left := false
	for d: Vector2i in Grid.DIRS:
		for g: Vector2i in Grid.DIRS:
			var c := w.clone()
			c.player().pos = c.stairs - d * 3
			var leap := {cards = [Cards.WATER, Cards.WOOD, Cards.FIRE], dir = d}
			var action := {t = &"cast", spells = [{cards = [Cards.METAL], dir = g}, leap]}
			if left or g == d or not c.open_floor(c.player().pos) or not c.can(action):
				continue
			c.act(action)
			if c.depth == 2:
				left = true
				assert_eq(c.flares, [] as Array[Vector2i])
				assert_true(c.light() == c.clone().light(), "the copy is lit as the world is")
	assert_true(left, "she fired and leapt onto the stairs")
