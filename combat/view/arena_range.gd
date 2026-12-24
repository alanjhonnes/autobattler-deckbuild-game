extends Resource

## Inclusive, one-based expedition fight numbers. First matching entry wins.
@export_range(1,999) var first := 1
@export_range(1,999) var last := 1
const Definition = preload("res://combat/view/arena_definition.gd")
@export var level: Definition
