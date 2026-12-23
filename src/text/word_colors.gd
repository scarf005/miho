class_name WordColors
extends RefCounted
## One rule that colours a word by what it means, for every screen that writes
## text: the hover, the 도감, the sidebar and the log all pass their runs
## through it. A run is [text, Color] and may carry a background Color and, in a
## panel row, the column it starts at. 인화성 and 가연성 are dark in a yellow and an orange box, a
## status that harms its holder BAD and one that helps it GOOD. A word is
## coloured only whole, never as part of a longer one. A run with a colour of
## its own is left as it is, unless it is nothing but such a word. A run may carry a
## tag, a String: what it stands for whatever it reads, the recipes of a spell
## (SpellInfo.tagged), whose name alone could mean several.

## Conditions besides Status.NAME that harm their holder, and those that help it.
const HARM := [
	"묶임", "기절", "눈멂", Curse.NAME[Curse.REAPER], Curse.NAME[Curse.SIGHT], Curse.NAME[Curse.BODY]
]
const BOON := [
	Guise.NAME[Guise.GUISE],
	Guise.NAME[Guise.TALON],
	Guise.NAME[Guise.CLOAK],
	Guise.NAME[Guise.FLAME],
	Guise.NAME[Guise.RAISE],
	Elixir.NAME,
	Guise.NAME[Guise.VAULT]
]
## What parts the recipes in a word (SpellInfo.tagged).
const RECIPES := ", "

## language -> {words: shown word -> colours, find: the RegEx for them}, made
## when first needed.
static var _tables := {}


## The Korean word -> [text colour] or [text colour, background colour].
static func _table() -> Dictionary:
	var out := {
		"인화성": [Palette.FIRE_TAG, Palette.FIERCE_BACK], "가연성": [Palette.FIRE_TAG, Palette.FLAMMABLE]
	}
	for word: String in Status.NAME.values() + HARM:
		out[word] = [Palette.BAD]
	for word: String in BOON:
		out[word] = [Palette.GOOD]
	return out


## The words and the pattern that finds them in the language shown.
static func known() -> Dictionary:
	var code := Lang.key()
	if not _tables.has(code):
		var words := {}
		var table := _table()
		for word: String in table:
			words[key(Lang.t(word))] = table[word]
		_tables[code] = {words = words, find = regex(words.keys())}
	return _tables[code]


## The RegEx that finds the whole words `words`, longest first. English words
## match in any case.
static func regex(words: Array, particles := "") -> RegEx:
	var keys := words.duplicate()
	keys.sort_custom(func(a: String, b: String): return a.length() > b.length())
	var edge := "[가-힣A-Za-z0-9\\x{30A0}-\\x{30FF}\\x{4E00}-\\x{9FFF}]"  # i18n: keep
	var after := "" if particles == "" else "(?:%s)?" % particles
	var find := "(?<!%s)(%s)%s(?!%s)" % [edge, "|".join(PackedStringArray(keys)), after, edge]
	return RegEx.create_from_string(("" if Lang.active() == &"ko" else "(?i)") + find)


static func key(word: String) -> String:
	return word if Lang.active() == &"ko" else word.to_lower()


## `text` as runs of `base` colour with each known word in its own.
static func runs(text: String, base: Color) -> Array:
	var out := []
	var at := 0
	var shown := known()
	for m in shown.find.search_all(text):
		if m.get_start() > at:
			out.append([text.substr(at, m.get_start() - at), base])
		out.append([m.get_string()] + shown.words[key(m.get_string())])
		at = m.get_end()
	if at < text.length() or out.is_empty():
		out.append([text.substr(at), base])
	return out


## One line's runs with the known words coloured.
static func paint(line: Array) -> Array:
	var out := []
	for run: Array in line:
		var plain: bool = run[1] == Palette.TEXT or run[1] == Palette.DIM
		var parts := []
		if tag(run) != "":
			pass
		elif plain:
			parts = runs(run[0], run[1])
		elif known().words.has(key(run[0])):
			parts = [[run[0]] + known().words[key(run[0])]]
		if parts.is_empty():
			out.append(run)
			continue
		parts[0] = parts[0] + run.slice(2).filter(func(v): return v is float or v is int)
		out.append_array(parts)
	return out


## Lines of runs with the known words coloured.
static func lines(rows: Array) -> Array:
	return rows.map(paint)


## A panel (Term.panel) with the words in its rows, detail and aside coloured.
## Rows already `painted` stay as they are: a log is thousands long.
static func panel(shown: Dictionary) -> Dictionary:
	var out := shown.duplicate()
	for key: String in ["rows", "detail", "aside"]:
		if out.has(key) and not (key == "rows" and out.get("painted", false)):
			out[key] = lines(out[key])
	return out


## The word a run stands for whatever it reads (SpellInfo.tagged), or empty.
static func tag(run: Array) -> String:
	var tags := run.slice(2).filter(func(v): return v is String)
	return tags[0] if not tags.is_empty() else ""
