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

static func valid(required: Array[StringName], excluded: Array[StringName]) -> bool:
	for tag in required:
		if tag.is_empty() or tag in excluded: return false
	return &"" not in excluded

static func matches(tags: Array[StringName], required: Array[StringName], excluded: Array[StringName]) -> bool:
	for tag in required:
		if tag not in tags: return false
	for tag in excluded:
		if tag in tags: return false
	return true
