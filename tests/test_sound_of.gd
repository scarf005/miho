extends GutTest
## Which sound each event makes, and that a plate going off is always heard.

const E := Vector2i(1, 0)
const PLATE := Vector2i(7, 8)
const FAR := Vector2i(30, 8)
## One sample of every event that makes a sound, and the sound it makes.
const SOUNDS := [
	[{t = &"move", word = "탁", loud = 0}, &"step"],
	[{t = &"move", word = "사각", loud = 2}, &"rustle"],
	[{t = &"move", word = "바스락", loud = 2}, &"rustle"],
	[{t = &"move", word = "철벅", loud = 2}, &"splash"],
	[{t = &"move", word = "삐걱", loud = 3}, &"creak"],
	[{t = &"leap"}, &"hiss"],
	[{t = &"vault"}, &"hiss"],
	[{t = &"unvault", fall = true}, &"hiss"],
	[{t = &"unvault"}, &"tick"],
	[{t = &"swap"}, &"foxfire"],
	[{t = &"ally", kind = Cards.BUNSIN}, &"foxfire"],
	[{t = &"ally", kind = Raise.WEAK}, &"stone"],
	[{t = &"raise"}, &"root"],
	[{t = &"unraise"}, &"hiss"],
	[{t = &"crumble"}, &"fall"],
	[{t = &"quake", tiles = []}, &"rumble"],
	[{t = &"pull"}, &"splash"],
	[{t = &"soak"}, &"splash"],
	[{t = &"wet"}, &"splash"],
	[{t = &"burnout"}, &"hiss"],
	[{t = &"calm"}, &"tick"],
	[{t = &"truce"}, &"tick"],
	[{t = &"heed"}, &"charge"],
	[{t = &"land"}, &"foxfire"],
	[{t = &"spot"}, &"tick"],
	[{t = &"fade", dropped = true}, &"hiss"],
	[{t = &"cheat", cmd = &"god", on = true}, &"click"],
	[{t = &"cast", cards = [Cards.FOX, Cards.FIRE]}, &"foxfire"],
	[{t = &"cast", cards = [Cards.ORB, Cards.FIRE]}, &"orb"],
	[{t = &"cast", cards = [Cards.ORB, Cards.WATER, Cards.WOOD, Cards.FIRE]}, &"orb"],
	[{t = &"hit"}, &"blast"],
	[{t = &"burst"}, &"blast"],
	[{t = &"blast"}, &"blast"],
	[{t = &"splash"}, &"blast"],
	[{t = &"drum", wet = false}, &"drum"],
	[{t = &"noise", word = "둥"}, &"drum"],
	[{t = &"clash"}, &"clash"],
	[{t = &"snuff"}, &"clash"],
	[{t = &"claw"}, &"clash"],
	[{t = &"melee"}, &"clash"],
	[{t = &"push"}, &"clash"],
	[{t = &"crash"}, &"clash"],
	[{t = &"move", word = Status.WINGS}, &"hiss"],
	[{t = &"smash", was = World.JAR}, &"shatter"],
	[{t = &"jar", what = &"water"}, &"splash"],
	[{t = &"jar", what = Jars.KIMCHI}, &"tick"],
	[{t = &"jar", what = &"effigy"}, &"tear"],
	[{t = &"jar", what = &"scarecrow"}, &"rustle"],
	[{t = &"heal", kimchi = true}, &"bite"],
	[{t = &"smash", was = World.WINDOW}, &"clash"],
	[{t = &"smash", was = World.WALL}, &"blast"],
	[{t = &"smash", was = World.DRUM}, &"tear"],
	[{t = &"smash", was = World.DOOR}, &"fall"],
	[{t = &"smash", was = World.WOOD_WALL}, &"fall"],
	[{t = &"collapse"}, &"blast"],
	[{t = &"absorb"}, &"absorb"],
	[{t = &"resist"}, &"absorb"],
	[{t = &"sleepless"}, &"absorb"],
	[{t = &"grow"}, &"card"],
	[{t = &"card"}, &"card"],
	[{t = &"scroll"}, &"page"],
	[{t = &"heal"}, &"card"],
	[{t = &"heal", peach = true}, &"bite"],
	[{t = &"altar"}, &"card"],
	[{t = &"creak"}, &"card"],
	[{t = &"read"}, &"page"],
	[{t = &"trap", kind = World.TRAP_ALARM}, &"gong"],
	[{t = &"trap", kind = World.TRAP_FIRE}, &"trap"],
	[{t = &"find", kind = World.DOOR}, &"tick"],
	[{t = &"find", kind = World.TRAP_FIRE}, &"warn"],
	[{t = &"find", kind = World.TRAP_ALARM}, &"warn"],
	[{t = &"noise", word = "바스락"}, &"rustle"],
	[{t = &"noise", word = "철벅"}, &"splash"],
	[{t = &"open"}, &"door"],
	[{t = &"close"}, &"door"],
	[{t = &"noise", word = "쨍그랑"}, &"shatter"],
	[{t = &"root"}, &"root"],
	[{t = &"freeze"}, &"root"],
	[{t = &"sprout"}, &"root"],
	[{t = &"guise"}, &"root"],
	[{t = &"unmask"}, &"hiss"],
	[{t = &"talon"}, &"root"],
	[{t = &"untalon"}, &"tick"],
	[{t = &"cloak"}, &"rustle"],
	[{t = &"uncloak"}, &"hiss"],
	[{t = &"flame"}, &"flame"],
	[{t = &"unflame"}, &"hiss"],
	[{t = &"sleep"}, &"hiss"],
	[{t = &"stun"}, &"stun"],
	[{t = &"unroot"}, &"rustle"],
	[{t = &"unstun"}, &"tick"],
	[{t = &"unblind"}, &"tick"],
	[{t = &"gas", kind = Gas.STEAM}, &"hiss"],
	[{t = &"scald"}, &"hiss"],
	[{t = &"cool"}, &"hiss"],
	[{t = &"douse"}, &"hiss"],
	[{t = &"dry"}, &"hiss"],
	[{t = &"quench"}, &"hiss"],
	[{t = &"thaw"}, &"hiss"],
	[{t = &"alight"}, &"burn"],
	[{t = &"ignite"}, &"burn"],
	[{t = &"heat"}, &"burn"],
	[{t = &"relight"}, &"burn"],
	[{t = &"become", tile = World.BRIDGE}, &"creak"],
	[{t = &"become", tile = World.SKY}, &"fall"],
	[{t = &"stick"}, &"foxfire"],
	[{t = &"yelp"}, &"foxfire"],
	[{t = &"noise", word = Lure.WORD}, &"foxfire"],
	[{t = &"hurt"}, &"hurt"],
	[{t = &"die"}, &"die"],
	[{t = &"die", gone = true}, &"hiss"],
	[{t = &"charge"}, &"charge"],
	[{t = &"notice"}, &"charge"],
	[{t = &"feud"}, &"charge"],
	[{t = &"noise", word = "낄낄"}, &"charge"],
	[{t = &"omen"}, &"omen"],
	[{t = &"arrive"}, &"dread"],
	[{t = &"wake"}, &"stone"],
	[{t = &"rise"}, &"stone"],
	[{t = &"curse", what = Curse.REAPER}, Sfx.EERIE],
	[{t = &"curse", what = Curse.SIGHT}, Sfx.EERIE],
	[{t = &"curse", what = Curse.BODY}, Sfx.EERIE],
	[{t = &"ascend"}, &"ascend"],
	[{t = &"descend"}, &"descend"],
	[{t = &"trail", depth = World.HOUSE}, &"rustle"],
	[{t = &"fall", depth = 2}, &"scream"],
	[{t = &"elixir"}, &"card"],
	[{t = &"won"}, &"win"],
	[{t = &"rescued"}, &"win"],
	[{t = &"lost"}, &"lose"],
	[{t = &"cough"}, &"cough"],
	[{t = &"noise", word = "콜록"}, &"cough"],
	[{t = &"noise", word = Traps.GONG}, &"gong"],
	[{t = &"noise", word = "우지끈"}, &"fall"],
]
## Events that only keep the books or are told by another event, so they are silent. A
## projectile's `fly` was heard where it was cast, and flies on for rounds.
const SILENT := [
	{t = &"hit", spray = true},
	{t = &"drum", wet = true},
	{t = &"fall"},
	{t = &"fall", depth = 2, soft = true},
	{t = &"gas", kind = Gas.SMOKE},
	{t = &"fly"},
	{t = &"fade"},
	{t = &"burn"},
	{t = &"become", tile = World.ICE},
	{t = &"cast", cards = [Cards.WATER, Cards.WOOD, Cards.FIRE]},
]
## Silent events by the events, one of which always sounds in the same round
## (`test_an_event_told_with_another_is_heard_in_its_round`).
const TOLD_WITH := {
	&"prick": [&"hurt"],
	&"sear": [&"hurt"],
	&"ride": [&"move"],
	&"trample": [&"move"],
	&"scatter": [&"die"],
	&"soul": [&"die"],
	&"shout": [&"notice"],
	&"spawn": [&"cast"],
	&"spray": [&"cast", &"hit"],
}


## An open hall walled at the edges with no light, Miho at (4, 8).
func _world() -> World:
	var w := World.new()
	w.tiles.resize(Grid.W * Grid.H)
	w.tiles.fill(World.WALL)
	for y in range(1, Grid.H - 1):
		for x in range(1, Grid.W - 1):
			w.tiles[Grid.index(Vector2i(x, y))] = World.FLOOR
	w.rooms.assign([Rect2i(1, 1, Grid.W - 2, Grid.H - 2)])
	var me := Actor.new()
	me.id = w.new_id()
	me.kind = &"miho"
	me.faction = Actor.FOX
	me.hp = 3
	me.max_hp = 3
	me.pos = Vector2i(4, 8)
	w.actors.append(me)
	w.depth = 2
	w.tails = 1
	w.sense()
	return w


## The sounds Miho is told of in the round from `before` to `after`.
func _heard(before: World, after: World) -> Array:
	var out := []
	for f in Perceived.of(before, after, after.events).facts:
		out.append(Sfx.sound_of(f))
	return out


func test_a_compound_cast_on_empty_ground_is_heard() -> void:
	for c: StringName in Cards.compounds():
		if c == Cards.VAULT:
			continue
		var w := _world()
		w.tails = 9
		w.cards.assign(Cards.ALL)
		w.set_tile(w.player().pos + Vector2i(0, -2), World.LANTERN)
		w.sense()
		var before := w.clone()
		w.act({t = &"cast", spells = [{cards = Cards.spell_of(c), dir = E}]})
		assert_false(_heard(before, w).all(func(n): return n == &""), c)


func test_every_spell_makes_a_sound_when_cast_and_each_sound_has_a_file() -> void:
	for lead: StringName in Cards.ELEMENTS + Cards.compounds():
		for form: Array in [[], [Cards.FOX], [Cards.ORB]]:
			var cards := form + Cards.recipe(lead)
			var spell := Spell.make(cards)
			if spell == null or spell.shape == Spell.LEAP:
				continue
			var sounds := Sfx.sounds_of({t = &"cast", cards = cards})
			assert_false(sounds.is_empty(), spell.key())
			for n in sounds:
				assert_has(Sfx.NAMES, n)


func test_armour_piercing_rounds_and_cannonballs_fire_a_cannon() -> void:
	var pierce := [Cards.FOX, Cards.METAL, Cards.METAL]
	assert_eq(Sfx.sound_of({t = &"cast", cards = pierce}), &"cannon")
	assert_eq(Sfx.sound_of({t = &"cast", cards = [Cards.ORB, Cards.METAL]}), &"cannon")
	assert_eq(Sfx.sound_of({t = &"hit", cards = pierce}), &"clang", "metal on metal")


func test_a_mortar_thumps_and_its_burst_is_the_explosion() -> void:
	var cards := [Cards.ORB] + Cards.made_of(&"shrapnel")
	assert_true(Spell.make(cards).mortar())
	assert_eq(Sfx.sound_of({t = &"cast", cards = cards}), &"mortar")
	assert_eq(Sfx.sounds_of({t = &"burst", cards = cards}), [])
	assert_eq(Sfx.sound_of({t = &"splash", cards = cards}), &"explosion")


func test_a_lone_bullet_cracks_a_second_metal_is_a_rifle_and_a_third_sprays_wider() -> void:
	assert_eq(Sfx.sound_of({t = &"cast", cards = [Cards.METAL]}), &"pistol")
	assert_eq(Sfx.sound_of({t = &"cast", cards = [Cards.METAL, Cards.METAL]}), &"rifle")
	var three := [Cards.METAL, Cards.METAL, Cards.METAL]
	assert_eq(Sfx.sound_of({t = &"cast", cards = three}), &"shotgun")
	assert_eq(Sfx.sound_of({t = &"cast", cards = [Cards.FOX, Cards.METAL]}), &"pistol")


func test_more_orbs_cast_and_strike_heavier_than_a_lone_orb() -> void:
	var lone := [Cards.ORB]
	for n in range(3, 6):
		var cards := []
		cards.resize(n)
		cards.fill(Cards.ORB)
		assert_ne(
			Sfx.sound_of({t = &"cast", cards = cards}), Sfx.sound_of({t = &"cast", cards = lone})
		)
		assert_ne(Sfx.sounds_of({t = &"burst", cards = cards}), [&"blast"], str(n))
	var five := [Cards.ORB, Cards.ORB, Cards.ORB, Cards.ORB, Cards.ORB]
	assert_has(Sfx.sounds_of({t = &"burst", cards = five}), &"explosion")
	assert_eq(Sfx.sounds_of({t = &"burst", cards = lone}), [&"blast"])


func test_a_projectile_carries_the_sound_of_its_element() -> void:
	assert_eq(Sfx.sounds_of({t = &"cast", cards = [Cards.ORB, Cards.FIRE]}), [&"orb", &"flame"])
	assert_eq(Sfx.sounds_of({t = &"cast", cards = [Cards.FOX, Cards.WATER]}), [&"foxfire", &"jet"])


func test_every_event_in_the_list_makes_its_sound() -> void:
	for pair in SOUNDS:
		assert_eq(Sfx.sound_of(pair[0]), pair[1], str(pair[0]))


func test_the_bookkeeping_events_are_silent() -> void:
	for e in SILENT:
		assert_eq(Sfx.sound_of(e), &"", str(e))
	for t: StringName in TOLD_WITH:
		assert_eq(Sfx.sound_of({t = t}), &"", t)


## A lit hall with a creature of `kind` at `at`, awake and slow to cast.
func _lit(kind: StringName, at: Vector2i) -> Dictionary:
	var w := _world()
	w.tails = 9
	w.cards.assign(Cards.ALL)
	for x in [4, 8]:
		w.set_tile(Vector2i(x, 6), World.LANTERN)
	var foe := FloorGen.spawn(w, kind, at)
	foe.magic.cooldown = 99
	foe.brain.alert = Actor.SEARCH
	foe.brain.target = at
	w.sense()
	return {w = w, foe = foe}


## The world before and after a round that makes an event of kind `t` in sight of Miho.
func _round_of(t: StringName) -> Array:
	var s := _lit(&"dokkaebi", Vector2i(6, 8))
	var w: World = s.w
	var me := w.player()
	var action := {t = &"move", dir = E}
	match t:
		&"prick", &"trample":
			s.foe.pos = FAR
			w.set_tile(me.pos + E, World.THORNS if t == &"prick" else World.LEAVES)
		&"sear":
			w.hot[me.pos + E] = Vector2i(0, Compounds.HOT_ROUNDS)
			s.foe.pos = FAR
		&"ride":
			s.foe.pos = FAR
			Elements.stick(w, Flight.spawn(w, me, Spell.make([Cards.FOX]), E, 0), me)
		&"scatter", &"soul":
			s.foe.hp = 1
			s.foe.pos = me.pos + E
			FloorGen.spawn(w, &"dokkaebi", Vector2i(8, 9)).ties.leader = s.foe.id
		&"shout":
			s.foe.brain.alert = Actor.REST
			action = {t = &"wait"}
		&"spawn":
			action = {t = &"cast", spells = [{cards = [Cards.ORB], dir = -E}]}
		&"spray":
			action = {t = &"cast", spells = [{cards = [Cards.WATER, Cards.WATER], dir = E}]}
	w.sense()
	var before := w.clone()
	w.act(action)
	return [before, w]


func test_an_event_told_with_another_is_heard_in_its_round() -> void:
	for t: StringName in TOLD_WITH:
		var round := _round_of(t)
		var facts := Perceived.of(round[0], round[1], round[1].events).facts
		assert_true(facts.any(func(f): return f.t == t), "%s is told" % t)
		var partners := facts.filter(func(f): return f.t in TOLD_WITH[t])
		assert_true(
			partners.any(func(f): return not Sfx.sounds_of(f).is_empty()), "%s is heard" % t
		)


func test_every_event_the_core_emits_is_sounded_or_silent_on_purpose() -> void:
	var known := {&"open": true, &"close": true}
	for pair in SOUNDS:
		known[pair[0].t] = true
	for e in SILENT:
		known[e.t] = true
	for t: StringName in TOLD_WITH:
		known[t] = true
	var found := RegEx.create_from_string('\\bt = &"(\\w+)"')
	for file in DirAccess.get_files_at("res://src/core"):
		for m in found.search_all(FileAccess.get_file_as_string("res://src/core/" + file)):
			assert_true(
				known.has(StringName(m.get_string(1))), "%s in %s" % [m.get_string(1), file]
			)


func test_every_sound_is_a_listed_file() -> void:
	var names := {}
	for pair in SOUNDS:
		names[pair[1]] = true
	for w: StringName in Sfx.WORDS.values():
		names[w] = true
	for n: StringName in names:
		assert_has(Sfx.NAMES, n)
	for n: StringName in Sfx.NAMES:
		assert_true(ResourceLoader.exists(Sfx.DIR % n), "%s has a file" % n)


func test_every_word_a_noise_is_heard_by_has_a_sound() -> void:
	for word: String in _noise_words():
		assert_true(Sfx.WORDS.has(word) or Bestiary.shouted(word), "%s has a sound" % word)


## Every word the rules hear a noise by: those the calls of Hearing.noise name, as a string or
## a constant, the treads and knocks of the tiles, and the casts of every spell in the 도감 and
## of every creature.
func _noise_words() -> Dictionary:
	var words := {}
	for file in DirAccess.get_files_at("res://src/core"):
		if not file.ends_with(".gd"):
			continue
		var path := "res://src/core/" + file
		var text := FileAccess.get_file_as_string(path)
		var at := text.find("Hearing.noise(")
		while at >= 0:
			var word := _named(path, _args(text, at + "Hearing.noise(".length())[3])
			if word != "":
				words[word] = true
			at = text.find("Hearing.noise(", at + 1)
	for t in Tiles.ROWS:
		words[Tiles.of(t, "tread")[1]] = true
		words[Tiles.of(t, "hit")[1]] = true
	var recipes := []
	for tab in Codex.TABS.size():
		for e: Dictionary in Codex.entries(tab):
			recipes.append_array(e.get("recipes", []))
	for kind in Codex.foes():
		for rank in range(1, Bestiary.RANKS + 1):
			recipes.append_array(Bestiary.casts(kind, rank))
	for cards: Array in recipes:
		var s := Spell.make(cards)
		words[s.cast_word()] = true
		if s.shape == Spell.SPRAY:
			words[Spray._word(s)] = true
	return words


## The arguments of the call whose parentheses open before `from` in `text`, as written.
func _args(text: String, from: int) -> Array:
	var args := [""]
	var depth := 0
	for c in text.substr(from):
		if depth == 0 and c == ")":
			break
		if depth == 0 and c == ",":
			args.append("")
			continue
		depth += 1 if c in "([{" else -1 if c in ")]}" else 0
		args[-1] += c
	return args.map(func(a: String): return a.strip_edges())


## The word that `arg`, an argument in the script at `path`, names: a string, or a constant of
## that script or of a class; empty for a word the call works out.
func _named(path: String, arg: String) -> String:
	if arg.begins_with('"'):
		return arg.trim_prefix('"').trim_suffix('"')
	var parts := arg.split(".")
	if not RegEx.create_from_string("^[A-Z_]+$").search(parts[-1]):
		return ""
	var script: Script = load(path)
	if parts.size() == 2:
		for c in ProjectSettings.get_global_class_list():
			if c.class == parts[0]:
				script = load(c.path)
	return script.get_script_constant_map().get(parts[-1], "")


func test_miho_stepping_on_the_alarm_plate_in_sight_hears_the_gong() -> void:
	var w := _world()
	w.player().pos = PLATE - E
	w.traps[PLATE] = World.TRAP_ALARM
	var before := w.clone()
	w.act({t = &"move", dir = E})
	var types := Perceived.of(before, w, w.events).facts.map(func(f): return f.t)
	assert_does_not_have(types, &"noise", "her own gong is no noise she is told of")
	assert_has(_heard(before, w), &"gong")
	assert_does_not_have(_heard(before, w), &"trap", "the gong replaces the click")


func test_a_creature_stepping_on_the_alarm_plate_in_sight_is_heard_once() -> void:
	var w := _world()
	w.tiles[Grid.index(PLATE + Vector2i(0, 2))] = World.LANTERN
	w._changed()
	w.traps[PLATE] = World.TRAP_ALARM
	var foe := FloorGen.spawn(w, &"dokkaebi", PLATE - E)
	foe.magic.cooldown = 99
	w.sense()
	var before := w.clone()
	w.push(foe, E, 1)
	w.sense()
	assert_eq(_heard(before, w).count(&"gong"), 1)


func test_a_creature_stepping_on_the_alarm_plate_out_of_sight_is_heard_as_a_noise() -> void:
	var w := _world()
	w.traps[FAR] = World.TRAP_ALARM
	var foe := FloorGen.spawn(w, &"dokkaebi", FAR - E)
	foe.magic.cooldown = 99
	w.sense()
	var before := w.clone()
	w.push(foe, E, 1)
	w.sense()
	assert_eq(_heard(before, w).count(&"gong"), 1)


## What Miho's step east onto a tile of `tile` sounds like: the sound and its level.
func _step_onto(tile: int, wet := 0) -> Dictionary:
	var w := _world()
	w.tiles[Grid.index(w.player().pos + E)] = tile
	w._changed()
	w.player().ailments.wet = wet
	var step: Dictionary = w.act({t = &"move", dir = E}).filter(func(e): return e.t == &"move")[0]
	return {sound = Sfx.sound_of(step), db = Sfx.level_of(step)}


func test_a_step_sounds_by_the_tile_stepped_onto() -> void:
	assert_eq(_step_onto(World.FLOOR).sound, &"step")
	assert_eq(_step_onto(World.BAMBOO).sound, &"rustle")
	assert_eq(_step_onto(World.LEAVES).sound, &"rustle")
	assert_eq(_step_onto(World.REEDS).sound, &"rustle")
	assert_eq(_step_onto(World.BOARD).sound, &"creak")
	assert_eq(_step_onto(World.SHALLOW).sound, &"splash")


func test_a_wet_creature_splashes_on_dry_floor() -> void:
	assert_eq(_step_onto(World.FLOOR, Status.WET).sound, &"splash")


func test_a_step_is_louder_the_farther_its_tread_is_heard() -> void:
	var bare: float = _step_onto(World.FLOOR).db
	assert_lt(bare, _step_onto(World.BAMBOO).db)
	assert_lt(_step_onto(World.BAMBOO).db, _step_onto(World.BOARD).db)
	assert_eq(bare, Sfx.LEVEL[&"move"], "bare ground keeps the old level")


func test_mud_swallows_the_step_to_the_plain_one() -> void:
	assert_eq(_step_onto(World.MUD).sound, &"step")


## The find events of a round in which Miho notices what stands next to her.
func _finds(setup: Callable) -> Array:
	var w := _world()
	setup.call(w)
	w.sense()
	return w.events.filter(func(e): return e.t == &"find")


func test_finding_a_plate_warns() -> void:
	var finds := _finds(func(w): w.traps[w.player().pos + E] = World.TRAP_FIRE)
	assert_eq(finds.size(), 1)
	assert_eq(Sfx.sound_of(finds[0]), &"warn")


func test_finding_a_hidden_door_ticks_quietly() -> void:
	var finds := _finds(
		func(w):
			w.tiles[Grid.index(w.player().pos + E)] = World.WALL
			w.secrets[w.player().pos + E] = true
	)
	assert_eq(finds.size(), 1)
	assert_eq(Sfx.sounds_of(finds[0]), [&"tick"])


## The heal events of Miho eating a peach at `hp` of 3 health.
func _eat_peach(hp: int) -> Array:
	var w := _world()
	w.player().hp = hp
	w.peaches.assign([w.player().pos + E])
	return w.act({t = &"move", dir = E}).filter(func(e): return e.t == &"heal")


func test_a_peach_is_bitten_and_chimes_only_when_it_raises_the_most_health() -> void:
	var hurt := _eat_peach(2)
	assert_eq(hurt.size(), 1)
	assert_eq(Sfx.sounds_of(hurt[0]), [&"bite"])
	var full := _eat_peach(3)
	assert_eq(full.size(), 1)
	assert_eq(Sfx.sounds_of(full[0]), [&"bite", &"find"])


func test_climbing_the_stairs_heals_with_the_card_sound_and_no_chime() -> void:
	assert_eq(Sfx.sounds_of({t = &"heal", id = 1, hp = 3}), [&"card"])


## The useful things first seen in Miho's move from tile `from` to tile `to` of the hall.
func _spotted_on(w: World, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	w.player().pos = from
	w.sense()
	var before := w.clone()
	w.player().pos = to
	w.sense()
	return Perceived.spotted(before, w)


func test_the_stairs_a_peach_and_the_elixir_are_spotted_once() -> void:
	var w := _world()
	w.stairs = Vector2i(24, 8)
	w.peaches.assign([Vector2i(24, 10)])
	w.elixir = Vector2i(24, 6)
	var far := Vector2i(4, 8)
	var near := Vector2i(18, 8)
	assert_eq(_spotted_on(w, far, far), [], "out of sight")
	assert_eq(_spotted_on(w, far, near).size(), 3, "all three come into sight")
	assert_eq(_spotted_on(w, near, near), [], "not again while in sight")
	_spotted_on(w, near, far)
	assert_eq(_spotted_on(w, far, near), [], "not again on coming back")


func test_a_new_storey_spots_what_is_in_sight_at_once() -> void:
	var w := _world()
	w.stairs = Vector2i(6, 8)
	var before := w.clone()
	before.depth -= 1
	assert_eq(Perceived.spotted(before, w), [w.stairs])


func test_a_talisman_stand_and_a_library_are_spotted_but_not_an_altar() -> void:
	var w := _world()
	w.sites.append({kind = &"yard", at = Vector2i(24, 8), card = Cards.FIRE})
	w.sites.append({kind = &"library", at = Vector2i(24, 10)})
	w.sites.append({kind = &"altar", at = Vector2i(24, 6), fallen = 0})
	assert_eq(_spotted_on(w, Vector2i(4, 8), Vector2i(18, 8)).size(), 2)


func test_the_view_ticks_for_a_spotted_thing_in_the_round_it_comes_into_sight() -> void:
	var w := _world()
	w.stairs = Vector2i(24, 8)
	var t: Term = autofree(Term.new())
	watch_signals(t)
	var before := w.clone()
	w.player().pos = Vector2i(18, 8)
	w.sense()
	await t.play([], before, w)
	assert_signal_emit_count(t, "shown", 1)
	assert_eq(get_signal_parameters(t, "shown")[0].t, &"spot")
	await t.play([], w.clone(), w)
	assert_signal_emit_count(t, "shown", 1, "the next round is quiet")
