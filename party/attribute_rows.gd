extends RefCounted

const Build = preload("res://party/profession_build.gd")

## Shared by party preparation and the camp. The caller owns the controls.
static func draw_rows(screen, parent: Control, build: Build, origin: Vector2, changed: Callable, extra := 0.) -> int:
	var row := 0
	var count := maxi(build.primary.attributes.size(), build.secondary.attributes.size() if build.secondary else 0)
	var drawn := {}
	for i in count:
		for profession in [build.primary,build.secondary]:
			if not profession or i >= profession.attributes.size():
				continue
			var key: String = profession.attributes[i]
			if drawn.has(key): continue
			drawn[key] = true
			var rank := int(build.ranks.get(key,0))
			var full: bool = rank == Build.MAX_RANK
			var price: int = 0 if full else Build.TABLE.prices[rank]
			var y := origin.y + row * 32
			var x := origin.x
			var color: Color = screen.IVORY if profession == build.primary else screen.BLUE
			screen.caption(parent,key,Rect2(x,y,155,29),color,14)
			screen.caption(parent,"Rank %d" % rank,Rect2(x+155+extra*.30,y,65,29),screen.MINT,14)
			screen.caption(parent,"Max" if full else "Next  %d" % price,Rect2(x+225+extra*.56,y,66,29),screen.MUTED,14)
			var down := screen.button(parent,"Refund"+str(row),"−",Rect2(x+300+extra,y,40,29),changed.bind(key,-1)) as Button
			var up := screen.button(parent,"Raise"+str(row),"+",Rect2(x+349+extra,y,40,29),changed.bind(key,1)) as Button
			down.disabled = rank == 0
			up.disabled = full or build.remaining() < price
			row += 1
	return row


static func description(skill: SkillDefinition) -> String:
	return skill.scaling_description()
