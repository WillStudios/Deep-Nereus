class_name TitanMonster
extends Node3D
## Etapa 6 — Monstro TITÃ de 40 metros (monstro-tita.obj) passando ao longe nos bolsões fundos
## a cada poucos minutos, com som grave distante, sombra enorme e olhos CIANO brilhando.
## Não ataca e nunca atravessa o terreno.

var orbit_center := Vector3(15.0, -72.0, 0.0)
var orbit_radius := 88.0
var speed_rad := 0.026 ## ~4 minutos por volta completa pelos bolsões fundos
var _angle := 0.4
var _sound_timer := 18.0
var _audio_3d: AudioStreamPlayer3D
var _body_mesh: Node3D
var _solid_body: AnimatableBody3D
var _tentacle_shapes: Array[CollisionShape3D] = []
var _tentacle_centers: Array[Vector3] = []
var _swim_time := 0.0
var _ground_y := -115.0
var _ground_timer := 0.0
var titan_length_m := 40.0


func _ready() -> void:
	add_to_group(&"deep_titan")
	_body_mesh = preload("res://scripts/marine_model.gd").make(
		"res://assets/models/marine_cc0/kraken-sea-monster.glb", titan_length_m, PI)
	if _body_mesh != null:
		_body_mesh.name = "CorpoTita"
		add_child(_body_mesh)
	var marine := preload("res://scripts/marine_model.gd")
	marine.enable_swim(_body_mesh, 1)
	_solid_body = marine.make_body(self)
	var samples: Array = preload("res://scripts/kraken_collision_data.gd").SAMPLES
	for sample: Array in samples:
		var raw := Vector3(sample[0], sample[1], sample[2])
		var factor := titan_length_m / 1.891194
		marine.sphere(_solid_body, _raw_to_body(raw), float(sample[3]) * factor)
		_tentacle_centers.append(raw)
		_tentacle_shapes.append(_solid_body.get_child(_solid_body.get_child_count() - 1) as CollisionShape3D)

	var eye_glow := OmniLight3D.new()
	eye_glow.name = "LuzTita"
	eye_glow.position = Vector3(0.0, 1.8, -10.0)
	eye_glow.light_color = Color(0.32, 0.92, 1.0)
	eye_glow.light_energy = 3.2
	eye_glow.omni_range = 28.0
	eye_glow.shadow_enabled = false
	add_child(eye_glow)

	_audio_3d = AudioStreamPlayer3D.new()
	_audio_3d.name = "ChamadoTita"
	_audio_3d.stream = _synthesize_titan_groan(4.2)
	_audio_3d.max_distance = 240.0
	_audio_3d.unit_size = 42.0
	_audio_3d.volume_db = -1.5
	add_child(_audio_3d)


func _sample_ground_y(x: float, z: float) -> float:
	return preload("res://scripts/marine_model.gd").ground_y(self, x, z, _ground_y)


func _raw_to_body(raw: Vector3) -> Vector3:
	return Basis(Vector3.UP, PI) * ((raw - Vector3(-0.000084, 0.001687, 0.001717)) * (titan_length_m / 1.891194))

func _deform_tentacle(p: Vector3, time: float) -> Vector3:
	var w := (1.0 - smoothstep(0.05, 0.40, p.y)) * smoothstep(0.15, 0.85, Vector2(p.x, p.z - 0.08).length())
	return p + Vector3(
		0.13 * w * sin(time * 1.7 + p.y * 4.0 + p.z * 3.0),
		0.10 * w * sin(time * 2.1 + p.x * 4.0 + p.z * 4.0),
		0.16 * w * cos(time * 1.55 + p.x * 3.5 + p.y * 3.0))

func _check_player_kill(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		var n := get_parent()
		while n != null and _player == null:
			_player = n.get_node_or_null("Jogador") as DeepPlayer
			n = n.get_parent()
		return
	if _player.inside_capsule or Jumpscare.active:
		return
	var d := global_position.distance_to(_player.global_position)
	_warn_timer -= delta
	if d < 48.0 and _warn_timer <= 0.0:
		_warn_timer = 40.0
		Inventory.notify.emit("Algo ENORME se move na escuridão...", Color(0.55, 0.85, 0.95))
		if _audio_3d != null:
			_audio_3d.play()
	if d < kill_radius:
		Jumpscare.trigger(_player, self, Color(0.30, 0.95, 1.0), "ENGOLIDO PELO TITÃ")


var _player: DeepPlayer
var _warn_timer := 0.0
var kill_radius := 21.0


func _physics_process(delta: float) -> void:
	_check_player_kill(delta)
	_swim_time += delta
	var marine := preload("res://scripts/marine_model.gd")
	marine.set_swim_time(_body_mesh, _swim_time)
	for i in _tentacle_shapes.size():
		_tentacle_shapes[i].position = _raw_to_body(_deform_tentacle(_tentacle_centers[i], _swim_time))
	_angle += speed_rad * delta
	_ground_timer -= delta
	if _ground_timer <= 0.0:
		_ground_timer = 0.6
		_ground_y = _sample_ground_y(global_position.x, global_position.z)

	var next_pos := orbit_center + Vector3(
		cos(_angle) * orbit_radius,
		sin(_angle * 2.0) * 6.0,
		sin(_angle) * orbit_radius * 0.72
	)
	next_pos.y = minf(maxf(next_pos.y, _ground_y + 18.0), -38.0)

	var dir := next_pos - global_position
	marine.swim_move(self, _solid_body, (dir * clampf(1.4 * delta, 0.0, 1.0)).limit_length(3.0 * delta))
	if dir.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(1.2 * delta, 0.0, 1.0))
	rotation.z = sin(_angle * 6.0) * 0.045
	# Respiração lenta do corpo e cabeça acompanhando o desnível do trajeto.
	var breathe := 1.0 + sin(_swim_time * 0.9) * 0.012
	scale = Vector3(breathe, 1.0 + sin(_swim_time * 0.9 + 0.8) * 0.02, breathe)
	rotation.x = lerpf(rotation.x, clampf(dir.y * 0.05, -0.18, 0.18), clampf(1.5 * delta, 0.0, 1.0))

	_sound_timer -= delta
	if _sound_timer <= 0.0:
		_sound_timer = 55.0
		if _audio_3d != null:
			_audio_3d.play()


func _synthesize_titan_groan(duration: float) -> AudioStreamWAV:
	var rate := 22050
	var frames := int(duration * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	for i in frames:
		var t := float(i) / float(rate)
		var env := sin(PI * clampf(t / duration, 0.0, 1.0))
		var f := lerpf(56.0, 34.0, t / duration)
		var sample := (sin(TAU * f * t) * 0.65 + sin(TAU * (f * 1.5) * t) * 0.25 + sin(TAU * (f * 0.5) * t) * 0.35) * env * 0.55
		var s16 := clampi(int(sample * 32767.0), -32768, 32767)
		pcm[i * 2] = s16 & 0xFF
		pcm[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = pcm
	return wav
