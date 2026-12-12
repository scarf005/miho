extends SceneTree
## Times what the term pays to light a storey (Term.show_world) and to draw the screen when the
## pointer moved, when a tint changed (the whole map drawn again) and when only the flames
## wavered. On two storeys: one in full sight with lanterns and fire everywhere, and storey 1
## as Miho sees it from the start, with every tile known.
## godot --headless --path . -s tools/bench_term.gd

const FRAMES := 300
## Frames left out at the start of each case, while the font caches its glyphs.
const WARM := 60
const CASES := ["pointer", "tint", "flames"]


class Timed:
	extends Term
	var took: Array[int] = []

	func _draw() -> void:
		var from := Time.get_ticks_usec()
		super()
		took.append(Time.get_ticks_usec() - from)


var _term: Timed
var _lit := true
var _case := 0
var _frame := 0


func _initialize() -> void:
	_term = Timed.new()
	root.add_child(_term)
	_term.fit(Vector2(1920, 1080), 0.0)
	_show()


func _show() -> void:
	var w := World.create(3)
	w.known.fill(1)
	if _lit:
		for y in range(4, Grid.H, 8):
			for x in range(4, Grid.W, 12):
				w.set_tile(Vector2i(x, y), World.LANTERN)
				w.burning[Vector2i(x + 2, y)] = World.BURN_ROUNDS
		w.seen.fill(1)
	var from := Time.get_ticks_usec()
	for i in 20:
		_term.show_world(w)
	print("%s: show_world: mean %d us" % [_name(), (Time.get_ticks_usec() - from) / 20])


func _name() -> String:
	return "lit in full sight" if _lit else "storey 1"


func _process(_delta: float) -> bool:
	_frame += 1
	match CASES[_case]:
		"pointer":
			_term.cursor = Vector2i(_frame % Grid.W, 5)
		"tint":
			_term.tints = {Vector2i(_frame % Grid.W, 3): Color(1, 0, 0, 0.3)}
	_term.queue_redraw()
	if _term.took.size() < FRAMES:
		return false
	var took := _term.took.slice(WARM)
	took.sort()
	var sum: int = took.reduce(func(n, t): return n + t, 0)
	print(
		(
			"%s: term draw, %s, %d: mean %d us, median %d us"
			% [_name(), CASES[_case], took.size(), sum / took.size(), took[took.size() / 2]]
		)
	)
	_term.took.clear()
	_term.cursor = Vector2i(-1, -1)
	_term.tints = {}
	_case += 1
	if _case < CASES.size():
		return false
	if not _lit:
		return true
	_lit = false
	_case = 0
	_show()
	return false
