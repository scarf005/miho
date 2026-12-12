class_name MapLayer
extends RefCounted
## The map as a Term draws it: every tile in the colour of the light on it, lantern light
## flickering, tiles out of sight from memory in dim blue, and on them the projectiles,
## creatures and marks.

static var _paint: MapDraw

var _term: Term
var _lanterns: Array[Dictionary] = []
var _shot_light := {}
## One byte a tile: 1 where a flame lights it or burns.
var _flamed := PackedByteArray()
## One byte a tile: 1 where the light wavers now, from the flames and from what flies (field).
var _wavering := PackedByteArray()
## The canvas items of the map behind the term's own drawing: the black under it, the tiles
## in a steady light and over them the tiles in a wavering one, each with what it showed when
## it was last drawn (draw_tiles).
var _back := RenderingServer.canvas_item_create()
var _tiles := RenderingServer.canvas_item_create()
var _flames := RenderingServer.canvas_item_create()
var _size := Vector2.ZERO
var _shown := []
var _shown_flames := []


func _init(of: Term) -> void:
	_term = of
	var items: Array[RID] = [_back, _tiles, _flames]
	for k in items.size():
		RenderingServer.canvas_item_set_parent(items[k], of.get_canvas_item())
		RenderingServer.canvas_item_set_draw_behind_parent(items[k], true)
		RenderingServer.canvas_item_set_draw_index(items[k], k - items.size())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for item in [_back, _tiles, _flames]:
			RenderingServer.free_rid(item)


## Finds the flames of world `w`: lanterns, what glows and what burns.
func light_up(w: World) -> void:
	_lanterns.clear()
	_flamed.resize(w.tiles.size())
	_flamed.fill(0)
	for i in w.tiles.size():
		var p := Grid.at(i)
		if w.tiles[i] == World.LANTERN:
			_lanterns.append(_flame(w, p, Light.LANTERN_RADIUS, Light.LANTERN, false))
		if Light.GLOW.has(w.tiles[i]):
			var glow: Dictionary = Light.GLOW[w.tiles[i]]
			_lanterns.append(_flame(w, p, glow.radius, glow.color, false))
		if w.burning.has(p):
			_flamed[i] = 1
			_lanterns.append(_flame(w, p, Light.FIRE_RADIUS, Light.FIRE, true))
	for l in _lanterns:
		for j: int in l.lit:
			_flamed[j] = 1


## A lantern or a burning tile as a flickering light: the tiles it lights and how much.
static func _flame(w: World, p: Vector2i, radius: int, color: Vector3, fire: bool) -> Dictionary:
	var s := Light.spread(p, radius, w.light_mask())
	var lit := PackedInt32Array()
	var amount := PackedFloat32Array()
	for j in s.size():
		if s[j] > 0.0:
			lit.append(j)
			amount.append(s[j])
	var phase := float(Grid.index(p)) * 1.7
	return {lit = lit, amount = amount, phase = phase, color = color, fire = fire}


## How bright a flame is now: lanterns waver a little, fire a lot.
func flicker(phase: float, fire: bool) -> float:
	var sway := _term.sway
	if fire:
		return 0.78 + 0.14 * sin(sway * 9.3 + phase) + 0.08 * sin(sway * 23.0 + phase)
	return 0.9 + 0.07 * sin(sway * 6.1 + phase) + 0.04 * sin(sway * 15.7 + phase)


## The light on every tile now, from the flames and from `shots` (id -> what flies).
func field(shots: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(Grid.W * Grid.H)
	_wavering = _flamed.duplicate()
	for l in _lanterns:
		var c: Vector3 = l.color * flicker(l.phase, l.fire)
		var lit: PackedInt32Array = l.lit
		var amount: PackedFloat32Array = l.amount
		for j in lit.size():
			out[lit[j]] += c * amount[j]
	for id in shots:
		var s: Dictionary = shots[id]
		var l: Dictionary = s.spell.light(s.faction)
		if l.is_empty():
			continue
		var key := "%d@%s" % [id, s.pos]
		if not _shot_light.has(key):
			_shot_light[key] = Light.spread(s.pos, l.radius, _term.world.light_mask())
		var spread: PackedFloat32Array = _shot_light[key]
		var c: Vector3 = l.color * (0.92 + 0.08 * sin(_term.sway * 11.0 + id))
		for i in spread.size():
			if spread[i] > 0.0:
				out[i] += c * spread[i]
				_wavering[i] = 1
	if _shot_light.size() > 256:
		_shot_light.clear()
	return out


## Shows the map's canvas items, or hides them under a page or with no world.
func show(shown: bool) -> void:
	for item in [_back, _tiles, _flames]:
		RenderingServer.canvas_item_set_visible(item, shown)
	if shown and _size != _term.size:
		_size = _term.size
		RenderingServer.canvas_item_clear(_back)
		RenderingServer.canvas_item_add_rect(_back, Rect2(Vector2.ZERO, _size), Palette.VOID)


## Draws every tile Miho knows under `light` (field), shaken by `shake`; `me_pos` is where the
## night light is. The tiles in a steady light are drawn again only when what they show has
## changed, and those in a wavering light, or in the night light, when the light has too.
func draw_tiles(light: PackedVector3Array, me_pos: Vector2i, shake: Vector2) -> void:
	var t := _term
	var w := t.world
	for item in [_tiles, _flames]:
		RenderingServer.canvas_item_set_transform(item, Transform2D(0.0, shake))
	var below := Storeys.below(w)
	# The arrays and dictionaries change in place, so their hashes stand for them.
	var shown := [
		w,
		hash(t.vis),
		hash(w.tiles),
		hash(w.known),
		hash(w.dim),
		w.burning.hash(),
		w.hot.hash(),
		w.gas.hash(),
		w.bodies.hash(),
		w.sites.hash(),
		w.peaches.hash(),
		[w.elixir, w.down, w.stairs],
		hash(below),
		t.tints.hash(),
		t.zone.hash(),
		t.zone_centres.hash(),
		t.debug.is_empty(),
		[t.cam, t.side, t.cols, t.rows, t.foot],
	]
	var wavering := [shown, me_pos, hash(light), t.sway if not w.burning.is_empty() else 0.0]
	if wavering == _shown_flames:
		return
	_shown_flames = wavering
	var tiles := _tiles_of(me_pos, light)
	if shown != _shown:
		_shown = shown
		RenderingServer.canvas_item_clear(_tiles)
		# In no light and far from Miho: the tiles in a wavering light or in the night light are
		# drawn again over them.
		var steady := {
			canvas = _tiles, me = -Vector2i(Grid.W, Grid.H), light = PackedVector3Array()
		}
		_painter().draw(tiles.merged(steady, true))
	var lit := _wavering.duplicate()
	var r: int = World.NIGHT[0]
	for y in range(me_pos.y - r, me_pos.y + r + 1):
		for x in range(me_pos.x - r, me_pos.x + r + 1):
			if Grid.inside(Vector2i(x, y)):
				lit[Grid.index(Vector2i(x, y))] = 1
	# A tile draws a little past its edges, over the tiles drawn before it and under those
	# drawn after it. So show the lit tiles with a margin of one tile, and draw one more tile
	# to the right and down for what it draws over the margin.
	var shown_area := MapDraw.bounds(lit, t.vis, Grid.W).grow(1)
	var drawn := shown_area.grow_individual(0, 0, 1, 1)
	var clip := Rect2(
		t.cell_of(shown_area.position) * Term.CELL, Vector2(shown_area.size) * Term.CELL
	)
	RenderingServer.canvas_item_clear(_flames)
	RenderingServer.canvas_item_set_custom_rect(_flames, true, clip)
	RenderingServer.canvas_item_set_clip(_flames, true)
	_painter().draw(tiles.merged({canvas = _flames, region = drawn}, true))


## What MapDraw.draw draws the tiles of the term's world by, `me_pos` and `light` as for
## draw_tiles.
func _tiles_of(me_pos: Vector2i, light: PackedVector3Array) -> Dictionary:
	var t := _term
	var w := t.world
	return {
		width = Grid.W,
		tiles = w.tiles,
		known = w.known,
		vis = t.vis,
		dim = w.dim,
		known_only = t.debug.is_empty(),
		cam = t.cam,
		view = t.map_view(),
		side = t.side,
		me = me_pos,
		light = light,
		sway = t.sway,
		below = Storeys.below(w),
		items = Palette.items(w),
		bodies = w.bodies.keys().filter(func(p): return w.bodies[p].met),
		burning = w.burning,
		hot = w.hot,
		gas = w.gas,
		tints = t.tints,
		zone = t.zone,
		centres = t.zone_centres,
		region = Rect2i(),
	}


## What draws the tiles (MapDraw), given the tables of Palette and Tiles once.
static func _painter() -> MapDraw:
	if _paint != null:
		return _paint
	_paint = MapDraw.new()
	var grain := PackedFloat32Array()
	for i in Grid.W * Grid.H:
		grain.append(0.92 + 0.16 * fposmod(sin(i * 12.9898) * 43758.5453, 1.0))
	var tiles := []
	tiles.resize(Palette.TILES.keys().max() + 1)
	for k: int in Palette.TILES:
		tiles[k] = Palette.TILES[k]
	var gas_alpha := PackedFloat64Array()
	for n in Gas.MAX + 1:
		gas_alpha.append(Palette.gas_alpha(n))
	_paint.setup(
		{
			font = Fonts.pixel(),
			tiles = tiles,
			fierce = Tiles.fierce,
			dither = range(tiles.size()).map(Dither.of),
			grain = grain,
			gas_color =
			PackedColorArray(range(Palette.GAS.size()).map(func(k): return Palette.GAS[k][1])),
			gas_alpha = gas_alpha,
			body = Palette.BODY,
			burning = Palette.BURNING,
			fierce_burning = Palette.FIERCE_BURNING,
			hot = Palette.HOT,
			zone_mark = Palette.ZONE_MARK,
			night = Palette.NIGHT,
			night_radius = World.NIGHT[0],
			starlight = Palette.STARLIGHT,
			memory_fg = Palette.MEMORY_FG,
			memory_bg = Palette.MEMORY_BG,
			below = Palette.BELOW,
			zone = Palette.ZONE,
			lantern = World.LANTERN,
			sky = World.SKY,
			black = Palette.VOID,
		}
	)
	return _paint


## Draws `shots` with their trails, `actors` and the game's marks over the tiles.
func draw_things(light: PackedVector3Array, actors: Dictionary, shots: Dictionary) -> void:
	var t := _term
	for id in shots:
		var s: Dictionary = shots[id]
		var tail: Array = t.anim.trails.get(id, [])
		var c := Palette.shot_color(s.spell, s.faction)
		for k in tail.size():
			var p: Vector2i = tail[k]
			if p == s.pos or not t.revealed(p) or not t.in_view(p):
				continue
			var fade := float(k + 1) / tail.size()
			var r := Rect2(t.cell_of(p) * Term.CELL, Term.CELL)
			t.draw_rect(r, Color(Palette.VOID, 0.75))
			t.draw_rect(r, Color(c, 0.12 + 0.3 * fade))
			t.draw_glyph(
				t.cell_of(p), "•" if k >= tail.size() - 2 else "·", Color(c, 0.35 + 0.65 * fade)
			)
	for id in shots:
		var s: Dictionary = shots[id]
		if t.revealed(s.pos) and t.in_view(s.pos):
			t.draw_glyph(
				t.cell_of(s.pos),
				Palette.shot_glyph(s.spell),
				Palette.shot_color(s.spell, s.faction)
			)
	for id in actors:
		var a: Actor = actors[id]
		if not a.is_miho() and not t.revealed(a.pos) or not t.in_view(a.pos) or t.hatted(a):
			continue
		var cell := t.cell_of(a.pos)
		var l := light[Grid.index(a.pos)]
		var c: Color = Palette.glyph_color(a)
		if not a.is_miho():
			c = c * clampf(0.55 + Light.level(l), 0.55, 1.2)
			c.a = 1.0
		elif Light.level(l) < Light.LIT:
			c = c.darkened(0.45)
		var back: Color = a.info().get("back", Color(0, 0, 0, 0.55))
		t.draw_rect(Rect2(cell * Term.CELL, Term.CELL), back)
		if t.tints.has(a.pos):
			t.draw_rect(Rect2(cell * Term.CELL, Term.CELL), t.tints[a.pos])
		t.draw_glyph(cell, Lang.t(Bestiary.info(Guise.looks(a)).glyph, "creature"), c)
		for s: Dictionary in shots.values():
			if s.pos == a.pos:
				var glow := Palette.shot_color(s.spell, s.faction)
				t.draw_small(cell + Vector2(0, -0.05), Palette.shot_glyph(s.spell), glow)
		if a.faction != Actor.FOX and t.sees(a.pos):
			var mark := Perceived.mark_of(a)
			if mark != "":
				t.draw_small(
					cell + Vector2(0.62, -0.05), mark, Palette.ALERT[maxi(a.brain.alert, 1)]
				)
		t.draw_status(cell + Vector2(0, 0.55), a)
	for p in t.marks:
		var m: Array = t.marks[p]
		if t.in_view(p):
			var at := t.cell_of(p) + Vector2(0.62, 0.55)
			var size := Vector2(
				t.font.get_string_size(m[0], 0, -1, Term.SMALL).x + 2, Term.SMALL + 2
			)
			t.draw_rect(Rect2(at * Term.CELL - Vector2(1, 1), size), Color(Palette.VOID, 0.8))
			t.draw_small(at, m[0], m[1])
