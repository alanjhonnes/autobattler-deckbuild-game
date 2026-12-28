extends Resource

enum Anchor { TARGET, CASTER }
@export var event := BattleEvent.HEAL
@export var anchor := Anchor.TARGET
@export var visual: SkillVisual
@export var audio_family: StringName

func valid() -> bool:
	return event in [BattleEvent.HIT,BattleEvent.HEAL,BattleEvent.INTERRUPT,BattleEvent.PROTECT,BattleEvent.STATUS,
		BattleEvent.APPLY_STACK,BattleEvent.PERIODIC_DAMAGE,BattleEvent.CLEANSE,BattleEvent.GRANT,BattleEvent.REFRESH,
		BattleEvent.CONSUME,BattleEvent.GRANT_EXPIRED] and anchor in Anchor.values() and (visual or audio_family) and (
		not visual or visual.valid_style()) and audio_family in SkillVisual.AUDIO
