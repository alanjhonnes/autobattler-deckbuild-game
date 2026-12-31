class_name StatusApplicationResult
extends RefCounted

enum Outcome { REJECTED, CREATED, REFRESHED, MERGED, ROTATED }
var outcome := Outcome.REJECTED
var applied := false
var refreshed := false
var instance: StatusInstance
var event: BattleEvent
var displaced: StatusInstance
var replaced_stance: StatusInstance
