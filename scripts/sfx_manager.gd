extends Node

## 程序化科幻音效合成器（无需外部音频素材）
var _muted: bool = false
var _sample_rate: float = 22050.0

func set_muted(value: bool) -> void:
	_muted = value

func is_muted() -> bool:
	return _muted

func play_click() -> void:
	_play_tone(660.0, 920.0, 0.06, 0.14, "sine")

func play_mine() -> void:
	_play_tone(320.0, 580.0, 0.09, 0.16, "triangle")

func play_build() -> void:
	_play_chord([261.63, 329.63, 523.25], 0.22, 0.15)

func play_upgrade() -> void:
	_play_arpeggio([440.0, 554.37, 659.25, 880.0], 0.07, 0.14)

func play_demolish() -> void:
	_play_tone(240.0, 110.0, 0.16, 0.18, "saw")

func play_error() -> void:
	_play_tone(180.0, 140.0, 0.14, 0.16, "saw")

func play_milestone() -> void:
	_play_arpeggio([392.0, 493.88, 587.33, 783.99, 987.77], 0.09, 0.16)

func play_event() -> void:
	_play_arpeggio([523.25, 659.25, 783.99], 0.08, 0.14)

func _play_tone(freq_start: float, freq_end: float, duration: float, volume: float, wave: String) -> void:
	if _muted:
		return
	var wav := AudioStreamWAV.new()
	wav.mix_rate = int(_sample_rate)
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = false

	var sample_count: int = max(1, int(_sample_rate * duration))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var phase: float = 0.0
	for i in range(sample_count):
		var t: float = float(i) / float(sample_count)
		var freq: float = lerpf(freq_start, freq_end, t)
		phase += TAU * freq / _sample_rate

		var s: float = 0.0
		match wave:
			"sine":
				s = sin(phase)
			"triangle":
				s = asin(sin(phase)) * (2.0 / PI)
			"saw":
				s = 2.0 * (phase / TAU - floor(phase / TAU + 0.5))
			_:
				s = sin(phase)

		var env: float = sin(min(t * 8.0, 1.0) * PI * 0.5) * pow(1.0 - t, 1.6)
		var sample_i16: int = clampi(int(s * env * volume * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample_i16)

	wav.data = data
	_spawn_player(wav)

func _play_chord(freqs: Array, duration: float, volume: float) -> void:
	if _muted:
		return
	var wav := AudioStreamWAV.new()
	wav.mix_rate = int(_sample_rate)
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = false

	var sample_count: int = max(1, int(_sample_rate * duration))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var t: float = float(i) / float(sample_count)
		var sec: float = float(i) / _sample_rate
		var s: float = 0.0
		for f in freqs:
			s += sin(TAU * float(f) * sec)
		s /= float(max(1, freqs.size()))
		var env: float = min(t * 14.0, 1.0) * pow(1.0 - t, 1.8)
		var sample_i16: int = clampi(int(s * env * volume * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample_i16)

	wav.data = data
	_spawn_player(wav)

func _play_arpeggio(freqs: Array, step_dur: float, volume: float) -> void:
	if _muted:
		return
	var total_dur: float = step_dur * float(freqs.size()) + 0.18
	var wav := AudioStreamWAV.new()
	wav.mix_rate = int(_sample_rate)
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = false

	var sample_count: int = max(1, int(_sample_rate * total_dur))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var sec: float = float(i) / _sample_rate
		var s: float = 0.0
		for n in range(freqs.size()):
			var start_t: float = n * step_dur
			var local_t: float = sec - start_t
			if local_t >= 0.0 and local_t < 0.24:
				var u: float = local_t / 0.24
				var env: float = min(u * 12.0, 1.0) * pow(1.0 - u, 1.9)
				s += sin(TAU * float(freqs[n]) * local_t) * env * 0.55
		var sample_i16: int = clampi(int(clampf(s, -1.0, 1.0) * volume * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample_i16)

	wav.data = data
	_spawn_player(wav)

func _spawn_player(stream: AudioStream) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
