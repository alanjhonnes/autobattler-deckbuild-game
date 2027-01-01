@tool
extends RefCounted

const Graph = preload("graph.gd")
const Slots = preload("slots.gd")

# Native validators decide whether saving is legal. Only resolve locations for
# errors they actually returned, most specific owner first.
const FIELDS := {
	"Missing executable effect":"effects", "Invalid condition context":"condition",
	"missing targeting policy":"targeting", "unknown targeting pattern":"targeting.pattern",
	"missing visual profile":"visual", "Invalid activation requirement":"activation_requirement",
	"Empty gameplay tag":"tags", "Unknown skill type":"type_flags",
	"costs must be nonnegative":"energy_cost_parameter adrenaline_cost_parameter",
	"timing must be finite and nonnegative":"cooldown_parameter cast_time_parameter aftercast weapon_speed",
	"weapon_speed must be positive":"weapon_speed", "cast_time must be positive":"cast_time_parameter",
	"Cast formula requires cast timing":"cast_time_parameter.formula timing",
	"Spells require energy":"type_flags energy_cost_parameter",
	"This type requires cast timing":"type_flags timing",
	"Flash Enchantments and Shouts must be instant":"type_flags timing",
	"Flash Enchantments must target self":"type_flags targets_ally targeting.pattern",
	"Signets cannot cost resources":"type_flags energy_cost_parameter adrenaline_cost_parameter",
	"Stances must be instant and self-targeted":"timing targets_ally targeting.pattern",
	"Stance requires a stance effect":"type_flags effects", "Sigil requires a Spell empowerment":"type_flags effects",
	"Curse requires an enemy curse effect":"type_flags targets_ally effects", "Expected a timed beneficial status":"type_flags effects",
	"Buffs are nonmagical":"type_flags",
	"Invalid trigger key, hook or roles":"key trigger side recipient source",
	"Invalid trigger limits":"cooldown activation_limit every scope", "Invalid health threshold":"health_threshold",
	"Conflicting trigger tags":"required_tags excluded_tags any_tags", "Missing trigger status":"conditions status",
	"Ailment source requires a status application":"ailment_source trigger",
	"Strength comparison requires a status payload":"conditions effects",
	"Status end triggers run for every departure":"trigger conditions once_per_action",
	"End filters require STATUS_ENDED":"trigger self_end_only",
	"Invalid trigger condition":"condition", "Unknown trigger condition":"conditions",
	"Damage and block rules always run per event":"trigger once_per_action",
	"Invalid exclusive status group":"exclusive_group stacking", "Invalid conditional Attack bonus":"attack_bonus_parameter attack_condition",
	"Only conditional Attack bonuses support hit formulas":"attack_bonus_parameter.formula attack_condition",
	"Invalid status application":"application amount_mode", "Expected empowerment definition":"category",
	"Invalid independent stack limit":"max_stacks stacking", "Refresh oldest needs a positive independent stack limit":"at_limit stacking max_stacks",
	"Invalid merge limit":"max_potency max_duration", "Merge limits require a merge policy":"stacking max_potency max_duration",
	"Extending requires a timed status":"duration stacking", "Empowerments require refresh stacking":"category stacking",
	"Stances require a positive duration and refresh stacking":"category duration stacking",
	"unknown status category":"category", "unknown stacking policy":"stacking", "invalid status duration":"duration",
	"Stun needs a positive duration":"stuns duration", "invalid stat modifier":"modifiers",
	"Conflicting empowerment tags":"required_tags excluded_tags any_tags", "Invalid empowerment modifier":"bonuses",
	"Invalid AI combat condition":"condition", "Missing or conflicting equipped skill tags":"required_tags excluded_tags any_tags",
	"Invalid party check":"minimum condition any_match", "Invalid pending damage check":"ailment minimum",
	"Invalid status window":"query minimum measure",
	"Invalid empowerment definition":"scope uses bonuses category stacking",
	"Invalid cooldown adjustment":"required_tags excluded_tags seconds percent",
	"periodic interval must be positive":"interval",
	"Invalid stat modifier":"value", "Unknown stat or operation":"stat operation", "Negative stat multiplier":"operation value",
	"Invalid operation or stack limit":"operation count stack_cap", "Expected an independent timed ailment":"ailment",
	"Invalid extension":"seconds", "Conversion requires one timed destination stack":"operation destination",
	"Only conversion accepts a destination":"operation destination", "Invalid status or potency":"status potency_parameter",
	"Invalid stack count":"stack_count_parameter", "Invalid duration":"duration_parameter", "Explicit duration must be positive":"duration_parameter",
	"Cleanse does not support formulas":"stacks_parameter.formula", "invalid cleanse parameter":"stacks_parameter",
	"Invalid cleanse or healing amount":"stacks per_stack", "Invalid conditional branch":"check effects",
	"Invalid effect condition":"condition", "Missing prior status":"status", "Empowered checks do not use a status":"check status",
	"Invalid stack threshold or cost":"minimum consume", "Only ailment stacks can be spent":"status consume",
	"Invalid consumption query":"query", "Invalid consumption limits":"count minimum order",
	"invalid weapon damage percentage":"amount_parameter bonus_parameter", "Conditional bonus does not support formulas":"bonus_parameter.formula",
	"invalid damage parameter":"amount_parameter bonus_parameter", "Expected a periodic damage status":"status",
	"Scale stacks instead of overriding status damage":"stack_count_parameter potency_parameter", "Expected exactly one empowerment":"status stack_count_parameter",
	"invalid guard parameter":"potency_parameter", "Formula requires flat heal basis":"amount_parameter.formula basis",
	"Invalid healing condition":"bonus_condition", "Targeted bonuses require flat healing":"basis bonus_condition",
	"Invalid heal multiplier":"bonus_multiplier", "invalid heal parameter":"amount_parameter", "Invalid indirect damage":"amount_parameter",
	"Invalid multi-hit count or strike":"hit_count_parameter strike", "Nested multi-hit effect":"strike",
	"Negative party effect":"base_parameter per_unit_parameter", "invalid protection parameter":"potency_parameter duration_parameter",
	"Missing stance status":"status", "Invalid targeted branch":"selection effects", "Invalid recipient condition":"condition"
}

static func fields_issue(issues: Array, code: String, at: String, message: String, fields: Array) -> void:
	var paths := []
	for field in fields: paths.append(at + "." + field)
	if not paths: paths.append(at)
	issues.append({"path":paths[0],"paths":paths,"message":message,"code":code})

static func report(root: Resource, at: String, errors: PackedStringArray, issues: Array) -> void:
	if errors.is_empty(): return
	var before := issues.size()
	var remaining := Array(errors)
	_locate(root,at,remaining,issues,{},false)
	for error in remaining: _native(root,at,error,issues)
	# A location lookup must never turn a validation failure into a successful save.
	if before == issues.size():
		for error in errors: _native(root,at,error,issues)

static func _native(node: Resource, at: String, error: String, issues: Array) -> void:
	var fields := []
	var names: String = FIELDS.get(error,"")
	if error.begins_with("Use the type picker"): names = "tags type_flags"
	if error == "Missing or conflicting equipped skill tags" and "any_equipped" in node: names = "any_equipped.required_tags any_equipped.excluded_tags any_equipped.any_tags"
	for field in names.split(" ",false):
		if field.get_slice(".",0) not in Graph.fields(node): continue
		var value: Variant = node.get(field.get_slice(".",0))
		if value is CombatCondition:
			var reaction := node is TriggeredReaction
			var action := reaction or node is ConditionalEffect
			var event: bool = node.trigger in TriggeredReaction.AMOUNT_HOOKS if reaction else error == "Invalid effect condition"
			if not value.valid(action,event,[],reaction):
				fields.append_array(_condition(value,field,action,event,reaction))
				continue
		if value is StatusQuery and not value.valid():
			fields.append_array(query_fields(value,field))
			continue
		if value == null and "." in field: field = field.get_slice(".",0)
		fields.append(field)
	fields_issue(issues,"validation",at,error + (". Review this resource." if not fields else ". Check the linked settings."),fields)

static func query_fields(query: StatusQuery, prefix: String) -> Array:
	var fields := []
	if query.count_limit < 0: fields.append(prefix+".count_limit")
	if query.category != -1 and query.category not in StatusDefinition.Category.values(): fields.append(prefix+".category")
	if query.source not in StatusQuery.Source.values(): fields.append(prefix+".source")
	if query.source == StatusQuery.Source.SPECIFIC and query.source_id < 0: fields.append_array([prefix+".source",prefix+".source_id"])
	for kind in query.required_types:
		if kind not in SkillTypeRegistry.IDS:
			fields.append(prefix+".required_types")
			break
	if not is_finite(query.minimum_seconds) or query.minimum_seconds < 0: fields.append(prefix+".minimum_seconds")
	if not is_finite(query.maximum_seconds): fields.append(prefix+".maximum_seconds")
	elif query.maximum_seconds != -1 and query.maximum_seconds < query.minimum_seconds:
		fields.append_array([prefix+".minimum_seconds",prefix+".maximum_seconds"])
	return fields

static func _value_fields(value: CombatValue, prefix: String) -> Array:
	var fields := [prefix+".field"]
	if value.subject != -1: fields.append(prefix+".subject")
	if value.field == CombatValue.Field.QUERY:
		if not value.query: fields.append(prefix+".query")
		else: fields.append_array(query_fields(value.query,prefix+".query"))
		if value.measure not in StatusQuery.Measure.values(): fields.append(prefix+".measure")
	if value.field in [CombatValue.Field.STACKS,CombatValue.Field.SHORTEST,CombatValue.Field.LONGEST]: fields.append(prefix+".status")
	return fields

static func _condition(rule: CombatCondition, prefix: String, action: bool, event: bool, roles: bool) -> Array:
	var fields := []
	if rule.test not in CombatCondition.Test.values(): fields.append(prefix+".test")
	elif rule.test < CombatCondition.Test.ALL:
		if rule.children: fields.append_array([prefix+".test",prefix+".children"])
		if not is_finite(rule.threshold): fields.append(prefix+".threshold")
		if not rule.value: fields.append(prefix+".value")
		elif not rule.value.valid(action,event,roles): fields.append_array(_value_fields(rule.value,prefix+".value"))
	elif not rule.children or (rule.test == CombatCondition.Test.NOT and rule.children.size() != 1):
		fields.append_array([prefix+".test",prefix+".children"])
	# A malformed parent still has editable children. Structure validation
	# already rejected cycles, so collect all descendant errors in one pass.
	for i in rule.children.size():
		var child := rule.children[i]
		var path := prefix+".children[%d]" % i
		if not child is CombatCondition: fields.append(path)
		else: fields.append_array(_condition(child,path,action,event,roles))
	return fields

static func _locate(node: Resource, at: String, errors: Array, issues: Array, keys: Dictionary, event: bool) -> void:
	if errors.is_empty(): return
	if node is TriggeredReaction: event = node.trigger in TriggeredReaction.AMOUNT_HOOKS
	if node is SkillEffect or node is TriggeredReaction:
		var duplicate := "Missing or duplicate status trigger" if node is TriggeredReaction else "Duplicate effect key " + String(node.key)
		if keys.has(node.key) and (node is TriggeredReaction or keys[node.key].node != node) and duplicate in errors:
			errors.erase(duplicate)
			issues.append({"code":"duplicate","path":at+".key","paths":[keys[node.key].path,at+".key"],"message":duplicate + ". Rename one key."})
		else: keys[node.key] = {"node":node,"path":at+".key"}
	if node is StatusDefinition:
		for i in node.stat_modifiers.size():
			var modifier: Resource = node.stat_modifiers[i]
			var sub := at+".stat_modifiers[%d]" % i
			_locate(modifier,sub,errors,issues,{},false)
			for message in StatusDefinition.Modifier.validate_all([modifier]):
				if message in errors:
					errors.erase(message)
					_native(modifier,sub,message,issues)
		for i in node.behaviors.size():
			for message in node.behaviors[i].validate():
				if message in errors:
					errors.erase(message)
					_native(node.behaviors[i],at+".behaviors[%d]" % i,message,issues)
		if node is EmpowermentDefinition:
			for i in node.bonuses.size():
				_locate(node.bonuses[i],at+".bonuses[%d]" % i,errors,issues,{},false)
				if not node.bonuses[i].valid() and "Invalid empowerment modifier" in errors:
					errors.erase("Invalid empowerment modifier")
					fields_issue(issues,"validation",at+".bonuses[%d]" % i,"Choose a valid operation and amount for this stat.",["stat","operation","value"])
	var branch_keys := {} if node is TriggeredReaction else keys
	for slot in Slots.for_owner(node):
		var items: Variant = node.get(slot.field)
		if not slot.many: items = [items]
		for i in items.size():
			if not items[i]: continue
			var sub := at + "." + String(slot.field) + ("[%d]" % i if slot.many else "")
			_locate(items[i],sub,errors,issues,branch_keys,event)
	for field in Graph.fields(node):
		if not node.get(field) is ScalableParameter: continue
		var parameter: ScalableParameter = node.get(field)
		var path := at + "." + field
		if not is_finite(parameter.base) and "Invalid parameter base" in errors:
			errors.erase("Invalid parameter base")
			fields_issue(issues,"validation",path,"Use a finite base amount.",["base"])
		if parameter.scaling and not parameter.scaling.valid() and "Invalid attribute scaling" in errors:
			errors.erase("Invalid attribute scaling")
			_scaling(parameter.scaling,path+".scaling",issues)
		var formula := parameter.formula
		if not formula: continue
		var caster := node is SkillDefinition
		var reason := "Action formulas require caster values" if caster else "Invalid effect formula"
		if node is StatusDefinition or node is StatusDefinition.Modifier or node is EmpowermentModifier: reason = "Only conditional Attack bonuses support hit formulas"
		if reason == "Only conditional Attack bonuses support hit formulas" and reason in errors and formula.valid(event):
			errors.erase(reason)
			var fields := [String(field)+".formula"]
			if field == &"attack_bonus_parameter": fields.append("attack_condition")
			fields_issue(issues,"formula",at,"Remove Formula or use it on a conditional Attack bonus.",fields)
		if reason in errors and not formula.valid(event,caster):
			for term in formula.terms:
				if term.scaling and not term.scaling.valid(): errors.erase("Invalid attribute scaling")
			errors.erase(reason)
			_formula(formula,path+".formula",event,caster,issues)
	if node is ConditionalEffect and node.condition and not node.condition.valid(true,event) and "Invalid condition context" in errors:
		errors.erase("Invalid condition context")
		_native(node,at,"Invalid condition context",issues)
	if node is SkillEffect or node is TriggeredReaction:
		for error in node.validate():
			if node is TriggeredReaction and error in ["Invalid effect formula","Invalid attribute scaling","Invalid parameter base"]: continue
			if error in errors:
				errors.erase(error)
				_native(node,at,error,issues)

static func _scaling(rule: AttributeScaling, at: String, issues: Array) -> void:
	var fields := []
	if rule.step_ranks < 1: fields.append("step_ranks")
	if not is_finite(rule.add_per_step): fields.append("add_per_step")
	if not is_finite(rule.gain): fields.append("gain")
	if not is_finite(rule.minimum) or rule.minimum < 0: fields.append("minimum")
	for weight in rule.weights.values():
		if not is_finite(weight): fields.append("weights"); break
	fields_issue(issues,"scaling",at,"Use finite scaling values, a nonnegative minimum and at least one rank per step.",fields)

static func _formula(formula: EffectFormula, at: String, event: bool, caster: bool, issues: Array) -> void:
	if not formula.terms:
		fields_issue(issues,"formula",at,"Empty formula. Add a term and choose its Value, or remove Formula to use the base amount.",["terms"])
	if not is_finite(formula.minimum) or formula.minimum < 0:
		fields_issue(issues,"formula",at,"Choose a finite, nonnegative minimum.",["minimum"])
	if not is_finite(formula.maximum) or (formula.maximum != -1 and formula.maximum < formula.minimum):
		fields_issue(issues,"formula",at,"Set Maximum to −1 or at least Minimum.",["maximum","minimum"])
	for i in formula.terms.size():
		var term := formula.terms[i]
		if term.valid(event,caster): continue
		var path := at + ".terms[%d]" % i
		var fields := []
		if not is_finite(term.coefficient): fields.append("coefficient")
		if term.operation not in FormulaTerm.Operation.values(): fields.append("operation")
		if term.scaling_mode not in FormulaTerm.ScalingMode.values(): fields.append("scaling_mode")
		if term.scaling and not term.scaling.valid(): _scaling(term.scaling,path+".scaling",issues)
		if caster and not term.value.caster: fields.append("value.caster")
		if not term.value.valid(not caster,event):
			fields.append_array(_value_fields(term.value,"value"))
		if fields: fields_issue(issues,"formula",path,"Use caster values for action formulas." if caster else "Choose a valid term and a Value available in this context.",fields)
