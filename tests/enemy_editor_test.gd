@tool
extends RefCounted

const Screen = preload("res://addons/enemy_workbench/screen.gd")

func run(t, attach := true) -> bool:
	var screen := Screen.new()
	if attach: t.root.add_child(screen)
	else: screen._ready()
	screen.folder = "res://.godot/enemies_%s/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(screen.folder)
	t.check(screen.create("New enemy","test_enemy"),"Create base")
	screen.active.edit(screen.local,"max_health",200)
	screen._skill(load("res://content/skills/barrage.tres"),"")
	screen.refresh()
	t.check(screen.save_all(),screen.message.text+" save base")
	t.check(screen.create("New variant","test_elite"),"Create variant")
	screen._number(1.5,"max_health","Multiply")
	screen.refresh()
	t.check(screen.unit.max_health == 300,"Inherited HP")
	screen.active.undo()
	t.check(screen.effective(screen.active).max_health == 200,"Undo")
	screen.active.redo()
	for i in 4:
		screen.section = i
		screen.refresh()
	var customize := _button(screen.form,"Customize AI")
	t.check(customize != null,"Can customize inherited rule")
	if customize: customize.pressed.emit()
	screen.refresh()
	var own := screen.local.priorities[0]
	screen.form._append(own,"conditions",own.conditions,FrontCondition.new())
	screen.refresh()
	t.check(own.conditions.size() == 1 and screen.parent.priorities[0].conditions.is_empty(),"Local AI only")
	screen._override("weapon",load("res://content/weapons/escort.tres"))
	screen.refresh()
	screen._copy_link("weapon")
	screen._copy_link("appearance")
	screen.active.edit(screen.local.weapon,"attack_damage",42)
	screen.active.edit(screen.local.appearance,"tint",Color.RED)
	screen._number(-1,"max_health","Replace")
	t.check(not screen.problems().is_empty(),"Reject invalid HP")
	screen.active.undo()
	screen.refresh()
	t.check(screen.save_all(),screen.message.text+" save variant")
	var reopened = Screen.Document.open(screen.active.path)
	if reopened:
		var result = reopened.draft.resolve()
		t.check(result.max_health == 300 and result.priorities.size() == 1,"Reopen variant")
		t.check(result.priorities[0].conditions.size() == 1 and result.attack == 42 and result.appearance.tint == Color.RED,"Reopen local AI and equipment")
		t.check(screen.parent.attack != 42 and screen.parent.appearance.tint != Color.RED,"Shared assets untouched")
		var source := screen.records[screen.parent.resource_path] as Screen.Document
		source.edit(screen.parent,"max_health",250)
		screen.refresh()
		t.check(screen.unit.max_health == 375,"Preview unsaved parent")
		var path := screen.active.path
		screen.select_file(source.path)
		screen._skill(load("res://content/skills/fireball.tres"),"")
		screen._move(1,-1)
		screen.select_file(path)
		t.check(screen.unit.priorities[1].conditions.size() == 1,"Reordering preserves slot")
		screen._slot(null,screen.unit.slot_keys[1])
		screen.refresh()
		t.check(screen.unit.priorities[1].conditions.is_empty(),"Reset follows inherited slot")
		t.check(screen.create("Make independent","standalone") and not screen.variant and screen.unit.max_health == 375,"Standalone copy")
		t.check(not screen.create("Duplicate","standalone"),"Reject duplicate identity")
		t.check(screen.save_all(),screen.message.text+" save batch")
	else: t.check(false,"Missing saved variant")
	screen.free()
	return true

func _button(root: Node, title: String) -> Button:
	for node in root.find_children("*","Button",true,false):
		if node.text == title: return node
	return null
