class_name CompoundInfo
extends RefCounted
## What each compound (Cards.COMPOUND, Compounds) does, as SpellInfo lays it out: its
## sentences and its numbers.


## The sentences of compound `c` (Compounds): a template and what fills it.
static func acts(c: StringName, where: String, first: bool) -> Array:
	var foe := Lang.t("첫 적" if first else "적", "reached")
	var deaf := ["젖은 북은 소리가 나지 않는다."]
	var mud := ["{0}을/를 밟은 생물은 {1}초 동안 묶인다.", Tiles.of(World.MUD, "name"), Compounds.MUD]
	match c:
		&"wildfire":
			return [["{0}에 불길을 내뿜어 가연성·인화성 칸과 적에게 불을 붙인다.", where]]
		&"lava":
			var hot: String = Compounds.HOT[Compounds.MOLTEN].name
			return [["{0}의 땅을 {1}로 뒤덮는다.", where, hot]]
		&"shrapnel":
			return [["{0}에 유탄을 터뜨린다.", where]]
		&"frost":
			return [["{0}의 {1}을/를 얼리고 깊은 물을 얼음으로 바꾼다.", where, foe]]
		&"rain":
			return [["{0}에 비를 내려 적을 묶고 불과 등불을 끈다.", where], ["비가 내린 자리에 안개가 낀다."], deaf]
		&"steam":
			return [["{0}에 시야를 가리는 뜨거운 증기를 피운다.", where], deaf]
		&"thorn":
			return [["{0}의 적을 찌르고 땅에 가시덤불을 키운다.", where], ["가시덤불을 지나는 생물도 찔린다."]]
		&"rift":
			return [["{0}을/를 소리 없이 무너뜨린다.", where]]
		&"mud":
			return [["{0}의 불과 등불을 끄고 땅을 진흙으로 바꾼다.", where], mud]
		Forge.FURNACE:
			return [
				["{0}칸 안의 무작위 빈 칸에 용광로를 세운다.", Forge.REACH],
				[
					"용광로는 보이는 적에게 {0}초마다 {1}을/를 쏜다.",
					Forge.FIRE_ROUNDS,
					Spell.make(Forge.ORB).shown()
				],
			]
		&"swamp":
			return [
				["{0}의 벽을 무너뜨리고 땅을 진흙으로 바꾸며, 적을 묶는다.", where],
				["불과 등불을 끈다."],
				mud,
			]
		&"hypnosis":
			return [["{0}의 {1}을/를 잠재운다.", where, foe], ["잠들지 않는 적에게는 효과가 없다."]]
		&"palisade":
			return [["{0}에 나무벽을 세운다.", where]]
		&"beacon":
			return [["{0}방향으로 {1}을/를 하나씩 쏜다.", Grid.DIRS.size(), Spell.make(Forge.HOMING).shown()]]
		&"magpie":
			return [["{0}의 하늘에 하늘다리를 놓는다.", where]]
		&"mist":
			return [["{0}을/를 짙은 안개로 뒤덮고 냄새를 지운다.", where]]
		&"sinkhole":
			return [
				["{0}의 땅과 하늘다리를 무너뜨려 그 위의 적을 추락시킨다.", where],
				["당신이 선 칸과 계단으로 가는 길은 무너지지 않는다."],
			]
		&"newmoon":
			return [["{0}의 불과 등불을 모두 끈다.", where]]
		&"discord":
			return [["{0}의 적들을 가까운 순서로 둘씩 싸우게 만든다.", where]]
		&"thunder":
			return [
				["{0}의 {1}에게 벼락을 내리친다.", where, foe],
				["벼락은 {0}칸 안의 다른 적에게 최대 {1}번 옮겨붙는다.", Compounds.ARC_REACH, Compounds.ARCS],
			]
		&"stillness":
			return [["{0}의 냄새를 지운다.", where], ["추격 중이던 적은 당신을 놓치고 그 자리를 수색한다."]]
		Cards.BUNSIN:
			return [
				["옆 빈 칸에 분신을 불러낸다. 한 층에 {0}명까지 둘 수 있다.", Bunsin.MOST],
				["분신은 꼬리 {0}개를 지니고 스스로 싸운다.", Bunsin.TAILS],
				["당신이 마지막에 던진 주문 중 꼬리 {0}개 이하인 것을 따라 쓴다.", Bunsin.TAILS],
			]
		Cards.SAMSARA:
			return [["당신의 체력을 {0} 회복하고 {1}의 적을 기절시킨다.", World.HEAL, where]]
		Cards.CONQUEST:
			return [["{0}의 적을 모두 공격한다. 약점이 있는 적에게는 피해를 {1}배로 준다.", where, Elements.WEAK]]
		Cards.DRAGON:
			return [["{0}의 벽을 무너뜨리고 적을 바깥으로 밀쳐내 기절시킨다.", where]]
	return []


## The numbers of compound `c`, as [label, value]: those of its row (Cards.COMPOUND
## `told`), or for one whose numbers take code, its case.
static func numbers(c: StringName) -> Array:
	var amount := func(gas: int, n: int) -> Array:
		return [Lang.t("%s 양") % Lang.t(Gas.of(gas, "name")), "%d/%d" % [n, Gas.MAX]]
	match c:
		&"frost":
			var frozen: String = Status.NAME[&"frozen"]
			return [
				[frozen, Lang.t("%d초") % Compounds.FROST],
				[
					Lang.t("젖은 적 ") + Lang.t(frozen),
					Lang.t("%d초") % (Status.FROZEN_WET * Compounds.FROST)
				],
			]
		&"steam":
			var harm := ["초당 피해", "%d" % Gas.of(Gas.STEAM, "harm")]
			return [amount.call(Gas.STEAM, Compounds.STEAM), harm, SpellInfo._soak()]
		Forge.FURNACE:
			return [
				["체력", "%d" % Bestiary.hp(c, 1)],
				["빛", Lang.t("%d칸") % Light.FIRE_RADIUS],
			]
		Cards.BUNSIN:
			return [
				["체력", "%d" % Bestiary.hp(c, 1)],
				["발톱 피해", "%d" % Bestiary.info(c).melee.damage],
			]
		&"palisade":
			return [
				[
					Lang.t("%s 체력") % Lang.t(SpellInfo._wall()),
					"%d" % Tiles.of(World.WOOD_WALL, "health")
				]
			]
		&"beacon":
			return [
				["소음", "%d" % Spell.make(Forge.HOMING).cast_noise()],
				["충돌 소음", "%d" % Spell.make(Forge.HOMING).burst_noise()],
			]
		&"mist":
			return [amount.call(Gas.FOG, Gas.MAX)]
		&"rain":
			return _rows(c) + [amount.call(Gas.FOG, Compounds.RAIN_FOG)]
	return _rows(c)


## The lines a compound's row tells (Cards.COMPOUND `told`).
static func _rows(c: StringName) -> Array:
	return Cards.COMPOUND[c].get("told", []).map(
		func(l): return [l[0], Lang.t(l[1]) % l[2]] if l.size() > 2 else l
	)
