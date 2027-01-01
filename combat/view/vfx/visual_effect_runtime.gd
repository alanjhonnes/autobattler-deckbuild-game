@tool
class_name VisualEffectRuntime
extends RefCounted

## All mutable presentation state is local to a view. Never write to a shared phase.
class Lamp:
	var point: Vector2
	var foot: Vector2
	var tint: Color
	var energy: float
	var radius: float
	var priority: int
	var order: int

var budget: VisualEffectBudget = preload("res://content/vfx/budget.tres")
var clock := 0.0
var art_scale := 1.0
var disabled := PackedStringArray()
var solo: VisualComponent
var lamps: Array[Lamp] = []
var lit := 0
var particles := 0
var trails := 0
var impacts := 0
var suppressed := 0
var allocated := 0
var reused := 0
# Keep trail buffers with their projectile contexts.
var _free := [[],[],[],[]]

func take(phase: VisualEffectContext.Phase) -> VisualEffectContext:
	var ctx: VisualEffectContext
	if _free[phase].is_empty():
		allocated += 1
		ctx = VisualEffectContext.new()
	else:
		reused += 1
		ctx = _free[phase].pop_back()
	ctx.phase = phase
	return ctx

func release(ctx: VisualEffectContext) -> void:
	ctx.reset()
	if _free[ctx.phase].size() < 512: _free[ctx.phase].append(ctx)

func clear(items: Array[VisualEffectContext]) -> void:
	for i in range(items.size()-1,-1,-1): release(items[i])
	items.clear()

func begin(time: float, factor: float) -> void:
	clock = time
	art_scale = factor
	particles = 0
	trails = 0
	impacts = 0
	suppressed = 0
	lit = 0

func enabled(part: VisualComponent) -> bool:
	return not solo or solo == part

func reserve(count: int) -> int:
	var granted := clampi(count,0,maxi(0,budget.particles-particles))
	suppressed += count-granted
	particles += granted
	return granted

func prepare(ctx: VisualEffectContext) -> void:
	if "lights" in disabled or ctx.simple: return
	_prepare(ctx,ctx.profile)
	if ctx.overlays.is_empty(): return
	var color := ctx.tint
	var power := ctx.power
	for overlay in ctx.overlays:
		ctx.tint = overlay.tint
		ctx.power = overlay.power
		_prepare(ctx,ctx.phase_for(overlay))
	ctx.power = power
	ctx.tint = color

func _prepare(ctx: VisualEffectContext, phase: VisualPhase) -> void:
	if not phase: return
	for part in phase.components:
		if not part is LightEffect or not enabled(part): continue
		var t := part.progress(ctx)
		if t >= 0: part.prepare(self,ctx,t)

## A tiny ordered queue shared by ground and actor lighting. Priority first,
## then brightness, then activation order. Never allocate rejected candidates.
func offer(at: Vector2, foot: Vector2, shade: Color, energy: float, radius: float, priority: int, order: int) -> void:
	if energy < .015 or "lights" in disabled: return
	var index := lit
	while index > 0:
		var prev := lamps[index-1]
		if prev.priority > priority: break
		if prev.priority == priority and (prev.energy > energy or (prev.energy == energy and prev.order <= order)): break
		index -= 1
	var limit := clampi(budget.lights,0,8)
	if index >= limit: return
	if lit < limit:
		if lit == lamps.size(): lamps.append(Lamp.new())
		lit += 1
	var lamp := lamps[lit-1]
	for i in range(lit-1,index,-1): lamps[i] = lamps[i-1]
	lamps[index] = lamp
	lamp.priority = priority
	lamp.order = order
	lamp.energy = energy
	lamp.point = at
	lamp.foot = foot
	lamp.radius = radius
	lamp.tint = Color(shade,1)
