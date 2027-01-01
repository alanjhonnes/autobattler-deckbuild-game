@tool
class_name SkillVisual
extends Resource

## A searchable label only. Playback uses the phase Resources below.
@export var motif: StringName = &"cut"
@export var tint := Color("ffe4b5")
@export var power := 0.0
@export var casting: VisualPhase
@export var projectile: ProjectileProfile
@export var impact: VisualPhase
@export var persistent: VisualPhase
## Allow this status to show its own weapon-triggered damage and minor stack applications.
@export var on_hit_feedback := false
@export var cast_audio := false
@export var icon: StringName = &"sword"

const Cue = preload("res://combat/view/presentation_cue.gd")
const AUDIO := [&"",&"frost",&"fire",&"shadow",&"ward",&"cast",&"heavy",&"bow",&"claw",&"blade",&"heal",&"interrupt",&"block"]
@export var audio_family: StringName
@export var cues: Array[Cue] = []

func valid_style() -> bool:
	if not Vector4(tint.r,tint.g,tint.b,tint.a).is_finite(): return false
	if (icon not in ICONS and not preload("res://combat/view/vfx/insignia.gd").PATHS.has(icon)) or audio_family not in AUDIO or not is_finite(power) or power < 0: return false
	if casting is ProjectileProfile or impact is ProjectileProfile or persistent is ProjectileProfile: return false
	for phase: VisualPhase in [casting,projectile,impact,persistent]:
		if phase and not phase.valid(): return false
	return not projectile or projectile.seconds > 0 or projectile.trajectory == ProjectileProfile.Path.BEAM

const ICONS := [&"barrier",&"blind",&"bow",&"crescent",&"cross",&"double",&"drain",&"drop",&"fire",&"flame",&"hammer",&"hex",&"lance",&"seal",&"shield",&"sight",&"skull",&"snow",&"spiral",&"sweep",&"sword",&"ward"]

func validate() -> PackedStringArray:
	var issues := PackedStringArray()
	if not valid_style(): issues.append("Invalid visual profile or audio family")
	var seen := {}
	for cue in cues:
		if not cue or not cue.valid() or seen.has(cue):
			issues.append("Missing, invalid or duplicate presentation cue")
		else: seen[cue] = true
	return issues

static func for_skill(skill: SkillDefinition, source: CombatantDefinition) -> SkillVisual:
	if skill == source.basic_attack and source.basic_visual:
		return source.basic_visual
	if skill.follows_weapon and source.equipment:
		return source.equipment.visual
	return skill.visual
