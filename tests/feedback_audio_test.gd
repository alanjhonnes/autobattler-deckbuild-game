extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",message)

func check_pitch(sound) -> void:
	sound.rng.seed = 731
	sound.last_pitch.clear()
	var previous := {}
	var fixed := ["level","recruit","victory","boss_win","defeat"]
	# Interleave every cue so consecutive plays often use the same voice for
	# different sounds. Read the actual player pitch, including float rounding.
	for i in 1000:
		for key in sound.CUES:
			sound.last.erase(key)
			sound.play(key)
			var player: AudioStreamPlayer = sound.priority[0] if key in sound.IMPORTANT else sound.ordinary[0]
			var pitch := player.pitch_scale
			if key in fixed:
				check(pitch == 1. and not sound.last_pitch.has(key),"fixed tuning "+key)
				continue
			var profile: Dictionary = sound.PITCH_PROFILES[key]
			check(absf(pitch-1.) <= profile.pitch_variance + .000001,"pitch range "+key)
			if previous.has(key):
				check(absf(pitch-previous[key]) >= profile.minimum_delta - .000001,"pitch gap "+key)
			previous[key] = pitch

	var history: Dictionary = sound.last_pitch.duplicate()
	var state: int = sound.rng.state
	sound.last.blade = Time.get_ticks_msec()
	sound.play("blade")
	check(sound.last_pitch == history and sound.rng.state == state,"suppression skips pitch roll")
	sound.last.erase("blade")
	var voices = sound.ordinary.duplicate()
	sound.ordinary.clear()
	sound.play("blade")
	sound.ordinary.assign(voices)
	check(sound.last_pitch == history and sound.rng.state == state,"no free voice skips pitch roll")
	sound.stop_combat()
	for key in history:
		if sound.CUES[key][0] == "Combat":
			check(not sound.last_pitch.has(key),"combat pitch reset "+key)
		else:
			check(sound.last_pitch.get(key) == history[key],"preserve pitch "+key)

func check_takes(sound) -> void:
	for family in sound.FAMILIES:
		var cue: String = sound.FAMILIES[family]
		var player: AudioStreamPlayer = sound.priority[0] if cue in sound.IMPORTANT else sound.ordinary[0]
		sound.remaining.erase(family)
		var previous: AudioStream
		for cycle in 12:
			var heard := []
			for i in 3:
				sound.last.erase(cue)
				sound.play(cue,family)
				check(player.stream != previous,"adjacent takes "+family)
				check(not heard.has(player.stream),"use every take before reshuffling "+family)
				check(player.stream in sound.takes[family].map(func(k): return sound.streams[k]),"family "+family)
				heard.append(player.stream)
				previous = player.stream

func run() -> void:
	var sound = root.get_node("Feedback")
	var heard := []
	sound.played.connect(func(key): heard.append(key))
	sound.restore({"Master":200,"Combat":-1,"Interface":"invalid"})
	check(sound.levels.Master==100 and sound.levels.Interface==80,"clamp and default profile levels")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Combat")),"zero mutes combat")
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Rewards")),"independent mute")
	check(sound.levels.Music==65,"existing profiles get the score default")
	sound.set_level("Music",0,false)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambience")),"mute only the score")
	sound.restore({})
	check(sound.ordinary.size()==8 and sound.priority.size()==2 and sound.loops.size()==2,"fixed pools")
	for bus in sound.DEFAULTS:
		check(AudioServer.get_bus_index(bus)>=0,"bus "+bus)
	for key in sound.CUES:
		var stream = sound.streams[key]
		check(stream is AudioStreamWAV and stream.get_length()>.05,"sample "+key)
		sound.play(key)
		sound.play(key)
		check(heard.count(key)==1,"collapse repeated "+key)
		var pool = sound.priority if key in sound.IMPORTANT else sound.ordinary
		var selected = sound.streams[sound.last_take.get(key,key)]
		check(pool.any(func(p): return p.stream==selected and p.bus==sound.CUES[key][0]),"routing "+key)
	for key in sound.ENVIRONMENTS:
		sound.ambience(key)
		var loop = sound.loops[0]
		sound.ambience(key)
		check(loop==sound.loops[0] and loop.stream==sound.streams[key],"stable loop "+key)
		check(loop.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and loop.stream.loop_end>0,"loop points")
		check(loop.pitch_scale == 1.,"stable ambience pitch "+key)
		check(loop.stream.loop_end==16*loop.stream.mix_rate,"full stereo ambience "+key)
	var quiet = sound.music[0]
	check(quiet.bus==&"Music" and quiet.stream==sound.streams.crossing,"exploration music")
	check(quiet.stream.loop_end==roundi(56.25*quiet.stream.mix_rate),"full exploration loop")
	sound.ambience("ruins",true)
	var battle = sound.music[0]
	check(battle!=quiet and battle.stream==sound.streams.siege,"switch score in the same environment")
	check(battle.stream.loop_end==55*battle.stream.mix_rate,"full battle loop")
	sound.ambience("forest",true)
	check(battle==sound.music[0] and battle.pitch_scale==1.,"arena change keeps battle music")
	sound.ambience("night")
	check(sound.music[0]==quiet,"return to exploration")
	sound.stop_combat()
	check(not sound.last.has("finish"),"restart clears suppression")
	for arena in sound.ARENA_SCORES:
		sound.ambience("night",true,arena)
		var player = sound.music[0]
		var track = sound.streams[sound.ARENA_SCORES[arena]]
		check(player.stream == track and player.bus == &"Music","arena score "+arena)
		check(track.loop_end == roundi(track.get_length()*track.mix_rate) and track.get_length()>40,"complete loop "+arena)
		sound.ambience("forest",true,arena)
		check(sound.music[0] == player,"keep music through ambience changes")
	check_takes(sound)
	check_pitch(sound)
	print("Audio feedback failures = ",failures)
	quit(1 if failures else 0)
