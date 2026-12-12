class_name Round
extends RefCounted
## One round is one second of game time. Round order: Miho acts, then every
## projectile flies (interleaved, one tile per sub-step), then every other
## creature acts. A creature spends one round charging (telegraphed) before it
## casts, and its new projectiles first fly after Miho's next action.
##
## Miho's action is a move, a wait, or any number of spells whose cards together
## cost no more than her unspent tails. A spent tail regrows every TAIL_REGROW
## rounds, and a kill gives one back. Each storey climbed gives back one health.


## Runs one round of `action` and returns the events the view animates. When Miho leaves
## the storey by any way (the stairs, a leap, a fall), the round stops there: none of the
## rest runs on the storey she comes to. No spell after the one that took her off it, or
## killed her, is cast or paid for.
static func run(w: World, action: Dictionary) -> Array[Dictionary]:
	w.events = []
	w.heard = []
	w._changed()
	if not w.can(action) or Cheat.handled(w, action) or Elixir.handled(w, action):
		return w.events
	var me := w.player()
	var storey := w.depth
	_regrow(w)
	var alight := w.burning.keys()
	Status.lapse(w, me, &"stunned")
	match action.t:
		&"move":
			var to: Vector2i = me.pos + action.dir
			var foe := w.actor_at(to)
			if foe != null and foe.faction != me.faction:
				Harm.claw(w, me, foe)
			elif Terrain.knockable(w.tile(to)):
				Terrain.knock(w, me, to)
			elif w.tile(to) == World.DOOR:
				Terrain.open_door(w, me, to)
			else:
				if foe != null:
					Walk.move(w, foe, me.pos)
				Walk.move(w, me, to)
				if foe != null:
					Fall.traded(w, foe, me, storey)
				if w.depth == storey:
					Scent.lay(w, to)
					Walk.arrive(w, me)
		&"close":
			Terrain.close_door(w, me, me.pos + action.dir)
		&"dispel":
			Guise.dispel(w, me, action.kind)
		&"cast":
			for one: Dictionary in action.spells:
				if not me.alive() or w.depth != storey:
					break
				var spell := Spell.make(one.cards)
				w.tails -= Cheat.cost(w, spell)
				Cast.cast(w, me, spell, one.dir)
	var phases: Array[Callable] = [
		Flight.phase,
		Mind.heaven_phase,
		func(_w): Terrain.burn(w, alight),
		Compounds.tick,
		Gas.tick,
		Status.tick,
		Vault.tick,
		EventRooms.tick,
		Statues.tick,
		Guise.tick,
		Lure.tick,
		end,
		func(_w): w.sense(),
		Raise.tick,
	]
	for phase in phases:
		if w.depth != storey:
			break
		phase.call(w)
	return w.events


## One round of a spent tail growing back, counted before the action: the round
## a tail is spent in does not count, and nothing counts while none is missing.
static func _regrow(w: World) -> void:
	if w.tails >= w.max_tails():
		w.regrow = 0
		return
	if w.elixir_held:
		w.tails = mini(w.tails + Elixir.REGROWN, w.max_tails())
		return
	w.regrow += 1
	if w.regrow >= World.TAIL_REGROW:
		w.regrow = 0
		w.tails += World.TAIL_REGROWN


static func end(w: World) -> void:
	Drums.dry(w)
	w.flares.clear()
	for a in w.actors:
		if a.alive():
			a.magic.cooldown = maxi(0, a.magic.cooldown - 1)
			Status.lapse(w, a, &"rooted")
			Status.lapse(w, a, &"blind")
			a.brain.wary = maxi(0, a.brain.wary - 1)
			a.ties.grudge = maxi(0, a.ties.grudge - 1)
	w.pungent = maxi(0, w.pungent - 1)
	Jars.arrive(w, w.player())
	for s in w.shots:
		if not s.gone and s.life > 0:
			s.life -= 1
			if s.life == 0:
				s.gone = true
				w.emit({t = &"fade", shot = s.id, at = s.pos})
				Elements.fade(w, s)
	prune(w)
	Sister.meet(w)
	w.round_no += 1
	w.rounds += 1
	Curse.tick(w)
	Collapse.tick(w)


static func prune(w: World) -> void:
	var before := w.shots.size() + w.actors.size()
	w.shots.assign(w.shots.filter(func(s): return not s.gone))
	w.actors.assign(w.actors.filter(func(a): return a.alive() or a.is_miho()))
	if w.shots.size() + w.actors.size() != before:
		w._changed()


static func ascend(w: World) -> void:
	if w.forecast:
		w.depth += 1
		return
	var party := Storeys.followers(w)
	Storeys.leave(w)
	Storeys.enter(w, w.depth + 1)
	Storeys.bring(w, party)
	w.regrow = 0
	w.tails = w.max_tails()
	w._changed()
	w.emit({t = &"ascend", depth = w.depth})
	var me := w.player()
	if me.hp < me.max_hp:
		me.hp += World.HEAL
		w.emit({t = &"heal", id = me.id, hp = me.hp})
	w.sense()


## Along the trail (World.trail_end) from storey 1 to the house or back, the allies by her
## along, onto the trail's tile beside its exit there, else the free tile nearest the exit. Her
## health and tails stay as they are.
static func trail(w: World) -> void:
	if w.forecast:
		w.depth = World.HOUSE if w.depth == 1 else 1
		return
	var party := Storeys.followers(w)
	Storeys.leave(w)
	Storeys.enter(w, World.HOUSE if w.depth == 1 else 1)
	var me := w.player()
	var at := Outside.beside(w)
	if me.pos != at:
		var off_exit := Masks.floor_of(w, [w.trail_end], func(_p): return false)
		var spot := FloorGen.nearest_free(w, at if at.x >= 0 else w.trail_end, off_exit)
		me.pos = spot if spot.x >= 0 else w.start
	Storeys.carry(w)
	Storeys.bring(w, party)
	w.emit({t = &"trail", depth = w.depth})
	w.sense()


## Down the stairs (World.down) onto the up stairs of the storey below, the allies by her
## along, as she left it. She keeps no more tails than it gives, as after a fall, and heals
## nothing; its 저승사자 comes sooner (Curse.descend).
static func descend(w: World) -> void:
	var party := Storeys.followers(w)
	Storeys.leave(w)
	Storeys.enter(w, w.depth - 1)
	var me := w.player()
	var spot := FloorGen.nearest_free(w, w.stairs)
	me.pos = spot if spot.x >= 0 else w.stairs
	Storeys.carry(w)
	Storeys.bring(w, party)
	w.tails = mini(w.tails, w.max_tails())
	w.emit({t = &"descend", depth = w.depth})
	Curse.descend(w)
	w.sense()
