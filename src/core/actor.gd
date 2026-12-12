class_name Actor
extends Entity
## A creature on the board. A heaven creature is resting (asleep, unless it patrols),
## searching a spot it heard or saw something at, or hunting Miho after it saw her.

const REST := 0
const SEARCH := 1
const HUNT := 2

var kind := &"":
	set(v):
		if v == kind:
			return
		var was := shines()
		kind = v
		shone(was)
## Its light starts or ends only when it falls or comes back to life.
var hp := 1:
	set(v):
		if (v > 0) == (hp > 0):
			hp = v
			return
		var was := shines()
		hp = v
		shone(was)
var max_hp := 1
## The rank of the storey it came to (Bestiary.rank): what it casts and its health.
var rank := 1
## Rounds left of each condition and status (Status).
var ailments: Ailments:
	set(v):
		var was := shines()
		ailments = v
		shone(was)
## What it casts with and charges (Magic).
var magic: Magic
## What it knows and means to do (Mind).
var brain: Brain
## Whom it fights and follows (Ties).
var ties: Ties
## The spells it holds on itself (Guise).
var buffs: Buffs


## `bare` leaves the parts a copy replaces unbuilt (`clone`).
func _init(bare := false) -> void:
	if not bare:
		ailments = Ailments.new()
		magic = Magic.new()
		ties = Ties.new()
		brain = Brain.new()
		buffs = Buffs.new()


func alive() -> bool:
	return hp > 0


## A creature alight or a furnace, while it lives (Light.sources).
func shines() -> bool:
	return ailments != null and hp > 0 and (ailments.alight > 0 or kind == Forge.FURNACE)


func is_miho() -> bool:
	return kind == &"miho"


## One of Miho's side but not Miho (Mind.enlist).
func ally() -> bool:
	return faction == FOX and not is_miho()


## Resting at its home with its eyes shut: it sees nothing, even the tiles next
## to it, until noise or a wound wakes it. One that walks while resting (a
## patrol not put to sleep, or one on its way home) is awake, and one that always
## knows where Miho is (`hunts`) or cannot walk (a 장승, `move` static) never sleeps.
func asleep() -> bool:
	return (
		brain.alert == REST
		and pos == brain.home
		and sleeps()
		and (brain.lulled or not info().get("patrol", false))
	)


## Whether it can sleep at all: a creature of heaven that does not always hunt,
## stand fixed or live under water (the tags 위치 감지, 고정 and 수중).
func sleeps() -> bool:
	return (
		faction == HEAVEN
		and not info().get("hunts", false)
		and info().get("move", &"static") != &"static"
		and not Bestiary.swims(kind)
	)


## Fighting another creature of heaven in place of Miho.
func fighting() -> bool:
	return ties.rival != 0 and ties.grudge > 0


## Resting in the train of its leader (Mind.rest): one on patrol, or an ally behind
## Miho. One that does not patrol sleeps at its own home, band or not.
func following() -> bool:
	var moves: bool = info().get("move", &"static") != &"static"
	return moves and ties.leader != 0 and (faction == FOX or info().get("patrol", false))


## Hunting Miho by way of a drum.
func drumming() -> bool:
	return brain.alert == HUNT and brain.drum != Vector2i(-1, -1)


func info() -> Dictionary:
	return Bestiary.info(kind)


## The kind whose elements it meets a spell with (Bestiary.weak, absorbs, burns):
## its own, but for Miho as 불여우 (Guise.FLAME_KIND).
func nature_kind() -> StringName:
	return Guise.FLAME_KIND if buffs.flame else kind


## Every spell it casts: the one it was imprinted with, else those of its rank
## (Bestiary.casts).
func repertoire() -> Array:
	return [magic.imprint] if not magic.imprint.is_empty() else Bestiary.casts(kind, rank)


func clone() -> Actor:
	var a := Actor.new(true)
	a.id = id
	a.kind = kind
	a.faction = faction
	a.pos = pos
	a.hp = hp
	a.max_hp = max_hp
	a.rank = rank
	a.ailments = ailments.copy()
	a.magic = magic.copy()
	a.ties = ties.copy()
	a.brain = brain.copy()
	a.buffs = buffs.copy()
	return a
