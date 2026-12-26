extends "res://app/expedition/screen.gd"

func build() -> void:
	if game.blocked or flow.failure:
		_error()
		return
	if game.phase=="setup":
		_collection()
		return
	var won := game.phase=="victory"
	backdrop(0.42)
	header("Expedition complete" if won else "Expedition lost","Legacy" if won else "Threat","HOLLOW CROSSING")
	var width := minf(span,1160)
	var h := minf(height,740)
	var x := (size.x-width)/2
	var y := TOP+(height-h)/2
	var w := (width-GAP)/2
	var panel := plate(self,Rect2(x,y,w,h),BRASS if won else RIM)
	var right_panel := plate(self,Rect2(x+w+GAP,y,w,h))
	var art_h := h-395
	var art := landscape(panel,Rect2(1,1,w-2,art_h),(art_h-15)/276,0.52,art_h-24)
	if not won:
		art.modulate = Color("c68899")
	fade(panel,Rect2(1,art_h-118,w-2,120),[Color(SURFACE,0),SURFACE])
	centered(panel,"The Heart falls" if won else "The party has fallen",Rect2(PAD,art_h-26,w-2*PAD,56),PAPER,34,true)
	var place_name := game.world.title(game.node)
	var note := game.message if won and game.message!="Complete" else "Defeated at " + place_name
	if won and game.message=="Complete":
		note = "All starting options unlocked"
	centered(panel,note,Rect2(PAD,art_h+34,w-2*PAD,30),MINT if won else ROSE,16)
	rule(panel,art_h+92)
	var labels := ["Party level","Guardians defeated","Threat","World seed"]
	var values := [str(game.final_level),str(game.guardians),"%d / %d" % [game.threat,game.world.limit],str(game.world.world_seed)]
	for i in values.size():
		var line := Rect2(PAD+14,art_h+105+39*i,w-2*PAD-28,38)
		caption(panel,labels[i],line,SUBTLE,16)
		ending(panel,values[i],line,PAPER,17)
	rule(panel,h-116)
	centered(panel,"%s   ·   %d nodes   ·   %d challenges" % [World.DIFFICULTY[game.world.difficulty],game.world.boss,game.world.mods.size()],Rect2(PAD,h-95,w-2*PAD,50),GOLD,16)
	section(right_panel,"Your legacy",20,str(game.profile.size()))
	paragraph(right_panel,"Discoveries and completed milestones carry over. Your next expedition begins with a fresh party.",Rect2(PAD,68,w-2*PAD,72))
	rule(right_panel,143)
	legacy_list(right_panel,Rect2(PAD,162,w-2*PAD,h-276))
	rule(right_panel,h-91)
	action(right_panel,"NewExpedition","New expedition   →",Rect2(PAD,h-73,w-2*PAD,51),flow._new_run,true)

func _collection() -> void:
	backdrop(0.57)
	header("Your legacy","Legacy")
	var w := 688.0
	var h := minf(768,height)
	var panel := plate(self,Rect2((size.x-w)/2,TOP+(height-h)/2,w,h),BRASS)
	section(panel,"Discoveries and milestones",20,str(game.profile.size()))
	paragraph(panel,"Use skills, defeat guardians and complete expeditions to unlock starting options. These discoveries survive defeat.",Rect2(PAD,72,w-2*PAD,64))
	rule(panel,142)
	legacy_list(panel,Rect2(PAD,163,w-2*PAD,h-273))
	rule(panel,h-92)
	action(panel,"Back","Back to setup",Rect2(PAD,h-73,w-2*PAD,51),flow._legacy,true)

func _error() -> void:
	backdrop()
	header("Expedition","Threat","HOLLOW CROSSING",not flow.failure)
	var panel := plate(self,Rect2(size.x/2-292,size.y/2-132,584,288))
	emblem(panel,"Threat",Vector2(292,45),41,ROSE)
	centered(panel,"Expedition unavailable" if game.blocked else "Could not save checkpoint",Rect2(PAD,78,540,40),PAPER,25,true)
	var text := "Neither checkpoint could be loaded safely. Your saves have been preserved." if game.blocked else "Check available disk space, then retry to continue without losing this result."
	paragraph(panel,text,Rect2(55,134,474,66),SUBTLE,16).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not game.blocked:
		action(panel,"Retry","Retry save",Rect2(92,211,400,48),flow._save,true)
	else:
		action(panel,"Return","Back to main menu",Rect2(92,211,400,48),flow.menu.emit,true)
