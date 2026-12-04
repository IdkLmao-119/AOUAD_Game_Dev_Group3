extends Node

const SAMPLE_RATE := 22050
const BUS_SFX := "SFX"
const POOL_SIZE := 6

var _clips: Dictionary = {}
var _overrides: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _pool_index: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_sfx_bus()
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = BUS_SFX
		add_child(player)
		_players.append(player)
	_build_clips()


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


func _ensure_sfx_bus() -> void:
	if AudioServer.get_bus_index(BUS_SFX) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS_SFX)


func _build_clips() -> void:
	_clips["jump"] = _make_sweep(280.0, 520.0, 0.12, 0.35)
	_clips["double_jump"] = _make_sweep(420.0, 760.0, 0.14, 0.35)
	_clips["stomp"] = _make_sweep(180.0, 70.0, 0.14, 0.45)
	_clips["hurt"] = _make_noise_hit(0.18, 0.4)
	_clips["pickup"] = _make_notes([783.99, 1174.66], 0.08, 0.35) # G5 -> D6
	_clips["goal"] = _make_notes([523.25, 659.25, 783.99, 1046.50], 0.11, 0.4) # C5-E5-G5-C6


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
