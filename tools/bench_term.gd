extends SceneTree
## Times what the term pays on a storey in full sight, lit by lanterns with fire about:
## lighting the storey (Term.show_world) and a draw of the screen in three cases: the pointer
## moved, a tint changed (the whole map drawn again) and nothing changed but the flames.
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
var _case := 0
var _frame := 0


func _initialize() -> void:
	var w := World.create(3)
	for y in range(4, Grid.H, 8):
		for x in range(4, Grid.W, 12):
			w.set_tile(Vector2i(x, y), World.LANTERN)
			w.burning[Vector2i(x + 2, y)] = World.BURN_ROUNDS
	w.seen.fill(1)
	w.known.fill(1)
	_term = Timed.new()
	root.add_child(_term)
	_term.fit(Vector2(1920, 1080), 0.0)
	var from := Time.get_ticks_usec()
	for i in 20:
		_term.show_world(w)
	print("show_world: mean %d us" % ((Time.get_ticks_usec() - from) / 20))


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
			"term draw, %s, %d: mean %d us, median %d us"
			% [CASES[_case], took.size(), sum / took.size(), took[took.size() / 2]]
		)
	)
	_term.took.clear()
	_term.cursor = Vector2i(-1, -1)
	_term.tints = {}
	_case += 1
	return _case == CASES.size()
