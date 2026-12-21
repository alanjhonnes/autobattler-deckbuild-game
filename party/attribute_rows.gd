extends RefCounted

const Build = preload("res://party/profession_build.gd")

## Shared by party preparation and the camp. The caller owns the controls.
static func draw_rows(screen, parent: Control, build: Build, origin: Vector2, changed: Callable) -> void:
	var row := 0
	for i in build.primary.attributes.size():
		for profession in [build.primary,build.secondary]:
			if not profession:
				continue
			var key: String = profession.attributes[i]
			var rank := int(build.ranks.get(key,0))
			var full: bool = rank == Build.MAX_RANK
			var price: int = 0 if full else Build.TABLE.prices[rank]
			var y := origin.y + row * 32
			var x := origin.x
			var color: Color = screen.IVORY if profession == build.primary else screen.BLUE
			screen.caption(parent,key,Rect2(x,y,155,29),color,14)
			screen.caption(parent,"Rank %d" % rank,Rect2(x+155,y,65,29),screen.MINT,14)
			screen.caption(parent,"Max" if full else "Next  %d" % price,Rect2(x+225,y,66,29),screen.MUTED,14)
			var down := screen.button(parent,"Refund"+str(row),"−",Rect2(x+300,y,40,29),changed.bind(key,-1)) as Button
			var up := screen.button(parent,"Raise"+str(row),"+",Rect2(x+349,y,40,29),changed.bind(key,1)) as Button
			down.disabled = rank == 0
			up.disabled = full or build.remaining() < price
			row += 1


static func description(skill: SkillDefinition) -> String:
	var labels := PackedStringArray()
	for path: String in skill.scaling:
		var names := " + ".join(skill.scaling[path].keys())
		if path.contains("."):
			var field := path.get_slice(".",1)
			var value = skill.effects[int(path.get_slice(".",0))].get(field)
			labels.append("%s  %s%s" % [names,value,"/s" if field=="damage_per_second" else ""])
		else:
			labels.append("%s  %.2fs" % [names,skill.get(path)])
	return "   ·   ".join(labels)
