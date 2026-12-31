extends Node2D

## Original silhouettes, drawn in local pixel coordinates facing right.
const OUT := Color("090e1e")
const STEEL := Color("798dae")
const LIGHT := Color("d4e1ed")
const DARK := Color("374566")
const GOLD := Color("e6ad56")
const RED := Color("ba4151")
const MINT := Color("60dab9")

var enemy := false
var profile: ActorProfile = ActorProfile.new()
var weapon: WeaponDefinition
var lunge := 0.0
var clock := 0.0
var stride := 0.0
var walking := false
var alive := true
var swing := 0.0
var lean := 0.0
var draw_bow := 0.0
var on_water := false
var reflecting := false
var dissolve := 1.0
const GRIP := Vector2(12,-15)
const REFLECTION := Transform2D(Vector2.RIGHT,Vector2(0,-.48),Vector2(0,3))


func combat_pose(recovery: float, windup: float, push: float) -> void:
	var melee := not (weapon and weapon.ranged) and not profile.ranged
	lunge = roundf((32*recovery-7*windup if melee else -6*recovery)-push*8)
	swing = (1.04*recovery-.35*windup) if melee else 0.0
	lean = (.084*recovery-.048*windup if melee else -.052*recovery)-.113*push


func _lift() -> int:
	return -roundi(absf(sin(stride))) if walking else roundi(sin(clock*3 + position.x))


func chest() -> Vector2:
	var height := profile.chest_height
	return position + Vector2(0,-height)*scale


func _feet() -> Transform2D:
	var pixels := profile.pixel_size
	var dir := -1 if enemy or profile.reverse else 1
	return Transform2D(Vector2(dir*pixels,0),Vector2(0,pixels),Vector2(dir*lunge,0))


func _body() -> Transform2D:
	return _feet() * Transform2D(lean,Vector2(0,_lift()))


func _grip() -> Transform2D:
	return Transform2D(swing,GRIP-GRIP.rotated(swing))


func _pose(pose: Transform2D) -> void:
	draw_set_transform_matrix(REFLECTION * pose if reflecting else pose)


func weapon_grip() -> Vector2:
	return position + (_body()*GRIP)*scale

func weapon_tip() -> Vector2:
	var tip := weapon.tip if weapon else Vector2(19,-34)
	if weapon and weapon.shape == WeaponDefinition.Shape.BOW:
		tip.x -= roundi(6*draw_bow)
	if profile.weapon_tip != Vector2.ZERO and (weapon == null or weapon.shape == WeaponDefinition.Shape.NONE): tip = profile.weapon_tip
	if not enemy or (weapon and weapon.shape != WeaponDefinition.Shape.NONE):
		tip = _grip()*tip
	return position + (_body()*tip)*scale


func block(x: int, y: int, w: int, h: int, color: Color) -> void:
	if reflecting:
		var fade := clampf(1.0 + y/32.0,0,1)
		if fade <= .01:
			return
		var wave := sin(y*2.17+clock*5.6)
		x += roundi(wave*.9)
		color = Color(color.lerp(Color("356496"),.28),(.13+.055*wave)*fade)
	elif not alive:
		# Scatter the original pixels up and out from the defeated silhouette.
		var key := sin(x*113.0+y*47.0+h*31.0)
		if .5+.5*key < dissolve:
			return
		x += roundi(sin(key*34)*dissolve*8)
		y -= roundi((1+key)*dissolve*8)
		color = Color(color.lightened(.44*dissolve),1.0-dissolve)
	draw_rect(Rect2(x,y,w,h),color)


func armor(x: int, y: int, w: int, h: int, color: Color) -> void:
	block(x-1,y-1,w+2,h+2,OUT)
	block(x,y,w,h,color)
	block(x,y,w,1,color.lightened(0.38))
	block(x,y+h-2,w,2,color.darkened(0.35))
	if w >= 5 and h >= 5:
		block(x,y+1,1,h-2,color.darkened(.22))
		block(x+w-1,y+1,1,h-3,color.lightened(.24))
		block(x+w-3,y,2,1,color.lightened(.68))
		block(x,y+h-1,1,1,OUT)
		block(x+w-1,y+h-1,1,1,OUT)


func _draw() -> void:
	if not alive and dissolve >= 1:
		return
	if on_water and alive:
		reflecting = true
		_sprite()
		reflecting = false
	draw_set_transform(_feet().origin,0,Vector2(1,0.24))
	var radius := profile.shadow_radius
	var shade := 1.0 if alive else 1.0-dissolve
	for i in 5:
		draw_circle(Vector2(0,5),radius+10-i*5,Color("03091a",.22*shade))
	draw_circle(Vector2.ZERO,radius*.6,Color("020616",.4*shade))
	_sprite()


func _sprite() -> void:
	_pose(_feet())
	for side in [-1,1]:
		var step_x := roundi(side * 4.0 * sin(stride)) if walking else 0
		var step_y := roundi(2 * maxf(0, side * cos(stride))) if walking else 0
		var foot: int = side*4-3+step_x
		armor(foot,-9-step_y,5,7,DARK)
		block(foot,-3-step_y,7,3,OUT)
		block(foot+1,-3-step_y,5,1,STEEL)
	_pose(_body())
	if profile.shape == ActorProfile.Shape.BOMBARDIER:
		_bombardier()
	elif profile.shape == ActorProfile.Shape.BURROWER:
		_burrower()
	elif profile.shape == ActorProfile.Shape.ESCORT:
		_escort()
	elif profile.shape == ActorProfile.Shape.RANGER:
		_ranger()
	elif profile.shape == ActorProfile.Shape.CLERIC:
		_cleric()
	elif profile.shape == ActorProfile.Shape.WARDEN:
		_warden()
	elif profile.shape == ActorProfile.Shape.PALADIN:
		_paladin()
	elif profile.shape == ActorProfile.Shape.SORCERER:
		_sorcerer()
	elif profile.shape == ActorProfile.Shape.WARLOCK:
		_warlock()
	else:
		_warrior()

	if profile.shape >= ActorProfile.Shape.WARDEN and profile.shape <= ActorProfile.Shape.BURROWER and weapon and weapon.shape != WeaponDefinition.Shape.NONE:
		_held_weapon(WeaponDefinition.Shape.NONE)


func _paladin() -> void:
	var ivory := Color("fff1cf")
	var bronze := Color("a96131")
	# Scalloped cape and swept crest sit behind the plate.
	for i in 19:
		var x := -8-i/3+roundi(sin(clock*3+i*.22))
		block(x-1,-22+i,11,2,OUT)
		block(x,-22+i,9,1,RED if i<17 else GOLD)
		block(x+3,-22+i,3,1,Color("882541"))
	armor(-7,-20,15,13,STEEL)
	armor(-6,-19,13,8,ivory)
	block(-5,-10,13,2,bronze)
	armor(-2,-12,5,8,RED)
	block(0,-12,1,7,GOLD)
	armor(-9,-10,6,6,LIGHT)
	armor(4,-10,5,6,LIGHT)
	armor(-6,-31,13,11,ivory)
	armor(-4,-29,12,6,DARK)
	block(-3,-27,11,2,OUT)
	block(3,-30,2,10,GOLD)
	block(-5,-30,12,1,GOLD)
	block(-1,-27,3,1,Color("6eeaff"))
	block(6,-27,2,1,Color("6eeaff"))
	armor(-4,-34,7,3,GOLD)
	armor(-10,-36,11,3,RED)
	block(-12,-35,4,6,RED)
	for x in [-12,6]:
		armor(x,-22,7,6,GOLD)
		block(x+1,-21,5,3,ivory)
	armor(-10,-16,5,5,STEEL)
	block(-4,-18,9,2,GOLD)
	block(0,-20,2,7,GOLD)
	_held_weapon(WeaponDefinition.Shape.HAMMER)


func _robes(cloth: Color, trim: Color) -> void:
	for i in 18:
		var w := 5+i/3
		block(-w-1,-21+i,2*w+2,1,OUT)
		block(-w,-21+i,2*w,1,cloth if i<16 else trim)
		block(-w+2,-21+i,3,1,cloth.darkened(.38))
		block(1,-21+i,2,1,trim)
		block(4,-21+i,1,1,cloth.lightened(.35))
	armor(-6,-13,13,3,trim)
	armor(-10,-19,6,9,cloth)
	armor(6,-18,7,5,cloth)
	block(-10,-12,6,1,trim)
	block(-9,-10,4,2,LIGHT)


func _sorcerer() -> void:
	var blue := Color("3454b7")
	var azure := Color("7ee9ff")
	_robes(blue,GOLD)
	armor(-9,-22,18,5,blue.lightened(.22))
	armor(-6,-29,12,8,Color("ebad84"))
	block(-6,-28,4,10,LIGHT)
	block(-3,-27,3,3,LIGHT)
	block(0,-25,2,2,OUT)
	block(5,-25,2,2,OUT)
	# Crooked hat, gold brim and a suspended blue jewel.
	for i in 10:
		var x := -7+i/2
		block(x-1,-37+i,5+i,1,OUT)
		block(x,-37+i,3+i,1,blue if i<7 else GOLD)
	armor(-12,-29,22,3,blue)
	block(-10,-27,18,1,GOLD)
	armor(-5,-31,4,4,azure)
	for i in 4:
		var phase := clock*1.8+i*1.57
		block(-14+roundi(sin(phase)*2),-17+roundi(cos(phase)*10),1+i%2,2,azure)
	_held_weapon(WeaponDefinition.Shape.STAFF)


func _warlock() -> void:
	var plum := Color("673798")
	var violet := Color("ba80ff")
	_robes(plum,Color("30234f"))
	for i in 5:
		var x := -10+4*i
		block(x,-6,3,3+i%2,violet)
		block(x+1,-6,1,2,OUT)
	armor(-9,-30,17,10,plum)
	armor(-6,-33,12,4,plum)
	block(-4,-35,7,3,plum)
	block(-5,-29,11,8,OUT)
	block(-2,-30,6,2,OUT)
	for x in [-3,3]:
		block(x,-26,3,2,MINT)
		block(x+1,-26,1,1,LIGHT)
	for i in 5:
		block(-8-i,-24-i,3,5,plum)
		block(6+i,-24-i,3,5,plum)
	armor(-7,-21,14,4,violet)
	armor(-2,-20,5,5,plum)
	block(-1,-19,3,3,MINT)
	block(0,-16,1,6,violet)
	for i in 3:
		var rise := fposmod(clock*6+i*4,12.)
		block(-14+roundi(sin(rise)), -9-roundi(rise),2,3,MINT)
	_held_weapon(WeaponDefinition.Shape.WAND)


func _cleric() -> void:
	var silk := Color("fff3d5")
	var blue := Color("4c88c5")
	for i in 16:
		var w := 5+i/3
		block(-w-1,-20+i,2*w+2,1,OUT)
		block(-w,-20+i,2*w,1,silk if i < 14 else GOLD)
		block(-w,-20+i,w-3,1,blue)
		block(1,-20+i,3,1,blue)
		block(2,-20+i,1,1,GOLD)
	armor(-8,-22,16,5,blue)
	armor(-7,-29,14,8,silk)
	block(-5,-32,10,3,LIGHT)
	block(-3,-33,7,2,silk)
	block(-3,-28,10,6,OUT)
	block(-1,-26,2,2,MINT)
	block(4,-26,2,2,MINT)
	block(1,-32,2,5,GOLD)
	block(-1,-31,6,1,GOLD)
	armor(-9,-17,5,6,silk)
	armor(6,-17,7,4,silk)
	_held_weapon(WeaponDefinition.Shape.SCEPTER)


func _held_weapon(default_type: WeaponDefinition.Shape) -> void:
	_pose(_body()*_grip())
	match weapon.shape if weapon else default_type:
		WeaponDefinition.Shape.SWORD:
			_sword()
		WeaponDefinition.Shape.BOW:
			_bow()
		WeaponDefinition.Shape.SCEPTER:
			_scepter()
		WeaponDefinition.Shape.HAMMER:
			armor(12,-29,3,24,Color("925135"))
			armor(5,-31,17,8,STEEL)
			armor(4,-32,4,10,LIGHT)
			armor(19,-32,4,10,LIGHT)
			block(12,-31,3,8,GOLD)
			armor(11,-17,5,4,DARK)
		WeaponDefinition.Shape.STAFF:
			armor(12,-30,3,27,Color("934431"))
			for x in [8,16]:
				armor(x,-31,3,7,GOLD)
			armor(11,-33,5,7,Color("ff6936"))
			block(12,-32,2,4,Color("fff3aa"))
			armor(11,-17,5,4,DARK)
		WeaponDefinition.Shape.WAND:
			for i in 11:
				block(10+i,-15-i,4,3,OUT)
				block(11+i,-15-i,2,2,GOLD)
			armor(18,-28,5,5,Color("ba6aff"))
			block(20,-27,2,2,LIGHT)
			armor(10,-17,4,4,DARK)
	_pose(_body())


func _scepter() -> void:
	block(12,-26,3,23,OUT)
	block(13,-26,1,22,GOLD)
	armor(10,-25,7,3,GOLD)
	for dx in [9,16]:
		block(dx,-30,2,6,GOLD)
	armor(12,-30,3,4,Color("6de7ff"))
	block(13,-29,1,2,Color.WHITE)
	armor(11,-17,4,4,GOLD)


func _warrior() -> void:
	for j in 15:
		block(-7-j/2,-21+j,9,1,Color("762843"))
		block(-7-j/2,-21+j,2,1,RED)
	armor(-6,-21,12,13,STEEL)
	block(-5,-13,11,3,OUT)
	block(1,-13,3,3,GOLD)
	armor(-5,-29,11,9,STEEL)
	block(-3,-31,7,2,LIGHT)
	block(-1,-29,2,9,LIGHT)
	block(0,-26,7,3,OUT)
	block(3,-26,3,1,Color("88ebff"))
	block(4,-23,1,3,OUT)
	block(-2,-34,4,5,RED)
	block(-8,-35,9,3,RED)
	block(-11,-34,5,4,RED)
	block(-12,-31,3,4,Color("802342"))
	block(-7,-21,13,2,RED)
	armor(-9,-21,8,6,LIGHT)
	armor(5,-18,6,4,STEEL)
	_held_weapon(WeaponDefinition.Shape.SWORD)
	armor(-9,-16,6,7,DARK)
	block(-9,-14,6,1,GOLD)


func _sword() -> void:
	for i in 15:
		var x := 11+i/2
		block(x-1,-19-i,5,1,OUT)
		block(x,-19-i,3,1,STEEL)
		block(x,-19-i,1,1,LIGHT)
	block(19,-35,1,3,LIGHT)
	block(8,-19,10,2,GOLD)
	armor(9,-17,4,4,DARK)


func _ranger() -> void:
	for i in 4:
		block(-10-i,-25+i*2,2,13,Color("bc8558"))
		block(-10-i,-26+i*2,2,3,LIGHT)
	for j in 18:
		block(-6-j/2,-22+j,10,1,Color("164251"))
		block(-6-j/2,-22+j,2,1,Color("33847d"))
	armor(-6,-20,12,11,Color("29746a"))
	block(-5,-13,11,2,Color("69412e"))
	block(2,-13,2,2,GOLD)
	armor(-6,-29,12,10,Color("268276"))
	block(-4,-31,7,2,MINT)
	block(-9,-30,6,3,Color("256365"))
	block(-2,-27,9,6,OUT)
	block(0,-25,2,1,MINT)
	block(4,-25,2,1,MINT)
	block(-6,-21,12,3,MINT)
	armor(4,-19,9,4,Color("357475"))
	armor(-7,-18,5,6,Color("754736"))
	_held_weapon(WeaponDefinition.Shape.BOW)


func _bow() -> void:
	var pull := roundi(draw_bow*6)
	for j in 23:
		var x := 16 - roundi(pow(absf(j-11)/11.0,2)*6)
		block(x-1,-28+j,3,2,OUT)
		block(x,-28+j,1,1,GOLD)
		block(10-roundi((5+pull)*(1-absf(j-11)/11)),-28+j,1,1,STEEL)
	block(4-pull,-17,16,1,LIGHT)
	block(19-pull,-18,2,3,MINT)
	block(21-pull,-17,1,1,LIGHT)
	block(4-pull,-18,3,1,RED)
	block(4-pull,-16,3,1,RED)


func _warden() -> void:
	var violet := Color("9456c6")
	for i in 18:
		block(-9-i/3,-22+i,17+i/3,1,Color("301e4d"))
		block(-9-i/3,-22+i,2,1,violet)
	armor(-8,-23,16,14,DARK)
	for i in 4:
		block(-6+i,-20+i*2,12-i*2,1,STEEL)
	block(-1,-20,4,5,Color("d275ff"))
	block(0,-19,2,3,LIGHT)
	armor(-6,-31,12,10,DARK)
	block(-4,-29,10,6,OUT)
	block(-2,-27,3,1,Color("fc83ff"))
	block(4,-27,2,1,Color("fc83ff"))
	block(2,-32,1,10,GOLD)
	for side in [-1,1]:
		for i in 10:
			block(side*(4+i/2)-1,-29-i,3 if i<7 else 2,1,GOLD if i>5 else STEEL)
		armor(side*9-4,-24,8,6,DARK)
		block(side*9-3,-24,6,1,GOLD)
		armor(side*10-3,-17,6,8,Color("3d3861"))
	if weapon == null or weapon.shape == WeaponDefinition.Shape.NONE:
		block(14,-33,3,33,OUT)
		block(15,-33,1,31,GOLD)
		block(12,-17,6,4,STEEL)
		for i in 9:
			block(10-i/3,-34+i,12+i/2,1,DARK)
			block(20+i/3,-34+i,2,1,LIGHT)
			block(10-i/3,-34+i,1,1,violet)
		block(14,-34,3,10,GOLD)
		block(14,-31,3,4,Color("de86ff"))


func _escort() -> void:
	armor(-7,-22,14,15,Color("773c7a"))
	armor(-6,-30,12,10,DARK)
	block(-3,-28,10,5,OUT)
	block(0,-26,6,1,RED)
	armor(-9,-20,6,9,STEEL)
	armor(2,-20,12,15,DARK)
	block(3,-19,10,12,Color("773c7a"))
	block(7,-19,2,12,GOLD)
	block(3,-14,10,2,GOLD)
	if weapon == null or weapon.shape == WeaponDefinition.Shape.NONE:
		block(16,-29,2,28,OUT)
		block(16,-32,2,7,LIGHT)
		block(15,-30,4,4,STEEL)


func _bombardier() -> void:
	armor(-12,-24,9,18,Color("904060"))
	armor(-8,-21,16,14,Color("ac503d"))
	armor(-7,-30,15,10,Color("734368"))
	armor(-4,-33,9,4,GOLD)
	block(-4,-28,12,6,OUT)
	for x in [-3,3]:
		block(x,-27,4,4,GOLD)
		block(x+1,-26,2,2,RED)
	armor(-10,-18,7,9,DARK)
	if weapon == null or weapon.shape == WeaponDefinition.Shape.NONE:
		armor(2,-17,14,10,STEEL)
		armor(11,-19,8,14,DARK)
		block(16,-17,3,10,GOLD)
		block(12,-15,3,6,OUT)
	else:
		armor(5,-18,6,4,STEEL)
	block(-10,-28,2,5,GOLD)
	block(-11,-30,4,3,RED)


func _burrower() -> void:
	for i in 4:
		armor(-14+i*5,-13-i*2,7,10+i*2,Color("37755d"))
		block(-13+i*5,-14-i*2,4,2,MINT)
	armor(2,-20,12,14,Color("6a497e"))
	block(4,-16,11,8,OUT)
	block(6,-15,3,2,Color("ceff58"))
	block(12,-15,2,2,Color("ceff58"))
	for x in [6,11]:
		block(x,-10,2,6,LIGHT)
	for x in [-10,-3,4]:
		armor(x,-6,5,5,DARK)
		block(x+4,-4,3,2,GOLD)
