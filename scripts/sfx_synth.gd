class_name SfxSynth
extends Node

const MIX_RATE: int = 22050

var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0

var _wav_laser: AudioStreamWAV
var _wav_hit: AudioStreamWAV
var _wav_explosion: AudioStreamWAV
var _wav_dash: AudioStreamWAV
var _wav_hurt: AudioStreamWAV
var _wav_wave: AudioStreamWAV


func _ready() -> void:
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.volume_db = -7.0
		add_child(p)
		_players.append(p)

	_wav_laser = _build_laser()
	_wav_hit = _build_hit()
	_wav_explosion = _build_explosion()
	_wav_dash = _build_dash()
	_wav_hurt = _build_hurt()
	_wav_wave = _build_wave()


func play_laser() -> void:
	_play(_wav_laser, -9.0, randf_range(0.95, 1.08))


func play_hit() -> void:
	_play(_wav_hit, -8.0, randf_range(0.92, 1.1))


func play_explosion() -> void:
	_play(_wav_explosion, -5.0, randf_range(0.9, 1.06))


func play_dash() -> void:
	_play(_wav_dash, -6.5, 1.0)


func play_hurt() -> void:
	_play(_wav_hurt, -4.5, 1.0)


func play_wave() -> void:
	_play(_wav_wave, -6.0, 1.0)


func _play(stream: AudioStreamWAV, vol_db: float, pitch: float) -> void:
	if stream == null or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	p.stream = stream
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s: float = clampf(samples[i], -1.0, 1.0)
		var pcm: int = int(s * 32760.0)
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _build_laser() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.11)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(1180.0, 260.0, pow(t, 0.65))
		phase += TAU * freq / float(MIX_RATE)
		var env: float = (1.0 - t) * (1.0 - t)
		var sig: float = sin(phase) * 0.75 + signf(sin(phase * 2.0)) * 0.25
		out[i] = sig * env * 0.65
	return _make_wav(out)


func _build_hit() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.07)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(620.0, 190.0, t)
		phase += TAU * freq / float(MIX_RATE)
		var env: float = 1.0 - t
		out[i] = (sin(phase) * 0.6 + sin(float(i) * 1.7) * 0.4) * env * 0.6
	return _make_wav(out)


func _build_explosion() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.36)
	var out := PackedFloat32Array()
	out.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42042
	var phase: float = 0.0
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(170.0, 38.0, pow(t, 0.5))
		phase += TAU * freq / float(MIX_RATE)
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.26)
		var env: float = pow(1.0 - t, 1.65)
		out[i] = (lp * 0.75 + sin(phase) * 0.55) * env * 0.85
	return _make_wav(out)


func _build_dash() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.18)
	var out := PackedFloat32Array()
	out.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(240.0, 880.0, t)
		phase += TAU * freq / float(MIX_RATE)
		var env: float = sin(t * PI)
		var hiss: float = rng.randf_range(-0.35, 0.35)
		out[i] = (sin(phase) * 0.55 + hiss) * env * 0.65
	return _make_wav(out)


func _build_hurt() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.20)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(220.0, 75.0, t)
		phase += TAU * freq / float(MIX_RATE)
		var env: float = 1.0 - t
		out[i] = clampf(sin(phase) * 2.2, -1.0, 1.0) * env * 0.7
	return _make_wav(out)


func _build_wave() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.42)
	var out := PackedFloat32Array()
	out.resize(count)
	var notes: Array[float] = [440.0, 554.37, 659.25, 880.0]
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var idx: int = mini(int(t * float(notes.size())), notes.size() - 1)
		phase += TAU * notes[idx] / float(MIX_RATE)
		var local_t: float = fmod(t * float(notes.size()), 1.0)
		var env: float = (1.0 - local_t * 0.55) * (1.0 - t * 0.25)
		out[i] = sin(phase) * env * 0.5
	return _make_wav(out)
