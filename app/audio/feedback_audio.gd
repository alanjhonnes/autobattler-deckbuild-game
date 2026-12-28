extends Node

signal played(cue: StringName)
signal settings_changed

const DEFAULTS := {"Master":85,"Music":65,"Combat":85,"Interface":80,"Ambience":55,"Rewards":80}
const LABELS := {"Rewards":"Rewards & Results"}
const ATTACK_PITCH := {"pitch_variance":.05, "minimum_delta":.02}
const ACCENT_PITCH := {"pitch_variance":.03, "minimum_delta":.015}
const UI_PITCH := {"pitch_variance":.03, "minimum_delta":.01}
const GAIN_PITCH := {"pitch_variance":.04, "minimum_delta":.015}
# Unlisted cues retain their original tuning, even when reusing a player.
const PITCH_PROFILES := {
	"blade":ATTACK_PITCH, "bow":ATTACK_PITCH, "heavy":ATTACK_PITCH,
	"block":ATTACK_PITCH, "cast":ATTACK_PITCH, "heal":ATTACK_PITCH, "bolt":ATTACK_PITCH,
	"interrupt":ACCENT_PITCH, "focus":ACCENT_PITCH, "finish":ACCENT_PITCH,
	"boss_hit":ACCENT_PITCH, "hover":UI_PITCH, "confirm":UI_PITCH,
	"back":UI_PITCH, "reject":UI_PITCH, "panel":UI_PITCH,
	"gold":GAIN_PITCH, "xp":GAIN_PITCH, "learn":GAIN_PITCH
}
# Bus, relative gain in dB. Priority effects have their own playback pool.
const CUES := {
	"hover":["Interface",-23], "confirm":["Interface",-14], "back":["Interface",-15],
	"reject":["Interface",-14], "panel":["Interface",-23],
	"bow":["Combat",-14], "blade":["Combat",-15], "heavy":["Combat",-16],
	"block":["Combat",-17], "cast":["Combat",-16], "heal":["Combat",-20], "bolt":["Combat",-21],
	"interrupt":["Combat",-9], "focus":["Combat",-13], "finish":["Combat",-9],
	"boss_hit":["Combat",-7], "gold":["Rewards",-14], "xp":["Rewards",-21],
	"level":["Rewards",-16], "learn":["Rewards",-15], "recruit":["Rewards",-14],
	"victory":["Rewards",-18], "boss_win":["Rewards",-13], "defeat":["Rewards",-15]
}
const IMPORTANT := ["interrupt","focus","finish","boss_hit","victory","boss_win","defeat"]
const ENVIRONMENTS := ["night","forest","ashlands","steppe","ruins"]
const ARENA_SCORES := {
	"forest":"briar", "emerald_steppe":"gale", "ashlands":"cinders",
	"ruins":"vault", "waystation":"lantern", "crimson":"blood"
}
static var SCORES := ["crossing","siege"] + ARENA_SCORES.values() + [
	"skybreak","skybreak_2","skybreak_3","ironfang","dreadspire"
]
# Each family uses <family>.wav, <family>_2.wav and <family>_3.wav.
# The logical cue controls gain, cooldown, pitch and gameplay signals.
const FAMILIES := {
	"blade":"blade", "claw":"blade", "heavy":"heavy", "bow":"bow", "block":"block",
	"bolt":"bolt", "wand":"bolt", "staff":"bolt", "scepter":"bolt",
	"cast":"cast", "fire":"cast", "frost":"cast", "shadow":"cast", "ward":"cast",
	"heal":"heal", "interrupt":"interrupt"
}
var takes := {}
var take_cues := {}
var remaining := {}
var last_take := {}
# Headless scene tests observe the same requests without starting audio threads.
var silent := DisplayServer.get_name() == "headless"
var levels := DEFAULTS.duplicate()
var streams := {}
var ordinary: Array[AudioStreamPlayer] = []
var priority: Array[AudioStreamPlayer] = []
var loops: Array[AudioStreamPlayer] = []
var music: Array[AudioStreamPlayer] = []
var environment := ""
var score := ""
var last := {}
var last_pitch: Dictionary[String, float] = {}
var rng := RandomNumberGenerator.new()
var fade: Tween
var music_fade: Tween
var save_timer := Timer.new()
var hover_id := 0
var specific_frame := -1
var previewing := false

func begin_preview() -> void:
	previewing = true
	for tween in [fade,music_fade]:
		if tween:
			tween.kill()
	for player in ordinary+priority+loops+music:
		player.stop()
	environment = ""
	score = ""

func _ready() -> void:
	for family in FAMILIES:
		takes[family] = [family, family+"_2", family+"_3"]
		for key in takes[family]:
			take_cues[key] = FAMILIES[family]
	var clips := CUES.duplicate()
	clips.merge(take_cues)
	for key in clips.keys()+ENVIRONMENTS+SCORES+["charge"]:
		var clip := load("res://assets/audio/%s.wav" % key) as AudioStreamWAV
		if clip and (key in ENVIRONMENTS or key in SCORES or key=="charge"):
			clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
			# Loop points are sample frames, independent of channels and compression.
			clip.loop_end = roundi(clip.get_length()*clip.mix_rate)
		streams[key] = clip
	_allocate(ordinary,8)
	_allocate(priority,2)
	_allocate(loops,2)
	_allocate(music,2)
	save_timer.one_shot = true
	save_timer.wait_time = .25
	add_child(save_timer)
	save_timer.timeout.connect(settings_changed.emit)
	restore({})
	get_tree().node_added.connect(_watch)

func _allocate(pool: Array[AudioStreamPlayer], count: int) -> void:
	for i in count:
		var player := AudioStreamPlayer.new()
		add_child(player)
		pool.append(player)

func _exit_tree() -> void:
	for player in ordinary+priority+loops+music:
		player.stop()

func restore(data: Variant) -> void:
	for bus in DEFAULTS:
		var value: Variant = data.get(bus) if data is Dictionary else null
		if not (value is float or value is int) or not is_finite(value):
			value = DEFAULTS[bus]
		set_level(bus,value,false)

func flush_settings() -> void:
	if not save_timer.is_stopped():
		save_timer.stop()
		settings_changed.emit()

func set_level(bus: String, value: float, save := true) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	var level := clampf(value,0,100)
	levels[bus] = level
	AudioServer.set_bus_mute(index,level == 0)
	AudioServer.set_bus_volume_db(index,linear_to_db(maxf(.001,level/100.0)))
	if save:
		save_timer.start()

func _roll_pitch(cue: String) -> float:
	if not PITCH_PROFILES.has(cue):
		return 1.
	var profile: Dictionary = PITCH_PROFILES[cue]
	var low: float = 1. - profile.pitch_variance
	var high: float = 1. + profile.pitch_variance
	if not last_pitch.has(cue):
		return lerpf(low,high,rng.randf())

	# Sample the two allowed intervals in proportion to their lengths.
	var previous := last_pitch[cue]
	var left := maxf(0.,previous - profile.minimum_delta - low)
	var right := maxf(0.,high - previous - profile.minimum_delta)
	var roll := rng.randf() * (left + right)
	if roll < left or right == 0.:
		return low + roll
	return high - (roll - left)

func _next_take(family: String) -> String:
	var bag: Array = remaining.get(family, [])
	if bag.is_empty():
		bag = takes[family].duplicate()
		remaining[family] = bag
	var index := rng.randi_range(0,bag.size()-1)
	if bag[index] == last_take.get(family):
		index = (index + rng.randi_range(1,bag.size()-1)) % bag.size()
	var key: String = bag.pop_at(index)
	last_take[family] = key
	return key

func play(cue: String, family := "") -> void:
	if previewing:
		return
	var now := Time.get_ticks_msec()
	if not streams.get(cue) or not CUES.has(cue):
		return
	if cue not in ["hover","confirm"]:
		specific_frame = Engine.get_process_frames()
	if now-last.get(cue,-1000) < (110 if cue=="hover" else 60):
		return
	var pool := priority if cue in IMPORTANT else ordinary
	var player: AudioStreamPlayer
	for candidate in pool:
		if not candidate.playing:
			player = candidate
			break
	if not player:
		if cue not in IMPORTANT and CUES[cue][0]=="Combat":
			return
		player = pool.pop_front()
		pool.append(player)
	last[cue] = now
	player.bus = CUES[cue][0]
	player.volume_db = CUES[cue][1]
	player.pitch_scale = _roll_pitch(cue)
	if PITCH_PROFILES.has(cue):
		last_pitch[cue] = player.pitch_scale
	if FAMILIES.get(family) != cue:
		family = cue
	player.stream = streams[_next_take(family) if takes.has(family) else cue]
	if not silent:
		player.play()
	played.emit(cue)

func stop_combat() -> void:
	for player in ordinary+priority:
		if player.bus == &"Combat":
			player.stop()
	for key in CUES:
		if CUES[key][0]=="Combat":
			last.erase(key)
			last_pitch.erase(key)

func ambience(key: String, battle := false, arena := "") -> void:
	if key not in ENVIRONMENTS:
		key = "steppe"
	var next_score: String = ARENA_SCORES.get(arena,"siege") if battle else "crossing"
	if score != next_score:
		score = next_score
		music_fade = _crossfade(music,music_fade,score,&"Music",-10. if battle else -12.,1.4)
	if key == environment:
		return
	environment = key
	fade = _crossfade(loops,fade,key,&"Ambience",-20.,.9)

func _crossfade(pair: Array[AudioStreamPlayer], previous: Tween, key: String,
		bus: StringName, gain: float, duration: float) -> Tween:
	if previous:
		previous.kill()
	pair.reverse()
	var incoming := pair[0]
	var outgoing := pair[1]
	if not incoming.playing or incoming.stream != streams[key]:
		incoming.bus = bus
		incoming.stream = streams[key]
		incoming.volume_linear = 0.
		if not silent:
			incoming.play()
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(incoming,"volume_linear",db_to_linear(gain),duration).set_ease(Tween.EASE_OUT)
	tween.tween_property(outgoing,"volume_linear",0.,duration).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(outgoing.stop)
	return tween

# GUI input excludes automatic Continue signals and keyboard focus restoration.
func _watch(node: Node) -> void:
	if node is BaseButton and not node.gui_input.is_connected(_button_input.bind(node)):
		node.gui_input.connect(_button_input.bind(node))
		node.mouse_exited.connect(_leave_button.bind(node.get_instance_id()))

func _leave_button(id: int) -> void:
	if hover_id == id:
		hover_id = 0

func _button_input(event: InputEvent, button: BaseButton) -> void:
	if button.disabled:
		return
	if event is InputEventMouseMotion and event.relative != Vector2.ZERO:
		if hover_id != button.get_instance_id():
			hover_id = button.get_instance_id()
			play("hover")
	elif event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and button.is_hovered()):
		_click.call_deferred(Engine.get_process_frames(),button.name in [&"Back",&"Cancel",&"Close"])

func _click(frame: int, back: bool) -> void:
	if specific_frame != frame:
		play("back" if back else "confirm")
