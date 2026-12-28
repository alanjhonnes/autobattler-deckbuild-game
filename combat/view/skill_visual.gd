class_name SkillVisual
extends Resource

## Finite rendering motifs are independent of content identity.
@export var motif: StringName = &"cut"
@export var tint := Color("ffe4b5")
@export var power := 0.0
@export var flight := 0
@export var icon: StringName = &"sword"

const Cue = preload("res://combat/view/presentation_cue.gd")
const AUDIO := [&"",&"frost",&"fire",&"shadow",&"ward",&"cast",&"heavy",&"bow",&"claw",&"blade",&"heal",&"interrupt",&"block"]
@export var audio_family: StringName
@export var cues: Array[Cue] = []

func cue_for(kind: StringName) -> Cue:
	for cue in cues:
		if cue.event == kind: return cue
	return null

func valid_style() -> bool:
	return motif in MOTIFS and icon in ICONS and audio_family in AUDIO and is_finite(power) and flight >= 0

const MOTIFS := [&"arrow",&"barrier",&"bloom",&"bolt",&"claw",&"crescent",&"cross",&"cut",&"dart",&"double",&"drain",&"eclipse",&"fangs",&"flame",&"guard",&"mortar",&"quake",&"seal",&"shatter",&"sight",&"spiral",&"sunrise",&"thrust",&"ward",&"wave"]
const ICONS := [&"barrier",&"blind",&"bow",&"crescent",&"cross",&"double",&"drain",&"drop",&"fire",&"flame",&"hammer",&"hex",&"lance",&"seal",&"shield",&"sight",&"skull",&"snow",&"spiral",&"sweep",&"sword",&"ward"]

func validate() -> PackedStringArray:
	var issues := PackedStringArray()
	if not valid_style(): issues.append("Invalid visual profile or audio family")
	var seen := {}
	for cue in cues:
		if not cue or not cue.valid() or seen.has(cue.event):
			issues.append("Missing, invalid or duplicate presentation cue")
		else: seen[cue.event] = true
	return issues

static func for_skill(skill: SkillDefinition, source: CombatantDefinition) -> SkillVisual:
	if skill == source.basic_attack and source.basic_visual:
		return source.basic_visual
	if skill.follows_weapon and source.equipment:
		return source.equipment.visual
	return skill.visual
