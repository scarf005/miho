extends GutTest
## Compound sprays: each compound's shape, the plain effects of the lone elements
## after it, a preview that equals the round, the hover text and the log.

const FOX := Cards.FOX
const ORB := Cards.ORB
const FIRE := Cards.FIRE
const WATER := Cards.WATER
const WOOD := Cards.WOOD
const METAL := Cards.METAL
const EARTH := Cards.EARTH
const E := Vector2i(1, 0)
const ME := Vector2i(20, 12)


## An open hall walled at the edges, lit by lanterns two rows above Miho, who
## stands at ME with five tails.
func _world() -> World:
	var w := World.new()
	w.tiles.resize(Grid.W * Grid.H)
	w.tiles.fill(World.WALL)
	for y in range(1, Grid.H - 1):
		for x in range(1, Grid.W - 1):
			w.tiles[Grid.index(Vector2i(x, y))] = World.FLOOR
	for x in range(2, Grid.W - 2, 3):
		w.tiles[Grid.index(Vector2i(x, ME.y - 2))] = World.LANTERN
	w.rooms.assign([Rect2i(1, 1, Grid.W - 2, Grid.H - 2)])
	var me := Actor.new()
	me.id = w.new_id()
	me.kind = &"miho"
	me.faction = Actor.FOX
	me.hp = 3
	me.max_hp = 3
	me.pos = ME
	w.actors.append(me)
	w.depth = 5
	w.tails = 5
	w.cards.assign(Cards.ALL)
	w.sense()
	return w


func _put(w: World, p: Vector2i, t: int) -> void:
	w.tiles[Grid.index(p)] = t
	w._changed()


func _cast(cards: Array, dir := E) -> Dictionary:
	return {t = &"cast", spells = [{cards = cards, dir = dir}]}


## A creature that neither moves nor casts: a 장승 (no element, 3 health).
func _post(w: World, at: Vector2i) -> Actor:
	var a := FloorGen.spawn(w, &"jangseung", at)
	a.magic.cooldown = 99
	return a


func _cover(w: World, cards: Array, dir := E) -> Array[Vector2i]:
	return Spray.cover(w, w.player(), Spell.make(cards), dir)


func _of(events: Array, t: StringName) -> Array:
	return events.filter(func(e): return e.t == t)


func test_every_compound_has_its_shape() -> void:
	var w := _world()
	assert_eq(_cover(w, [WATER, FIRE]), Spray.square(w, ME + E * 3), "증기 3 ahead")
	assert_eq(_cover(w, [EARTH, WATER]), Spray.square(w, ME + E * 2), "진흙 2 ahead")
	assert_eq(_cover(w, [WATER, WOOD]), Spray.square(w, ME + E * 3), "단비 3 ahead")
	assert_eq(_cover(w, [EARTH, METAL]), Spray.square(w, ME + E * 3), "유탄 3 ahead")
	assert_eq(_cover(w, [WOOD, FIRE]).size(), 15, "들불: a fan of radius 3")
	assert_eq(_cover(w, [METAL, WOOD]).size(), 8, "가시: a fan of radius 2")
	assert_eq(_cover(w, [METAL, WATER]), Spray.line(w, ME, E, 4, false), "서리")
	assert_eq(_cover(w, [METAL, WATER]).size(), 4)
	assert_true(_cover(w, [WOOD, EARTH]).is_empty(), "균열 with no wall near")
	assert_eq(Spray.square(w, ME).size(), 9)


func test_a_burst_lands_short_of_a_wall_or_on_a_creature() -> void:
	var w := _world()
	_put(w, ME + E * 2, World.WALL)
	assert_eq(_cover(w, [WATER, WOOD]), Spray.square(w, ME + E), "short of the wall")
	assert_false(_cover(w, [WATER, WOOD]).has(ME + E * 2), "the wall is left out")
	w = _world()
	_post(w, ME + E)
	assert_eq(_cover(w, [EARTH, METAL]), Spray.square(w, ME + E))
	assert_eq(_cover(w, [METAL, WATER]), [ME + E] as Array[Vector2i], "a line stops at it")


func test_wall_splitting_fells_the_first_wall_and_its_neighbours_silently() -> void:
	var w := _world()
	for y in range(1, Grid.H - 1):
		_put(w, Vector2i(ME.x + 3, y), World.WALL)
	var tiles := _cover(w, [WOOD, EARTH])
	assert_eq(tiles, [ME + E * 3, ME + Vector2i(3, 1), ME + Vector2i(3, -1)] as Array[Vector2i])
	var events := w.act(_cast([WOOD, EARTH]))
	for p in tiles:
		assert_eq(w.tile(p), World.RUBBLE, str(p))
	assert_eq(w.tile(ME + Vector2i(3, 2)), World.WALL)
	assert_true(_of(events, &"noise").is_empty(), "silent")


func test_more_slots_after_a_compound_add_their_plain_effect() -> void:
	var mud := Spell.make([EARTH, WATER, EARTH])
	assert_eq(mud.slots, [&"mud", EARTH] as Array[StringName])
	var w := _world()
	var foe := _post(w, ME + Vector2i(2, 0))
	var events := w.act(_cast([EARTH, WATER, EARTH]))
	assert_eq(_of(events, &"stun")[0].rounds, Elements.STUN, "the lone 흙 stuns")
	assert_eq(foe.pos, ME + Vector2i(2, 0), "the 물 in 진흙 pushes no one")
	assert_eq(w.tile(foe.pos), World.MUD)


func test_a_spray_preview_equals_the_round() -> void:
	var queues := [
		[FIRE],
		[FIRE, FIRE],
		[FIRE, FIRE, FIRE],
		[WATER],
		[WATER, WATER],
		[WATER, WATER, WATER],
		[METAL],
		[METAL, METAL],
		[METAL, METAL, METAL],
		[EARTH],
		[EARTH, EARTH],
		[EARTH, EARTH, EARTH],
		[WOOD],
		[WOOD, WOOD],
		[WOOD, WOOD, WOOD],
		[EARTH, WATER, EARTH],
		[WATER, FIRE, WATER, FIRE],
	]
	for pair: Array in Cards.PAIRS.values():
		if not Forge.needs_orb(Spell.make(pair)):
			queues.append(pair)
	for q in queues:
		var w := _world()
		_put(w, ME + Vector2i(2, 2), World.BAMBOO)
		_put(w, ME + Vector2i(1, -1), World.POND)
		_put(w, ME + Vector2i(3, -1), World.WALL)
		for at in [Vector2i(1, 1), Vector2i(2, 0), Vector2i(4, 0), Vector2i(-3, 0)]:
			_post(w, ME + at)
		w.sense()
		var f := Forecast.of(w, _cast(q))
		var events := w.act(_cast(q))
		var spray: Dictionary = _of(events, &"spray")[0]
		assert_eq(f.sprays.size(), 1, str(q))
		assert_eq(f.sprays[0].tiles, spray.tiles, str(q))
		var harm := {}
		for e in _of(events, &"hurt"):
			harm[e.id] = harm.get(e.id, 0) + e.n
		assert_eq(f.harm, harm, str(q))
		for a in w.actors:
			var b := f.after.actor(a.id)
			assert_eq(
				[b.pos, b.ailments.rooted, b.ailments.stunned],
				[a.pos, a.ailments.rooted, a.ailments.stunned],
				"%s %d" % [q, a.id]
			)
		assert_eq(f.after.tiles, w.tiles, str(q))
		assert_eq([f.after.hot, f.after.gas, f.after.burning], [w.hot, w.gas, w.burning], str(q))


func test_a_talisman_hover_tells_its_range_and_what_the_queue_becomes() -> void:
	var card := Info.plain(SpellInfo.card(FIRE, Spell.make([FIRE, FIRE])))
	assert_true(card.begins_with("불 부적 · 꼬리: 1"), card)
	assert_string_contains(card, "범위: 1칸")
	assert_string_contains(card, "넣으면: 불길 · 꼬리: 2")


func test_the_log_tells_the_harm_a_spray_deals() -> void:
	var w := _world()
	var foe := _post(w, ME + Vector2i(2, 0))
	w.sense()
	var before := w.clone()
	var events := w.act(_cast([METAL]))
	var lines: Array = Messages.of(before, w, events).map(Messages.plain)
	assert_has(lines, "%s에게 피해를 1 주었다" % foe.info().name)


func test_a_talisman_entry_shows_every_count_and_only_what_each_changes() -> void:
	for c: StringName in Cards.FORMS + Cards.ELEMENTS:
		var text := Info.plain(SpellInfo.stacked(c))
		for n in range(2, Spell.MAX_SLOTS + 1):
			var copies := []
			copies.resize(n)
			copies.fill(Cards.part(c, Lang.t))
			assert_string_contains(text, "+".join(copies))
	var orb := Info.plain(SpellInfo.stacked(Cards.ORB))
	assert_string_contains(orb, "피해: %d" % Spell.make([Cards.ORB, Cards.ORB]).damage(0))
	var wisp := Info.plain(SpellInfo.stacked(Cards.FOX))
	assert_eq(wisp.count("사거리:"), 1, "a line no copy changes shows once")
