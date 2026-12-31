extends RefCounted

const Content = preload("res://app/tooltip_content.gd")
const Icon = preload("res://party/skill_icon.gd")
enum Filter { ALL, PRODUCES, EXPLOITS, CONSUMES, SUPPORT }
const INTERACTIONS := ["All","Produces","Exploits","Consumes","Support"]


static func matches(skill: SkillDefinition, summary: String, query: String, interaction: Filter) -> bool:
	if interaction == Filter.SUPPORT:
		if not skill.targets_ally: return false
	elif interaction != Filter.ALL:
		var relation: int = [SkillEffect.Relation.PRODUCES,SkillEffect.Relation.EXPLOITS,SkillEffect.Relation.CONSUMES][interaction-1]
		if not skill.links().any(func(link): return link.kind == relation): return false
	var term := query.strip_edges()
	if term.is_empty():
		return true
	var profession := skill.profession.title if skill.profession else "Shared"
	var weapon := skill.weapon.title if skill.weapon else ""
	return " ".join([skill.title,SkillTypeRegistry.labels(skill.type_flags),profession,weapon,summary,skill.scaling_description()]).containsn(term)


static func related(a: SkillDefinition, b: SkillDefinition) -> bool:
	if a.id == b.id:
		return false
	var left := a.relationships()
	var right := b.relationships()
	for kind in left:
		for status in left[kind]:
			for other in right:
				if status in right[other]:
					return true
	return false


static func icon(parent: Control, skill: SkillDefinition, center: Vector2, factor: float) -> Control:
	var picture := Icon.new()
	picture.visual = skill.visual
	picture.position = center
	picture.scale = Vector2.ONE*factor
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(picture)
	return picture


static func row(screen, parent: Control, key: String, rect: Rect2, action: Callable, skill: SkillDefinition, description: String, large := false) -> Button:
	var item: Button = screen.button(parent,key,"",rect,action)
	var left := 72 if large else 56
	var y := 7 if large else 0
	var picture := icon(item,skill,Vector2(36 if large else 28,rect.size.y*.5),1.08 if large else .85)
	picture.name = "Icon"
	var title: Label = screen.caption(item,skill.title,Rect2(left,y,rect.size.x-left-120,23),screen.IVORY,18 if large else 17)
	title.name = "Title"
	var summary: Label = screen.caption(item,description,Rect2(left,y+22,rect.size.x-left-9,20),screen.MUTED,14)
	summary.clip_text = true
	summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	summary.size.x = rect.size.x-left-9
	return item
