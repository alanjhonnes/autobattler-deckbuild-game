extends Control

## Combat is the clock and the source of truth. A wind-up exists only while
## the action is live. Only a recorded resolution can leave an impact behind.
const Visual = preload("res://combat/view/skill_visual.gd")
const MAX_LIGHTS := 8
const MAX_TAIL := 42
const REVIVAL_SECONDS := 1.1
const SOUL := Color("bc9aff")
const RETURN_LIGHT := Color("73ffcc")
const RESOLUTIONS := [BattleEvent.HIT, BattleEvent.INTERRUPT, BattleEvent.PROTECT, BattleEvent.STATUS, BattleEvent.HEAL, BattleEvent.CLEANSE, BattleEvent.PERIODIC_DAMAGE, BattleEvent.DEFEAT]
const MAJOR := [&"flame", &"mortar", &"eclipse", &"bloom", &"spiral", &"ward", &"sunrise", &"drain", &"barrier"]

class Pulse:
	var event: BattleEvent
	var style: Visual
	var duration: int
	var age: float
	var foot: Vector2
	var point: Vector2
	var source: Vector2

class Charge:
	var casting := false
	var style: Visual
	var tip: Vector2
	var foot: Vector2
	var targets: Array[Vector2] = []
	var progress: float
	var strength: float
	var warning: bool

class Shot:
	var style: Visual
	var trail: PackedVector2Array
	var foot: Vector2

var final_point := Vector2.ZERO
var final_progress := 1.
var final_boss := false

func finishing_blow(target: int, boss: bool) -> void:
	final_point = cards[target].actor.chest()
	final_boss = boss
	set_finish_progress(0.)

func set_finish_progress(progress: float) -> void:
	final_progress = progress
	$Bursts.queue_redraw()

var state: BattleState
var cards: Array[Control]
var arena: SubViewportContainer
var profiles: Array[Dictionary] = []
var styles: Array[Dictionary] = []
var pulses: Array[Pulse] = []
var reviving: Array[Control] = []
var revival_age := 0.0
var charges: Array[Charge] = []
var shots: Array[Shot] = []
var lights: Array[PointLight2D] = []
var lit := 0
var clock := 0.0
var tail := 0.0
var walking := false
var previous_clock := 0.0
var time_offset := 0.0
var effect_scale := 1.0
var light_strength := 1.0


func _ready() -> void:
	$Ground.draw.connect(_under)
	$Bursts.draw.connect(_over)


func bind(battle: BattleState, views: Array[Control], stage: SubViewportContainer) -> void:
	state = battle
	cards = views
	arena = stage
	$Foreground.texture = arena.foreground.get_texture()
	$Foreground.material = arena.material
	styles.clear()
	profiles.clear()
	pulses.clear()
	final_progress = 1.
	reviving.clear()
	revival_age = 0.0
	previous_clock = clock
	time_offset = 0
	tail = 0
	walking = false
	# Resolve stable definition IDs within their own source's
	# loadout, independently of the next skill the AI might already be using.
	for unit in state.units:
		var visuals := {}
		var authored := {}
		for slot in unit.loadout.slots:
			var skill := slot.definition
			authored[skill.id] = skill.visual
			visuals[skill.id] = Visual.for_skill(skill,unit.definition)
			for effect in skill.all_effects():
				for status in effect.referenced_statuses():
					if status and status.category == StatusDefinition.Category.CURSE:
						visuals[status.id] = skill.visual
		styles.append(visuals)
		profiles.append(authored)


func cue_for(event: BattleEvent) -> Visual.Cue:
	if event.actor_id < 0 or event.actor_id >= profiles.size(): return null
	var profile: SkillVisual = profiles[event.actor_id].get(event.skill_id)
	return profile.cue_for(event.kind) if profile else null


func revive(fallen: Array[String]) -> void:
	for i in state.party_size:
		var hero := state.units[i]
		if hero.health > 0 and String(hero.definition.instance_id) in fallen:
			reviving.append(cards[i])


func react(event: BattleEvent) -> void:
	var cue := cue_for(event)
	if not event.applied or event.missed or (not cue and event.kind not in RESOLUTIONS and event.kind not in [BattleEvent.GRANT,BattleEvent.REFRESH]) or event.tick + MAX_TAIL <= state.tick:
		return
	# Multiple poison stacks and combined interrupt + damage effects resolve
	# together. Keep the numbers in the overlay, with one burst per contact.
	for i in range(pulses.size()-1,-1,-1):
		var other := pulses[i].event
		if other.tick != event.tick:
			break
		if other.target_id == event.target_id and other.skill_id == event.skill_id:
			if event.kind == BattleEvent.PERIODIC_DAMAGE or (not cue and other.actor_id == event.actor_id and other.kind == BattleEvent.INTERRUPT and event.kind == BattleEvent.HIT):
				return
	var pulse := Pulse.new()
	pulse.event = event
	if event.actor_id >= 0:
		pulse.style = styles[event.actor_id].get(event.skill_id)
	var anchor := event.target_id
	if cue:
		if cue.visual: pulse.style = cue.visual
		if cue.anchor == Visual.Cue.Anchor.CASTER and event.actor_id >= 0: anchor = event.actor_id
	pulse.foot = cards[anchor].anchor
	pulse.point = cards[anchor].actor.chest()
	pulse.source = cards[event.actor_id].actor.chest() if event.actor_id >= 0 else pulse.point
	if event.kind != BattleEvent.DEFEAT and pulse.style and pulse.style.motif == &"fangs":
		# Separate simultaneous bites at the front unit without moving it.
		var index := event.actor_id-state.party_size-1
		pulse.point += Vector2(18*index,-19*index)
	if event.kind == BattleEvent.DEFEAT:
		pulse.duration = MAX_TAIL
	elif event.kind == BattleEvent.PERIODIC_DAMAGE:
		pulse.duration = 17
	elif pulse.style and pulse.style.motif in MAJOR:
		pulse.duration = 35
	elif event.bonus or event.kind != BattleEvent.HIT:
		pulse.duration = 28
	else:
		pulse.duration = 19
	pulses.append(pulse)


func walk(progress: float, elapsed: float) -> void:
	walking = progress < 1.0
	# Continue the weather from the last scene while combat waits at tick zero.
	time_offset = previous_clock + elapsed
	revival_age = elapsed / REVIVAL_SECONDS
	_frame(0)


func finish(seconds: float) -> void:
	if tail < MAX_TAIL:
		tail = minf(MAX_TAIL,tail + seconds*BattleState.HZ)
		_frame(state.tick + tail)


func refresh() -> void:
	if not walking:
		_frame(state.tick + tail)


func _frame(tick: float) -> void:
	clock = time_offset + tick / BattleState.HZ
	shots.clear()
	charges.clear()
	lit = 0
	if not walking:
		revival_age = maxf(revival_age,tick / BattleState.HZ / REVIVAL_SECONDS)
	for i in range(reviving.size()-1,-1,-1):
		var card := reviving[i]
		if revival_age >= 1.0 or not card.unit.health:
			reviving.remove_at(i)
		else:
			_light(card.actor.chest(),card.actor.position,RETURN_LIGHT,1.6*sin(PI*revival_age),225)
	for i in range(pulses.size()-1,-1,-1):
		var pulse := pulses[i]
		pulse.age = (tick-pulse.event.tick)/pulse.duration
		if pulse.age >= 1.0:
			pulses.remove_at(i)
		elif pulse.event.kind == BattleEvent.DEFEAT:
			if pulse.event.target_id < state.party_size:
				_light(pulse.point,pulse.foot,SOUL,1.3*(1.0-pulse.age),195)
		elif pulse.style:
			var power := pulse.style.power * (1.0-smoothstep(.03,.87,pulse.age))
			if pulse.event.bonus:
				power *= 1.5
			_light(pulse.point,pulse.foot,pulse.style.tint,power,316 if pulse.style.motif in MAJOR else 207)
	if not walking and not state.outcome:
		for unit in state.units:
			if unit.action and unit.health:
				_charge(unit)
	for i in range(lit,lights.size()):
		lights[i].visible = false
	arena.present(clock,lit)
	$Ground.queue_redraw()
	$Bursts.queue_redraw()


func _charge(unit: CombatantState) -> void:
	var action := unit.action
	var style: Visual = styles[unit.id][action.skill.id]
	var duration := maxi(1, action.due-action.started)
	var left := action.due-state.tick
	var c := Charge.new()
	c.style = style
	c.foot = cards[unit.id].actor.position
	c.progress = clampf(1.0-float(left)/duration,0,1)
	c.warning = unit.hostile and action.skill.timing == SkillDefinition.Timing.CAST
	var cast := action.skill.timing == SkillDefinition.Timing.CAST
	c.casting = cast
	var travel_ticks := mini(style.flight, maxi(1,roundi(duration*.64)))
	var flying := travel_ticks > 0 and left <= travel_ticks
	c.strength = smoothstep(0,.33,c.progress) * (.65+.35*c.progress) if cast else 1.0-smoothstep(0,17,left-travel_ticks)
	if flying:
		c.strength *= smoothstep(0,1,float(left)/travel_ticks)
	elif cards[unit.id].actor.weapon and cards[unit.id].actor.weapon.shape == WeaponDefinition.Shape.BOW:
		cards[unit.id].actor.draw_bow = smoothstep(0,.75,c.progress)
	c.tip = cards[unit.id].actor.weapon_tip()
	for id in action.target_ids:
		if state.units[id].health <= 0:
			continue
		var foot: Vector2 = cards[id].actor.position
		c.targets.append(foot)
		if flying:
			var point: Vector2 = cards[id].actor.chest()
			_shoot(c,foot,point,1.0-float(left)/travel_ticks)
	if c.targets.is_empty():
		return
	charges.append(c)
	var pulse := .9+.1*sin(clock*12)
	_light(c.tip,c.foot,style.tint,style.power*c.strength*pulse*(.55 if cast else .21),268)


func _shoot(c: Charge, destination: Vector2, point: Vector2, progress: float) -> void:
	var shot := Shot.new()
	shot.style = c.style
	var arc := 22.0
	if c.style.motif == &"mortar":
		arc = 155.0
	elif c.style.motif == &"flame":
		arc = lerpf(38.,100.,clampf((destination.y-375.)/90.,0.,1.))
	shot.foot = c.foot.lerp(destination,progress)
	for i in 11:
		var t := maxf(0,progress-i*.024)
		var at := c.tip.lerp(point,t)
		at.y -= arc * 4*t*(1-t)
		shot.trail.append(at)
	shots.append(shot)
	_light(shot.trail[0],shot.foot,c.style.tint,c.style.power*.78,284)


func _light(point: Vector2, foot: Vector2, tint: Color, power: float, radius: float) -> void:
	power *= light_strength
	if power < .015 or lit == MAX_LIGHTS:
		return
	arena.illuminate(lit,point,foot,tint,radius,power)
	# A matching soft light reaches only the cutouts, never the UI or the
	# already-lit viewport. Reuse both lights across casts and restarts.
	if lit == lights.size():
		var light := PointLight2D.new()
		light.texture = $Bursts.halo
		light.range_item_cull_mask = 2
		add_child(light)
		lights.append(light)
	var source := lights[lit]
	source.position = point + $Actors.position
	source.texture_scale = radius*2.0/source.texture.get_width()
	source.color = tint
	source.energy = power*.43
	source.visible = true
	lit += 1


func _under() -> void:
	arena.world.draw_ambient($Ground,clock)
	$Ground.motes(clock,arena.distance,arena.level,arena.world.bank_offset)
	for card in cards:
		if card.unit.health > 0:
			$Ground.footing(card.actor.position,card.unit,clock,card.focused,card.grid)
	for c in charges:
		$Ground.charge_ground(c,clock)
	for p in pulses:
		if effect_scale != 1.0: $Ground.scale_artwork(p.foot,effect_scale)
		$Ground.ripple(p)
	if effect_scale != 1.0: $Ground.scale_artwork(Vector2.ZERO,1.0)
	for card in reviving:
		$Ground.revival_circle(card.actor.position,revival_age,RETURN_LIGHT)


func _over() -> void:
	arena.world.draw_foreground($Bursts,clock)
	for c in charges:
		if effect_scale != 1.0: $Bursts.scale_artwork(c.tip,effect_scale)
		$Bursts.charge(c,clock)
	for shot in shots:
		if effect_scale != 1.0: $Bursts.scale_artwork(shot.trail[0],effect_scale)
		$Bursts.projectile(shot,clock)
	for p in pulses:
		if effect_scale != 1.0: $Bursts.scale_artwork(p.point,effect_scale)
		if p.event.kind == BattleEvent.DEFEAT and p.event.target_id < state.party_size:
			$Bursts.soul(p.point,p.age,SOUL)
		else:
			$Bursts.impact(p,clock)
	if effect_scale != 1.0: $Bursts.scale_artwork(Vector2.ZERO,1.0)
	for card in reviving:
		$Bursts.soul(card.actor.chest(),revival_age,RETURN_LIGHT,true)
	if final_progress < 1.:
		$Bursts.finisher(final_point,final_progress,final_boss)
