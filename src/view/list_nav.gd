class_name ListNav
extends RefCounted
## How a list page moves, whatever the page: Up and Down step and wrap, Page
## Up and Page Down move a page and stop at the ends, Home and End jump to the
## ends. One is the place in one list, which its page keeps: the row `selected`,
## `top` the first row shown and `hover` the row under the pointer (-1 for none),
## in a list of `count` rows, `fits` of them shown at once, the rows in `inert`
## acting on nothing. A list that is only read (`reading`) selects no row and
## its keys scroll it. `save` keeps the place, with what the page adds to it, and
## `back` and `forward` go along the places kept, as a browser's history does.

## Rows a wheel notch scrolls.
const WHEEL := 3
## The navs that repeat while their key is held.
const REPEATS := [
	&"up", &"down", &"left", &"right", &"page_up", &"page_down", &"tab_prev", &"tab_next"
]
## The navs that move along a list.
const MOVES := [&"up", &"down", &"page_up", &"page_down", &"home", &"end"]

var selected := 0
var top := 0
var hover := -1
var count := 0
var fits := 1
var inert: Array = []
var reading := false
## The places `save` kept, the latest last, and those `back` left, the next one last.
var trail: Array = []
var ahead: Array = []


## The row that nav `nav` moves `selected` to, going on past the rows in `skip`, which act on
## nothing, in the way it moved; `selected` for any other nav.
static func step(nav: StringName, selected: int, count: int, fits: int, skip := []) -> int:
	var at := _moved(nav, selected, count, fits)
	var dir := -1 if nav in [&"up", &"page_up", &"end"] else 1
	while skip.has(at) and skip.size() < count:
		at = posmod(at + dir, count)
	return at


static func _moved(nav: StringName, selected: int, count: int, fits: int) -> int:
	if count <= 0:
		return 0
	match nav:
		&"up":
			return posmod(selected - 1, count)
		&"down":
			return posmod(selected + 1, count)
		&"page_up":
			return maxi(0, selected - fits)
		&"page_down":
			return mini(count - 1, selected + fits)
		&"home":
			return 0
		&"end":
			return count - 1
	return selected


## The first row shown once `selected` must be in view, scrolling the least.
static func reveal(top: int, selected: int, count: int, fits: int) -> int:
	return clampi(clampi(top, selected - fits + 1, selected), 0, maxi(0, count - fits))


## The first row shown after scrolling `lines` rows, kept inside the list.
static func scrolled(top: int, lines: int, count: int, fits: int) -> int:
	return clampi(top + lines, 0, maxi(0, count - fits))


## The list now has `rows` rows, `shown` of them in view; the place stays inside it.
func size(rows: int, shown: int) -> ListNav:
	count = rows
	fits = maxi(1, shown)
	selected = clampi(selected, 0, maxi(0, count - 1))
	top = clampi(top, 0, maxi(0, count - fits))
	return self


## Back to the first row, with nothing under the pointer.
func reset() -> void:
	selected = 0
	top = 0
	hover = -1


## Moves as menu movement `nav` says: the selection, kept in view, or on a list that
## is only read the rows shown. False for a nav that moves no list.
func move(nav: StringName) -> bool:
	if not nav in MOVES:
		return false
	if reading:
		var last := maxi(0, count - fits)
		top = step(nav, mini(top, last), last + 1, fits)
	else:
		select(step(nav, selected, count, fits, inert))
	return true


## Selects row `row`, or the last when it is past the end, kept in view.
func select(row: int) -> void:
	selected = clampi(row, 0, maxi(0, count - 1))
	top = reveal(top, selected, count, fits)


## Scrolls `lines` rows, kept inside the list.
func scroll(lines: int) -> void:
	top = scrolled(top, lines, count, fits)


## Keeps the place, with what the page adds to it (`more`), to come back to; the places
## gone back from are dropped.
func save(more := {}) -> void:
	trail.append(_place(more))
	ahead.clear()


## The place kept last, which the place now (with `more`) is kept ahead of; empty with none.
## The page restores it (`restore`) once it shows what the place adds.
func back(more := {}) -> Dictionary:
	if trail.is_empty():
		return {}
	ahead.append(_place(more))
	return trail.pop_back()


## The place `back` left last, as `back` returns one; empty with none.
func forward(more := {}) -> Dictionary:
	if ahead.is_empty():
		return {}
	trail.append(_place(more))
	return ahead.pop_back()


## Returns to a place `back` or `forward` gave.
func restore(place: Dictionary) -> void:
	selected = place.selected
	top = place.top


## Forgets the places kept.
func forget() -> void:
	trail.clear()
	ahead.clear()


func _place(more: Dictionary) -> Dictionary:
	return {selected = selected, top = top}.merged(more)
