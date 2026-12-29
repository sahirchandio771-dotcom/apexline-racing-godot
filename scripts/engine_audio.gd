class_name EngineAudio
extends Node
## Procedural V8 supercar engine synth, gearshift pop, tire screech, and race countdown beeps.

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _beep_player: AudioStreamPlayer
var _beep_playback: AudioStreamGeneratorPlayback

var _sample_rate: float = 22050.0
var _phase: float = 0.0
var _phase2: float = 0.0
var _screech_phase: float = 0.0

var target_rpm: float = 1200.0
var target_throttle: float = 0.0
var target_slip: float = 0.0
var active: bool = true

var _beep_timer: float = 0.0
var _beep_freq: float = 440.0
var _beep_phase: float = 0.0

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _sample_rate
	gen.buffer_length = 0.12
	_player.stream = gen
	_player.volume_db = -8.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

	_beep_player = AudioStreamPlayer.new()
	var bgen := AudioStreamGenerator.new()
	bgen.mix_rate = _sample_rate
	bgen.buffer_length = 0.08
	_beep_player.stream = bgen
	_beep_player.volume_db = -6.0
	add_child(_beep_player)
	_beep_player.play()
	_beep_playback = _beep_player.get_stream_playback() as AudioStreamGeneratorPlayback

func play_countdown_beep(go_signal: bool) -> void:
	_beep_freq = 880.0 if go_signal else 440.0
	_beep_timer = 0.36 if go_signal else 0.18

func _process(delta: float) -> void:
	_fill_engine_buffer()
	_fill_beep_buffer(delta)

func _fill_engine_buffer() -> void:
	if _playback == null or not active:
		return
	var vol := clampf(GameState.engine_volume, 0.0, 1.0)
	if vol <= 0.01:
		return
	var frames := _playback.get_frames_available()
	var base_freq := clampf(38.0 + (target_rpm / 8800.0) * 145.0, 35.0, 200.0)
	var amp := lerpf(0.11, 0.28, target_throttle) * vol
	var slip_amp := clampf(target_slip, 0.0, 1.0) * 0.10 * vol

	for _i in range(frames):
		_phase = fmod(_phase + base_freq / _sample_rate, 1.0)
		_phase2 = fmod(_phase2 + (base_freq * 1.505) / _sample_rate, 1.0)
		_screech_phase = fmod(_screech_phase + 1120.0 / _sample_rate, 1.0)

		# V8 raspy harmonic blend (fundamental + 1.5x fifth + slight soft-clip growl)
		var raw := sin(_phase * TAU) * 0.55 + sin(_phase * TAU * 2.0) * 0.28 + sin(_phase2 * TAU) * 0.22
		raw = tanh(raw * lerpf(1.2, 2.3, target_throttle))
		var sample := raw * amp

		if slip_amp > 0.005:
			var noise := sin(_screech_phase * TAU) * (randf() * 0.6 + 0.4)
			sample += noise * slip_amp

		sample = clampf(sample, -0.95, 0.95)
		_playback.push_frame(Vector2(sample, sample))

func _fill_beep_buffer(delta: float) -> void:
	if _beep_playback == null:
		return
	var frames := _beep_playback.get_frames_available()
	if _beep_timer <= 0.0:
		for _i in range(frames):
			_beep_playback.push_frame(Vector2.ZERO)
		return
	_beep_timer = maxf(0.0, _beep_timer - delta)
	var env := clampf(_beep_timer * 6.0, 0.0, 1.0)
	for _i in range(frames):
		_beep_phase = fmod(_beep_phase + _beep_freq / _sample_rate, 1.0)
		var s := sin(_beep_phase * TAU) * 0.22 * env * GameState.master_volume
		_beep_playback.push_frame(Vector2(s, s))
