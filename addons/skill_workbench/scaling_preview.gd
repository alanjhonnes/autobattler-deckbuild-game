@tool
extends VBoxContainer

const Chart = preload("res://app/story/scaling_chart.gd")
const Progression = preload("res://content/progression.tres")
const Value = SkillDefinition.Value
var chart: Chart
var inputs := {}
var ranks: Dictionary
var binding: Value
var term: FormulaTerm
var rule: AttributeScaling
var caption: String

func setup(owner: Resource, source: Resource, title: String, allocation: Dictionary) -> void:
	ranks = allocation
	caption = title
	if source is FormulaTerm:
		term = source
		rule = term.scaling
		caption = "Formula coefficient"
	else:
		rule = source.scaling
		if owner is SkillEffect or owner is SkillDefinition or owner is StatusDefinition:
			for candidate in owner.scalable_values():
				if candidate.parameter == source:
					binding = candidate
					break
		if not binding: binding = Value.new(source)
		if source.formula: caption += " · before formula"
	if not rule or not rule.valid() or not rule.weights: return
	for key in rule.weights:
		var row := HBoxContainer.new()
		add_child(row)
		var label := Label.new()
		label.text = "Preview rank · " + String(key)
		row.add_child(label)
		var spin := SpinBox.new()
		spin.max_value = Progression.prices.size()
		inputs[key] = spin
		spin.value = ranks.get(key,0)
		spin.tooltip_text = "Preview only. Each curve varies one attribute and holds the others at these ranks."
		spin.value_changed.connect(func(n):
			ranks[key] = int(n)
			if is_inside_tree(): get_tree().call_group(&"workbench_scaling_previews","redraw_curves")
			else: redraw_curves()
		)
		row.add_child(spin)
	add_to_group(&"workbench_scaling_previews")
	chart = Chart.new()
	chart.size_flags_horizontal = SIZE_SHRINK_BEGIN
	add_child(chart)
	redraw_curves()

func redraw_curves() -> void:
	var curves := {}
	for key in rule.weights:
		inputs[key].set_value_no_signal(ranks.get(key,0))
		var points := PackedFloat32Array()
		var sample := ranks.duplicate()
		for rank in Progression.prices.size()+1:
			sample[key] = rank
			points.append(rule.apply(term.coefficient,sample,true,term.scaling_mode == FormulaTerm.ScalingMode.FIXED) if term else binding.at_ranks(sample))
			if not is_finite(points[-1]):
				chart.hide()
				return
		curves[key] = points
	chart.show()
	chart.configure(caption,curves,ranks)
