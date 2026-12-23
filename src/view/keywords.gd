class_name Keywords
extends RefCounted
## The names that have an entry in the 도감 (`terms`), of every tab, which WordHover shows and
## links where the pointer is over one. Such a name is found whole, or with a particle after
## it; inside a longer word it is not. A run (WordColors) may carry a tag, the recipes of a
## spell, which is found in place of its text.

## Particles that may follow a name, which stays a link: 진흙이, 풀을.
const PARTICLES := "이|가|을|를|은|는|의|에서|에게|에|으로|로|과|와|도|만|까지|부터|처럼|이다"  # i18n: keep
## The tabs in the order their names win: a name that is a rule or a state means
## that, before a feature of the floor or a spell of the same name.
const TAB_ORDER := [6, 5, 4, 3, 2, 1, 0]

## Characters a row does not start with: closing marks, the long vowel mark, the
## middle dot and small kana.
const _NO_START := "。、，．」』）】〕！？：；ー・ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮ"

## language -> what the 도감 lists (_entries), and the last entry looked up as
## [[language, (tab, index), part, rank], lines], which a pointer over one word asks for again.
static var _listed := {}
static var _last := []


## The background of a run, or a clear colour for none.
static func back(run: Array) -> Color:
	var colors := run.slice(2).filter(func(v): return v is Color)
	return colors[0] if not colors.is_empty() else Color(0, 0, 0, 0)


## The column a run starts at in a panel row, else `x`, where the last one ended.
static func column(run: Array, x: float) -> float:
	var at := run.slice(2).filter(func(v): return v is float or v is int)
	return at[0] if not at.is_empty() else x


## The part `text` of `run`: its colours and its tag, not its column.
static func piece(run: Array, text: String, color: Variant = null) -> Array:
	return (
		[text, run[1] if color == null else color]
		+ run.slice(2).filter(func(v): return v is Color or v is String)
	)


## The names that have an entry of their own in the 도감, in the language
## shown, longest first: every entry of every tab (Codex.entries), so a new
## entry is a word with no other change here.
static func terms() -> Array:
	return _entries().names.keys()


## What the 도감 lists, made on first use in each language: name -> where its entry is as
## (tab, index), the parts recipes name, and the RegEx that finds the names
## whole, or with a particle after them, in a text.
static func _entries() -> Dictionary:
	var code := Lang.key()
	if not _listed.has(code):
		var tabs := {}
		var at := {}
		for tab: int in TAB_ORDER:
			tabs[tab] = Codex.entries(tab)
			for k in tabs[tab].size():
				var key := WordColors.key(tabs[tab][k].name)
				if not at.has(key):
					at[key] = Vector2i(tab, k)
		for i in Info.WITS.size():
			at[WordColors.key(Lang.t(Info.WITS_WHO[i]))] = at[WordColors.key(Lang.t(Info.WITS[i]))]
		# The burning floor and the element are both 불: the bare word is the element
		# (면역: 불), the floor is told where one stands on it (불 위: 3초).
		var fire := WordColors.key(Lang.t(Cards.NAME[Cards.FIRE]))
		at[WordColors.key(Lang.t("%s 위") % fire)] = at[fire]
		for c: StringName in Cards.FORMS + Cards.ELEMENTS:
			at[WordColors.key(Cards.part(c, Lang.t))] = at[WordColors.key(Codex.talisman_name(c))]
		var stages := {}
		for tab: int in TAB_ORDER:
			for k in tabs[tab].size():
				_add_stages(tabs[tab][k], Vector2i(tab, k), at, stages)
		var names := at.keys()
		names.sort_custom(func(a: String, b: String): return a.length() > b.length())
		var sorted := {}
		for name: String in names:
			sorted[name] = at[name]
		var particles := PARTICLES if code == &"ko" else ""
		_listed[code] = {
			names = sorted, stages = stages, find = WordColors.regex(names.map(_escape), particles)
		}
	return _listed[code]


## What `entry`, which is at `place`, tells at each of its parts: each recipe is a word for that
## part (`stages`), and each title as well when no entry has that name (`at`).
static func _add_stages(
	entry: Dictionary, place: Vector2i, at: Dictionary, stages: Dictionary
) -> void:
	var recipes: Array = entry.get("recipes", [])
	for part in recipes.size():
		var title := WordColors.key(entry.titles[part])
		stages.get_or_add(WordColors.key(SpellInfo.spell_word(recipes[part])), [place, part])
		if not at.has(title):
			at[title] = place
			stages[title] = [place, part]


static func _escape(name: String) -> String:
	for c in "\\.^$*+?()[]{}|":
		name = name.replace(c, "\\" + c)
	return name


## Where the entry of `word` is, as (tab, index), or (-1, -1). A word may be a recipe, or several
## (SpellInfo.tagged): the first tells.
static func locate(word: String) -> Vector2i:
	var key := WordColors.key(word).get_slice(WordColors.RECIPES, 0)
	var shown := _entries()
	return shown.names.get(key, shown.stages.get(key, [Vector2i(-1, -1)])[0])


## The part of its entry that `word` names, a recipe or a title with a count; else the first.
static func part_of(word: String) -> int:
	return (
		_entries().stages.get(WordColors.key(word).get_slice(WordColors.RECIPES, 0), [null, 0])[1]
	)


## The 도감 entry of `word` as hover lines, or none for a word without one, a creature as it
## comes at rank `at_rank`, as the 도감 shows it on a storey of that rank. For several recipes
## that one name has, the head of each.
static func entry(word: String, at_rank := 1) -> Array:
	if word.contains(WordColors.RECIPES):
		var heads := Array(word.split(WordColors.RECIPES)).map(func(w): return entry(w, at_rank))
		return heads.filter(func(h): return not h.is_empty()).map(func(h): return h[0])
	var at := locate(word)
	if at.x < 0:
		return []
	var asked := [Lang.key(), at, part_of(word), at_rank]
	if _last.size() == 2 and _last[0] == asked:
		return _last[1]
	_last = [asked, Codex.detail(Codex.entries(at.x, at_rank)[at.y], asked[2])]
	return _last[1]


## The word under column `col` (in cells) of a row of `runs` that starts at
## column `x`, or empty.
static func word_at(row: Array, x: float, col: float) -> String:
	var text := ""
	var starts := PackedFloat32Array()
	for run: Array in row:
		x = column(run, x)
		var from := x
		for c in run[0]:
			starts.append(x)
			x += Term.text_cells(c)
			text += c
		if (
			col >= from
			and col < x
			and WordColors.tag(run) != ""
			and locate(WordColors.tag(run)).x >= 0
		):
			return WordColors.tag(run)
	starts.append(x)
	for m in _entries().find.search_all(text):
		if col >= starts[m.get_start(1)] and col < starts[m.get_end(1)]:
			return WordColors.key(m.get_string(1))
	return ""


## The entry of the word under column `col` of a row, or none.
static func entry_at(row: Array, x: float, col: float) -> Array:
	return entry(word_at(row, x, col))


## Coloured runs broken into rows no wider than `width` cells, at the spaces;
## a word wider than that takes a row of its own.
static func rows_of(runs: Array, width: float) -> Array:
	var out := [[]]
	var x := 0.0
	for run: Array in runs:
		if x + Term.text_cells(run[0]) <= width:
			out[-1].append(run)
			x += Term.text_cells(run[0])
			continue
		var words: PackedStringArray = run[0].split(" ")
		for i in words.size():
			for part in _breakable((" " if i > 0 else "") + words[i]):
				var word: String = part
				if x > 0.0 and x + Term.text_cells(word) > width:
					out.append([])
					x = 0.0
					word = word.lstrip(" ")
				if word != "":
					out[-1].append(piece(run, word))
					x += Term.text_cells(word)
	return out


## Kana, kanji and their punctuation: written without spaces, so a row may end
## between any two of them.
static func _cjk(c: int) -> bool:
	return (
		(c >= 0x3000 and c <= 0x30FF)
		or (c >= 0x4E00 and c <= 0x9FFF)
		or (c >= 0xFF00 and c <= 0xFFEF)
	)


## `word` cut between every two CJK characters, except before one a row does
## not start with; other text stays whole.
static func _breakable(word: String) -> Array:
	var parts := []
	var from := 0
	for i in range(1, word.length()):
		if _cjk(word.unicode_at(i - 1)) and _cjk(word.unicode_at(i)) and not word[i] in _NO_START:
			parts.append(word.substr(from, i - from))
			from = i
	parts.append(word.substr(from))
	return parts
