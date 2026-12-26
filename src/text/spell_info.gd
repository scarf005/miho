class_name SpellInfo
extends RefCounted
## Every number of a spell, a talisman or a projectile in flight, as Info
## lines ([text, Color] runs). Sentences tell what it does and where; its numbers (damage,
## speed, turn, reach, light, sound) follow on one row (`_pack`).

const LABEL := Palette.DIM
## The talismans that make each shape but a spray.
const RECIPE := {
	Spell.LEAP: Cards.COMPOUND[Cards.VAULT].made,
	Spell.WISP: [Cards.FOX],
	Spell.HOMING: [Cards.FOX, Cards.ORB],
	Spell.ORB: [Cards.ORB],
}
## The label of the tiles a second an orb gains each round it flies.
const ACCEL := "가속"
## The label of the harm a projectile does after it has flown MOMENTUM tiles.
const FAR := "%d칸 이상 날아간 뒤 피해"
## The label of the blast harm after MOMENTUM tiles.
const FAR_BLAST := "%d칸 이상 날아간 뒤 폭발 피해"
## The word for a round that goes through (Spell.pierces).
const PIERCE := "관통"
## The guns that are named (Spell.bullet, Spell.bores, Spell.mortar), by their talismans.
const GUNS := [
	[Cards.FOX, Cards.METAL],
	[Cards.FOX, Cards.METAL, Cards.METAL],
	[Cards.ORB, Cards.EARTH, Cards.METAL],
]
const SPRAY_NAME := "뿌리기"
## The tiles a leap and a pond-crossing spell fly over besides creatures.
const CROSSED := [World.SKY, World.POND]
## The tiles roots cannot grow under (Spray: not walkable ground, and bridges).
const ROOT_STOPS := [World.SKY, World.POND, World.WALL, World.BRIDGE]


## The names of the tile kinds whose `column` holds (Tiles), in the language shown.
static func tiles_with(column: String) -> Array:
	var kinds := Tiles.ROWS.keys().filter(func(t): return Tiles.of(t, column))
	return kinds.map(func(t): return Lang.t(Tiles.of(t, "name")))


## A shape a spell takes: its name, the talismans that make it, and its numbers.
static func shape(kind: StringName) -> Array:
	if kind == Spell.SPRAY:
		return [
			[[Lang.t(SPRAY_NAME), Palette.TEXT]],
			_line("만드는 법", "오행 부적만"),
			_say("투사체를 날리지 않고 곧바로 효과를 낸다."),
		]
	var s := Spell.make(RECIPE[kind])
	return (
		[[[Lang.t(Spell.SHAPE_NAME[kind]), Palette.shot_color(s, Actor.FOX)]], _recipe(s)]
		+ _pack(_shape(s))
	)


## The talismans a spell is made of: "만드는 법: 여+나무+불".
static func _recipe(s: Spell) -> Array:
	return [[Lang.t("만드는 법: "), LABEL]] + _recipe_runs(s.cards)


## Talismans joined by "+", each in its colour.
static func _recipe_runs(cards: Array) -> Array:
	var runs := []
	for i in cards.size():
		runs.append([("+" if i > 0 else "") + Cards.part(cards[i], Lang.t), Palette.card(cards[i])])
	return runs


## Talismans joined by "+", as plain text.
static func recipe_text(cards: Array) -> String:
	return "+".join(cards.map(func(c): return Cards.part(c, Lang.t)))


## The word that stands for the spell of `cards`, in whatever order they go, and for no
## other text on the screen (Keywords.stages).
static func spell_word(cards: Array) -> String:
	return "+" + recipe_text(Spell.make(cards).slots)


## A run of `text` that stands for `spells`, those of one name (Keywords.tag), so that the
## word of it tells their recipes whatever the name could mean.
static func tagged(text: String, color: Color, spells: Array) -> Array:
	var words := spells.map(func(s): return spell_word(s.cards))
	return [text, color, Keywords.RECIPES.join(PackedStringArray(words))]


## A creature's spell in the 도감: its name and talismans, then every number. What it costs
## the creature is told on the creature.
static func foe_spell(s: Spell) -> Array:
	var head := [[s.shown(), Palette.card(s.slots.back())], [" · ", LABEL]] + _recipe_runs(s.cards)
	return [head] + spell(s).slice(1)


## A talisman, and what the queue becomes with it (null when it does not fit).
static func card(c: StringName, after: Spell) -> Array:
	var head := [
		[Lang.t(Cards.NAME[c]) + Lang.t(" 부적"), Palette.card(c)],
		[Lang.t(" · 꼬리: %d") % Spell.price(1), LABEL]
	]
	var lines: Array = [head] + spell(Spell.make([c])).slice(1)
	if after != null and after.cards.size() > 1:
		lines.append(
			[
				[Lang.t("넣으면: "), LABEL],
				[after.shown(), Palette.card(after.slots.back())],
				[" · " + _cost(after), LABEL]
			]
		)
	return lines


## A talisman in the 도감 at stage `n`: `n` copies of it, the first as the talisman itself.
static func stage(c: StringName, n: int) -> Array:
	if n == 1:
		return card(c, null)
	var copies := []
	copies.resize(n)
	copies.fill(c)
	return spell(Spell.make(copies))


## A talisman where the 도감 has no room to pick a stage: one copy, then each further copy with
## the lines it changes.
static func stacked(c: StringName) -> Array:
	var lines := card(c, null)
	var before := _told(Spell.make([c])).map(func(l): return Info.plain([l]))
	for n in range(2, Spell.MAX_SLOTS + 1):
		var copies := []
		copies.resize(n)
		copies.fill(c)
		var s := Spell.make(copies)
		var told := _told(s)
		lines.append(_head(s))
		lines.append_array(_pack(told.filter(func(l): return not before.has(Info.plain([l])))))
		before = told.map(func(l): return Info.plain([l]))
	return lines


## What a talisman on the status rows shows: a compound as in the 도감, else the
## talisman and what it makes with the queue `picked`.
static func hovered(c: StringName, picked: Array[StringName]) -> Array:
	if Cards.compounds().has(c):
		return combo(c)
	return card(c, Spell.make(picked + [c]))


## A queue slot: its talisman and its tails, then the whole spell. A lone
## plain talisman is the whole spell, so it is named once.
static func slot(s: Spell, i: int) -> Array:
	if s.cards.size() == 1:
		return spell(s)
	var head := _slot_head(s.slots[i], Cards.recipe(s.slots[i]))
	return [head] + (spell(s).slice(1) if s.slots.size() == 1 else spell(s))


## A compound talisman alone: its tails and parts, then what it does.
static func combo(c: StringName) -> Array:
	var parts := Cards.spell_of(c)
	return [_slot_head(c, parts)] + spell(Spell.make(parts)).slice(1)


static func _slot_head(c: StringName, parts: Array) -> Array:
	var head := [
		[Lang.t(Cards.NAME[c]), Palette.card(c)],
		[Lang.t(" · 꼬리: %d") % Spell.price(parts.size()), LABEL]
	]
	if parts.size() > 1:
		head += [[" · ", LABEL]] + _recipe_runs(parts)
	return head


## A spell's name, cost and talismans.
static func _head(s: Spell) -> Array:
	return (
		[[s.shown(), Palette.card(s.slots.back())], [" · " + _cost(s) + " · ", LABEL]]
		+ _recipe_runs(s.cards)
	)


## A spell: name, cost and talismans, then what it does and its numbers.
static func spell(s: Spell) -> Array:
	var lines := [_head(s)]
	if Guise.ANYWHERE.has(Guise.kind(s)):
		return lines + ward(s)
	if s.shape == Spell.LEAP:
		lines.append_array(_pack(_shape(s)))
		var then := s.rest()
		if then != null:
			lines.append(
				[[Lang.t("착지 후: "), LABEL], [then.shown(), Palette.card(then.slots.back())]]
			)
			lines.append_array(spell(then).slice(1))
		return lines + ward(s)
	return lines + _nature(s) + _pack(_told(s)) + ward(s)


## What a spell that is no leap does: sentences, tags and numbers in the order they are
## worked out (`_pack` sorts them).
static func _told(s: Spell) -> Array:
	if s.has(Cards.BUNSIN) and s.slots.size() == 1:
		return _does(Cards.BUNSIN)
	if Forge.around(s):
		return _does(&"beacon" if s.has(&"beacon") else Forge.FURNACE) + _fuse(Flight.fused(s))
	var lines := []
	if s.shape == Spell.SPRAY:
		lines = _spray(s)
		if s.level() > 0:
			lines.append_array(_reacts(s, s.slots[0]))
		return lines + _lines(_sounds(s))
	lines = _shape(s) + _fuse(Flight.fused(s))
	if s.edged():
		lines.append_array(blast(s))
	for e in Cards.ELEMENTS:
		if s.has(e):
			lines.append_array(_effect(s, e) + _reacts(s, e, true))
	if s.has(Cards.WATER):
		lines.append(_pair(_soak(), Palette.CARD[Cards.WATER]))
	for c in s.compounds():
		if s.mortar() and c == &"shrapnel":
			lines.append_array(_mortar(s))
		elif not Guise.ALONE.has(c):
			lines.append_array(_does(c, _carried(s, c)))
	if s.swaps():
		lines.append_array(_swap())
	if not s.light(Actor.FOX).is_empty():
		lines.append(_light(s.light(Actor.FOX)))
	return lines + _lines(_sounds(s))


## Lines as a detail lays them out: sentences and tags, each on its own row, then every
## `이름: 값` line on one row, a " · " between them.
static func _pack(lines: Array) -> Array:
	var stats := lines.filter(_is_stat)
	var out := lines.filter(func(l): return not _is_stat(l))
	return out if stats.is_empty() else out + [Info._row(stats)]


static func _is_stat(line: Array) -> bool:
	return line[0][0].ends_with(": ")


## A sentence: `template` (a message id) with `args` in its `{0}` slots, each with the
## particle that fits it (Lang.runs).
static func _say(template: String, args := []) -> Array:
	var slots := args.map(func(a): return [str(a), Palette.TEXT])
	var runs := Lang.runs(template, slots, Palette.TEXT)
	Lang.capitalize(runs)
	return [["".join(runs.map(func(r): return r[0])), Palette.TEXT]]


## A spell that goes on Miho herself (Guise): its name and talismans, then
## what it does there.
static func own(kind: StringName) -> Array:
	var s := Spell.make(Guise.RECIPE[kind])
	return (
		[[[Lang.t(Guise.NAME[kind]), Palette.card(s.slots.back())]] + _head(s).slice(1)] + ward(s)
	)


## What `s` does cast on Miho herself, with , or a click on her; nothing for a
## spell that does not go on her.
static func ward(s: Spell) -> Array:
	var kind := Guise.kind(s)
	if kind == &"":
		return []
	var name: String = Guise.NAME[kind]
	var loud := _line(Lang.t("%s 소음") % Lang.t(name), "%d" % Guise.CAST_LOUD)
	if kind == Guise.GUISE:
		return [
			_say("마지막으로 처치한 적의 모습으로 둔갑한다."),
			[[Info._text(Info.NOT_FOOLED), Palette.TEXT]],
			_say("둔갑한 채로 발톱을 휘둘러 기습할 수 있다."),
			[[Info._text(Guise.ENDS), Palette.TEXT]],
			loud,
		]
	if kind == Guise.TALON:
		return (
			[_say("발톱을 쇠처럼 날카롭게 벼린다."), [[Info._text(Guise.BLUNTED), Palette.TEXT]]]
			+ _pack(
				[
					_line("발톱 피해", "+%d" % Guise.TALON_HARM),
					loud,
					_line("근접 소음", "%d" % Guise.TALON_LOUD),
				]
			)
		)
	if kind == Guise.CLOAK:
		return [
			_say("모습을 감춘다."),
			[[hat_seen(), Palette.TEXT]],
			[[Info._text(Info.CLOAK_SMELT), Palette.TEXT]],
			[[Info._text(Info.CLOAK_SHOT), Palette.TEXT]],
			loud,
		]
	if kind == Guise.FLAME:
		return (
			[_say("불여우로 변한다."), [[Info._text(Info.FLAME_THROUGH), Palette.TEXT]]]
			+ Info.nature(Guise.FLAME_KIND)
			+ [loud]
		)
	if kind == Guise.VAULT:
		return [_say("자신에게 걸면 다음 한 번은 떨어져도 다치지 않는다."), loud]
	if kind == Guise.RAISE:
		return Raise.TOLD.map(func(l): return [[Info._text(l), Palette.TEXT]])
	var dark: int = Guise.dark(s).light(Actor.FOX).radius
	return [
		_say("둘레 {0}칸을 어둠으로 덮는다. 바로 옆의 적에게만 보인다.", [dark]),
		_say(
			"{0} 부적 한 장마다 어둠이 {1}칸 넓어진다.", [Lang.t(Cards.NAME[Cards.WATER]), Spell.DARK_PER_WATER]
		),
		_say("어둠 안에서 불이 붙거나 등불이 켜지면 풀린다."),
	]


## When the next 저승사자 comes: on the hover of the one whose fall starts it, in the 도감 (`w` null).
static func returns(a: Actor, w: World) -> Array:
	var first := w == null or (a.id == w.first_reaper and w.depth < World.FLOORS)
	var out := [Lang.t("재등장: %d초 뒤") % World.REAPER_AGAIN, Lang.t("다시 나타날 때마다 간격이 절반으로 준다.")]
	return (
		out.slice(0, 2 if w == null else 1).map(Info.labelled)
		if a.kind == &"saja" and first
		else []
	)


## What a creature's spell asks the player to dodge, as [label, value, color]:
## the element a name does not tell, the harm of a hit when it has any, how far
## a homing orb turns, and how far a spray reaches. Everything else of it is in
## its own 도감 entry.
static func cast(s: Spell) -> Array:
	var gun := s.shape == Spell.SPRAY and s.level() > 0 and s.slots[0] == Cards.METAL
	var harm: int = (
		Spray.LONE[Cards.METAL].harm[s.level() - 1]
		if gun
		else (0 if s.shape in [Spell.SPRAY, Spell.LEAP] else s.damage(0))
	)
	if _blasts_first(s):
		harm = s.blast(harm)
	var out := []
	if _tells_nature(s):
		out.append(["오행", _nature_text(s), Palette.TEXT])
	if harm > 0:
		out.append(["피해", str(harm), Palette.HURT])
	if s.homing():
		out.append(["회전", _turn_rate(s), Palette.TEXT])
	if s.shape == Spell.SPRAY and Spray.reach(s) > 0:
		out.append(["범위", Lang.t("%d칸") % Spray.reach(s), Palette.TEXT])
	return out


## What a spray does and its numbers.
static func _spray(s: Spell) -> Array:
	var level := s.level()
	if level == 0:
		return _compound(s)
	var i := level - 1
	var c := s.slots[0]
	var color: Color = Palette.CARD[c]
	var row: Dictionary = Spray.LONE[c]
	var reach: int = row.reach[i]
	match c:
		Cards.FIRE:
			return [
				_say("{0}에 불길을 내뿜어 가연성·인화성 칸에 불을 붙인다.", [_fan(reach)]),
				_harm("피해", 0),
			]
		Cards.WATER:
			var out := [
				_say("{0}까지 물줄기를 쏘아 적을 밀쳐내고 불과 등불을 끈다.", [_ahead(reach)]),
				_say("물에 젖은 북은 소리가 나지 않는다."),
				_line("밀침", Lang.t("%d칸") % row.push[i], color),
				_pair(_soak(), color),
			]
			if level >= Spray.THROUGH_LEVEL:
				out.insert(1, _say("물줄기는 적을 관통한다."))
			return out
		Cards.METAL:
			var shot := (
				_say("{0}에 {1}을/를 쏜다.", [_fan(reach, row.angle[i]), row.name[i]])
				if level >= Spray.SHOTGUN_LEVEL
				else _say("{0}까지 {1}을/를 쏜다.", [_ahead(reach), row.name[i]])
			)
			return [shot, _harm("피해", row.harm[i])]
		Cards.EARTH:
			var out := [
				_say("땅을 울려 {0}의 적을 기절시킨다.", [_round(reach)]),
				_line("기절", Lang.t("%d초") % row.stun[i], color),
			]
			if level >= Spray.CRACK_LEVEL:
				out.append(_say("벽에 금을 낸다."))
			if level >= Spray.FELL_LEVEL:
				out.append(_say("금 간 벽을 무너뜨린다."))
			return out
	var many: int = row.count[i]
	return [
		(
			_say("땅속으로 덩굴을 뻗어 {0}칸 안에 보이는 적을 모두 묶는다.", [reach])
			if many == 0
			else _say("땅속으로 덩굴을 뻗어 {0}칸 안에 보이는 가까운 적 {1}명을 묶는다.", [reach, many])
		),
		_say("덩굴은 {0}을/를 지나지 못한다.", [_names(ROOT_STOPS)]),
		_line("묶임", Lang.t("%d초") % row.rounds[i], color),
	]


## The places a spell reaches, as its sentences name them.
static func _fan(r: int, angle := Spray.FAN_ANGLE) -> String:
	return Lang.t("앞쪽 %d° 부채꼴 %d칸") % [angle, r]


static func _ahead(n: int) -> String:
	return Lang.t("앞쪽 %d칸") % n


static func _round(n: int) -> String:
	return Lang.t("둘레 %d칸") % n


## What each compound in a spray does where the one that leads it reaches, then the plain
## effect of each lone element.
static func _compound(s: Spell) -> Array:
	var lines := []
	for c in s.compounds():
		lines.append_array(_does(c, _form(s), _first_only(s.slots[0])))
	var plain := {
		Cards.FIRE: [_say("가연성·인화성 칸과 나무 적, 꺼진 등불에 불을 붙인다.")],
		Cards.WATER:
		[_say("적을 밀쳐내고 불과 등불을 끈다."), _pushed(Spray.PLAIN_PUSH + s.extra(Cards.WATER), Cards.WATER)],
		Cards.WOOD:
		[
			_say("적을 묶는다."),
			_held("묶임", Elements.ROOT + s.extra(Cards.WOOD), Cards.WOOD),
		],
		Cards.METAL: [_harm("피해", s.count(Cards.METAL))],
		Cards.EARTH:
		[
			_say("적을 기절시킨다."),
			_held("기절", Elements.STUN + s.extra(Cards.EARTH), Cards.EARTH),
		],
	}
	if Cards.COMPOUND[s.slots[0]].shape[0] == Spray.CLEAVE:
		plain[Cards.EARTH].append(_say("벽에 금을 낸다."))
	for e in Cards.ELEMENTS:
		if s.has(e):
			lines.append_array(plain[e] + _reacts(s, e))
	if s.has(Cards.WATER):
		lines.append(_pair(_soak(), Palette.CARD[Cards.WATER]))
	return lines


static func _pushed(n: int, e: StringName) -> Array:
	return _line("밀침", Lang.t("%d칸") % n, Palette.CARD[e])


static func _held(status: String, n: int, e: StringName) -> Array:
	return _line(status, Lang.t("%d초") % n, Palette.CARD[e])


## Where a spray led by a compound reaches.
static func _form(s: Spell) -> String:
	return _area(s.slots[0], s.grown(s.slots[0]))


## Where compound `c` reaches when it leads a spray, `grown` tiles farther.
static func _area(c: StringName, grown := 0) -> String:
	var shape: Array = Cards.COMPOUND[c].shape
	var n: int = shape[1] + grown
	match shape[0]:
		Spray.FAN_SHAPE:
			return _fan(n)
		Spray.LINE:
			return _ahead(n)
		Spray.BURST, Spray.BREACH:
			return Lang.t("%d칸 앞 %s 범위") % [shape[1], _square(shape[2] + grown)]
		Spray.ACROSS:
			return Lang.t("%d칸 앞 가로 %d칸") % [shape[1], shape[2] + grown]
		Spray.AROUND:
			return _round(n)
		Spray.BAND:
			return Lang.t("앞쪽 %d×%d칸") % [n, shape[2]]
		Spray.SIGHT:
			return Lang.t("시야")
	return Lang.t("%d칸 안에 있는 첫 벽과 그 양옆") % n


## Whether a spray led by compound `c` is a line, which stops at the first creature.
static func _first_only(c: StringName) -> bool:
	return Cards.COMPOUND[c].shape[0] == Spray.LINE


## What compound `c` does at `where`, and its numbers in its colour; `first` when it
## reaches the first creature there alone.
static func _does(c: StringName, where := _area(c), first := false) -> Array:
	var lines := CompoundInfo.acts(c, where, first).map(func(a): return _say(a[0], a.slice(1)))
	if Cards.marked(c, "electric"):
		lines.append([[Lang.t(Info.ELECTRIC) + ".", Palette.TEXT]])
	return lines + _lines(CompoundInfo.numbers(c), Palette.card(c))


## What a 비격진 does where it ends.
static func _mortar(s: Spell) -> Array:
	return [
		_say("멈춘 곳에서 폭발해 {0}칸 안의 적에게 피해를 주고 벽에 금을 낸다.", [Compounds.reach(s, &"shrapnel")]),
		_harm("폭발 피해", Compounds.MORTAR + s.count(Cards.METAL)),
	]


## Where a compound carried on a projectile reaches.
static func _carried(s: Spell, c: StringName) -> String:
	var r := Compounds.reach(s, c)
	if c == &"rift":
		return Lang.t("멈춘 곳에서 %d칸 안에 있는 첫 벽과 그 양옆") % r
	return Lang.t("멈춘 곳 %s 범위") % _square(r)


static func _square(r: int) -> String:
	return Lang.t("%d×%d") % [2 * r + 1, 2 * r + 1]


## The names of tile kinds, joined: "하늘, 깊은 물".
static func _names(tiles: Array) -> String:
	return ", ".join(tiles.map(func(t): return Lang.t(Tiles.of(t, "name"))))


## What a wooden wall is called.
static func _wall() -> String:
	return Tiles.of(World.WOOD_WALL, "name")


## Where a 도약 goes behind a projectile: "여·구 뒤 맨 끝".
static func behind() -> String:
	return Lang.t("%s 뒤 맨 끝") % _forms()


static func _forms() -> String:
	return "·".join(Cards.FORMS.map(func(c): return Lang.t(Cards.GLYPH[c], "talisman")))


## A projectile in flight, from what Miho knows of `w`.
static func shot(w: World, s: Shot) -> Array:
	var spell := s.spell
	var caster := w.actor(s.caster)
	var side := Lang.t("당신의 " if s.faction == Actor.FOX else "적의 ")
	if caster != null and caster.ally():
		side = Lang.t("%s의 ") % Lang.t(caster.info().name)
	var lines := [
		[
			[side, Palette.SIDE[s.faction]],
			tagged(spell.shot_shown(), Palette.shot_color(spell, s.faction), [spell])
		]
	]
	lines.append_array(_nature(spell))
	lines.append(_harm("피해", s.spell.damage(s.distance())))
	if s.turn > 0:
		var t := w.actor(s.target)
		lines.append(_line("대상", "없음" if t == null else Lang.t(t.info().name)))
		lines.append(_line("회전", _turn(s.turn)))
	lines.append(_line("속도", Lang.t("초당 %d칸") % s.pace() if s.dir != Vector2i.ZERO else "정지"))
	lines.append_array(_fuse(s.fused))
	if spell.accel() > 0:
		lines.append(_line(ACCEL, Lang.t("초당 %d칸") % spell.accel()))
	if s.life > 0:
		lines.append(_line("남은 시간", Lang.t("%d초") % s.life))
	if spell.swaps():
		lines.append_array(_swap())
	if s.faction == Actor.FOX and Lure.lures(spell):
		lines.append_array(_lure(spell))
	if not spell.light(s.faction).is_empty():
		lines.append(_light(spell.light(s.faction)))
	if spell.burst_noise() > 0:
		lines.append(_line("충돌 소음", "%d" % spell.burst_noise()))
	return lines


## Whether the spell tells its elements (Spell.nature): it has some and they are not
## just the talismans it is made of, which its title or recipe shows; a creature
## names its own spell, so that always tells them.
static func _tells_nature(s: Spell) -> bool:
	var held := s.cards.filter(func(c): return Cards.ELEMENTS.has(c))
	return (
		not s.nature().is_empty()
		and (s.called != "" or held.any(func(c): return not s.nature().has(c)))
	)


## The elements of the spell, "+" between them.
static func _nature_text(s: Spell) -> String:
	return "+".join(s.nature().map(func(e): return Lang.t(Cards.NAME[e])))


## "오행: 불+쇠" with each name in its colour, as the creature's line has it; no
## line for a spell with no element or one whose title names them.
static func _nature(s: Spell) -> Array:
	if not _tells_nature(s):
		return []
	var line := [[Lang.t("오행: "), LABEL]]
	for i in s.nature().size():
		var e: StringName = s.nature()[i]
		line.append([("+" if i > 0 else "") + Lang.t(Cards.NAME[e]), Palette.CARD[e]])
	return [line]


## A turn of `degrees` a tile.
static func _turn(degrees: int) -> String:
	if degrees >= Spell.TURN_STEP * Spell.TURN_FREE:
		return "제한 없음"
	return "%d°" % degrees if degrees > 0 else "없음"


## How far a homing spell turns: "칸당 45°".
static func _turn_rate(s: Spell) -> String:
	var turn := Lang.t(_turn(s.turn()))
	return turn if s.turn() >= Spell.TURN_STEP * Spell.TURN_FREE else Lang.t("칸당 %s") % turn


static func _cost(s: Spell) -> String:
	return Lang.t("꼬리: %d") % s.cost()


static func _line(label: String, value: String, color := Palette.TEXT) -> Array:
	return [[Lang.t(label, "spell") + ": ", LABEL], [Lang.t(value), color]]


static func _pair(pair: Array, color := Palette.TEXT) -> Array:
	return _line(pair[0], pair[1], color)


## What a spell that soaks or sets alight says, as [label, value].
static func _soak() -> Array:
	return ["젖음", Lang.t("%d초") % Status.WET]


static func _alight_on() -> Array:
	return ["불붙음", Lang.t("%d초") % Status.ALIGHT]


## What the hat of 감투 도깨비 and 은신 do to sight (Hat).
static func hat_seen() -> String:
	return Lang.t("%d칸 안에 있거나 도깨비불이 붙었을 때만 보인다.") % Hat.REACH


## What each status (Status) does, past its name and time, a line each.
static func status_does(key: StringName) -> Array:
	match key:
		&"wet":
			return [Lang.t("걸을 때 물소리가 난다."), Lang.t("소음: %d") % Status.SPLASH]
		&"alight":
			return [Lang.t("초당 피해: %d") % World.FIRE_DAMAGE, Lang.t("빛: %d칸") % Light.FIRE_RADIUS]
		&"frozen":
			return [Lang.t("다음에 입는 피해가 %d배가 된다.") % Status.SHATTER]
	return []


## [label, value] pairs as lines, the value in `color`.
static func _lines(pairs: Array, color := Palette.TEXT) -> Array:
	return pairs.map(func(p): return _pair(p, color))


static func _swap() -> Array:
	var color := Palette.card(Cards.VAULT)
	var noise := Lang.t("%s 소음") % Lang.t(Leap.SWAP_NAME)
	return [
		[[Lang.t("멈춘 칸으로 이동한다."), color]],
		[[Lang.t("맞힌 적과 자리를 바꾼다."), color]],
		_line(noise, "%d" % Leap.SWAP_LOUD, color),
	]


## The tag of a proximity fuse (Flight.fused, Shot.fused), told in the glossary.
static func _fuse(fused: bool) -> Array:
	return [[[Lang.t(Info.FUSE) + ".", Palette.TEXT]]] if fused else []


## What a leap does, whoever casts it: how far it goes, what it crosses, what stops
## it and the sound of the landing.
static func leap(s: Spell) -> Array:
	return [
		_say("앞으로 {0}칸을 뛰어 {1}, 생물을 넘는다.", [s.leap(), _names(CROSSED)]),
		_say("벽, 닫힌 문, 등불은 넘지 못한다. 부딪친 벽은 남은 칸 수만큼 피해를 입는다."),
		_say("지나간 자리에 {0}을/를 남긴다.", [Gas.of(Gas.STEAM, "name")]),
		_say("진흙에는 소리 없이 착지한다."),
		_line("착지 소음", "%d" % Leap.LOUD),
	]


## Shape, damage, speed, turn and reach of a projectile spell; where a leap
## goes and what it is heard as.
static func _shape(s: Spell) -> Array:
	if s.shape == Spell.LEAP:
		var out := leap(s)
		out.insert(
			1,
			_say("{0} 부적 한 장마다 {1}칸 더 뛴다.", [Lang.t(Cards.NAME[Cards.WOOD]), Spell.LEAP_PER_WOOD])
		)
		return (
			out
			+ [
				_say("냄새는 착지한 칸에만 남는다."),
				_say("{0} 뒤 맨 끝에 넣으면 {1}이/가 된다.", [_forms(), Lang.t(Leap.SWAP_NAME)]),
			]
		)
	var lines := []
	var mine := s.wisp_name == ""
	match s.shape:
		Spell.WISP:
			lines.append(_say("{0}을/를 {1}발 날린다.", [s.wisp(), s.shots()]))
			if mine:
				lines.append(
					_say(
						(
							"보이는 적에게 가까운 순서로, 쓰러뜨릴 만큼씩 나눠 날아간다."
							if s.shots() > 1
							else "보이는 적 중 가장 가까운 적을 쫓아간다."
						)
					)
				)
			if s.pierces():
				lines.append(_say("적을 모두 관통하고 벽도 한 칸 뚫는다." if s.bores() else "적을 관통한다."))
			if not s.gun():
				lines.append(_say("맞은 적에게 달라붙는다."))
			lines.append(_harm("발당 피해", s.damage(0)) if s.damage(0) > 0 else _harm("피해", 0))
			lines.append(_line("회전", _turn_rate(s)))
			lines.append(_line("사거리", Lang.t("%d칸") % Spell.RANGE))
			if not Elements.bolt(s):
				lines.append(_line("지속 시간", Lang.t("%d초") % Spell.WISP_LIFE))
			if mine and Lure.lures(s):
				lines.append_array(_lure(s))
		Spell.HOMING:
			if s.shots() > 1:
				lines.append(_say("{0} 부채꼴 안의 적을 나눠 쫓아가는 구슬을 {1}발 던진다.", [_arc(), s.shots()]))
			else:
				lines.append(_say("가장 가까운 적을 쫓아가는 구슬을 던진다."))
			lines.append_array(_orb_harm(s))
			lines.append(_line("회전", _turn_rate(s)))
			lines.append(_line("지속 시간", Lang.t("%d초") % Spell.HOMING_LIFE))
		Spell.ORB:
			if s.shots() > 1:
				lines.append(_say("{0} 부채꼴 안의 적에게 구슬을 {1}발 나눠 던진다.", [_arc(), s.shots()]))
			elif Forge.lobbed(s):
				lines.append(_say("곧게 날아가는 구슬을 던진다."))
			else:
				lines.append(_say("벽에 닿을 때까지 곧게 날아가는 구슬을 던진다."))
			lines.append_array(_orb_harm(s))
	if Forge.lobbed(s):
		lines.append(_line("사거리", Lang.t("%d칸") % Forge.RANGE))
	lines.append(_line("속도", "즉시" if Elements.bolt(s) else Lang.t("초당 %d칸") % s.speed()))
	if s.accel() > 0:
		lines.append(_line(ACCEL, Lang.t("초당 %d칸") % s.accel()))
	return lines


## The arc the orbs of one cast spread among.
static func _arc() -> String:
	return "%d°" % Homing.ARCS.back()


## What the blast of an orb that ends hurts: its radius and harm, and the harm
## after MOMENTUM tiles when that is more.
static func blast(s: Spell) -> Array:
	var near := s.blast(s.damage(0))
	var far := s.blast(s.damage(Spell.MOMENTUM))
	var out := [_say("멈춘 곳에서 폭발해 {0}칸 안의 적에게 피해를 준다.", [Grid.NEAR]), _harm("폭발 피해", near)]
	if far > near:
		out.append(_harm(Lang.t(FAR_BLAST) % Spell.MOMENTUM, far))
	return out


## A harm line: its number in the red of harm, unless there is none.
static func _harm(label: String, n: int) -> Array:
	return _line(label, str(n), Palette.HURT if n > 0 else Palette.TEXT)


## 여우 홀림: what a hovering wisp of 여 alone is heard as (Lure).
static func _lure(s: Spell) -> Array:
	var loud := _line("정지 중 소음", Lang.t("%d초마다 %d") % [Lure.EVERY, Lure.loud(s)], Palette.SOUND)
	return [loud, [[Lang.t("교활한 적은 던진 곳을 수색한다."), Palette.SOUND]]]


## Whether its fuse sets off its blast before it can strike the foe that set it off.
static func _blasts_first(s: Spell) -> bool:
	return Flight.fused(s) and s.blasts()


static func _orb_harm(s: Spell) -> Array:
	if _blasts_first(s):
		return [_harm("바로 옆 적 피해", s.damage(0))]
	return [
		_harm("피해", s.damage(0)),
		_harm(Lang.t(FAR) % Spell.MOMENTUM, s.damage(Spell.MOMENTUM)),
	]


## What an element does on a projectile, and its numbers.
static func _effect(s: Spell, e: StringName) -> Array:
	var color: Color = Palette.CARD[e]
	match e:
		Cards.FIRE:
			var out := [
				(
					_say("지나간 가연성·인화성 칸과 맞은 나무 적에게 불을 붙인다.")
					if s.orb
					else _say("지나간 가연성·인화성 칸과 맞은 적에게 불을 붙인다.")
				)
			]
			if s.orb and not s.edged():
				out.append(_say("멈춘 곳에서 폭발해 주위 {0}칸에 피해를 준다.", [Grid.DIRS.size()]))
				out.append(_harm("폭발 피해", World.FIRE_DAMAGE + s.extra(e)))
			return out + [_pair(_alight_on(), color)]
		Cards.WATER:
			var out := [_say("멈춘 곳 {0} 범위의 불과 등불을 끈다.", [_square(Grid.NEAR)])]
			if s.orb:
				out.append(_say("맞은 적을 밀쳐낸다."))
				out.append(_pushed(Spray.PLAIN_PUSH + s.extra(e), e))
			return out
		Cards.WOOD:
			if s.orb:
				return [
					_say("멈춘 곳에 {0}을/를 가로로 {1}칸 세운다.", [_wall(), Elements.WALL + s.extra(e)]),
					_line(
						Lang.t("%s 체력") % Lang.t(_wall()),
						"%d" % Tiles.of(World.WOOD_WALL, "health"),
						color
					)
				]
			return [_say("맞은 적을 묶는다."), _held("묶임", Elements.ROOT + s.extra(e), e)]
		Cards.METAL:
			if not s.orb:
				return []
			if s.mortar():
				return [_say("벽을 한 번에 부순다.")]
			return [_say("맞은 적을 밀쳐내고 벽을 한 번에 부순다."), _pushed(Elements.CANNON_PUSH, e)]
	var thud := _line("멈춘 곳 소음", "%d" % World.THUD, color)
	if s.orb:
		return [_say("벽을 한 번에 부순다."), thud]
	return [_say("맞은 적을 기절시킨다."), _held("기절", Elements.STUN + s.extra(e), e), thud]


## What element `e` of `s` makes of the tiles it reaches (Terrain.react), read
## from the Tiles rows, in one sentence: "진흙을 바닥으로 바꾼다."; `at_stop` for a
## spell that reaches the round where it stops, where an orb of water also floods the floor.
static func _reacts(s: Spell, e: StringName, at_stop := false) -> Array:
	var changes := {}
	if e in Terrain.reacting(s) and e != Cards.METAL:
		for t: int in Tiles.ROWS:
			var change: Variant = Tiles.of(t, "reacts").get(e)
			if change != null and (at_stop or Spray.holds(s, t)):
				changes.get_or_add(change, []).append(Lang.t(Tiles.of(t, "name")))
	if at_stop and s.orb and e == Cards.WATER:
		changes.get_or_add(World.SHALLOW, []).append(Lang.t(Tiles.of(World.FLOOR, "name")))
	if changes.is_empty():
		return []
	var parts: Array = changes.keys().map(
		func(to):
			var names := [", ".join(changes[to]), Tiles.of(to, "name")]
			return _say("{0}을/를 {1}으로/로", names)[0][0]
	)
	var all := ", ".join(parts)
	return [
		(
			_say("멈춘 곳 {0} 범위의 {1} 바꾼다.", [_square(Grid.NEAR), all])
			if at_stop
			else _say("{0} 바꾼다.", [all])
		)
	]


## What turns into tile kind `to`, as a tile tells it: "바닥이 됨".
static func becomes(to: int) -> String:
	return turned(Tiles.of(to, "name"))


## `template` with the name of tile kind `to`: "떠나면 하늘이 된다."
static func turns(template: String, to: int) -> String:
	return _say(template, [Lang.t(Tiles.of(to, "name"))])[0][0]


## What turns into what is called `name`, as a tile tells it.
static func turned(name: String) -> String:
	var runs := Lang.runs("{0}이/가 됨", [[name, LABEL]], LABEL)
	return "".join(runs.map(func(r): return r[0]))


## How far a spell lights, or darkens, the tiles round it.
static func _light(l: Dictionary) -> Array:
	return _line("어둠" if Light.level(l.color) <= 0.0 else "빛", Lang.t("%d칸") % l.radius)


## What a spell is heard as, as [label, value] lines: when cast, and when it
## hits or bursts.
static func _sounds(s: Spell) -> Array:
	if s.cast_noise() == 0:
		return []
	var out := [["소음", "%d" % s.cast_noise()]]
	if s.burst_noise() > 0:
		out.append(["충돌 소음", "%d" % s.burst_noise()])
	return out
