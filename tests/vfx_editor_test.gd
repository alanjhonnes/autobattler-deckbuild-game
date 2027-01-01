@tool
extends RefCounted

const Session = preload("res://addons/skill_workbench/session.gd")
const Frame = preload("res://addons/skill_workbench/preview_frame.gd")
const Screen = preload("res://addons/skill_workbench/screen.gd")
const Fireball = preload("res://content/skills/fireball.tres")
const Catalog = preload("res://content/catalog.tres")
const Phase = VisualEffectContext.Phase

func run(t, exercise_controls := true) -> bool:
	_sampling(t)
	_shared(t)
	_round_trip(t)
	if exercise_controls: _screen(t)
	return true

func _sampling(t) -> void:
	var frame := Frame.new()
	var style: SkillVisual = Fireball.visual.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	frame.bind(style,Fireball,-1,-1)
	frame.sample(frame.activation-frame.travel*.5)
	t.check(frame.contexts.size() == 2,"Flight overlaps the final cast ticks")
	var shot := frame.contexts[1]
	var point := shot.point
	t.check(shot.profile == style.projectile and shot.trail.size() == style.projectile.samples and is_equal_approx(shot.progress,.5),"Authored flight timing and samples")
	t.check(point.y < shot.tip.lerp(shot.target,.5).y and frame.runtime.lit > 0,"Projectile arc and runtime lights")
	frame.sample(frame.activation)
	t.check(frame.contexts.size() == 1 and frame.contexts[0].phase == Phase.CONTACT and frame.contexts[0].elapsed == 0,"Impact replaces cast and flight")
	frame.sample(frame.activation-frame.travel*.5)
	t.check(frame.contexts[1].point == point,"Backward scrubbing is deterministic")
	style.projectile.trajectory = ProjectileProfile.Path.BEAM
	style.projectile.seconds = 0
	frame.bind(style,Fireball,Phase.FLIGHT,-1)
	t.check(frame.length == frame.activation,"Beam spans activation")
	var part := style.impact.components[2]
	part.delay = .25
	part.duration = .5
	frame.bind(style,Fireball,Phase.CONTACT,2)
	frame.sample(14)
	t.check(frame.length == 45 and part.progress(frame.contexts[0]) == -1 and frame.runtime.lit == 0,"Delayed solo suppresses other lights and extends impact")
	frame.sample(30)
	t.check(is_equal_approx(part.progress(frame.contexts[0]),.5),"Delayed component samples local time")
	part.scale = -1
	frame.bind(style,Fireball,Phase.CONTACT,2)
	t.check(frame.length == 0 and frame.contexts.is_empty() and not frame.runtime.solo and frame.runtime.lit == 0,"Invalid edits clear playback")
	part.scale = 1
	style.persistent = VisualPhase.new()
	style.persistent.components.append(RingEffect.new())
	frame.bind(style,Fireball,Phase.PERSISTENT,-1)
	frame.sample(12)
	t.check(frame.contexts[0].looping and frame.contexts[0].duration == BattleState.HZ,"Persistent reference clock")
	for skill in Catalog.skills:
		frame.bind(skill.visual,skill,-1,-1)
		frame.sample(frame.length*.5)
		t.check(frame.style != null, "Sample " + skill.id)

func _shared(t) -> void:
	var session := Session.new()
	session.open_file(Fireball.resource_path,Catalog)
	var linked := session.open_visual(Fireball.visual.impact)
	var original: float = Fireball.visual.impact.seconds
	t.check(linked == session.open_visual(Fireball.visual.impact) and not session.dirty(),"Open linked phase once, clean")
	t.check(linked.edit(linked.draft,&"seconds",original+.5),"Edit explicitly opened phase")
	var projected := session.preview_skill()
	t.check(projected.visual.impact.seconds == original+.5 and Fireball.visual.impact.seconds == original and not session.skill.dirty(),"Shared changes resolve through locked parent without touching cached content")
	var path := "res://.godot/vfx-preview-test-%d-%d.tres" % [OS.get_process_id(),Time.get_ticks_usec()]
	t.check(session.snapshot(path).is_empty(),"Unsaved Lab snapshot")
	var snapshot := ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE) as SkillDefinition
	t.check(snapshot.visual.impact.seconds == original+.5 and snapshot.profession == Fireball.profession,"Snapshot keeps caster identity and draft phase")
	DirAccess.remove_absolute(path)
	session.skill.edit(session.skill.draft,&"visual",SkillVisual.new())
	t.check(linked not in session.documents(),"Dropped links leave the save set")
	t.check(session.detached_edits() == [linked] and session.resolve(Fireball.visual.impact) == linked.draft,"Detached phase stays available for review and copy")
	session.skill.undo()
	t.check(linked in session.documents() and linked.undo() and not session.dirty(),"Undo restores linked document with its own history")
	var empty: Array[VisualComponent] = []
	linked.edit(linked.draft,&"components",empty)
	t.check(not session.snapshot(path).is_empty() and not FileAccess.file_exists(path),"Invalid draft cannot enter Lab")

func _round_trip(t) -> void:
	var prefix := "res://.godot/visual-test-%d-%d-" % [OS.get_process_id(),Time.get_ticks_usec()]
	var skill := Session.Document.new(Fireball,prefix+"skill.tres")
	var phase := Session.Document.new(Fireball.visual.impact,prefix+"impact.tres")
	var profile := Session.Document.new(Fireball.visual,prefix+"profile.tres")
	skill.edit(skill.draft,&"visual",profile.draft)
	profile.insert(profile.draft,&"impact",phase.draft)
	phase.edit(phase.draft.components[2],&"offset",Vector2(14,-5))
	var errors := Session.Store.save([skill,profile,phase])
	t.check(errors.is_empty(),"Save linked visual files " + str(errors))
	if errors.is_empty():
		var reopened := Session.Document.open(skill.path) as Session.Document
		var visual: SkillVisual = reopened.draft.visual
		t.check(visual.resource_path == profile.path and visual.impact.resource_path == phase.path,"Save keeps separate profile and phase references")
		t.check(visual.impact.components[2].offset == Vector2(14,-5) and visual.projectile == Fireball.visual.projectile,"Vector edit and untouched flight survive reload")
	for doc in [skill,profile,phase]:
		if FileAccess.file_exists(doc.path): DirAccess.remove_absolute(doc.path)

func _screen(t) -> void:
	var screen := Screen.new()
	screen.hide()
	t.root.add_child(screen)
	screen.show()
	screen.open_skill(Fireball.resource_path)
	screen.switch_view.pressed.emit()
	var ui := screen.visuals
	var preview := ui.preview
	t.check(ui.visible and ui.style == Fireball.visual and preview.frame.style != Fireball.visual and not screen.session.dirty(),"Live preview is detached on first open")
	var impact := ui.tree.get_root().get_child(3)
	impact.get_child(2).select(0)
	t.check(ui.focus == Phase.CONTACT and ui.index == 2 and not ui.form.current,"Shared component starts read-only")
	var linked := screen.session.open_visual(Fireball.visual.impact)
	linked.edit(linked.draft,&"seconds",-1.0)
	screen._render()
	var revision := linked.revision
	screen.summary.meta_clicked.emit(screen.review_links[0])
	t.check(ui.phase == linked.draft and ui.form.highlighted.get_child(0).text == "Seconds" and linked.revision == revision and not screen.session.skill.dirty(),"Shared phase link uses explicitly opened draft without editing parent")
	ui.index = 2
	linked.edit(linked.draft,&"seconds",.8)
	screen._render()
	ui._local()
	screen._render()
	t.check(ui.phase.seconds == .8 and screen.session.detached_edits() == [linked],"Local copy includes unsaved shared phase timing")
	linked.edit(linked.draft,&"seconds",-1.0)
	screen._render()
	screen._save_dialog()
	var review := screen.get_child(-1) as ConfirmationDialog
	t.check(review and review.dialog_text.contains("$.seconds") and review.get_ok_button().disabled and screen.summary.get_parsed_text().contains("Detached"),"Detached problems keep paths and block only save all")
	screen.summary.meta_clicked.emit(screen.review_links[0])
	t.check(screen.session.detached_edits() == [linked] and ui.phase != linked.draft,"Detached link cannot reattach a file")
	linked.undo()
	t.check(review and review.dialog_text.contains(linked.path) and review.dialog_text.contains(screen.session.skill.path),"Review names linked and detached files")
	if review: review.free()
	var phase := ui.phase
	t.check(phase != Fireball.visual.impact and ui.style.projectile == Fireball.visual.projectile and ui.form.current == phase.components[2],"Localize just the selected phase")
	preview._pause(true)
	preview.seek(5)
	preview.solo.button_pressed = true
	ui.form._write(phase.components[2],&"radius",81.0)
	screen._render()
	t.check(preview.tick == 5 and preview.paused and preview.frame.runtime.solo.radius == 81 and Fireball.visual.impact.components[2].radius != 81,"Paused edit updates isolated solo")
	ui._add(phase.components[2].duplicate())
	screen._render()
	t.check(phase.components.size() == 5 and phase.valid() and phase.components[3].key != phase.components[2].key,"Copies get independent keys")
	ui._move(1)
	screen._render()
	t.check(phase.components[4].key == &"explosion_2","Reorder by occurrence")
	ui._move(0)
	screen._render()
	t.check(phase.components.size() == 4 and not preview.frame.runtime.solo,"Removing solo clears it")
	screen._history(false)
	screen._render()
	t.check(phase.components.size() == 5,"Undo removal")
	screen._history(true)
	screen._render()
	t.check(phase.components.size() == 4,"Redo removal")
	for i in [Phase.CONTACT,Phase.FLIGHT]:
		ui.focus = i
		ui.index = -1
		screen._render()
		if i == Phase.FLIGHT:
			ui._local()
			screen._render()
		var palette: OptionButton
		for child in ui.form.get_children():
			if child is OptionButton: palette = child
		var labels := []
		for j in palette.item_count:
			labels.append(palette.get_item_text(j))
			t.check(palette.get_popup().get_item_tooltip(j).length() > 12, "Component option help for " + labels[j])
		t.check(("Trail" in labels) == (i == Phase.FLIGHT) and "Spark" in labels,"Phase-specific component palette")
		palette.item_selected.emit(labels.find("Spark"))
		screen._render()
		t.check(ui.form.current is SparkEffect and ui.phase.valid(),"Add valid spark from palette")
	var sparkle := ui.form.current as SparkEffect
	for option in ui.form.find_children("*","OptionButton",true,false):
		for index in option.item_count:
			t.check(option.get_popup().get_item_tooltip(index).length() > 12, "Component and ramp help for " + option.get_item_text(index))
		if option.item_count > 1 and option.get_item_text(1) == "Fade out": option.item_selected.emit(1)
		if option.item_count > 1 and option.get_item_text(1) == "Linear": option.item_selected.emit(4)
	screen._render()
	t.check(sparkle.gradient and sparkle.gradient.sample(0) == Color.WHITE and sparkle.gradient.sample(1).a == 0,"Fade preserves the original tint")
	t.check(sparkle.curve and is_equal_approx(sparkle.curve.sample(.5),1),"Curve preset edits the selected component")
	preview.seek(preview.frame.length-1)
	preview.speed = .1
	preview._pause(false)
	for i in 12: preview._process(1.0/60)
	t.check(preview.tick < 1,"Fractional playback wraps at slow speed")
	screen.hide()
	t.check(not preview.is_processing(),"Hidden preview stops processing")
	screen.show()
	screen._toggle_visuals()
	t.check(not preview.is_processing() and screen.session.dirty() and screen.current_doc == screen.session.skill,"Switch back without losing edits")
	screen.free()
