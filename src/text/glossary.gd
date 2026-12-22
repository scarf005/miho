class_name Glossary
extends RefCounted
## The rules many things share, by the tag their hover shows instead (Info): the 도감's
## glossary (Codex). A number or a list is an `이름: 값` line, what one does is a sentence.


## What washes the scent away: water, the spells that say so and the gases that do.
static func _scent_erasers() -> Array:
	var gases := Gas.ROWS.values().filter(func(g): return g.get("erases", false))
	return (
		[Lang.t("물 주문"), Lang.t(Cards.NAME[&"mist"]), Lang.t(Cards.NAME[&"stillness"])]
		+ gases.map(func(g): return Lang.t(g.name))
	)


## A term as the 도감 tells it: the tag, then its rules.
static func facts(term: String) -> Array:
	return (
		[[[Lang.t(term) + ".", Palette.TEXT]]]
		+ rows()[term].map(func(r): return [[Lang.t(r), Palette.DIM]])
	)


static func rows() -> Dictionary:
	var spread := roundi(Tiles.DEFAULT.spread * 100)
	var burn := Lang.t("불타는 시간: %d초") % World.BURN_ROUNDS
	var night: int = World.NIGHT[Actor.HEAVEN]
	var no_sleep := Lang.t(Info.NO_SLEEP) + "."
	var no_scent := ", ".join(SpellInfo.tiles_with("scentless") + [Lang.t("불")])
	return {
		Info.ALLY: ["걸어 들어가 자리를 바꿀 수 있다.", Lang.t("%d칸 안의 아군은 함께 올라간다.") % Storeys.FOLLOW],
		"밀침": ["벽에 부딪히면 남은 칸 수만큼 벽과 함께 피해를 입는다."],
		"이동 불가": [Lang.t("넘을 수 있음: 주문, %s") % Lang.t(Spell.SHAPE_NAME[Spell.LEAP])],
		"가연성":
		[
			burn,
			"불탄 뒤: 재",
			Lang.t("번지는 속도: 초당 %d칸") % Terrain.SPREAD_STEPS,
			Lang.t("번질 확률: %d%%") % spread
		],
		"인화성":
		[
			burn,
			"불탄 뒤: 재",
			Lang.t("번지는 속도: 초당 %d칸") % Terrain.FIERCE_STEPS,
			Lang.t("초당 피해: %d") % World.FIERCE_DAMAGE
		],
		"소화":
		[
			"불이 붙지 않는다.",
			(
				Lang.t("깔리지 않음: %s")
				% ", ".join(Compounds.HOT.map(func(spec): return Lang.t(spec.name)))
			),
		],
		"땅": TileActs.ground(),
		"함정":
		[
			Lang.t("발견: 밝은 칸 또는 %d칸 안") % Traps.REACH,
			"밟은 생물과 지나가는 투사체에 작동한다.",
			"적은 추격 중일 때만 밟는다.",
		],
		"흔적": ["추격 중이 아닌 적이 한 번씩 수색한다."],
		"약점":
		[
			Lang.t("피해: ×%d") % Elements.WEAK,
			"대상: 그 원소가 든 주문",
			Lang.t("막는 원소가 섞인 주문: ×%d") % (Elements.WEAK / Elements.HALF),
		],
		Info.ELECTRIC: _shocks(),
		Info.FUSE:
		[
			Lang.t("날아가다 %d칸 안의 적에 반응해 터진다.") % Flight.FUSE,
			(
				Lang.t("터질 때 %s 위의 적: 피해 %d")
				% [
					Lang.t(Compounds.HOT[Compounds.MOLTEN].name),
					Compounds.HOT[Compounds.MOLTEN].harm
				]
			),
		],
		"달라붙음": ["맞은 대상을 따라다니며 빛을 낸다.", "감투를 쓴 적도 보인다."],
		"둔함": ["당신의 주문이 날아가는 곳을 수색한다."],
		"영리함":
		[
			"당신이 주문을 쏜 곳을 수색한다.",
			"날아오는 투사체를 피할 수 있다.",
			"눈앞에서 둔갑한 당신을 쫓아온다.",
			Lang.t("추격을 시작할 때 걸어서 %d칸 안의 북을 치러 간다.") % Drums.REACH,
			Info.SUSPECTS
		],
		"교활함":
		[
			"당신이 주문을 쏜 곳으로 쫓아온다.",
			"날아오는 투사체를 피할 수 있다.",
			"둔갑에 속지 않는다.",
			Lang.t("추격을 시작할 때 걸어서 %d칸 안의 북을 치러 간다.") % Drums.REACH,
			"여우불 소리를 듣고 던진 곳을 수색한다.",
			Info.SUSPECTS,
		],
		"순찰": ["쉴 때도 방 사이를 돌아다닌다.", "무리는 대장을 따라다닌다."],
		"비행": _flight(),
		"불규칙한 움직임": [Lang.t("%d번에 1번은 아무 방향으로 움직인다.") % Mind.FLITS],
		"고정": ["움직이지 않음.", no_sleep],
		"수중":
		[
			Lang.t("이동: %s") % ", ".join(SpellInfo.tiles_with("water")),
			no_sleep,
			"서 있는 물이 없어지면 사라진다."
		],
		"끌어당김":
		[
			(
				Lang.t("물 밖에서 맞으면 적 옆의 빈 %s 끌려간다.")
				% StepGuard.toward(Lang.t(Tiles.of(World.SHALLOW, "name")))
			),
			"풀린 뒤에야 다시 묶을 수 있다."
		],
		"불에 탐": ["불이 든 주문에 불이 붙는다."],
		Info.FIREPROOF: [Lang.t("피해 없음: %s") % ", ".join(_fireproof())],
		"위치 감지": ["보이지 않아도 항상 당신을 쫓아온다.", no_sleep],
		Info.SMELL:
		[
			"쉬거나 수색하다가도 당신의 냄새를 따라온다.",
			"은신한 당신도 냄새로 쫓아온다.",
			"둔갑에 속지 않는다.",
			Lang.t("%d초 안에 남긴 냄새만 맡을 수 있다.") % Scent.TRAIL_AGE,
		],
		"등불 켜기": ["옆 칸의 꺼진 등불을 다시 켠다."],
		"밝음": ["적에게 보이는 거리: 제한 없음"],
		"어두움":
		[
			Lang.t("적에게 보이는 거리: %d칸") % night,
			Lang.t("경계한 적에게 보이는 거리: %d칸") % (night + World.WARY_SIGHT),
			Lang.t("당신이 보는 거리: %d칸") % World.NIGHT[Actor.FOX],
		],
		"외침": ["추격을 시작할 때 외친다.", "추격 중이 아닌 적이 듣고 당신이 있던 곳을 수색한다."],
		"수색":
		[
			"시작: 소음, 흔적, 날아오는 주문",
			Lang.t("그곳으로 가서 %d번 둘러본 뒤 돌아간다.") % World.SEARCH_ROUNDS,
		],
		"추격":
		[
			"당신을 보거나 당신의 주문에 맞은 적이 쫓아온다.",
			"당신을 놓친 적은 마지막으로 본 곳까지 가서 냄새를 따라간다.",
			"냄새까지 놓친 적은 수색한다.",
		],
		"내성": ["해당 주문에 피해를 절반만 입음"],
		Info.ASLEEP: ["시야: 없음", "깨어남: 소음, 피해"],
		"소음":
		[
			"소음 값만큼 떨어진 칸까지 벽을 돌아서 퍼진다.",
			"당신은 범위 안의 소음을 모두 들을 수 있다.",
			"추격 중이 아닌 적은 소음이 난 곳을 수색한다.",
		],
		"냄새":
		[
			"당신이 지나간 칸에 남는다.",
			Lang.t("남는 시간: %d초") % Scent.TRAIL_AGE,
			Lang.t("진한 냄새 남는 시간: %d초") % (Scent.TRAIL_AGE + Scent.STRONG_EXTRA),
			Lang.t("남지 않는 칸: %s") % no_scent,
			Lang.t("지워짐: %s") % ", ".join(_scent_erasers()),
		],
	}


## What does nothing to a fireproof creature (Harm.fire, Status.ignite).
static func _fireproof() -> Array:
	var names := [Lang.t(Cards.NAME[Cards.FIRE]), Lang.t(Status.NAME[&"alight"])]
	return names + Compounds.HOT.map(func(h): return Lang.t(h.name))


## What flying crosses and what it does not step on (Terrain.stepped).
static func _flight() -> Array:
	var names := func(ts): return ts.map(func(t): return Lang.t(Tiles.of(t, "name")))
	var hot := Compounds.HOT.map(func(h): return Lang.t(h.name))
	return [
		Lang.t("넘을 수 있음: %s") % ", ".join(names.call([World.POND, World.SKY])),
		(
			Lang.t("밟지 않음: 함정, %s")
			% ", ".join(names.call([World.THORNS, World.MUD, World.BOARD_ROTTEN]) + hot)
		),
	]


## What 전기 does to a creature (Elements.charge), one `이름: 값` line each: the
## elements that double its harm, wet, and those that make a dry creature immune.
static func _shocks() -> Array:
	var twice := Lang.t("피해 ×%d") % Elements.WEAK
	var out := []
	for e in Elements.CONDUCTS:
		out.append("%s %s: %s" % [Lang.t("오행"), Lang.t(Cards.NAME[e]), twice])
	out.append("%s: %s" % [Lang.t(Status.NAME[&"wet"]), twice])
	for e in Elements.GROUNDS:
		out.append("%s %s: %s" % [Lang.t("오행"), Lang.t(Cards.NAME[e]), Lang.t("면역")])
	return out
