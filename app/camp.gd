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
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	active = run_state.party.formation[0]
	add_child(content)
	button(self,"Menu","Main menu",Rect2(90,685,170,52),menu.emit)
	button(self,"Continue","Continue to fight %d   →" % (run_state.completed+1),Rect2(925,685,264,52),confirmed.emit,true)
	_refresh()


func _draw() -> void:
	box(0,0,1280,800,Color("0b1220"))
	label(90,80,"ADVENTURE    /    %d VICTORIES     ·     LEVEL %d" % [run_state.completed,run_state.party.level],16,GOLD)
	label(90,139,"Final preparation" if run_state.completed == 76 else "Party camp",44,IVORY,true)
	label(90,177,"Everyone is back at full health and energy. Cooldowns cleared. Adrenaline reset.",18,MINT)
	draw_style_box(frame(PANEL,EDGE),Rect2(90,282,1100,370))
	label(123,333,"Attributes",24,IVORY,true)
	label(592,333,"Skill effects",24,IVORY,true)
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
		var text := "%s    ·    %d points left" % [hero,party.builds[hero].remaining()]
		var tab := button(content,hero,text,Rect2(90+i*370,206,360,56),_pick.bind(hero))
		style(tab,false,hero == active)
	var build := party.builds[active]
	Rows.draw_rows(self,content,build,Vector2(123,364),_adjust)
	var y := 360
	for id in party.rules:
		var skill := build.tuned(party.rules[id].skill)
		var relevant := false
		for weights in skill.scaling.values():
			for key in weights:
				if key in build.attributes():
					relevant = true
		if relevant and not skill.requirement(build.primary,build.secondary,build.weapon_source.weapon):
			var equipped: bool = id in party.bars[active]
			caption(content,skill.title,Rect2(592,y,149,26),IVORY if equipped else MUTED,14)
			caption(content,Rows.description(skill),Rect2(740,y,433,26),GOLD,14)
			y += 27
