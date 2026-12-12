class_name Codex
extends RefCounted
## The 도감: every creature, spell, compound, item and terrain feature, whether
## or not Miho has met it, and the rules many of them share (Glossary.rows),
## by the tag their hovers show. The list is on the left; on the right the selected
## entry reads as its hover does, from the same Info and SpellInfo functions,
## less the lines about how it stands now (state, sight, light): a creature
## from `foe`, a feature of the floor on the tile AT of a stand-in world
## (`stage`, an unlit hall with Miho at ME). The entries come from the data
## tables, so a new kind appears with no change here. Beside the detail, an entry with
## a scene (CodexScene) plays it (CodexSim) where the screen has room.
## `key` returns &"close" or nothing.

const TABS := ["적", "주문", "조합", "물건", "지형지물", "상태이상", "용어"]
## The cell where the detail starts.
## Where the detail starts at least; a name too long for the list pushes it right.
const SIDE_X := 13.0
const ME := Vector2i(4, 8)
const AT := Vector2i(5, 8)
## The run between the parts of a row (`flow` breaks only at it).
const SEP := " · "
## Rows an example keeps for the parts to pick from; a longer list scrolls.
const LEAST_CHOICES := 3

static var _words := RegEx.create_from_string(" *[^ ]+| +")
## The spells of creatures that have no entry otherwise, by language (`_casts`).
static var _cast_names := {}
## The entries of each tab (`entries`), made once for each rank and language.
static var _made := {}

var tab := 0
## The rank of the storey Miho is on (Bestiary.rank): the creatures read as there.
var rank := 1
## The part of the selected entry's example that plays, and the one under the pointer.
var part := 0
var lit := -1
var part_top := 0
## The place in the list of the tab. Its trail holds the entries a link was followed from,
## with the tab, the detail's scroll and the part, and Esc goes back along them.
var list := ListNav.new()
## Lines the detail is scrolled down.
var scroll := 0
## The screen in cells: columns, rows.
var room := Vector2i(40, 18)


## An unlit hall walled all round, Miho at ME, full health.
static func stage() -> World:
	var w := World.new()
	w.tiles.resize(Grid.W * Grid.H)
	w.tiles.fill(World.FLOOR)
	for x in Grid.W:
		w.tiles[x] = World.WALL
		w.tiles[Grid.W * (Grid.H - 1) + x] = World.WALL
	for y in Grid.H:
		w.tiles[Grid.W * y] = World.WALL
		w.tiles[Grid.W * y + Grid.W - 1] = World.WALL
	var me := Actor.new()
	me.id = w.new_id()
	me.kind = &"miho"
	me.faction = Actor.FOX
	me.hp = Bestiary.info(&"miho").hp
	me.max_hp = me.hp
	me.pos = ME
	w.actors.append(me)
	w.sense()
	return w


## The entries of a tab: {glyph, color, name, lines}, `lines` a Callable
## returning the hover lines; a creature as it comes at rank `at_rank`. They are made
## once in each language, and only the creatures for each rank.
static func entries(tab_index: int, at_rank := 1) -> Array[Dictionary]:
	var key := "%d %d %s" % [tab_index, at_rank if tab_index == 0 else 1, Lang.key()]
	if not _made.has(key):
		_made[key] = _entries(tab_index, at_rank)
	return _made[key].duplicate()


static func _entries(tab_index: int, at_rank: int) -> Array[Dictionary]:
	match tab_index:
		0:
			return _foe_entries(at_rank)
		1:
			return _talisman_entries()
		2:
			return _spell_entries()
		3:
			return _thing_entries()
		4:
			return _terrain_entries()
		5:
			return _status_entries()
		6:
			return _term_entries()
	return []


## Each creature of heaven, as it comes at rank `at_rank`.
static func _foe_entries(at_rank: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kind in foes():
		var spec := Bestiary.info(kind)
		var lines := func(): return Info.creature_facts(foe(kind, at_rank), [])
		out.append(_entry(Lang.t(spec.glyph, "creature"), Palette.KIND[kind], spec.name, lines))
		out.back().scene = CodexScene.foe(kind, at_rank)
	return out


## The talismans, the shapes they make alone and the spray.
static func _talisman_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in Cards.FORMS + Cards.ELEMENTS:
		out.append(_talisman(c))
	for kind in SpellInfo.RECIPE:
		if SpellInfo.RECIPE[kind].size() == 1:
			out.append(_shape_entry(kind))
	out.append(
		_entry(
			":", Palette.TEXT, SpellInfo.SPRAY_NAME, _shape(Spell.SPRAY), Spell.SPRAY, [Cards.FIRE]
		)
	)
	return out


## The spells of several talismans: the shapes, the guns, the buffs and the compounds.
static func _spell_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kind in SpellInfo.RECIPE:
		var cards: Array = SpellInfo.RECIPE[kind]
		if cards.size() > 1 and not Cards.TRIPLES.values().has(cards):
			out.append(_shape_entry(kind))
	for cards in SpellInfo.GUNS:
		var s := Spell.make(cards)
		var lines := func(): return SpellInfo.spell(s)
		out.append(
			_entry(
				Palette.shot_glyph(s),
				Palette.shot_color(s, Actor.FOX),
				s.shown(),
				lines,
				StringName(s.key()),
				s.cards
			)
		)
	for kind in Guise.RECIPE:
		if Cards.compounds().has(kind):
			continue
		var s := Spell.make(Guise.RECIPE[kind])
		var lines := func(): return SpellInfo.own(kind)
		var color := Palette.card(s.slots.back())
		out.append(_entry(",", color, Guise.NAME[kind], lines, kind, s.cards))
	for c in Cards.compounds():
		var lines := func(): return SpellInfo.combo(c)
		var cards := Cards.spell_of(c)
		out.append(
			_entry(
				Lang.t(Cards.GLYPH[c], "talisman"), Palette.card(c), Cards.NAME[c], lines, c, cards
			)
		)
		if c == Cards.VAULT:
			out.back().scene = SpellScene.leaps()
			var more := SpellScene.parts(out.back().scene).slice(1)
			out.back().stages = [lines] + more.map(_spell_text)
			var woods := [cards] + more.map(_cards_of)
			out.back().recipes = woods
			out.back().titles = woods.map(func(w): return Spell.make(w).shown())
	_add_casts(out)
	return out


## The talismans of `part`, an example of SpellScene or a row of CodexScene.
static func _cards_of(part: Dictionary) -> Array:
	return part.get("spell", part.get("cards"))


## The text of a spell made of the talismans of `part`, a part of an example.
static func _spell_text(part: Dictionary) -> Callable:
	return func(): return SpellInfo.spell(Spell.make(_cards_of(part)))


## The spells creatures cast that `out` and the talismans do not tell, under the name of one shot:
## a new entry, or more parts of the entry of that name. A part plays and tells one
## recipe; the creature casts it itself (CodexScene.charged).
static func _add_casts(out: Array[Dictionary]) -> void:
	var names := _casts(out)
	for name: String in names:
		var cast: Dictionary = names[name]
		var at := out.find_custom(func(e): return e.name == name)
		if at < 0:
			var first: Spell = cast.spells[0]
			var look := [Palette.shot_glyph(first), Palette.shot_color(first, Actor.HEAVEN)]
			out.append(_entry(look[0], look[1], name, cast.texts[0]))
			at = out.size() - 1
		var e := out[at]
		var had: Array = e.get("recipes", [])
		var own := SpellScene.parts(e.scene).map(
			func(p): return p.merged({label = SpellInfo.recipe_text(had[0])})
		)
		e.scene = {key = &"", each = own + cast.parts}
		e.stages = ([e.lines] if not had.is_empty() else []) + cast.texts
		e.recipes = had + cast.recipes
		e.titles = e.get("titles", []) + cast.titles


## What `_add_casts` adds, made once in each language: name -> {spells, texts, parts, recipes,
## titles}, a recipe's each, the fewest talismans first.
static func _casts(out: Array[Dictionary]) -> Dictionary:
	var code := Lang.key()
	if _cast_names.has(code):
		return _cast_names[code]
	var known := {}
	for e: Dictionary in _talisman_entries() + out:
		for cards: Array in e.get("recipes", []):
			known[SpellInfo.spell_word(cards)] = true
	var found := {}
	for kind: StringName in foes():
		for rank in range(1, Bestiary.RANKS + 1):
			for cards: Array in Bestiary.casts(kind, rank):
				var s := Bestiary.spell(kind, cards)
				if (
					not known.has(SpellInfo.spell_word(cards))
					or s.shown() != Spell.make(cards).shown()
				):
					found.get_or_add(s.shot_shown(), {}).get_or_add(s.key(), [kind, s])
	var names := {}
	for name: String in found:
		var casts: Array = found[name].values()
		casts.sort_custom(func(a, b): return a[1].cards.size() < b[1].cards.size())
		var spells := casts.map(func(c): return c[1])
		names[name] = {
			spells = spells,
			texts = spells.map(func(s): return SpellInfo.foe_spell.bind(s)),
			parts = casts.map(_cast_part),
			recipes = spells.map(func(s): return s.cards),
			titles = spells.map(func(s): return s.shown()),
		}
	_cast_names[code] = names
	return names


## The creature of `cast`, [kind, spell], casting it, named by its recipe.
static func _cast_part(cast: Array) -> Dictionary:
	var label := SpellInfo.recipe_text(cast[1].cards)
	return CodexScene.charged(cast[0], cast[1].cards).merged({label = label}, true)


## What Miho finds on a floor: the elixir, the peach, kimchi, a scroll, the elements.
static func _thing_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append(_elixir_entry())
	out.append(_feature(Palette.PEACH[0], Palette.PEACH[1], "복숭아", _peach, &"peach"))
	var kimchi := Jars.name_of(Jars.KIMCHI)
	out.append(_feature(Palette.KIMCHI[0], Palette.KIMCHI[1], kimchi, _kimchi, Jars.KIMCHI))
	out.append(_feature(Palette.SCROLL, Palette.CARD[Cards.FIRE], "주문서", _scroll, &"scroll"))
	for c in Cards.ELEMENTS:
		out.append(_talisman(c))
	return out


## The elixir: on the floor, then carried (Elixir), a part for each.
static func _elixir_entry() -> Dictionary:
	var out := _feature(Palette.ELIXIR[0], Palette.ELIXIR[1], Elixir.NAME, _elixir, &"elixir")
	var parts := [
		CodexScene.of(&"elixir").merged({label = Lang.t("바닥")}),
		CodexScene.of(Elixir.NAME).merged({label = Lang.t("지녔을 때")}),
	]
	out.scene = {key = &"", each = parts}
	out.stages = [out.lines, Info.carried_facts]
	return out


## Each kind of tile that has a name, then the stairs and what lies on the floor.
static func _terrain_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in Tiles.ROWS:
		if Tiles.of(t, "name") != "":
			var tile := func(w: World): w.set_tile(AT, t)
			var glyph: Array = Palette.TILES[t]
			out.append(_feature(glyph[0], glyph[1], Tiles.of(t, "name"), tile, t))
			var kept := func(): return TileActs.jar() if t == World.JAR else []
			out.back().lines = func(): return _ground(tile) + kept.call() + TileActs.lines(t)
	out.append_array(_extras())
	return out


## The statuses, then the other conditions.
static func _status_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key in Status.NAME:
		var glyph: Array = Palette.STATUS[key]
		var lines := Info.status_facts.bind(key)
		out.append(_entry(glyph[0], glyph[1], Status.NAME[key], lines, key))
	for name: String in Info.CONDITIONS:
		out.append(_entry("", Palette.TEXT, name, Info.condition_facts.bind(name), name))
	return out


## The glossary's terms, in the order of their names in the language shown (DCSS
## `lookup-help.cc` sorts every list it looks up).
static func _term_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for term: String in Glossary.rows():
		out.append(_entry("", Palette.TEXT, term, Glossary.facts.bind(term)))
	out.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0)
	return out


## The creatures of heaven, as the bestiary lists them: Miho's side has no group.
static func foes() -> Array:
	return Bestiary.KINDS.keys().filter(func(k): return Bestiary.info(k).has("group"))


## A creature of `kind` of rank `at_rank` at full health, unaware.
static func foe(kind: StringName, at_rank := 1) -> Actor:
	var a := Actor.new()
	a.kind = kind
	a.rank = at_rank
	a.hp = Bestiary.hp(kind, at_rank)
	a.max_hp = a.hp
	a.magic.mana = Bestiary.mana(kind)
	return a


## The lines of an entry: what the hover tells of it, less how it stands now. An entry with
## `stages` tells the one of its parts that is picked (`at`).
static func detail(entry: Dictionary, at := 0) -> Array:
	var stages: Array = entry.get("stages", [])
	return entry.lines.call() if stages.is_empty() else stages[posmod(at, stages.size())].call()


## `lines` cut to rows `width` cells wide. A line of parts with a SEP run
## between them breaks only between its parts, the rest of it indented under the
## first. Any other line breaks after a space, or inside a word wider than the row.
## Its known words are coloured first, since a name of two words is cut in two here.
static func flow(lines: Array, width: float) -> Array:
	var out := []
	for line: Array in Keywords.lines(lines):
		if line.any(func(run: Array): return run[0] == SEP):
			out.append_array(_by_parts(line, width))
		else:
			out.append_array(_by_words(line, width))
	return out


static func _by_parts(line: Array, width: float) -> Array:
	var parts := [[]]
	for run: Array in line:
		if run[0] == SEP:
			parts.append([])
		else:
			parts.back().append(run)
	var out := []
	var row := []
	var x := 0.0
	for part: Array in parts:
		var size := Term.text_cells("".join(part.map(func(run): return run[0])))
		var sep := Term.text_cells(SEP) if x > 0.0 else 0.0
		if x > 0.0 and x + sep + size > width:
			out.append(row)
			row = [["  ", Palette.DIM]]
			x = Term.text_cells("  ")
			sep = 0.0
		if x + sep + size > width:
			var words := _by_words(part, width - x)
			out.append(row + words[0])
			out.append_array(words.slice(1))
			row = []
			x = 0.0
			continue
		if sep > 0.0:
			row.append([SEP, Palette.DIM])
		row.append_array(part)
		x += sep + size
	if not row.is_empty():
		out.append(row)
	return out


static func _by_words(line: Array, width: float) -> Array:
	var out := []
	var row := []
	var x := 0.0
	for run: Array in line:
		for m in _words.search_all(run[0]):
			var word := m.get_string()
			if x > 0.0 and x + Term.text_cells(word) > width:
				out.append(row)
				row = []
				x = 0.0
				word = word.lstrip(" ")
			while Term.text_cells(word) > width:
				var cut := 1
				while Term.text_cells(word.left(cut + 1)) <= width:
					cut += 1
				out.append(row + [Keywords.piece(run, word.left(cut))])
				row = []
				word = word.substr(cut)
			row.append(Keywords.piece(run, word))
			x += Term.text_cells(word)
	out.append(row)
	return out


## What the page shows, as a Term.panel.
func panel() -> Dictionary:
	var all := entries(tab, rank)
	var rows := []
	var glyphs := all.any(func(e): return e.glyph != "")
	for e in all:
		var row := [[e.glyph, e.color, 2.0]] if e.glyph != "" else []
		rows.append(row + [[e.name, Palette.TEXT, 4.0 if glyphs else 2.0]])
	var lines := _lines(all)
	var fits := _lines_fit()
	scroll = clampi(scroll, 0, maxi(0, lines.size() - fits))
	var shown := lines.slice(scroll, scroll + fits).map(_legible)
	var example := _example(all[list.selected], _side_x(all))
	return {
		title = Lang.t("도감"),
		tabs = TABS.map(Lang.t),
		tab = tab,
		rows = rows,
		selected = list.selected,
		top = list.top,
		hover = list.hover,
		aside = shown,
		aside_x = _side_x(all),
		opaque = true,
		aside_up = scroll > 0,
		aside_down = scroll + fits < lines.size(),
		example = example,
		choices = _choices(all[list.selected], example),
		shown = Vector2i(tab, list.selected),
	}


## The example beside `entry`, the selected one (CodexSim): empty when it has none or
## the screen has no room for one. A creature's reads as its entry does, at `rank`. It
## stands right after the widest line of the detail, so a short detail leaves no empty
## middle (Infra Arcana `set_info_scrreen_panel` keeps the text and what it shows together).
func _example(entry: Dictionary, side: float) -> Dictionary:
	var parts := SpellScene.parts(entry.scene)
	var k := CodexSim.scale_for(
		room, side, mini(parts.size(), LEAST_CHOICES) if parts.size() > 1 else 0
	)
	if parts.is_empty() or k == 0.0:
		return {}
	part = posmod(part, parts.size())
	var widest: float = detail(entry, part).reduce(
		func(n: float, line: Array) -> float:
			return maxf(n, Term.text_cells("".join(line.map(func(r): return r[0])))),
		0.0
	)
	var right := room.x - CodexSim.beside(k) + 1.0
	return {
		entry = [tab, list.selected, part],
		scene = parts[part],
		rank = rank if tab == 0 else 0,
		scale = k,
		at = Vector2(minf(right, side + ceilf(widest) + 2.0), CodexSim.TOP),
	}


## The parts of `entry` to pick from, under its example, or none when it has one.
func _choices(entry: Dictionary, example: Dictionary) -> Dictionary:
	var parts := SpellScene.parts(entry.scene)
	if example.is_empty() or parts.size() < 2:
		return {}
	var k: float = example.scale
	var from := Vector2(example.at.x, CodexSim.TOP + CodexScene.VIEW.y * k)
	var fit: int = room.y - int(from.y) - int(CodexSim.FOOT)
	part_top = ListNav.reveal(part_top, part, parts.size(), fit)
	return {
		names = parts.map(func(p): return p.label),
		at = part,
		lit = lit,
		from = from,
		wide = ceilf(CodexScene.VIEW.x * k),
		top = part_top,
		fit = fit,
	}


## A line with the dim runs in plain text colour, so a whole page reads.
static func _legible(line: Array) -> Array:
	return line.map(
		func(run):
			return Keywords.piece(run, run[0], Palette.TEXT if run[1] == Palette.DIM else null)
	)


## Handles a key press that menu movement `nav` names: Left and Right, Tab and
## Shift+Tab (or 1 to 7) change the tab; Up, Down, Home and End the entry, which
## wrap at the ends; Page Up and Down scroll the detail while it overflows, else
## move the entry a page.
func key(e: InputEventKey, nav: StringName) -> StringName:
	var action := Keys.action_of(e)
	if action == &"codex":
		list.forget()
	if nav == &"back" or action == &"codex":
		return &"close"
	if e.keycode in [KEY_BRACKETLEFT, KEY_BRACKETRIGHT]:
		part += 1 if e.keycode == KEY_BRACKETRIGHT else -1
		return &""
	var pick := int(action.trim_prefix("pick_")) if action.begins_with("pick_") else 0
	if pick > 0 and pick <= TABS.size():
		go(pick - 1)
	elif nav in [&"left", &"right", &"tab_prev", &"tab_next"]:
		go(posmod(tab + (1 if nav in [&"right", &"tab_next"] else -1), TABS.size()))
	elif nav == &"page_down" and scroll < _lines().size() - _lines_fit():
		scroll = ListNav.scrolled(scroll, maxi(1, _lines_fit() - 1), _lines().size(), _lines_fit())
	elif nav == &"page_up" and scroll > 0:
		scroll = ListNav.scrolled(scroll, -maxi(1, _lines_fit() - 1), _lines().size(), _lines_fit())
	else:
		select(ListNav.step(nav, list.selected, sized().count, _fits()))
	return &""


## The selection moves to entry k, kept in view.
func select(k: int) -> void:
	if k != list.selected:
		scroll = 0
		part = 0
		part_top = 0
	sized().select(k)


## The list of the tab, sized to the screen.
func sized() -> ListNav:
	return list.size(entries(tab, rank).size(), _fits())


## Scrolls `dir` notches of the wheel: the detail when the pointer is over it,
## else the list.
func wheel(dir: int, aside: bool) -> void:
	scroll_by(dir * ListNav.WHEEL, aside)


## Scrolls `lines` lines of the detail, or rows of the list.
func scroll_by(lines: int, aside: bool) -> void:
	if aside:
		scroll = ListNav.scrolled(scroll, lines, _lines().size(), _lines_fit())
	else:
		sized().scroll(lines)


## Opens the entry of `word` in its own tab, kept in view. With `keep` the entry
## shown now is put on the trail, unless it is the one.
func link(word: String, keep: bool) -> void:
	var at := Keywords.locate(word)
	if at.x < 0 or at == Vector2i(tab, list.selected):
		return
	if keep:
		list.save(_place())
	list.ahead.clear()
	go(at.x)
	select(at.y)
	part = Keywords.part_of(word)


## Goes back to the entry the last link was followed from; false with none.
func back() -> bool:
	return _return_to(list.back(_place()))


## Goes forward again to the entry `back` left.
func forward() -> void:
	_return_to(list.forward(_place()))


## What the list's place leaves out: the tab, the detail's scroll and the example's part.
func _place() -> Dictionary:
	return {tab = tab, scroll = scroll, part = part, part_top = part_top}


## Shows the entry at `place` as it was left; false for none.
func _return_to(place: Dictionary) -> bool:
	if place.is_empty():
		return false
	tab = place.tab
	list.restore(place)
	scroll = place.scroll
	part = place.part
	part_top = place.part_top
	return true


func go(t: int) -> void:
	tab = t
	list.selected = 0
	list.top = 0
	part = 0
	part_top = 0
	scroll = 0


## The detail of the selected entry of `all`, cut to the room.
func _lines(all := entries(tab, rank)) -> Array:
	var side := _side_x(all)
	var entry: Dictionary = all[list.selected]
	var example := _example(entry, side)
	var taken: float = 0.0 if example.is_empty() else CodexSim.beside(example.scale)
	var text: Array = (
		entry.whole.call() if example.is_empty() and entry.has("whole") else detail(entry, part)
	)
	return flow(text, room.x - side - 1.0 - taken)


## The column the detail starts at: after the longest name of `list`, but not
## before SIDE_X.
static func _side_x(all: Array) -> float:
	return maxf(
		SIDE_X,
		(
			5.0
			+ all.reduce(
				func(n: float, e: Dictionary) -> float: return maxf(n, Term.text_cells(e.name)), 0.0
			)
		)
	)


## Rows of the list that fit.
func _fits() -> int:
	return PanelView.fits(room.y, 0)


## Lines of the detail that fit.
func _lines_fit() -> int:
	return PanelView.lines_fit(room.y, 0)


## An entry, its example the row `key` of CodexScene, or, with `cards` of a spell and no
## row, the spell's own (SpellScene).
static func _entry(
	glyph: String, color: Color, name: String, lines: Callable, key: Variant = null, cards := []
) -> Dictionary:
	var scene := CodexScene.of(key, cards)
	if scene.is_empty() and not cards.is_empty():
		scene = SpellScene.of(cards)
	var out := {glyph = glyph, color = color, name = Lang.t(name), lines = lines, scene = scene}
	if not cards.is_empty():
		out.recipes = [cards]
		out.titles = [Spell.make(cards).shown()]
	return out


## The name of a plain talisman's entry.
static func talisman_name(c: StringName) -> String:
	return Lang.t("%s 부적") % Lang.t(Cards.NAME[c])


## A talisman: its example and its text at 1 to Spell.MAX_SLOTS copies, a part for each
## (SpellScene.counts); all the copies at once on a screen with no room to pick them.
static func _talisman(c: StringName) -> Dictionary:
	var lines := func(): return SpellInfo.stage(c, 1)
	var out := _entry(Lang.t(Cards.GLYPH[c], "talisman"), Palette.CARD[c], talisman_name(c), lines)
	out.scene = SpellScene.counts(c)
	out.stages = range(1, Spell.MAX_SLOTS + 1).map(func(n): return SpellInfo.stage.bind(c, n))
	out.whole = SpellInfo.stacked.bind(c)
	out.recipes = SpellScene.parts(out.scene).map(func(p): return p.spell)
	out.titles = out.recipes.map(func(cards): return Spell.make(cards).shown())
	return out


static func _shape_entry(kind: StringName) -> Dictionary:
	var s := Spell.make(SpellInfo.RECIPE[kind])
	return _entry(
		Palette.shot_glyph(s),
		Palette.shot_color(s, Actor.FOX),
		Spell.SHAPE_NAME[kind],
		_shape(kind),
		kind,
		s.cards
	)


static func _shape(kind: StringName) -> Callable:
	return func(): return SpellInfo.shape(kind)


## A feature of the floor: the hover over tile AT after `change` has set it up.
static func _feature(
	glyph: String, color: Color, name: String, change: Callable, key: Variant = null
) -> Dictionary:
	return _entry(glyph, color, name, func(): return _ground(change), key)


static func _ground(change: Callable) -> Array:
	var w := stage()
	change.call(w)
	w.sense()
	return Info.terrain_facts(w, AT)


## Like `_feature`, for what lies on a plain floor tile (fire, hot ground, gas):
## the hover's floor name line is left out, as the mark's own lines say what it is.
static func _mark(
	glyph: String, color: Color, name: String, change: Callable, key: StringName
) -> Dictionary:
	return _entry(glyph, color, name, func(): return _ground(change).slice(1), key)


## The stairs, then what lies on a plain floor tile.
static func _extras() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append(_feature(Palette.STAIRS[0], Palette.STAIRS[1], Lang.t("계단"), _stairs))
	out.append(_feature(Palette.DOWN[0], Palette.DOWN[1], Lang.t("내려가는 계단"), _down))
	var fire := func(w: World): w.burning[AT] = World.BURN_ROUNDS
	out.append(_mark(Palette.BURNING[0], Palette.BURNING[1], "불", fire, &"burning"))
	out.back().lines = func(): return _ground(fire).slice(1) + TileActs.fire()
	var fierce := func(w: World):
		w.set_tile(AT, World.STRAW)
		w.burning[AT] = World.BURN_ROUNDS
	var flame: Array = Palette.FIERCE_BURNING
	out.append(_mark(flame[0], flame[1], "맹렬한 불", fierce, &"fierce"))
	out.back().lines = func(): return _ground(fierce).slice(1) + TileActs.fire()
	for kind in Compounds.HOT.size():
		var heat := func(w: World): w.hot[AT] = Vector2i(kind, Compounds.HOT_ROUNDS)
		var row := StringName("hot%d" % kind)
		out.append(_mark(Palette.HOT[0], Palette.HOT[1], Compounds.HOT[kind].name, heat, row))
	for kind in Gas.ROWS:
		var gas := func(w: World): Gas.put(w, AT, kind, Gas.MAX)
		var look: Array = Palette.GAS[kind]
		var row := StringName("gas%d" % kind)
		out.append(_mark(look[0], look[1], Gas.of(kind, "name"), gas, row))
	var label := Lang.t(Notice.LABEL[&"body"])
	var body := func(): return [[[label, Palette.BODY[1]]], [[Lang.t(Info.TRACE), Palette.DIM]]]
	out.append(_entry(Palette.BODY[0], Palette.BODY[1], label, body, &"body"))
	return out


static func _stairs(w: World) -> void:
	w.stairs = AT


static func _down(w: World) -> void:
	w.down = AT


static func _elixir(w: World) -> void:
	w.elixir = AT


static func _peach(w: World) -> void:
	w.peaches.append(AT)


static func _kimchi(w: World) -> void:
	w.sites.append({kind = Jars.KIMCHI, at = AT})


static func _scroll(w: World) -> void:
	w.sites.append({kind = &"scroll", at = AT, card = Cards.FIRE})
