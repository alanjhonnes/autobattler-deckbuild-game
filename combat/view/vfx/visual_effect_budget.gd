@tool
class_name VisualEffectBudget
extends Resource

@export_range(0,8) var lights := 8
@export_range(1,18) var charges := 18
@export_range(1,162) var paths := 162
@export_range(0,162) var trails := 12
@export_range(0,4096) var particles := 512
@export_range(0,512) var impacts := 24
## Collapse repeated hits on the same anchor beyond this concurrent count.
@export_range(0,512) var overlap_threshold := 12
