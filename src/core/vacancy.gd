class_name Vacancy
extends RefCounted
## Where a creature or a thing may be put: one rule for every placement of a storey's build
## (FloorGen, Placement, Labyrinth, Outside and the event rooms) and for Miho's arrival.

## The tables of `only`, by tile kind.
static var _only := {}


## 1 for every tile a creature or a thing may be put on. Its `ground` holds it (Tiles.walk
## unless given). Nobody stands on it: no creature alive (Miho may when `standing` is
## &"miho", anyone may when it is &"any") and no orb or moving projectile, unless `standing`
## is &"any". No plate lies on it unless `plates`. It holds nothing Miho takes or leaves by
## (the stairs, the elixir, the trail's exit, a peach or a talisman) unless `items`. It lies
## more than `clear` tiles from the start (Chebyshev), when `clear` is 0 or more.
static func mask(w: World, opts := {}) -> PackedByteArray:
	var out := Native.mask(w.tiles, opts.get("ground", Tiles.walk))
	var shut: Array = []
	if not opts.get("plates", false):
		shut.append_array(w.traps.keys())
	if not opts.get("items", false):
		shut.append_array(w.peaches + [w.stairs, w.elixir, w.trail_end])
		var i := w.tiles.find(World.TALISMAN)
		while i >= 0:
			out[i] = 0
			i = w.tiles.find(World.TALISMAN, i + 1)
	var standing: StringName = opts.get("standing", &"none")
	if standing != &"any":
		for a in w.actors:
			if a.alive() and not (standing == &"miho" and a.is_miho()):
				shut.append(a.pos)
		for s in w.shots:
			if not s.gone and (s.spell.orb or s.dir != Vector2i.ZERO):
				shut.append(s.pos)
	var clear: int = opts.get("clear", -1)
	for y in range(-clear, clear + 1):
		for x in range(-clear, clear + 1):
			shut.append(w.start + Vector2i(x, y))
	for p: Vector2i in shut:
		if Grid.inside(p):
			out[Grid.index(p)] = 0
	return out


## A table for Native.mask and `mask`: 1 for tile kind `kind` alone.
static func only(kind: int) -> PackedByteArray:
	if not _only.has(kind):
		_only[kind] = Grid.table(func(t): return t == kind)
	return _only[kind]
