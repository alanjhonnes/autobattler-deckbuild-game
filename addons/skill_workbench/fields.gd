@tool
extends VBoxContainer

const StatusForms = preload("status_forms.gd")
const Options = preload("option_help.gd")
const Help = preload("field_help.gd")
const Session = preload("session.gd")
const Document = Session.Document
const Slots = Document.Slots
const Graph = Session.Graph
const Types = Session.Types
var FACTORIES := {
	"targeting": TargetSelector, "activation_requirement": CombatCondition, "condition": CombatCondition,
	"attack_condition": CombatCondition, "bonus_condition": CombatCondition, "any_match": CombatCondition,
	"any_equipped": EquippedSkillCondition, "scaling": AttributeScaling, "formula": EffectFormula,
	"query": StatusQuery, "value": CombatValue
}
var ARRAYS := {
	"terms": FormulaTerm, "children": CombatCondition, "stat_modifiers": StatusDefinition.Modifier,
	"bonuses": EmpowermentModifier
}
signal refresh
signal edit_status(source: StatusDefinition)
signal fork_status(owner: Resource, field: StringName)
signal review_types(mask: int)
signal notice(message: String)
var doc: Document
var assets: Dictionary
var preview_ranks := {}
const ScalingPreview = preload("scaling_preview.gd")
var expanded := {}
var current: Resource
var scale_factor := 1.0
var read_only := false
var requested := ""
var highlighted: Control
var _body: VBoxContainer = self

func _nested(build: Callable) -> void:
	var parent := _body
	var guide := MarginContainer.new()
	guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guide.add_theme_constant_override("margin_left", roundi(24 * scale_factor))
	parent.add_child(guide)
	_body = VBoxContainer.new()
	guide.add_child(_body)
	guide.draw.connect(_draw_guide.bind(guide, _body))
	_body.sort_children.connect(guide.queue_redraw)
	build.call()
	_body = parent

# Measure the actual gutter after layout. Nested groups draw their own branches.
static func guide_segments(body: VBoxContainer) -> PackedVector2Array:
	var points := PackedVector2Array()
	var x := body.position.x * 0.5
	for child in body.get_children():
		if child is MarginContainer or not child.visible: continue
		var y: float = body.position.y + child.position.y + child.size.y * 0.5
		points.append(Vector2(x, y))
		points.append(Vector2(body.position.x, y))
	if points:
		var end := points[-2]
		points.append(Vector2(x, 0))
		points.append(end)
	return points

func _draw_guide(guide: MarginContainer, body: VBoxContainer) -> void:
	var points := guide_segments(body)
	if points:
		guide.draw_multiline(points, Color("7ad6ce99"), maxf(1.0, roundf(1.5 * scale_factor)))

func mark(control: Control) -> void:
	highlighted = control
	control.modulate = Color("ffbf83")

func _matches(key: String) -> bool:
	return requested == key or requested.begins_with(key + ".") or requested.begins_with(key + "[")

func heading(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color("7ad6ce"))
	_body.add_child(label)

# Labels ignore the mouse by default. PASS enables hover without blocking scrolling.
static func explain(control: Control, hint: String) -> void:
	if not hint: return
	control.tooltip_text = hint
	if control is Label: control.mouse_filter = Control.MOUSE_FILTER_PASS
	if control is Container:
		for child in control.get_children():
			if child is Control and not child.tooltip_text: explain(child,hint)

func note(text: String, hint := "") -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate.a = 0.84
	explain(label,hint)
	_body.add_child(label)

func row(title := "") -> HBoxContainer:
	var box := HBoxContainer.new()
	_body.add_child(box)
	if title:
		var label := Label.new()
		label.text = title
		label.custom_minimum_size.x = 126 * scale_factor
		box.add_child(label)
	return box

static func button(parent: Control, title: String, callback: Callable) -> Button:
	var item := Button.new()
	item.text = title
	item.pressed.connect(callback)
	parent.add_child(item)
	return item

static func picker(parent: Control, names: Array, selected: int, hints: Array, callback: Callable) -> OptionButton:
	var options := OptionButton.new()
	options.fit_to_longest_item = false
	options.size_flags_horizontal = SIZE_EXPAND_FILL
	options.custom_minimum_size.x = 92
	for title in names: options.add_item(title)
	options.select(selected)
	parent.add_child(options)
	Options.install(options,hints)
	options.item_selected.connect(callback)
	return options

func _write(owner: Resource, field: StringName, value: Variant) -> void:
	if not doc.edit(owner, field, value) and owner.get(field) != value:
		notice.emit("Could not edit " + String(field).capitalize() + ". Check the value or shared reference.")
	refresh.emit()

func _text(box: Control, value: Variant, callback: Callable) -> void:
	var input := LineEdit.new()
	input.text = str(value)
	input.size_flags_horizontal = SIZE_EXPAND_FILL
	input.text_submitted.connect(func(_s): input.release_focus())
	input.focus_exited.connect(func():
		if not input.is_inside_tree() or input.text == str(value): return
		if typeof(value) in [TYPE_FLOAT, TYPE_INT] and not input.text.is_valid_float():
			input.text = str(value)
			notice.emit("Enter a number.")
			return
		callback.call(type_convert(input.text, typeof(value)))
	)
	box.add_child(input)

func _toggle(key: String) -> void:
	expanded[key] = not expanded.get(key, false)
	refresh.emit()

func show_node(document: Document, node: Resource, references: Dictionary, section := "") -> void:
	doc = document
	current = node
	assets = references
	var path := str(node.get_instance_id())
	if node is StatusDefinition:
		note(StatusForms.guidance(node,section))
		_properties(node,path,null,StatusForms.SECTIONS[section])
		if section == "Stacking" and node.stacking_text(): note(node.stacking_text())
		return
	if node is SkillDefinition:
		_types(node)
		heading("Activation")
		if node.targeting: _nested(_properties.bind(node.targeting, "targeting"))
	elif node is HitEffect:
		note("On hit requires a surviving target. Caster recovery requires HP damage and still runs on a killing blow.")
	elif node is TriggeredReaction:
		note("The owner holds the status. Source and recipient choose who performs and receives the payload.")
		_inactive(node)
		for group in StatusForms.REACTION:
			heading(group)
			_properties(node,path,null,StatusForms.REACTION[group])
		return
	elif node is ApplyStatusEffect:
		note("Edit this application here. Duration −1 inherits the status duration. An empty type override clears inherited types.")
	elif node is SkillRule:
		note("Conditions gate automatic use. Rankings break ties in order. Manual activation follows the skill's own requirements.")
	_properties(node, str(node.get_instance_id()))

func _types(skill: SkillDefinition) -> void:
	heading("Skill types")
	var chips := HFlowContainer.new()
	add_child(chips)
	if requested == str(skill.get_instance_id()) + ".type_flags": mark(chips)
	for kind in Types.IDS:
		var bit := Types.bit(kind)
		var item := button(chips, String(kind).capitalize(), review_types.emit.bind(skill.type_flags ^ bit))
		item.toggle_mode = true
		item.button_pressed = bool(skill.type_flags & bit)
		if item.button_pressed: item.modulate = Color("76d7c8")
		item.toggled.connect(func(_on): item.set_pressed_no_signal(bool(skill.type_flags & bit)))
		item.tooltip_text = Session.hint(kind)
	var inherited := Types.labels(skill.type_flags, true)
	if inherited: note("Inherited   " + inherited)
	for kind in Types.selected(skill.type_flags): note(Session.hint(kind))
	if not skill.type_flags: note(Session.hint(&""))

static func field_label(node: Resource, field: StringName) -> String:
	var title := String(field).trim_suffix("_parameter").capitalize()
	if field in [&"cooldown_parameter", &"cast_time_parameter", &"duration_parameter", &"duration", &"cooldown", &"aftercast", &"delay"]: title += " (s)"
	if field == &"rotation" and node is VisualComponent: title += " (rad)"
	if node is HealEffect and field == &"amount_parameter" and node.basis == HealEffect.HealBasis.HIT_DAMAGE_PERCENT: title = "Damage healed (%)"
	if node is DamageEffect and field == &"amount_parameter" and node.weapon_mode: title = "Weapon damage (%)"
	if field == &"attack_bonus_parameter": title = "Attack bonus (%)"
	if field == &"percent_parameter": title = "Value (%)"
	if field == &"modifiers": title = "Flat adjustments"
	if field in [&"interval",&"max_duration"]: title += " (s)"
	if node is SkillVisual.Cue: title = {"scope":"Repeat scope","delay":"Visual delay (s)"}.get(field,title)
	if node is ScalableParameter and field == &"scaling": title = "Attribute"
	return title

# Presentation only. Switching a selector must not clear the previous inputs.
func _condition_fields(node: Resource, owner: Resource, skip: Array) -> void:
	if node is CombatCondition:
		if node.test in [CombatCondition.Test.ALL, CombatCondition.Test.ANY, CombatCondition.Test.NOT]:
			skip.append_array([&"value", &"threshold"])
		elif not node.children:
			skip.append(&"children")
	elif node is CombatValue and owner is CombatCondition:
		if node.field != CombatValue.Field.QUERY:
			skip.append_array([&"query", &"measure"])
		if node.field not in [CombatValue.Field.STACKS, CombatValue.Field.SHORTEST, CombatValue.Field.LONGEST]:
			skip.append(&"status")
		var unit_field: bool = node.field not in [CombatValue.Field.ENERGY_PAID, CombatValue.Field.ADRENALINE_PAID,
			CombatValue.Field.EVENT_AMOUNT, CombatValue.Field.CONSUMED_COUNT]
		if not unit_field or node.subject != -1: skip.append(&"caster")
		# Preserve a way to reset an invalid subject on an existing draft.
		if node.subject == -1 and (not unit_field or not current is TriggeredReaction):
			skip.append(&"subject")

func _properties(node: Resource, path: String, owner: Resource = null, order: Array = []) -> void:
	var skip := [&"type_flags", &"skill"]
	_condition_fields(node, owner, skip)
	if node is SkillDefinition and node.targeting: skip.append(&"targeting")
	for slot in Slots.for_owner(node): skip.append(slot.field)
	var properties := node.get_property_list()
	if order:
		var by_name := {}
		for info in properties: by_name[info.name] = info
		properties.clear()
		for name in order:
			if by_name.has(name): properties.append(by_name[name])
	if node is CombatValue and owner is CombatCondition:
		# Keep the selector above the fields it reveals.
		var selector := properties.find_custom(func(info): return info.name == "field")
		if selector >= 0: properties.push_front(properties.pop_at(selector))
	for info in properties:
		var field := StringName(info.name)
		if not (info.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and info.usage & PROPERTY_USAGE_STORAGE): continue
		if field in skip and not ((node is CombatValue or node is CombatCondition) and _matches(path+"."+field)): continue
		if not StatusForms.visible_field(node,field) and not _matches(path+"."+field): continue
		var parameter := StatusForms.parameter_for(node)
		var fixed := &"attack_bonus" if node is StatusDefinition else &"value"
		if parameter:
			if field == parameter and not node.get(parameter): continue
			if field == fixed and node.get(parameter): continue
		if node is SkillDefinition:
			if field == &"weapon_speed" and node.timing != Session.Timing.WEAPON: continue
			if field == &"cast_time_parameter" and node.timing != Session.Timing.CAST and node.cast_time_parameter and not node.cast_time_parameter.formula: continue
			if field == &"id":
				note("ID   " + String(node.id), Help.describe(node,field))
				continue
			if field == &"energy_cost_parameter" and node.type_flags & Types.bit(&"signet"):
				note("Signet costs must be zero, with no formulas.")
		if node is StatusDefinition and field == &"id":
			note("Status ID   " + String(node.id), Help.describe(node,field))
			if _matches(path+".id"): mark(_body.get_child(-1))
			continue
		if node is ApplyStatusEffect and field == &"status_types" and not node.override_types: continue
		var value: Variant = node.get(field)
		var key := path + "." + field
		var title := field_label(node,field)
		var first := _body.get_child_count()
		if _matches(key) and requested != key: expanded[key] = true
		if node is DamageOverTimeEffect and field == &"potency_parameter" and node.status and node.status.damage_per_second:
			note("Rate   %s/s per stack from %s" % [node.status.damage_per_second, node.status.title])
			if value and not value.base and not value.formula and not value.scaling: continue
		if parameter and field == fixed:
			var fixed_box := row(title)
			_text(fixed_box,value,func(v): _write(node,field,v))
			button(fixed_box,"Use scaling",_enable_scaling.bind(node,field,parameter,key)).tooltip_text = "Keep this amount as the base and add attribute scaling."
		elif value is ScalableParameter:
			var box := row(title)
			_text(box, value.base, func(v): _write(value, &"base", v))
			button(box, "Scaling •" if value.scaling or value.formula else "Scaling", _toggle.bind(key)).tooltip_text = "Edit attribute scaling and combat formulas. A dot indicates an existing rule."
			if parameter:
				if not node is StatusDefinition:
					box.get_child(-1).tooltip_text = "Edit attribute scaling. Combat formulas are unavailable for this amount."
				button(box,"Use fixed",_use_fixed.bind(node,fixed,field)).tooltip_text = "Keep the base amount and detach scaling and formula. Review any description bindings."
			if expanded.get(key, false):
				_nested(func():
					heading(title + "  /  Scaling")
					_object(value, &"scaling", "Attribute", key + ".scaling", value.scaling)
					if value.scaling: _curve(node,value,title)
					if not parameter or node is StatusDefinition or value.formula:
						_object(value, &"formula", "Formula", key + ".formula", value.formula)
				)
		elif node is SkillVisual and field in [&"icon", &"audio_family"] or node is VisualComponent and field == &"symbol":
			var symbols := preload("res://combat/view/vfx/insignia.gd").PATHS.keys()
			var options := symbols
			if field == &"icon": options = SkillVisual.ICONS + symbols
			if field == &"audio_family": options = SkillVisual.AUDIO
			var labels := options.map(func(id): return String(id).capitalize() if id else "None")
			picker(row(title), labels, options.find(value), Options.property(node,field,labels,options), func(i): _write(node, field, options[i]))
		elif info.type == TYPE_OBJECT and info.hint_string in ["Curve", "Gradient"]:
			_ramp(node, field, title, value, info.hint_string == "Gradient")
		elif info.type == TYPE_OBJECT:
			_object(node, field, title, key, value)
		elif value is Array:
			_array(node, field, title, key, value)
		elif value is Dictionary:
			_dictionary(node, field, title, value)
		else:
			_scalar(node, field, title, value, info)
		var hint := Help.describe(node,field)
		for i in range(first,_body.get_child_count()):
			var item := _body.get_child(i)
			if item is HBoxContainer or item is Label: explain(item,hint)
		if parameter and field == parameter and requested in [path+"."+fixed,key+".base"]: mark(_body.get_child(first))
		if parameter and field == fixed and _matches(path+"."+parameter): mark(_body.get_child(first))
		if _matches(key) and not highlighted and _body.get_child_count() > first: mark(_body.get_child(first))

	if node is FormulaTerm and node.scaling: _curve(owner,node,"Coefficient")
	if not order: _inactive(node)

func _curve(owner: Resource, source: Resource, title: String) -> void:
	if not source.scaling.weights:
		note("Add an attribute weight to preview scaling.")
		return
	var preview := ScalingPreview.new()
	_body.add_child(preview)
	preview.setup(owner,source,title,preview_ranks)

func _inactive(node: Resource) -> void:
	var changes := []
	var labels := PackedStringArray()
	for field in Graph.fields(node):
		if Session.Links.Usage.reads(node,field): continue
		var value: Variant = node.get(field)
		if value is Resource or (value is Array and value):
			labels.append(field_label(node,field))
			changes.append([node,field,null if value is Resource else value.slice(0,0)])
	if changes:
		button(row(),"Clear inactive: " + ", ".join(labels),func():
			doc.apply_changes("Clear inactive settings",changes)
			refresh.emit()
		).tooltip_text = "Detach only the listed inputs ignored by this selection. Undo restores their original links."

func _enable_scaling(node: Resource, fixed: StringName, parameter: StringName, key: String) -> void:
	var factor := 1.0 if node is StatusDefinition.Modifier else 100.0
	expanded[key.trim_suffix(fixed)+parameter] = true
	_write(node,parameter,ScalableParameter.new(node.get(fixed)*factor))

func _use_fixed(node: Resource, fixed: StringName, parameter: StringName) -> void:
	doc.apply_changes("Use fixed amount",[[node,parameter,null],[node,fixed,node.get(fixed),true]])
	refresh.emit()

func _scalar(node: Resource, field: StringName, title: String, value: Variant, info: Dictionary) -> void:
	var box := row(title)
	if value is bool:
		var check := CheckBox.new()
		check.button_pressed = value
		check.toggled.connect(func(v): _write(node, field, v))
		box.add_child(check)
	elif info.hint == PROPERTY_HINT_ENUM:
		var names := []
		var values := []
		for entry in info.hint_string.split(","):
			names.append(entry.get_slice(":", 0).capitalize())
			values.append(int(entry.get_slice(":", 1)) if ":" in entry else values.size())
		var menu := picker(box, names, values.find(value), Options.property(node,field,names,values), func(i): _write(node, field, values[i]))
		if node is StatusDefinition and field == &"category":
			for i in values.size():
				menu.set_item_disabled(i,(values[i] == StatusDefinition.Category.EMPOWERMENT) != (node is EmpowermentDefinition))
		if node is StatusDefinition and field == &"stacking" and (node is EmpowermentDefinition or node.category == StatusDefinition.Category.STANCE):
			for i in values.size(): menu.set_item_disabled(i,values[i] != StatusDefinition.Stacking.REFRESH)
		if node is EmpowermentModifier and field == &"operation":
			for i in values.size():
				menu.set_item_disabled(i,values[i] == StatusDefinition.Modifier.Operation.OVERRIDE or (node.stat == EmpowermentModifier.Stat.ENERGY_REFUND and values[i] != StatusDefinition.Modifier.Operation.FLAT))
	elif info.hint == PROPERTY_HINT_FLAGS:
		var flags := HFlowContainer.new()
		flags.size_flags_horizontal = SIZE_EXPAND_FILL
		box.add_child(flags)
		var index := 0
		for option in info.hint_string.split(","):
			var bit := 1 << index
			var toggle := button(flags, option, _write.bind(node, field, value ^ bit))
			toggle.toggle_mode = true
			toggle.button_pressed = bool(value & bit)
			index += 1
	elif value is Vector2:
		_text(box, value.x, func(x): _write(node, field, Vector2(x, value.y)))
		_text(box, value.y, func(y): _write(node, field, Vector2(value.x, y)))
	elif value is Color:
		var color := ColorPickerButton.new()
		color.custom_minimum_size.x = 90
		color.color = value
		color.popup_closed.connect(func(): _write(node, field, color.color))
		box.add_child(color)
	else:
		_text(box, value, func(v): _write(node, field, v))

func _ramp(node: Resource, field: StringName, title: String, value: Resource, gradient: bool) -> void:
	var choices := ["None", "Fade out", "Fade in", "Pulse"] if gradient else ["None", "Linear", "Ease in", "Ease out", "Arc"]
	if value: choices.append("Current")
	picker(row(title), choices, choices.size()-1 if value else 0, Options.choices("ramp",choices), func(i):
		if not i: _write(node, field, null)
		elif value and i == choices.size()-1: return
		elif gradient:
			var ramp := Gradient.new()
			var clear := Color(Color.WHITE, 0)
			ramp.set_color(0, Color.WHITE if i == 1 else clear)
			ramp.set_color(1, Color.WHITE if i == 2 else clear)
			if i == 3: ramp.add_point(.5, Color.WHITE)
			_write(node, field, ramp)
		else:
			var curve := Curve.new()
			curve.add_point(Vector2.ZERO, 0, [0,1,0,2,4][i])
			if i == 4: curve.add_point(Vector2(.5,1))
			curve.add_point(Vector2(1,0 if i == 4 else 1), [0,1,2,0,-4][i])
			_write(node, field, curve)
	)
	if value and not read_only:
		var track := preload("key_track.gd").new()
		track.bind(value,scale_factor)
		track.changed.connect(func(after): _write(node,field,after))
		_nested(func(): _body.add_child(track))

func _object(node: Resource, field: StringName, title: String, key: String, value: Resource) -> void:
	var box := row(title)
	_object_controls(box,node,field,title,key,value)
	explain(box,Help.describe(node,field))

func _object_controls(box: HBoxContainer, node: Resource, field: StringName, title: String, key: String, value: Resource) -> void:
	if _matches(key):
		if requested == key or not value or Graph.external(value): mark(box)
		else: expanded[key] = true
	var kind := ""
	if field == &"visual" or field == &"empowered_visual": kind = "visuals"
	elif field == &"profession": kind = "professions"
	elif field == &"weapon": kind = "weapons"
	elif field in [&"status", &"ailment", &"bonus_status"] or value is StatusDefinition: kind = "statuses"
	if kind:
		var choices := [null]
		var labels := ["None"]
		if value:
			choices.append(value)
			labels.append(_asset_name(value))
		for asset in assets[kind]:
			if value and asset.resource_path == value.resource_path: continue
			if kind == "statuses" and not compatible(node,asset,current): continue
			choices.append(asset)
			labels.append(_asset_name(asset))
		var hints := []
		for i in choices.size(): hints.append(Options.asset(choices[i],labels[i],field))
		picker(box, labels, 1 if value else 0, hints, func(i): _write(node, field, choices[i]))
		if kind == "statuses":
			button(box, "Fork" if value else "New", fork_status.emit.bind(node,field))
			if value and Graph.external(value): button(box, "Edit", edit_status.emit.bind(value))
			if value: note("Linked   %s   •   %s s   •   %s" % [value.title, value.duration, StatusDefinition.Category.keys()[value.category].capitalize()])
		return
	if value:
		if Graph.external(value):
			button(box, "Make local", func(): doc.make_unique(node, field); refresh.emit())
		else:
			button(box, "Close" if expanded.get(key, false) else "Edit", _toggle.bind(key))
		button(box, "Remove", _write.bind(node, field, null))
		if expanded.get(key, false) and not Graph.external(value):
			_nested(func():
				heading(title)
				_properties(value, key, node)
			)
	elif field in FACTORIES or String(field).ends_with("_parameter"):
		button(box, "+ Add", func():
			expanded[key] = true
			_write(node, field, FACTORIES.get(field, ScalableParameter).new())
		)
	else:
		note("No linked resource")

static func compatible(receiver: Resource, status: StatusDefinition, context: Resource = null) -> bool:
	if receiver is GrantEmpowermentEffect: return status is EmpowermentDefinition
	if receiver is Session.Stance: return status.category == StatusDefinition.Category.STANCE
	if receiver is DamageOverTimeEffect:
		if status.damage_per_second and (receiver.potency or receiver.potency_parameter.scaling or receiver.amount_formula): return false
		return status.behaviors.any(func(b): return b is PeriodicDamageBehavior)
	if receiver is ConditionalEffect and receiver.consume: return status.category == StatusDefinition.Category.AILMENT
	if receiver is AilmentOperationEffect: return receiver._valid_ailment(status)
	if context is AilmentOperationEffect and receiver == context.destination:
		return context._valid_ailment(status) and (not context.ailment or context.ailment.resource_path != status.resource_path)
	return true

func _asset_name(asset: Resource) -> String:
	if asset is SkillVisual: return asset.resource_path.get_file().get_basename().capitalize() if asset.resource_path else "Local visual"
	return asset.title

func _bindings(status: StatusDefinition, key: String) -> void:
	var options := Session.Links.parameters(status)
	var names := ["Select parameter…"]
	var hints := ["Choose a live parameter used by this status. Use its numbered placeholder in Description Template."]
	for path: String in options:
		names.append(path.trim_prefix("$.").replace(".", " → ").replace("_", " "))
		hints.append("Use the value of %s. Current base is %s." % [path,options[path].base])
	var values := status.description_values
	for i in values.size() + 1:
		var existing := i < values.size()
		var box := row(("{%d}" if existing else "+ Bind {%d}") % i)
		var selected := options.values().find(values[i]) + 1 if existing else 0
		var menu := picker(box,names,selected,hints,func(choice):
			if not choice: return
			var after := values.duplicate()
			if existing: after[i] = options.values()[choice-1]
			else: after.append(options.values()[choice-1])
			_write(status,&"description_values",after)
		)
		menu.set_item_disabled(0,true)
		if requested == key + "[%d]" % i: mark(box)
		if existing:
			button(box,"Remove",func():
				var after := values.duplicate()
				after.remove_at(i)
				_write(status,&"description_values",after)
			).tooltip_text = "Remove this binding. Later indices shift down by one. Review the template."
	if not options: note("Add a scalable modifier, bonus or reaction effect to bind its value here.")
	if values: note("Preview   " + status.description)

func _array(node: Resource, field: StringName, title: String, key: String, values: Array) -> void:
	if field == &"description_values":
		_bindings(node,key)
		return
	if values.get_typed_builtin() == TYPE_STRING_NAME:
		_text(row(title), ", ".join(values), func(text):
			var tags: Array[StringName] = []
			for tag in text.split(",", false):
				if tag.strip_edges(): tags.append(StringName(tag.strip_edges()))
			_write(node, field, tags)
		)
		return
	var box := row(title)
	if node is TriggeredReaction and field == &"conditions":
		var labels := ["+ Event filter"]
		for entry in TriggeredReaction.Condition.keys(): labels.append(entry.capitalize())
		var hints := ["Add another requirement to this reaction."] + Options.choices("conditions",labels.slice(1))
		picker(box, labels, 0, hints, func(i):
			if i > 0 and not values.has(i-1): _append(node, field, values, i-1)
		)
	elif node is CombatCondition and field == &"children" and node.test < CombatCondition.Test.ALL:
		note("Comparisons cannot have children. Remove these entries or choose All, Any or Not.")
	elif node is CombatCondition and node.test == CombatCondition.Test.NOT and values:
		if values.size() > 1: note("Not requires exactly one child. Remove the extra entries.")
	elif field in ARRAYS:
		button(box, "+ Add", func(): _append(node, field, values, ARRAYS[field].new()))
	elif field == &"behaviors":
		var labels := ["+ Behavior", "Periodic damage", "Mitigation", "Regeneration"]
		var hints := ["Add an ongoing status behavior."] + Options.choices("behavior",labels.slice(1))
		picker(box, labels, 0, hints, func(i):
			if i: _append(node, field, values, [null, PeriodicDamageBehavior, MitigationBehavior, StatusForms.Regeneration][i].new())
		)
	else:
		note("Preserved • " + str(values.size()) + " entries")
		return
	if values: _nested(_entries.bind(node, field, title, key, values))

func _entries(node: Resource, field: StringName, title: String, key: String, values: Array) -> void:
	for i in values.size():
		var item: Variant = values[i]
		var line: Container
		if node is StatusDefinition:
			line = HFlowContainer.new()
			_body.add_child(line)
		else:
			line = row()
		var sub := key + "[%d]" % i
		if _matches(sub):
			expanded[sub] = true
			if requested == sub: mark(line)
		if item is Resource:
			if node is StatusDefinition and not expanded.has(sub): expanded[sub] = true
			var caption := StatusForms.entry_name(item)
			button(line, "%d   %s" % [i+1,caption] if caption else "%s %d" % [title, i + 1], _toggle.bind(sub))
			if node is StatusDefinition:
				for step in [-1,1]:
					var move := button(line,"↑" if step < 0 else "↓",_move_entry.bind(node,field,values,i,step))
					move.tooltip_text = "Move this entry earlier." if step < 0 else "Move this entry later."
					move.disabled = i+step < 0 or i+step >= values.size()
				button(line,"Copy",func(): _append(node,field,values,doc.copy_branch(item))).tooltip_text = "Append an independent copy of this entry."
		else:
			var label := Label.new()
			label.text = TriggeredReaction.Condition.keys()[item].capitalize() if item in TriggeredReaction.Condition.values() else ("Missing entry" if item == null else "Unknown filter")
			line.add_child(label)
		button(line, "Remove", func():
			var copy := values.duplicate()
			copy.remove_at(i)
			_write(node, field, copy)
		)
		if item is Resource and expanded.get(sub, false):
			if Graph.external(item):
				button(line,"Make local",func(): doc.make_unique(node,field,i); refresh.emit()).tooltip_text = "Copy the shared file into this entry for local editing."
			elif item is StatusForms.Regeneration:
				note("Heals each second using potency divided by the default duration.")
			else: _nested(_properties.bind(item, sub))
		explain(line, Help.describe(node,field))

func _move_entry(node: Resource, field: StringName, values: Array, index: int, delta: int) -> void:
	var copy := values.duplicate()
	var entry: Resource = copy.pop_at(index)
	copy.insert(index+delta,entry)
	_write(node,field,copy)

func _append(node: Resource, field: StringName, values: Array, item: Variant) -> void:
	var copy := values.duplicate()
	copy.append(item)
	_write(node, field, copy)

func _dictionary(node: Resource, field: StringName, title: String, values: Dictionary) -> void:
	var options := []
	if field == &"weights": options = assets.attributes
	elif field == &"modifiers": options = CombatStat.Type.keys()
	else: return
	var hints := ["Choose a new entry for " + title + "."]
	for option in options:
		hints.append("Add %s as a weighted source of attribute ranks." % option if field == &"weights" else Options.lookup("stat",option))
	picker(row(title), ["+ Add"] + options, 0, hints, func(i):
		if not i: return
		var key: Variant = StringName(options[i-1]) if field == &"weights" else i-1
		if not values.has(key): _set_entry(node, field, values, key, 1.0)
	)
	for key in values:
		var box := row(String(key) if field == &"weights" else options[key].capitalize())
		_text(box, values[key], func(v): _set_entry(node, field, values, key, v))
		button(box, "Remove", _set_entry.bind(node, field, values, key, null))

func _set_entry(node: Resource, field: StringName, values: Dictionary, key: Variant, amount: Variant) -> void:
	var copy := values.duplicate()
	if amount == null: copy.erase(key)
	else: copy[key] = amount
	_write(node, field, copy)
