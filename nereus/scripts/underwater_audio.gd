class_name UnderwaterAudio
extends Node
## Etapa 10 — Sons ambiente subaquáticos + bolhas ao respirar (100% procedural).

var _amb: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _breath_timer := 3.5
var _player: DeepPlayer
var external_breath := false


func _ready() -> void:
	name = "AudioSubaquatico"
	add_to_group(&"deep_audio")
	_amb = AudioStreamPlayer.new()
	_amb.stream = _make_ocean_drone(4.0)
	_amb.volume_db = -14.0
	add_child(_amb)
	_amb.play()

	_breath = AudioStreamPlayer.new()
	_breath.stream = _make_bubbles_sfx(0.85)
	_breath.volume_db = -10.0
	add_child(_breath)


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		var root := get_tree().current_scene
		if root != null:
			_player = root.get_node_or_null("Jogador") as DeepPlayer
		return
	var inside := _player.inside_capsule
	var under := (not inside) and _player.depth_m > 0.4
	# Dentro da cápsula: som oceânico bem abafado pelo casco fechado e sem bolhas de respiração.
	var target_db := -30.0 if inside else (-11.0 if under else -21.0)
	var target_pitch := 0.72 if inside else (0.95 if under else 1.05)
	_amb.volume_db = lerpf(_amb.volume_db, target_db, clampf(3.5 * delta, 0.0, 1.0))
	_amb.pitch_scale = lerpf(_amb.pitch_scale, target_pitch, clampf(3.5 * delta, 0.0, 1.0))
	if under and not external_breath:
		_breath_timer -= delta
		if _breath_timer <= 0.0:
			_breath_timer = 4.6
			_breath.pitch_scale = randf_range(0.92, 1.08)
			_breath.play()


func _make_ocean_drone(dur: float) -> AudioStreamWAV:
	var rate := 16000
	var count := int(dur * float(rate))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var lp := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in count:
		var t := float(i) / float(rate)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.965 + white * 0.035
		var swell := sin(TAU * 0.5 * t) * 0.25 + 0.75
		var low := sin(TAU * 48.0 * t) * 0.12
		var s := clampf((lp * 2.2 + low) * swell * 0.42, -0.95, 0.95)
		var pcm := int(s * 32767.0)
		bytes[i * 2] = pcm & 0xFF
		bytes[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	wav.data = bytes
	return wav


func _make_bubbles_sfx(dur: float) -> AudioStreamWAV:
	var rate := 16000
	var count := int(dur * float(rate))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(rate)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0))
		var pop := pow(maxf(0.0, sin(t * 28.0)), 3.0)
		var f := 320.0 + 380.0 * pop + t * 180.0
		phase += TAU * f / float(rate)
		var s := clampf(sin(phase) * env * (0.25 + 0.75 * pop) * 0.35, -0.95, 0.95)
		var pcm := int(s * 32767.0)
		bytes[i * 2] = pcm & 0xFF
		bytes[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = bytes
	return wav
