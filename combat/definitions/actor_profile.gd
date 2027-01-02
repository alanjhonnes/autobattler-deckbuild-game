@tool
class_name ActorProfile
extends Resource

enum Shape { WARRIOR, RANGER, CLERIC, WARDEN, ESCORT, BOMBARDIER, BURROWER, PALADIN, SORCERER, WARLOCK }
enum Rank { FRONT, MIDDLE, BACK }
@export var shape := Shape.WARRIOR
@export var chest_height := 67
@export var pixel_size := 4
@export var reverse := false
@export var shadow_radius := 51
@export var weapon_tip := Vector2.ZERO
@export var ranged := false
@export var rank := Rank.MIDDLE
@export var tint := Color("e6ad56")
