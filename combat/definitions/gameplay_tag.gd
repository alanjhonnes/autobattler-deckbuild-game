class_name GameplayTag
extends RefCounted

const ATTACK := &"attack"
const SPELL := &"spell"
const WEAPON := &"weapon"
const BASIC := &"basic"
const HEALING := &"healing"
const DAMAGE := &"damage"
const STANCE := &"stance"
const INSTANT := &"instant"

static func valid(required: Array[StringName], excluded: Array[StringName], any_tags: Array[StringName] = []) -> bool:
	for tag in required:
		if tag.is_empty() or tag in excluded: return false
		for parent in SkillTypeRegistry.resolve(SkillTypeRegistry.bit(tag)):
			if parent in excluded: return false
	if &"" in excluded or &"" in any_tags: return false
	for tag in any_tags:
		if tag not in excluded: return true
	return any_tags.is_empty()

static func matches(tags: Array[StringName], required: Array[StringName], excluded: Array[StringName], any_tags: Array[StringName] = []) -> bool:
	for tag in required:
		if tag not in tags: return false
	for tag in excluded:
		if tag in tags: return false
	for tag in any_tags:
		if tag in tags: return true
	return any_tags.is_empty()
