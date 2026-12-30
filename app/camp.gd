extends "res://app/screen.gd"

signal confirmed
signal menu
const Rows = preload("res://party/attribute_rows.gd")
const Adventure = preload("res://party/adventure.gd")
var run_state: Adventure
var active: String
var content := Control.new()

func _ready() -> void:
	name = "Camp"
	get_viewport().size_changed.connect(_layout)
	fit_screen(800,1280)
	active = run_state.party.formation[0]
	add_child(content)
	button(self,"Menu","Main menu",Rect2(90,685,170,52),menu.emit)
	button(self,"Continue","Continue to fight %d   →" % (run_state.completed+1),Rect2(925,685,264,52),confirmed.emit,true)
	_layout()


func _layout() -> void:
	fit_screen(800,1280)
	$Menu.position.y = size.y-115
	$Continue.position = Vector2(size.x-355,size.y-115)
	_refresh()


func _draw() -> void:
	box(0,0,size.x,size.y,Color("0b1220"))
	label(90,80,"ADVENTURE    /    %d VICTORIES     ·     LEVEL %d" % [run_state.completed,run_state.party.level],16,GOLD)
	label(90,139,"Final preparation" if Adventure.TABLE.preparation_camp(run_state.completed) else "Party camp",44,IVORY,true)
	label(90,177,"Everyone is back at full health and energy. Cooldowns cleared. Adrenaline reset.",18,MINT)
	draw_style_box(frame(PANEL,EDGE),Rect2(90,282,size.x-180,size.y-430))
	label(123,333,"Attributes",24,IVORY,true)
	label(592+(size.x-1280)*.33,333,"Skill effects",24,IVORY,true)
	label(123,595,"Refund ranks freely or save points for later.",15,MUTED)
	label(123,620,"Blue attributes come from your secondary.",15,BLUE)


func _pick(hero: String) -> void:
	active = hero
	_refresh()


func _adjust(key: String, step: int) -> void:
	if run_state.party.builds[active].adjust(key,step):
		_refresh()


func _refresh() -> void:
	for node in content.get_children():
		content.remove_child(node)
		node.queue_free()
	var party := run_state.party
	for i in party.formation.size():
		var hero := party.formation[i]
		var text := "%s    ·    %d points left" % [party.hero_name(hero),party.builds[hero].remaining()]
		var tab := button(content,hero,text,Rect2(90+i*(size.x-170)/3,206,(size.x-170)/3-10,56),_pick.bind(hero))
		style(tab,false,hero == active)
	var build := party.builds[active]
	Rows.draw_rows(self,content,build,Vector2(123,364),_adjust,(size.x-1280)*.33)
	var picker := preload("res://party/passive_picker.gd").new(party, active, _refresh)
	caption(content, "Passive", Rect2(123, 503, 82, 34), GOLD, 16)
	picker.position = Vector2(205, 503)
	picker.size = Vector2(307 + (size.x-1280)*.33, 34)
	style(picker)
	content.add_child(picker)
	var selected_passive := party.equipped_passive(active)
	var explanation := caption(content, selected_passive.describe() if selected_passive else "No passive equipped.", Rect2(123, 538, 405 + (size.x-1280)*.33, 42), MINT, 13)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var y := 360
	var left := 592+(size.x-1280)*.33
	for id in party.rules:
		var skill := build.tuned(party.rules[id].skill)
		if not skill.scaling_description().is_empty() and not skill.requirement(build.primary,build.secondary,build.equipped):
			var equipped: bool = id in party.bars[active]
			caption(content,skill.title,Rect2(left,y,169,26),IVORY if equipped else MUTED,14)
			caption(content,Rows.description(skill),Rect2(left+170,y,size.x-left-280,26),GOLD,14)
			y += 27
