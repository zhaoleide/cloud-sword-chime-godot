extends Node

# Polyphonic procedural pentatonic Xianxia audio engine (gracefully silent & fast in headless mode)

const PENTATONIC: Array[float] = [261.63, 293.66, 329.63, 392.00, 440.00, 523.25, 587.33, 659.25]
const VALID_MOODS: Array[String] = ["town", "mortal", "demon", "immortal", "divine", "boss"]

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _bgm_player: AudioStreamPlayer = null
var _sfx_muted: bool = false
var _bgm_muted: bool = false
var _current_mood: String = ""
var _bgm_cache: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _bgm_mutex: Mutex = Mutex.new()
var _prewarm_task_id: int = -1

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for _i: int in range(8):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.volume_db = -9.0
		add_child(p)
		_sfx_pool.append(p)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -17.0
	add_child(_bgm_player)
	_prewarm_core_sfx()
	_prewarm_task_id = WorkerThreadPool.add_task(_prewarm_bgm_worker, false, "XianxiaBGMPrewarm")

func _exit_tree() -> void:
	if _prewarm_task_id != -1:
		WorkerThreadPool.wait_for_task_completion(_prewarm_task_id)
		_prewarm_task_id = -1

func _prewarm_core_sfx() -> void:
	_cached_tone("slash_0", 240.0, 0.13, 0.24, "whoosh", 88.0)
	_cached_tone("slash_1", 305.0, 0.13, 0.24, "whoosh", 88.0)
	_cached_tone("slash_2", 370.0, 0.13, 0.24, "whoosh", 88.0)
	_cached_tone("hit_crit", 520.0, 0.20, 0.34, "chime", 260.0)
	_cached_tone("hit_norm", 190.0, 0.11, 0.26, "whoosh", 72.0)
	_cached_tone("dodge", 420.0, 0.16, 0.20, "whoosh", 180.0)
	_cached_tone("parry", 880.0, 0.36, 0.38, "shatter")
	_cached_tone("guard", 320.0, 0.15, 0.26, "whoosh", 135.0)
	_cached_tone("heavy_slash", 215.0, 0.30, 0.36, "noise_boom", 56.0)
	_cached_tone("pill_use", 523.25, 0.38, 0.30, "arp_up")

func _prewarm_bgm_worker() -> void:
	for m: String in VALID_MOODS:
		_get_or_build_bgm(m)

func is_sfx_muted() -> bool:
	return _sfx_muted

func is_bgm_muted() -> bool:
	return _bgm_muted

func set_sfx_muted(v: bool) -> void:
	_sfx_muted = v

func set_bgm_muted(v: bool) -> void:
	_bgm_muted = v
	if _bgm_player == null:
		return
	if _bgm_muted:
		_bgm_player.stop()
	elif not _current_mood.is_empty():
		var stream: AudioStreamWAV = _get_or_build_bgm(_current_mood)
		if stream != null:
			_bgm_player.stream = stream
			_bgm_player.play()

func toggle_mute() -> bool:
	var next: bool = not (_sfx_muted and _bgm_muted)
	set_sfx_muted(next)
	set_bgm_muted(next)
	return next

func get_current_mood() -> String:
	return _current_mood

func set_bgm_mood(mood: String) -> void:
	var m: String = mood if VALID_MOODS.has(mood) else "town"
	if _current_mood == m and _bgm_player != null and _bgm_player.playing:
		return
	_current_mood = m
	if DisplayServer.get_name() == "headless" or _bgm_player == null:
		return
	if _bgm_muted:
		_bgm_player.stop()
		return
	var stream: AudioStreamWAV = _get_or_build_bgm(m)
	if stream != null:
		_bgm_player.stream = stream
		_bgm_player.play()

# ---------------------------------------------------------------------------
# Procedural SFX (8-voice round-robin pool)
# ---------------------------------------------------------------------------

func _play_wav(wav: AudioStreamWAV, vol_db: float = -9.0) -> void:
	if _sfx_muted or _sfx_pool.is_empty() or wav == null:
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_idx % _sfx_pool.size()]
	_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	p.volume_db = vol_db
	p.stream = wav
	p.play()

func _cached_tone(key: String, freq: float, dur: float, amp: float, mode: String = "chime", freq_end: float = -1.0) -> AudioStreamWAV:
	if _sfx_cache.has(key):
		return _sfx_cache[key] as AudioStreamWAV
	var wav: AudioStreamWAV = _build_tone(freq, dur, amp, mode, freq_end)
	_sfx_cache[key] = wav
	return wav

func play_chime(pitch_mult: float = 1.0) -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	var freq: float = PENTATONIC[randi() % PENTATONIC.size()] * pitch_mult
	_play_wav(_build_tone(freq, 0.28, 0.26, "chime"), -10.0)

func play_slash(combo_step: int = 0) -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	var k: String = "slash_%d" % combo_step
	var base: float = 240.0 + float(combo_step) * 65.0
	_play_wav(_cached_tone(k, base, 0.13, 0.24, "whoosh", 88.0), -10.0)

func play_hit(is_crit: bool = false) -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	if is_crit:
		_play_wav(_cached_tone("hit_crit", 520.0, 0.20, 0.34, "chime", 260.0), -7.5)
	else:
		_play_wav(_cached_tone("hit_norm", 190.0, 0.11, 0.26, "whoosh", 72.0), -10.5)

func play_dodge() -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	_play_wav(_cached_tone("dodge", 420.0, 0.16, 0.20, "whoosh", 180.0), -11.0)

func play_perfect_dodge() -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	_play_wav(_cached_tone("pdodge", 587.33, 0.42, 0.34, "arp_up"), -7.5)

func play_thunder() -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	_play_wav(_cached_tone("thunder", 118.0, 0.38, 0.38, "noise_boom", 48.0), -8.0)

func play_boss_roar() -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	_play_wav(_cached_tone("boss_roar", 140.0, 0.65, 0.40, "roar", 58.0), -7.0)

func play_poise_break() -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	_play_wav(_cached_tone("poise_break", 440.0, 0.50, 0.38, "shatter"), -6.5)

func play_chest() -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	_play_wav(_cached_tone("chest", 523.25, 0.46, 0.30, "arp_up"), -9.0)

func play_breakthrough() -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	_play_wav(_cached_tone("breakthrough", 392.0, 0.72, 0.32, "arp_up"), -8.0)

func play_victory() -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	_play_wav(_cached_tone("victory", 329.63, 0.95, 0.34, "fanfare"), -7.5)

func play_parry() -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	_play_wav(_cached_tone("parry", 880.0, 0.36, 0.38, "shatter"), -6.0)

func play_guard() -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	_play_wav(_cached_tone("guard", 320.0, 0.15, 0.26, "whoosh", 135.0), -9.0)

func play_heavy_slash() -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	_play_wav(_cached_tone("heavy_slash", 215.0, 0.30, 0.36, "noise_boom", 56.0), -6.8)

func play_pill_use() -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	_play_wav(_cached_tone("pill_use", 523.25, 0.38, 0.30, "arp_up"), -8.5)

func play_boss_entrance() -> void:
	if _sfx_muted or _sfx_pool.is_empty():
		return
	_play_wav(_cached_tone("boss_entrance", 112.0, 0.85, 0.42, "roar", 46.0), -6.2)

func _build_tone(freq: float, dur: float, amp: float, mode: String, freq_end: float = -1.0) -> AudioStreamWAV:
	var sample_rate: int = 22050
	var frames: int = maxi(64, int(sample_rate * dur))
	var data: PackedByteArray = PackedByteArray()
	data.resize(frames * 2)
	var phase: float = 0.0
	var end_f: float = freq_end if freq_end > 0.0 else freq * 0.45
	var seed_val: int = 1234567
	for i: int in range(frames):
		var t: float = float(i) / float(sample_rate)
		var u: float = float(i) / float(maxi(1, frames - 1))
		var sample: float = 0.0
		match mode:
			"whoosh":
				var env: float = exp(-t * 16.0) * minf(1.0, t * 180.0)
				var f: float = lerpf(freq, end_f, u)
				phase += TAU * maxf(50.0, f) / float(sample_rate)
				seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
				var nz: float = (float(seed_val) / 1073741824.0) - 1.0
				sample = (sin(phase) * 0.65 + nz * 0.35) * env
			"noise_boom":
				var env: float = exp(-t * 5.2)
				var f: float = lerpf(freq, end_f, pow(u, 0.6))
				phase += TAU * maxf(38.0, f) / float(sample_rate)
				seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
				var nz: float = (float(seed_val) / 1073741824.0) - 1.0
				sample = (sin(phase) * 0.72 + nz * 0.28 * exp(-t * 9.0)) * env
			"roar":
				var env: float = sin(minf(PI, u * PI)) * exp(-t * 1.4)
				var f: float = lerpf(freq, end_f, u) + sin(t * 28.0) * 8.0
				phase += TAU * maxf(40.0, f) / float(sample_rate)
				sample = (sin(phase) * 0.6 + sin(phase * 1.98) * 0.28 + sin(phase * 3.01) * 0.14) * env
			"shatter":
				var env: float = exp(-t * 5.5)
				phase += TAU * (freq * (1.0 - u * 0.2)) / float(sample_rate)
				sample = (sin(phase) * 0.48 + sin(phase * 2.5) * 0.34 + sin(phase * 3.7) * 0.18) * env
			"arp_up":
				var notes: Array[float] = [freq, freq * 1.25, freq * 1.5, freq * 2.0]
				var idx: int = mini(notes.size() - 1, int(u * float(notes.size())))
				var lt: float = fmod(t, dur / float(notes.size()))
				var env: float = exp(-lt * 6.5) * (1.0 - u * 0.35)
				phase += TAU * notes[idx] / float(sample_rate)
				sample = (sin(phase) + 0.32 * sin(phase * 2.0) * exp(-lt * 9.0)) * env
			"fanfare":
				var notes: Array[float] = [261.63, 329.63, 392.00, 523.25, 659.25]
				var idx: int = mini(notes.size() - 1, int(u * float(notes.size())))
				var lt: float = fmod(t, dur / float(notes.size()))
				var env: float = exp(-lt * 4.2) * (1.0 - u * 0.15)
				phase += TAU * notes[idx] / float(sample_rate)
				sample = (sin(phase) * 0.72 + 0.35 * sin(phase * 2.0)) * env
			_:
				var env: float = exp(-t * 6.5)
				phase += TAU * maxf(55.0, freq) / float(sample_rate)
				sample = (sin(phase) + 0.35 * sin(phase * 2.0) * exp(-t * 9.0)) * env
		var v: int = clampi(int(sample * amp * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, v)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

# ---------------------------------------------------------------------------
# Procedural 8-second looping pentatonic BGM per world mood
# ---------------------------------------------------------------------------

func _get_or_build_bgm(mood: String) -> AudioStreamWAV:
	_bgm_mutex.lock()
	if _bgm_cache.has(mood):
		var cached: AudioStreamWAV = _bgm_cache[mood] as AudioStreamWAV
		_bgm_mutex.unlock()
		return cached
	_bgm_mutex.unlock()
	var wav: AudioStreamWAV = _synthesize_bgm_wav(mood)
	_bgm_mutex.lock()
	if not _bgm_cache.has(mood):
		_bgm_cache[mood] = wav
	var out: AudioStreamWAV = _bgm_cache[mood] as AudioStreamWAV
	_bgm_mutex.unlock()
	return out

func _synthesize_bgm_wav(mood: String) -> AudioStreamWAV:
	var sr: int = 16000
	var dur: float = 8.0
	var frames: int = int(sr * dur)
	var data: PackedByteArray = PackedByteArray()
	data.resize(frames * 2)

	var scale: Array[float] = []
	var drone_f: float = 130.81
	var bpm: float = 75.0
	var has_drums: bool = false
	var pattern: Array[int] = [0, 2, 3, 4, 3, 2, 5, 4, 2, 0, 1, 3, 4, 2, 1, 0]

	match mood:
		"demon":
			scale = [146.83, 174.61, 196.00, 220.00, 261.63, 293.66, 349.23]
			drone_f = 73.42
			bpm = 96.0
			has_drums = true
			pattern = [0, 0, 2, 1, 3, 2, 4, 3, 0, 5, 4, 2, 3, 1, 2, 0]
		"boss":
			scale = [130.81, 155.56, 196.00, 233.08, 261.63, 311.13, 392.00]
			drone_f = 65.41
			bpm = 120.0
			has_drums = true
			pattern = [0, 4, 2, 5, 3, 6, 4, 2, 0, 5, 3, 4, 2, 1, 3, 0]
		"immortal":
			scale = [329.63, 392.00, 440.00, 493.88, 587.33, 659.25, 783.99]
			drone_f = 164.81
			bpm = 68.0
			pattern = [0, 2, 4, 5, 6, 4, 3, 2, 1, 3, 5, 4, 2, 0, 2, 4]
		"divine":
			scale = [293.66, 329.63, 392.00, 440.00, 523.25, 587.33, 659.25]
			drone_f = 146.83
			bpm = 82.0
			has_drums = false
			pattern = [0, 3, 5, 6, 4, 5, 3, 2, 4, 6, 5, 3, 2, 4, 3, 1]
		"mortal":
			scale = [261.63, 293.66, 329.63, 392.00, 440.00, 523.25, 587.33]
			drone_f = 130.81
			bpm = 78.0
			pattern = [0, 2, 3, 5, 4, 3, 2, 4, 1, 3, 4, 6, 5, 3, 2, 0]
		_:
			# town: serene guzheng courtyard melody
			scale = [261.63, 293.66, 329.63, 392.00, 440.00, 523.25]
			drone_f = 130.81
			bpm = 64.0
			pattern = [0, 2, 3, 4, 5, 4, 3, 2, 3, 1, 2, 0, 4, 3, 2, 1]

	var note_dur: float = dur / float(pattern.size())
	var drone_ph: float = 0.0
	var fifth_ph: float = 0.0
	var pluck_ph: float = 0.0
	var drum_ph: float = 0.0
	var last_note_i: int = -1
	var drum_period: float = 60.0 / bpm
	for i: int in range(frames):
		var t: float = float(i) / float(sr)
		# Soft looping warm drone + fifth harmonic
		drone_ph += TAU * drone_f / float(sr)
		fifth_ph += TAU * (drone_f * 1.5) / float(sr)
		var lfo: float = 0.75 + 0.25 * sin(TAU * t / dur)
		var drone: float = (sin(drone_ph) * 0.16 + sin(fifth_ph) * 0.08) * lfo

		# Plucked guzheng / pipa melody
		var note_i: int = mini(pattern.size() - 1, int(t / note_dur))
		if note_i != last_note_i:
			last_note_i = note_i
			pluck_ph = 0.0
		var lt: float = t - float(note_i) * note_dur
		var n_freq: float = scale[pattern[note_i] % scale.size()]
		pluck_ph += TAU * n_freq / float(sr)
		var p_env: float = exp(-lt * 4.8) * minf(1.0, lt * 120.0)
		var pluck: float = (sin(pluck_ph) + 0.42 * sin(pluck_ph * 2.0) * exp(-lt * 8.0) + 0.16 * sin(pluck_ph * 3.0) * exp(-lt * 12.0)) * p_env * 0.24

		# Soft taiko war drum pulse on demon & boss moods
		var drum: float = 0.0
		if has_drums:
			var dt: float = fmod(t, drum_period)
			var df: float = lerpf(98.0, 44.0, minf(1.0, dt * 8.0))
			drum_ph += TAU * df / float(sr)
			var d_env: float = exp(-dt * 11.0)
			drum = sin(drum_ph) * d_env * (0.28 if mood == "boss" else 0.20)

		var mixed: float = clampf(drone + pluck + drum, -0.95, 0.95)
		data.encode_s16(i * 2, int(mixed * 32767.0))

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = frames
	wav.data = data
	return wav
