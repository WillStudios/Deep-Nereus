extends Node3D
## Peixe com esqueleto animado e três níveis de detalhe.

const MARINE := preload("res://scripts/marine_model.gd")
const MODEL_PATH := "res://assets/models/reef_animated_cc0/reef-fish-lod%d.glb"

var phase_offset := 0.0
var swim_intensity := 0.0
var _speed := 1.0
var _lod := -1
var _check_in := 0.0
var _model: Node3D
var _animation: AnimationPlayer

func set_swim_intensity(value: float) -> void:
	swim_intensity = clampf(value, 0.0, 1.0)

func _ready() -> void:
	_set_lod(1)
	_check_in = fposmod(phase_offset, 0.7)

func _process(delta: float) -> void:
	_check_in -= delta
	if _check_in <= 0.0:
		_check_in = 0.7
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			var distance := global_position.distance_to(camera.global_position)
			# Limites diferentes na ida e na volta evitam trocas repetidas.
			var target := _lod
			if _lod == 0:
				if distance > 11.0: target = 1
			elif _lod == 1:
				if distance < 8.0: target = 0
				elif distance > 23.0: target = 2
			else:
				if distance < 18.0: target = 1
			if target != _lod:
				_set_lod(target)
	if _animation != null:
		_speed = move_toward(_speed, 1.0 + 0.18 * sin(phase_offset * 2.7) + 0.75 * swim_intensity, delta * 2.5)
		_animation.speed_scale = _speed

func _set_lod(level: int) -> void:
	var time := phase_offset * 0.35
	if _animation != null:
		time = _animation.current_animation_position
	if _model != null:
		_model.hide()
		_model.queue_free()
	_lod = level
	_model = MARINE.make(MODEL_PATH % level, 1.1)
	if _model == null:
		_animation = null
		return
	# As matrizes de ligação do arquivo usam escala de 0,1.
	_model.scale = Vector3.ONE * 10.0
	add_child(_model)
	MARINE.enable_swim(_model, 7)
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).set_instance_shader_parameter("fish_hue_angle", sin(phase_offset * 3.17) * 0.32)
	var players := _model.find_children("*", "AnimationPlayer", true, false)
	_animation = players[0] as AnimationPlayer if not players.is_empty() else null
	if _animation != null and _animation.has_animation("swim"):
		var clip := _animation.get_animation("swim")
		clip.loop_mode = Animation.LOOP_LINEAR
		_animation.play("swim")
		_animation.seek(fposmod(time, clip.length), true)
