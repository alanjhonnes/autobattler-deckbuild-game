@tool
extends RefCounted

const Help = preload("field_help.gd")

# Stable option names keep the explanations independent of menu order.
const HINTS := {

	# test
	"test.at_least": "Pass when Value is greater than or equal to Threshold.",
	"test.above": "Pass only when Value is strictly greater than Threshold.",
	"test.at_most": "Pass when Value is less than or equal to Threshold.",
	"test.below": "Pass only when Value is strictly less than Threshold.",
	"test.equal": "Pass when Value approximately equals Threshold, allowing for rounding.",
	"test.all": "Require every child condition to pass.",
	"test.any": "Require at least one child condition to pass.",
	"test.not": "Reverse the result of exactly one child condition.",

	# timing
	"timing.weapon": "Use the equipped weapon's attack interval adjusted by attack speed and Weapon Speed.",
	"timing.cast": "Use Cast Time adjusted by the caster's casting speed.",
	"timing.instant": "Activate without a wind-up. Cooldown and recovery still apply.",

	# pattern
	"pattern.single": "Apply the primary effects to the chosen unit.",
	"pattern.rear": "Require the chosen unit to be in the rear rank.",
	"pattern.all": "Apply the primary effects once to each eligible unit on the selected side.",
	"pattern.self": "Target only the caster. Enable Targets Ally for this pattern.",

	# kind
	"kind.focus": "Prefer the enemy marked as the party's focus target.",
	"kind.lowest_health": "Prefer the lowest fraction of remaining HP, regardless of maximum HP.",
	"kind.missing_status": "Prefer units without the selected Status.",
	"kind.highest_query": "Prefer the largest result of Query and Measure.",
	"kind.lowest_query": "Prefer the smallest result of Query and Measure.",
	"kind.fastest_weapon": "Prefer the shortest interval between weapon attacks.",

	# measure
	"measure.count": "Count matching status instances, including repeated stacks.",
	"measure.distinct_statuses": "Count each matching status ID once even if it has multiple stacks.",
	"measure.distinct_types": "Count different skill types carried by the matching statuses.",
	"measure.shortest": "Read the shortest remaining duration among matches in seconds.",
	"measure.longest": "Read the longest remaining duration among matches in seconds.",
	"measure.present": "Return 1 if any status matches and 0 otherwise.",

	# source
	"source.any": "Accept statuses from any source.",
	"source.caster": "Match statuses applied by the caster.",
	"source.other": "Match statuses applied by someone other than the caster.",
	"source.specific": "Match statuses applied by the combatant identified by Source ID.",

	# role
	"role.default": "Use the Caster checkbox to choose between caster and target.",
	"role.owner": "Use the unit holding the reacting status.",
	"role.actor": "Use the unit performing the action that triggered this event.",
	"role.event_actor": "Use the unit performing the action that triggered this event.",
	"role.target": "Use the recipient of the triggering event.",
	"role.event_target": "Use the recipient of the triggering event.",
	"role.status_source": "Use the unit that originally applied the reacting status.",
	"role.original_target": "Use the original target before any redirection.",

	# category
	"category.any": "Accept every status category that satisfies the other filters.",
	"category.tag": "A marker that other skills and conditions can check.",
	"category.buff": "A beneficial status that can be queried as a positive effect.",
	"category.ailment": "A harmful condition tracked by ailment checks and cleansing effects.",
	"category.curse": "A hostile curse tracked separately from ailments.",
	"category.stance": "A timed stance that replaces the previous stance.",
	"category.empowerment": "A benefit consumed by qualifying actions according to its uses and filters.",

	# stacking
	"stacking.unique": "Prevent a second instance while this status is active.",
	"stacking.refresh": "Renew the existing status instead of creating another stack.",
	"stacking.independent": "Give each stack its own timer. Max Stacks and At Limit control overflow.",
	"stacking.replace_weaker": "Keep the higher potency. For equal potency keep the longer duration.",
	"stacking.extend_duration": "Add time while keeping the original potency and caster.",
	"stacking.add_potency": "Add strength while keeping the longer duration and original caster.",

	# at limit
	"at_limit.reject": "Refuse a new stack when Max Stacks has been reached.",
	"at_limit.refresh_oldest": "Reuse the oldest stack for the new application when full.",

	# application
	"application.status": "Report a standard status application event.",
	"application.protect": "Report a protection event so protection cues can respond.",
	"application.stack": "Report a stack application event for stack-specific feedback.",

	# amount mode
	"amount_mode.none": "Report no numeric amount for the application.",
	"amount_mode.potency": "Report the strength of the applied status.",
	"amount_mode.stack_count": "Report the number of stacks applied.",

	# operation
	"operation.flat": "Add a fixed amount to the affected stat.",
	"operation.increased": "Combine percentage changes additively. A value of 0.2 adds 20%.",
	"operation.multiply": "Apply a separate factor. A value of 1.5 multiplies the result by 1.5.",
	"operation.override": "Set the stat before its limits apply. Extra stacks do not multiply this value. Highest priority wins, with ties going to the last entry processed.",
	"operation.add": "Add Value times Coefficient to the base before percentage changes.",
	"operation.increase": "Add this contribution to the shared percentage bonus. Two 10% increases give 20%.",
	"operation.more": "Multiply separately by one plus this contribution. Two 10% bonuses give 21%.",
	"operation.extend": "Add Seconds to the remaining lifetime of each selected stack.",
	"operation.refresh": "Restore each selected stack to its original duration.",
	"operation.detonate": "Spend selected periodic stacks and deal their pending damage immediately.",
	"operation.convert": "Replace selected stacks using the destination application.",
	"operation.duplicate": "Copy eligible stacks up to the configured stack cap.",

	# scaling mode
	"scaling_mode.relative": "Scale the coefficient proportionally. A gain of 0.1 adds 10% of its base per weighted rank.",
	"scaling_mode.fixed": "Add the gain directly to the coefficient per weighted rank.",

	# check
	"check.prior_stacks": "Require at least Minimum stacks of Status in the pre-hit snapshot.",
	"check.prior_absent": "Require Status to have been absent immediately before the hit.",
	"check.empowered": "Run this branch only for an empowered action.",
	"check.condition": "Evaluate the nested combat condition before running this branch.",

	# basis
	"basis.flat": "Restore the specified HP amount, with optional formula and bonus multiplier.",
	"basis.hit_damage_percent": "Heal a percentage of HP lost to the triggering hit. Enter 25 for one quarter.",
	"basis.energy_percent_from_status": "Heal for energy spent times the triggering status potency divided by 100.",

	# order
	"order.newest": "Spend the most recently applied matching stacks first.",
	"order.oldest": "Spend the earliest applied matching stacks first.",
	"order.shortest": "Spend matching stacks closest to expiry first.",

	# output
	"output.damage": "Deal a hit to the target using the base amount plus the bonus per qualifying unit.",
	"output.adrenaline": "Grant the calculated adrenaline to the caster, up to their maximum.",

	# selection
	"selection.caster": "Apply this branch to the acting unit.",
	"selection.original": "Return to the original primary recipient.",
	"selection.current_enemy": "Use the enemy currently focused by the caster.",
	"selection.all_allies": "Consider all living allies, including the caster.",
	"selection.all_enemies": "Consider all living enemies for this branch.",
	"selection.lowest_ally": "Choose the eligible ally with the lowest remaining health fraction.",
	"selection.other_enemy": "Consider living enemies except the original recipient.",

	# scope
	"scope.skills": "Apply the empowerment to eligible skills only.",
	"scope.basic_attacks": "Apply the empowerment to basic attacks only.",
	"scope.any": "Allow both basic attacks and skills that satisfy the tag filters.",
	"scope.global": "Share one set of counters and cooldowns across all matching events.",
	"scope.target": "Track reaction progress separately for each target.",
	"scope.source": "Track reaction progress separately for each source.",
	"scope.skill": "Track reaction progress separately for each skill.",
	"scope.event": "Allow a response for every matching event.",
	"scope.activation": "Respond once per action activation across recipients.",
	"scope.recipient": "Respond once per recipient within the activation.",
	"scope.application": "Respond once for each distinct status application.",
	"scope.tick_recipient": "Respond once per recipient per simulation tick.",

	# side
	"side.actor": "Require the status owner to be the actor in the triggering event.",
	"side.target": "Require the status owner to be the event recipient.",
	"side.either": "Accept events on either side of the interaction.",

	# tag subject
	"tag_subject.action": "Check tags on the triggering action.",
	"tag_subject.status": "Check tags carried by the status involved in the event.",
	"tag_subject.source_skill": "Check the skill responsible for the triggering effect.",

	# ailment source
	"ailment_source.unfiltered": "Apply no additional restriction on the ailment source.",
	"ailment_source.caster": "Require a successful ailment application by the caster.",
	"ailment_source.hostile": "Require a successful ailment application against an opposing unit.",

	# trigger
	"trigger.unset": "No event is selected. Choose a trigger before saving.",
	"trigger.action_resolved": "React when an action finishes resolving.",
	"trigger.hit_attempt": "React when a hit is attempted, before its final outcome.",
	"trigger.hit_resolved": "React to the resolved hit result, including damage and block information.",
	"trigger.after_hit": "React during follow-up processing after a hit.",
	"trigger.buff_applied": "React to a beneficial buff application.",
	"trigger.interrupted_enemy": "React when an enemy activation is interrupted.",
	"trigger.stance_started": "React when a stance becomes active.",
	"trigger.stance_expired": "React when a stance runs out of time.",
	"trigger.stance_ended": "React when a stance ends, including replacement.",
	"trigger.empowerment_consumed": "React when an eligible action spends an empowerment.",
	"trigger.status_applied": "React to a status application. Use filters to require success or refresh.",
	"trigger.status_ended": "React when a status leaves play. Filters can distinguish expiry and replacement.",
	"trigger.damage_taken": "React when a unit takes damage. Event Amount supplies the damage value.",
	"trigger.block": "React when a hit is blocked.",
	"trigger.kill": "React to a defeat caused by damage.",
	"trigger.ailment_tick": "React when an ailment deals a periodic tick.",
	"trigger.health_crossing": "React when HP crosses the configured fraction in the selected direction.",

	# conditions
	"conditions.landed": "Require a hit that connected.",
	"conditions.damaged": "Require a hit that removed HP.",
	"conditions.survived": "Require the recipient to still be alive.",
	"conditions.interrupted": "Require a successful enemy interruption.",
	"conditions.present": "Require the recipient to have the selected status.",
	"conditions.absent": "Require the recipient to lack the selected status.",
	"conditions.applied": "Require a successful status application.",
	"conditions.refreshed": "Require an existing status to have been refreshed.",
	"conditions.consumed": "Require consumption of an empowerment matching the optional status filter.",
	"conditions.energy_spent": "Require the action to have paid some energy.",
	"conditions.adrenaline_spent": "Require the action to have paid some adrenaline.",
	"conditions.other_activation": "Exclude the activation that created this status.",
	"conditions.cursed_enemy": "Require a cursed opposing recipient.",
	"conditions.weaker": "Require the current status strength to be below the proposed application.",
	"conditions.expired": "Require the status to have ended because its timer ran out.",
	"conditions.replaced": "Require the status to have been displaced by another application.",
	"conditions.empowered": "Require an action enhanced by an empowerment.",

	# stat
	"stat.attack": "Adjust the attack value used by weapon-based damage.",
	"stat.attack_speed": "Adjust the rate of weapon attacks. Higher speed shortens the interval.",
	"stat.cast_speed": "Adjust the rate of timed casting.",
	"stat.weapon_damage": "Modify the weapon damage contribution.",
	"stat.block_chance": "Adjust the chance to block a hit.",
	"stat.armor": "Adjust the armor used in damage calculations.",
	"stat.recharge_rate": "Adjust how fast cooldowns recover.",
	"stat.max_health": "Adjust the maximum number of HP.",
	"stat.max_energy": "Adjust the energy capacity.",
	"stat.max_adrenaline": "Adjust the adrenaline capacity.",
	"stat.energy_regen": "Adjust how quickly energy regenerates.",
	"stat.hit_chance": "Adjust the chance that an attempted hit connects.",
	"stat.attack_block_chance": "Adjust block chance specifically against attacks.",
	"stat.hit_damage_taken": "Modify incoming hit damage.",
	"stat.healing_received": "Modify healing applied to this recipient.",
	"stat.healing_dealt": "Modify healing produced by this unit.",
	"stat.direct_damage_dealt": "Modify outgoing direct damage.",
	"stat.periodic_damage_dealt": "Modify outgoing damage over time.",
	"stat.damage": "Modify damage produced by the empowered action.",
	"stat.healing": "Modify healing produced by the empowered action.",
	"stat.potency": "Modify the strength of statuses the action applies.",
	"stat.energy": "Modify the action's energy cost.",
	"stat.adrenaline": "Modify the action's adrenaline cost.",
	"stat.speed": "Modify the speed of the empowered action.",
	"stat.output": "Modify the empowered action's output across applicable effect types.",
	"stat.penetration": "Adjust how much armor the empowered attack bypasses.",
	"stat.energy_refund": "Recover a fraction of energy paid when the action completes.",
	"stat.curse_duration": "Adjust how long curses from the empowered action last.",

	# trajectory
	"trajectory.straight": "Travel directly from the weapon tip to the target without an arc.",
	"trajectory.parabola": "Follow a symmetric arc whose midpoint rises by Height.",
	"trajectory.height_adjusted": "Blend Height and Far Height according to the target's position.",
	"trajectory.curve": "Use the Elevation curve to scale Height throughout the flight.",
	"trajectory.beam": "Connect the endpoints directly for the full activation time.",

	# layer
	"layer.ground": "Draw behind combatants at ground level.",
	"layer.foreground": "Draw in front of combatants.",

	# priority
	"priority.decorative": "Give this cosmetic detail the lowest priority under load.",
	"priority.normal": "Use the standard priority for routine effects.",
	"priority.high": "Favor this effect over normal and decorative details.",
	"priority.critical": "Give this effect the highest priority when visuals compete for budget.",

	# anchor
	"anchor.default": "Follow the phase's current point, including projectile movement.",
	"anchor.feet": "Attach to the combatant's ground position.",
	"anchor.source": "Attach to the source position of the visual.",
	"anchor.target": "Attach to the recipient of the effect.",
	"anchor.weapon": "Attach to the source's weapon tip.",
	"anchor.original_target": "Follow the original target before secondary targeting.",
	"anchor.caster": "Use the unit performing the event.",
	"anchor.granter": "Use the unit that granted the originating effect.",
	"anchor.reaction_owner": "Use the unit holding the status that triggered the reaction.",

	# event
	"event.hit": "Respond to a hit result. Use conditions to distinguish misses, blocks and damage.",
	"event.heal": "Respond when health is restored.",
	"event.interrupt": "Respond when an activation is interrupted.",
	"event.protect": "Respond to a protection application.",
	"event.status": "Respond to a standard status application.",
	"event.stack_applied": "Respond to a stack application.",
	"event.periodic_damage": "Respond to a tick of damage over time.",
	"event.cleanse": "Respond when a cleansing effect removes statuses.",
	"event.empowerment_granted": "Respond when a unit receives an empowerment.",
	"event.empowerment_refreshed": "Respond when an existing empowerment is renewed.",
	"event.empowerment_consumed": "Respond when an action uses an empowerment.",
	"event.empowerment_expired": "Respond when an empowerment runs out of time.",
	"event.expire": "Respond when a timed status expires.",
	"event.passive": "Respond to a passive effect event.",
	"event.start": "Respond when an action begins.",
	"event.cancel": "Respond when an action is cancelled.",
	"event.defeat": "Respond when a combatant is defeated.",
	"event.indirect_damage": "Respond to damage that bypasses the direct hit sequence.",
	"event.stacks_consumed": "Respond when status stacks are spent.",

	# audio
	"audio_family.none": "Leave the sound family unspecified. A visual cue can play without its own audio.",
	"audio_family.cast": "Use the general spellcasting sound.",
	"audio_family.fire": "Use the fire variant of the casting sound.",
	"audio_family.frost": "Use the frost variant of the casting sound.",
	"audio_family.shadow": "Use the shadow variant of the casting sound.",
	"audio_family.ward": "Use the defensive ward variant of the casting sound.",
	"audio_family.heavy": "Play a heavy weapon impact.",
	"audio_family.bow": "Play the ranged bow sound.",
	"audio_family.claw": "Use the claw variant of the blade strike.",
	"audio_family.blade": "Play a cutting weapon strike.",
	"audio_family.heal": "Use healing feedback. A healing cue plays only for a positive amount.",
	"audio_family.interrupt": "Play the sound of an interrupted action.",
	"audio_family.block": "Play the defensive block sound.",

	# sample
	"sample.first_event": "Preview one matching event with no previous response.",
	"sample.same_event_again": "Repeat the same event to test duplicate suppression.",
	"sample.another_recipient": "Change the target while keeping the activation the same.",
	"sample.next_tick": "Repeat on the following simulation tick to check tick limits.",
	"sample.new_application": "Simulate another application to test application-based repetition.",
	"sample.new_activation": "Simulate a separate action to test activation-based repetition.",

	# ramp
	"ramp.none": "Remove the custom track and use the component default.",
	"ramp.fade_out": "Start opaque and finish transparent.",
	"ramp.fade_in": "Start transparent and finish opaque.",
	"ramp.pulse": "Fade in to full opacity halfway through, then fade out.",
	"ramp.linear": "Progress at a constant rate from zero to one.",
	"ramp.ease_in": "Start slowly and accelerate toward the end.",
	"ramp.ease_out": "Start quickly and slow down toward the end.",
	"ramp.arc": "Rise to a peak halfway through, then return to zero.",
	"ramp.current": "Keep the existing points and their interpolation.",

	# behavior
	"behavior.periodic_damage": "Deal damage at the applied potency per second, paid at the configured interval.",
	"behavior.mitigation": "Use status potency to absorb incoming hit damage.",
	"behavior.regeneration": "Heal each second using applied potency divided by the positive default duration.",

	# shape
	"shape.orbit": "Arrange moving elements around the anchor.",
	"shape.charges": "Display indicators for remaining charges.",
	"shape.rising": "Send aura particles upward around the unit.",
	"shape.caster": "Draw the casting circle at the caster.",
	"shape.allies": "Draw casting circles for allied units.",
	"shape.targets": "Draw casting circles at the action targets.",
	"shape.standard": "Use the regular charge buildup.",
	"shape.small": "Use a compact charge effect.",
	"shape.magic": "Build a magical glow during casting.",
	"shape.flame": "Use a fiery charge buildup.",
	"shape.eclipse": "Use a dark eclipse motif.",
	"shape.plates": "Arrange armor plates around the recipient.",
	"shape.facets": "Use angular shield facets.",
	"shape.sun": "Use a sun-shaped guard emblem.",
	"shape.guard": "Display a defensive guard motif.",
	"shape.wings": "Frame the recipient with wings.",
	"shape.bands": "Wrap bands around the recipient.",
	"shape.fury": "Use the offensive fury buff motif.",
	"shape.focus": "Use a focused concentration motif.",
	"shape.aim": "Display a mark for improved aim.",
	"shape.haste": "Use the speed buff motif.",
	"shape.arrow": "Draw an arrow along the flight path.",
	"shape.fire": "Draw a fire projectile.",
	"shape.seal": "Carry a seal emblem along the path.",
	"shape.star": "Use a star-shaped projectile.",
	"shape.bloom": "Open a flower-like burst at the anchor.",
	"shape.mane": "Use the mane-shaped healing effect.",
	"shape.pulse": "Send a healing pulse outward.",
	"shape.cleanse": "Use the cleansing burst.",
	"shape.helix": "Twist strands around the recipient.",
	"shape.return": "Show the returning recovery effect.",
	"shape.renew": "Show the renewal effect.",
	"shape.sight": "Use a targeting mark on impact.",
	"shape.shatter": "Break the sigil into fragments.",
	"shape.barrier": "Use a protective barrier impact.",
	"shape.spark": "Emit small points of light.",
	"shape.shard": "Emit angular fragments.",
	"shape.ember": "Emit glowing embers.",
	"shape.droplet": "Emit rounded drops.",
	"shape.glint": "Emit bright glints.",
	"shape.nova": "Burst outward from the center.",
	"shape.flare": "Use a bright flaring impact.",
	"shape.dart": "Use a compact dart strike.",
	"shape.lock": "Use the locking spell motif.",
	"shape.break": "Show a breaking spell impact.",
	"shape.torch": "Use a torch-like flame.",
	"shape.lance": "Use a narrow piercing spell impact.",
	"shape.ice": "Show a frost impact.",
	"shape.curse": "Mark the recipient with a curse effect.",
	"shape.siphon": "Use the draining spell motif.",
	"shape.orb": "Use a rounded magical burst.",
	"shape.spiral": "Arrange the support effect in a spiral.",
	"shape.sunrise": "Use a rising sun motif.",
	"shape.ward": "Use a defensive ward motif.",
	"shape.contact": "Show a standard weapon strike.",
	"shape.needle": "Use a fine, concentrated puncture.",
	"shape.flank": "Use the flanking strike motif.",
	"shape.verdict": "Use a decisive finishing strike motif.",
	"shape.maul": "Show a heavy blunt impact.",
	"shape.fracture": "Show a cracking impact.",
	"shape.fang": "Use a biting strike motif.",
	"shape.hook": "Use a curved hooking strike.",
	"shape.fan": "Spread the strike into a fan.",
	"shape.pierce": "Show a penetrating strike.",

	# component
	"component.shout_art": "Show an expanding shout with its selected emblem.",
	"component.signet_art": "Animate the signet emblem as the skill activates.",
	"component.weapon_art": "Display an emblem for a weapon enhancement.",
	"component.impact_shape": "Draw a shaped impact at the contact point.",
	"component.aura": "Surround the unit with orbiting or rising details or charge markers.",
	"component.beam": "Connect source and target with a continuous stroke.",
	"component.casting_circle": "Mark the caster or affected units during preparation.",
	"component.charge": "Show energy gathering before release.",
	"component.explosion": "Add a radial burst or a flame front.",
	"component.flash": "Add a brief bright area at the anchor.",
	"component.glow": "Draw a soft halo with adjustable falloff.",
	"component.light": "Illuminate the surrounding scene.",
	"component.periodic": "Show feedback for a recurring effect.",
	"component.projectile_body": "Draw the moving object on a flight path.",
	"component.returning_particles": "Move particles between the anchor and source.",
	"component.ring": "Draw an expanding or contracting outline.",
	"component.ripple": "Send a circular ripple outward.",
	"component.shield": "Surround the anchor with a shield.",
	"component.sigil": "Draw a rotating glyph with radial markings.",
	"component.sigil_hit": "Show a sigil activating on impact.",
	"component.slash": "Draw one or more sweeping weapon strokes.",
	"component.spark": "Scatter particles with adjustable direction and gravity.",
	"component.star": "Add a starburst at the anchor.",
	"component.support": "Add a supportive burst or ward.",
	"component.trail": "Draw a ribbon or plume behind a projectile.",
	"component.guard_impact": "Show a protective or weapon buff impact.",
	"component.restoration_impact": "Show healing or cleansing feedback.",
	"component.spell_impact": "Show a themed magical impact.",
	"component.weapon_impact": "Show contact from a weapon hit.",
	"component.sigil_art": "Display an orbiting or activated sigil.",
	"component.emblem_component": "Draw a selected insignia at the anchor.",
}

static func lookup(group: String, label: String) -> String:
	return HINTS.get(group + "." + label.to_lower().replace(" ", "_"), "")

static func choices(group: String, labels: Array) -> Array:
	return labels.map(func(label): return lookup(group,label))

static func property(node: Resource, field: StringName, labels: Array, values: Array) -> Array:
	if node is CombatValue and field == &"field":
		return values.map(func(id): return Help.FIELD_HINTS.get(id,""))
	var group := String(field)
	if field == &"subject" or (node is TriggeredReaction and field in [&"source",&"recipient"]):
		group = "role"
	if node is SkillVisual.Cue and field == &"source": group = "anchor"
	if field in [&"symbol",&"icon"]:
		var hints := []
		for label in labels:
			if field == &"icon": hints.append("Show the %s icon in the interface. This does not change the animation." % label)
			else: hints.append("Draw the %s insignia on this visual component." % label)
		return hints
	return choices(group,labels)

static func asset(item: Resource, label: String, field: StringName) -> String:
	if not item:
		match field:
			&"profession": return "Allow any profession to use this skill."
			&"weapon": return "Remove the requirement for a particular weapon."
			&"bonus_status": return "Disable the conditional damage bonus."
		return "Clear the %s reference." % String(field).capitalize()
	var hint := "Use %s for %s." % [label,String(field).capitalize()]
	if item is StatusDefinition:
		hint += " Default duration: %s." % (str(item.duration) + " s" if item.duration else "untimed")
	elif item is WeaponDefinition:
		hint += " Base attack %s every %s s." % [item.attack_damage,item.attack_time]
	elif item is SkillVisual:
		hint += " Visual motif: %s." % item.motif
	if item.resource_path: hint += "\n" + item.resource_path
	return hint

static func links(paths: Array) -> Array:
	var result := ["Choose a shared resource to link to this slot."]
	for path in paths: result.append("Link this file as a shared resource.\n" + path)
	return result

static func install(menu: OptionButton, hints: Array) -> void:
	assert(menu.item_count == hints.size())
	for i in menu.item_count:
		menu.get_popup().set_item_tooltip(i,hints[i])
	update(menu)
	menu.item_selected.connect(func(i): update(menu,i))

static func update(menu: OptionButton, index := -1) -> void:
	if index < 0: index = menu.selected
	if index < 0: return
	menu.tooltip_text = menu.get_popup().get_item_tooltip(index)
	var row := menu.get_parent()
	if row is HBoxContainer and row.get_child(0) is Label:
		var label: Label = row.get_child(0)
		label.tooltip_text = menu.tooltip_text
		label.mouse_filter = Control.MOUSE_FILTER_PASS
