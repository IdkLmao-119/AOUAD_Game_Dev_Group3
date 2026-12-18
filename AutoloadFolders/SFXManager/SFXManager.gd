extends Node

const SAMPLE_RATE := 22050
const BUS_SFX := "SFX"
const BUS_MUSIC := "Music"
const POOL_SIZE := 6

var _clips: Dictionary = {}
var _overrides: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _pool_index: int = 0
var _music_tracks: Dictionary = {}
var _music_player: AudioStreamPlayer
var _current_music: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_music_player = AudioStreamPlayer.new()
	add_child(_music_player)
	_build_clips()
	_build_music_tracks()
	_load_external_assets()
	get_tree().node_added.connect(_on_node_added)


func _load_external_assets() -> void:
	for clip_name in _clips.keys():
		var path := "res://Assets/Audio/sfx/%s.wav" % clip_name
		if ResourceLoader.exists(path):
			var s := ResourceLoader.load(path) as AudioStream
			if s != null:
				_overrides[clip_name] = s
	for track_name in _music_tracks.keys():
		var path := "res://Assets/Audio/music/%s.wav" % track_name
		if ResourceLoader.exists(path):
			var s := ResourceLoader.load(path) as AudioStream
			if s is AudioStreamWAV:
				var wav := s as AudioStreamWAV
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				var bpf := 4 if wav.stereo else 2
				wav.loop_end = wav.data.size() / bpf
			if s != null:
				_music_tracks[track_name] = s


func _exit_tree() -> void:
	var cb := Callable(self, "_on_node_added")
	if get_tree() != null and get_tree().node_added.is_connected(cb):
		get_tree().node_added.disconnect(cb)
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	for p in _players:
		if p != null:
			p.stop()
			p.stream = null
	_clips.clear()
	_overrides.clear()
	_music_tracks.clear()


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var btn := node as BaseButton
		var cb := Callable(self, "_on_any_button_pressed")
		if not btn.pressed.is_connected(cb):
			btn.pressed.connect(cb)


func _on_any_button_pressed() -> void:
	play("ui_click", -8.0, randf_range(0.96, 1.04))


func set_override(clip_name: String, stream: AudioStream) -> void:
	if stream == null:
		_overrides.erase(clip_name)
	else:
		_overrides[clip_name] = stream


func has_clip(clip_name: String) -> bool:
	return _overrides.has(clip_name) or _clips.has(clip_name)


func play(clip_name: String, volume_db: float = -4.0, pitch_scale: float = 1.0) -> bool:
	var stream: AudioStream = _overrides.get(clip_name, _clips.get(clip_name))
	if stream == null:
		return false
	var bus_idx := AudioServer.get_bus_index(BUS_SFX)
	var player := _players[_pool_index]
	_pool_index = (_pool_index + 1) % POOL_SIZE
	player.bus = BUS_SFX if bus_idx != -1 else "Master"
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()
	return true


func _build_clips() -> void:
	_clips["jump"] = _make_sweep(280.0, 520.0, 0.12, 0.35)
	_clips["double_jump"] = _make_sweep(420.0, 760.0, 0.14, 0.35)
	_clips["stomp"] = _make_sweep(180.0, 70.0, 0.14, 0.45)
	_clips["hurt"] = _make_noise_hit(0.18, 0.4)
	_clips["pickup"] = _make_notes([783.99, 1174.66], 0.08, 0.35) # G5 -> D6
	_clips["goal"] = _make_notes([523.25, 659.25, 783.99, 1046.50], 0.11, 0.4) # C5-E5-G5-C6
	_clips["swing"] = _make_sweep(340.0, 140.0, 0.09, 0.35)
	_clips["dodge"] = _make_sweep(520.0, 220.0, 0.10, 0.30)
	_clips["lure"] = _make_notes([659.25, 783.99, 659.25, 987.77], 0.12, 0.35)
	_clips["alarm"] = _make_notes([880.0, 440.0, 880.0, 440.0], 0.14, 0.45)
	_clips["level_up"] = _make_notes([523.25, 659.25, 783.99, 1046.50, 1318.51], 0.08, 0.4)
	_clips["land"] = _make_sweep(130.0, 58.0, 0.06, 0.22)
	_clips["ui_click"] = _make_sweep(680.0, 920.0, 0.035, 0.18)
	_clips["crate_break"] = _make_noise_hit(0.14, 0.42)
	_clips["weapon_break"] = _make_sweep(420.0, 95.0, 0.16, 0.42)
	_clips["keypad_beep"] = _make_notes([1046.5], 0.05, 0.22)
	_clips["keypad_error"] = _make_notes([185.0, 140.0], 0.11, 0.35)
	_clips["heal"] = _make_notes([523.25, 659.25, 783.99], 0.07, 0.30)
	_clips["parry"] = _make_notes([1318.5, 1760.0], 0.055, 0.38)
	_clips["save"] = _make_notes([659.25, 987.77], 0.06, 0.26)


func has_music(track_name: String) -> bool:
	return _music_tracks.has(track_name)


func get_current_music() -> String:
	return _current_music


func play_music(track_name: String, volume_db: float = -14.0) -> bool:
	var stream: AudioStream = _music_tracks.get(track_name)
	if stream == null:
		return false
	if _current_music == track_name and _music_player.playing:
		return true
	var bus_idx := AudioServer.get_bus_index(BUS_MUSIC)
	_music_player.bus = BUS_MUSIC if bus_idx != -1 else "Master"
	_music_player.stream = stream
	_music_player.volume_db = volume_db
	_music_player.play()
	_current_music = track_name
	return true


func stop_music() -> void:
	_current_music = ""
	if _music_player != null:
		_music_player.stop()


func _build_music_tracks() -> void:
	_music_tracks["menu"] = _make_loop_track([110.0, 130.81, 164.81, 146.83], 1.0, 0.14, 329.63)
	_music_tracks["tension"] = _make_loop_track([98.0, 98.0, 116.54, 103.83, 98.0, 130.81, 116.54, 92.50], 0.5, 0.15, 293.66)
	_music_tracks["boss"] = _make_loop_track([110.0, 110.0, 130.81, 146.83, 110.0, 164.81, 155.56, 130.81], 0.25, 0.17, 440.0)


func _make_loop_track(bass_freqs: Array[float], step_dur: float, amp: float, chime_freq: float) -> AudioStreamWAV:
	var step_samples := int(SAMPLE_RATE * step_dur)
	var count := step_samples * bass_freqs.size()
	var samples := PackedFloat32Array()
	samples.resize(count)
	var bass_phase := 0.0
	var chime_phase := 0.0
	for s_idx in bass_freqs.size():
		var freq := bass_freqs[s_idx]
		for i in step_samples:
			var t := float(i) / float(step_samples)
			bass_phase += TAU * freq / float(SAMPLE_RATE)
			chime_phase += TAU * chime_freq / float(SAMPLE_RATE)
			var bass_env := sin(PI * minf(t * 2.5, 1.0)) * (0.45 + 0.55 * (1.0 - t))
			var chime_env := (1.0 - t) * (1.0 - t) if s_idx % 2 == 0 else 0.0
			samples[s_idx * step_samples + i] = clampf(sin(bass_phase) * amp * bass_env + sin(chime_phase) * amp * 0.22 * chime_env, -0.9, 0.9)
	var wav := _make_wav(samples)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	return wav


func _make_sweep(freq_start: float, freq_end: float, duration: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var freq := lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := (1.0 - t)
		samples[i] = sin(phase) * amp * env
	return _make_wav(samples)


func _make_noise_hit(duration: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in count:
		var t := float(i) / float(count)
		var env := (1.0 - t) * (1.0 - t)
		samples[i] = rng.randf_range(-1.0, 1.0) * amp * env
	return _make_wav(samples)


func _make_notes(freqs: Array[float], note_dur: float, amp: float) -> AudioStreamWAV:
	var per_note := int(SAMPLE_RATE * note_dur)
	var count := per_note * freqs.size()
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for n in freqs.size():
		var freq := freqs[n]
		for i in per_note:
			var t := float(i) / float(per_note)
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := minf(t * 10.0, 1.0) * (1.0 - t)
			samples[n * per_note + i] = sin(phase) * amp * env
	return _make_wav(samples)


static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var s := clampi(int(samples[i] * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, s)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
