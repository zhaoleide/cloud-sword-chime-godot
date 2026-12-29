extends Node

# Lightweight procedural pentatonic Xianxia synthesizer (gracefully silent in headless mode)

const PENTATONIC: Array[float] = [261.63, 293.66, 329.63, 392.00, 440.00, 523.25, 587.33, 659.25]

var _player: AudioStreamPlayer = null
var _muted: bool = false

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_player = AudioStreamPlayer.new()
	_player.volume_db = -11.0
	add_child(_player)

func toggle_mute() -> bool:
	_muted = not _muted
	return _muted

func play_chime(pitch_mult: float = 1.0) -> void:
	if _muted or _player == null:
		return
	var freq: float = PENTATONIC[randi() % PENTATONIC.size()] * pitch_mult
	_play_tone(freq, 0.24, 0.26, true)

func play_slash(combo_step: int = 0) -> void:
	if _muted or _player == null:
		return
	var base: float = 210.0 + float(combo_step) * 58.0
	_play_tone(base, 0.12, 0.22, false)

func play_thunder() -> void:
	if _muted or _player == null:
		return
	_play_tone(110.0, 0.34, 0.35, false)

func play_breakthrough() -> void:
	if _muted or _player == null:
		return
	_play_tone(392.0, 0.62, 0.30, true)

func _play_tone(freq: float, dur: float, amp: float, chime_like: bool) -> void:
	if _player == null:
		return
	var sample_rate: int = 22050
	var frames: int = int(sample_rate * dur)
	var data: PackedByteArray = PackedByteArray()
	data.resize(frames * 2)
	var phase: float = 0.0
	for i: int in range(frames):
		var t: float = float(i) / float(sample_rate)
		var env: float = exp(-t * (6.5 if chime_like else 14.0))
		var f: float = freq if chime_like else freq * (1.0 - t * 2.2)
		phase += TAU * maxf(55.0, f) / float(sample_rate)
		var sample: float = sin(phase)
		if chime_like:
			sample += 0.35 * sin(phase * 2.0) * exp(-t * 9.0)
		var v: int = clampi(int(sample * env * amp * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, v)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	_player.stream = wav
	_player.play()
