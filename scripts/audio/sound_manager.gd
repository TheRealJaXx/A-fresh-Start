class_name SoundManager
extends Node

var _muted := false
var _player: AudioStreamPlayer
var _generator: AudioStreamGenerator


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.volume_db = -8.0
	_generator = AudioStreamGenerator.new()
	_generator.mix_rate = 22050.0
	_generator.buffer_length = 0.25
	_player.stream = _generator
	add_child(_player)


func set_muted(muted: bool) -> void:
	_muted = muted
	if _muted and _player != null:
		_player.stop()


func is_muted() -> bool:
	return _muted


func play_tap() -> void:
	_play_notes([{"freq": 520.0, "dur": 0.045, "amp": 0.16}])


func play_build_start() -> void:
	_play_notes([
		{"freq": 392.0, "dur": 0.06, "amp": 0.18},
		{"freq": 523.25, "dur": 0.08, "amp": 0.20},
	])


func play_complete_chime() -> void:
	_play_notes([
		{"freq": 523.25, "dur": 0.07, "amp": 0.18},
		{"freq": 659.25, "dur": 0.07, "amp": 0.18},
		{"freq": 783.99, "dur": 0.12, "amp": 0.22},
	])


func play_coin() -> void:
	_play_notes([
		{"freq": 987.77, "dur": 0.035, "amp": 0.10},
		{"freq": 1318.51, "dur": 0.06, "amp": 0.11},
	])


func play_blocked() -> void:
	_play_notes([
		{"freq": 196.0, "dur": 0.06, "amp": 0.18},
		{"freq": 164.81, "dur": 0.09, "amp": 0.16},
	])


func _play_notes(notes: Array) -> void:
	if _muted or _player == null or _generator == null:
		return
	if not _player.playing:
		_player.play()
	var pb := _player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return

	var rate := _generator.mix_rate
	var phase := 0.0
	for note in notes:
		var freq: float = note["freq"]
		var dur: float = note["dur"]
		var amp: float = note["amp"]
		var frames := int(rate * dur)
		var available := pb.get_frames_available()
		frames = mini(frames, available)
		if frames <= 0:
			break
		var inc := freq / rate
		for i in range(frames):
			var env := 1.0 - (float(i) / float(frames))
			var sample := sin(phase * TAU) * amp * env * env
			pb.push_frame(Vector2(sample, sample))
			phase = fmod(phase + inc, 1.0)
