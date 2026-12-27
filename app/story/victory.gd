extends "res://app/screen.gd"

@onready var feedback := get_node("/root/Feedback")

## A replayable summary. All gains were committed by Campaign.resolve.
signal continued
const Campaign = preload("res://story/campaign.gd")
const Progression = Campaign.Progression
const TABLE = Campaign.Setup.TABLE
const Actor = preload("res://combat/view/pixel_actor.gd")
const ContinueButton = preload("res://app/continue_button.gd")
const CONTINUE_SECONDS := 5.0
const ROW := 86.0
const WIDTH := 826.0
const FILL_SECONDS := 1.05
const STAGGER := 0.13

var report: Dictionary
var portraits := []
var elapsed := 0.0
var recap_elapsed := 0.0
var finished := false
var next: Button
var skip: Button
var origin := Vector2.ZERO
var height := 0.0

func setup(game: Campaign) -> void:
	report = game.victory
	height = 227 + ROW*report.members.size()
	for member in report.members:
		var template: CombatantDefinition = game.templates[member.job]
		var actor := Actor.new()
		actor.profile = template.appearance
		actor.weapon = template.equipment
		actor.scale = Vector2.ONE*0.43
		add_child(actor)
		portraits.append(actor)

func _ready() -> void:
	name = "Victory"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_layout)
	var timed: bool = report.wave < report.count
	next = ContinueButton.new() if timed else Button.new()
	next.name = "Continue"
	next.text = "Continue   ·   Fight %d of %d" % [report.wave+1,report.count] if timed else "Return to village"
	next.size = Vector2(326,46)
	next.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	if not timed:
		style(next,true)
	next.pressed.connect(continued.emit)
	add_child(next)
	skip = button(self,"Skip","Show rewards",Rect2(0,0,165,44),finish)
	_layout()
	_update_portraits()
	if next is ContinueButton:
		next.start(CONTINUE_SECONDS-recap_elapsed,true)

func _layout() -> void:
	fit_screen(800,1280)
	origin = ((size-Vector2(WIDTH,height))*0.5).round()
	next.position = origin + Vector2(WIDTH-354,height-67)
	skip.position = origin + Vector2(28,height-66)
	for i in portraits.size():
		portraits[i].position = origin + Vector2(70,207+ROW*i)

func _process(delta: float) -> void:
	var previous := elapsed
	elapsed += delta
	if previous < .34 and elapsed >= .34 and report.gold > 0:
		feedback.play("gold")
	if previous < .9 and elapsed >= .9:
		feedback.play("xp")
	if previous < 1.95 and elapsed >= 1.95 and report.members.any(func(m): return m.after > m.before):
		feedback.play("level")
	if elapsed >= 0.9 + STAGGER*(portraits.size()-1) + FILL_SECONDS + 0.65:
		finish()
	else:
		_update_portraits()
		queue_redraw()

func finish() -> void:
	if finished:
		return
	finished = true
	if report.recruit:
		feedback.play("recruit")
	elapsed = 4.0
	set_process(false)
	skip.hide()
	_update_portraits()
	queue_redraw()

func _update_portraits() -> void:
	for i in portraits.size():
		var actor: Node2D = portraits[i]
		actor.modulate.a = smoothstep(0.48,0.74,elapsed-i*STAGGER)
		actor.clock = elapsed
		actor.queue_redraw()

func _draw() -> void:
	box(0,68,size.x,size.y-168,Color("050b16",0.58*smoothstep(0.0,0.32,elapsed)))
	draw_set_transform(origin)
	draw_style_box(frame(Color("0c192bf9"),Color("a58555"),12),Rect2(0,0,WIDTH,height))
	var reveal := smoothstep(0.0,0.4,elapsed)
	var span := 187*reveal
	for direction in [-1,1]:
		var tip: float = WIDTH/2+direction*(144+span)
		var edge: float = WIDTH/2+direction*144
		draw_line(Vector2(edge,52),Vector2(tip,52),Color(GOLD,0.7),1.5)
		diamond(tip,52,5,GOLD)
	label(0,68-14*(1-reveal),"Victory",44,Color(GOLD,reveal),true,WIDTH,HORIZONTAL_ALIGNMENT_CENTER)
	label(0,97,report.title.to_upper()+"   ·   FIGHT %d / %d" % [report.wave,report.count],13,MUTED,false,WIDTH,HORIZONTAL_ALIGNMENT_CENTER)
	var coins := smoothstep(0.34,1.0,elapsed)
	var amount := roundi(report.gold*coins)
	_gold(Vector2(321,122),coins)
	label(342,130,"+%d gold" % amount,21,GOLD,true)
	label(467,128,"%d total" % [report.wallet+amount],16,IVORY)
	for i in report.members.size():
		_member(report.members[i],i)
	if finished:
		var note := "Rewards saved"
		if report.recruit:
			note = report.recruit+" joined your party"
		elif report.members.any(func(m): return m.after > m.before):
			note = "Spend new points in Party  ›  Attributes"
		label(30,height-38,note,16,MINT)

func _gold(center: Vector2, progress: float) -> void:
	for i in 3:
		var p := clampf(progress*1.5-i*0.25,0,1)
		if p > 0:
			var at := center+Vector2(0,6-i*5-25*(1-p))
			draw_set_transform(origin+at,0,Vector2(1,0.55))
			draw_circle(Vector2.ZERO,12,Color("b67428"))
			draw_circle(Vector2(0,-4),12,GOLD)
			draw_circle(Vector2(0,-4),8,Color("d29842"))
	draw_set_transform(origin)

func _member(member: Dictionary, index: int) -> void:
	var y := 147 + ROW*index
	var time := elapsed-0.9-STAGGER*index
	var p := clampf(time/FILL_SECONDS,0.0,1.0)
	var total := int(member.start)+floori(member.gain*p)
	var level := Progression.level(total)
	var leveled: bool = level > member.before
	var edge := Color("30445b")
	var accent := MINT
	var flash := 0.0
	if leveled:
		accent = GOLD
		edge = Color("a78448")
		var boundary := Progression.start_xp(level)
		var age: float = time - FILL_SECONDS*(boundary-member.start)/float(member.gain)
		flash = 1.0-smoothstep(0,0.6,age)
	var rect := Rect2(25,y,WIDTH-50,ROW-7)
	draw_style_box(frame(Color("14273d").lerp(Color("59462d"),flash),edge,7),rect)
	var bar := Rect2(281,y+47,299,10)
	var current := total-Progression.start_xp(level)
	var capped := level == TABLE.max_level
	var fraction := 1.0 if capped else float(current)/Progression.needed(level)
	draw_rect(bar,Color("07111f"))
	var fill := bar
	fill.size.x *= fraction
	draw_rect(fill,accent)
	if p>0 and p<1 and fill.size.x>2:
		box(fill.end.x-2,bar.position.y-2,3,14,IVORY)
	if leveled:
		_level_effect(Vector2(70,y+40),flash)
	label(126,y+34,member.name,21,IVORY,true)
	var level_text := "Lv %d → %d" % [member.before,level] if leveled else "Lv %d" % level
	label(126,y+58,level_text,15,accent)
	label(281,y+32,"+%d XP" % floori(member.gain*p),16,accent)
	if member.bonus:
		label(360,y+32,"+%d bonus" % member.bonus,12,BLUE)
	label(448,y+32,Progression.progress(total),14,MUTED,false,132,HORIZONTAL_ALIGNMENT_RIGHT)
	if leveled:
		var points: int = TABLE.budgets[level-1]-TABLE.budgets[member.before-1]
		label(598,y+33-5*flash,"LEVEL UP",16,GOLD,false,192,HORIZONTAL_ALIGNMENT_CENTER)
		label(593,y+58,"+%d HP   ·   +%d pts" % [(level-member.before)*TABLE.health_gain,points],15,IVORY,false,202,HORIZONTAL_ALIGNMENT_CENTER)

func _level_effect(center: Vector2, flash: float) -> void:
	if flash < 0.12:
		return
	for i in 5:
		var offset := (i-2)*11
		var beam := (46+12*(i%2))*flash
		box(center.x+offset-5,center.y+29-beam,10,beam,Color(GOLD,0.23*flash))
	draw_circle(center,34+8*flash,Color(GOLD,0.3*flash))
	for i in 12:
		var angle := TAU*i/12
		var at := center+Vector2.from_angle(angle)*(32+28*(1-flash))
		diamond(at.x,at.y,4*flash,Color(GOLD,flash))
