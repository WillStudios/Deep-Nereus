class_name Jumpscare
extends Node
## Jumpscare de morte: o monstro grande engole o jogador. Trava controles, vira a câmera
## para o monstro, treme, grita (áudio procedural), mostra o rosto e leva ao respawn na cápsula
## perdendo metade dos itens.

static var active := false

var _player: DeepPlayer
var _monster: Node3D
var _eye_color := Color(1.0, 0.25, 0.15)
var _label := "DEVORADO"
var _layer: CanvasLayer
var _face: ColorRect
var _black: ColorRect
var _title: Label
var _mat: ShaderMaterial
var _scream: AudioStreamPlayer
var _shake := 0.0
var _base_fov := 75.0


static func trigger(player: DeepPlayer, monster: Node3D, eye_color: Color = Color(1.0, 0.25, 0.15), label: String = "DEVORADO") -> void:
	if active or player == null or not is_instance_valid(player):
		return
	active = true
	var j := Jumpscare.new()
	j._player = player
	j._monster = monster
	j._eye_color = eye_color
	j._label = label
	j.name = "JumpscareDeMorte"
	player.add_child(j)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player.controls_locked = true
	_player.velocity = Vector3.ZERO
	_base_fov = _player.camera.fov if _player.camera != null else 75.0
	_build_overlay()
	_run()


func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)
	_face = ColorRect.new()
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/jumpscare.gdshader")
	_mat.set_shader_parameter("eye_color", Vector3(_eye_color.r, _eye_color.g, _eye_color.b))
	_mat.set_shader_parameter("t", 0.0)
	_face.material = _mat
	_face.visible = false
	_layer.add_child(_face)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_black)
	_title = Label.new()
	_title.text = _label
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 54)
	_title.add_theme_color_override("font_color", Color(0.72, 0.05, 0.05))
	_title.modulate.a = 0.0
	_layer.add_child(_title)
	_scream = AudioStreamPlayer.new()
	_scream.stream = make_scream(1.9)
	_scream.volume_db = 3.0
	add_child(_scream)


func _run() -> void:
	# 1) Vira a câmera para o monstro num estalo.
	var cam := _player.camera
	if _monster != null and is_instance_valid(_monster) and cam != null:
		var d := _monster.global_position - cam.global_position
		if d.length() > 0.1:
			var yaw := atan2(-d.x, -d.z)
			var pitch := clampf(asin(clampf(d.y / d.length(), -1.0, 1.0)), -1.2, 1.2)
			var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			tw.tween_property(_player, "rotation:y", lerp_angle(_player.rotation.y, yaw, 1.0), 0.14)
			tw.tween_property(_player.head, "rotation:x", pitch, 0.14)
	# 2) Silêncio de meio segundo (tensão) e então o susto.
	await get_tree().create_timer(0.35).timeout
	_scream.play()
	_face.visible = true
	_shake = 1.0
	var scare := create_tween()
	scare.tween_method(func(v: float) -> void:
		_mat.set_shader_parameter("t", v)
		if cam != null:
			cam.fov = lerpf(_base_fov, 112.0, v), 0.0, 1.0, 1.15)
	await get_tree().create_timer(1.55).timeout
	# 3) Corte seco para preto e título.
	_face.visible = false
	_black.color.a = 1.0
	_shake = 0.0
	if cam != null:
		cam.fov = _base_fov
		cam.h_offset = 0.0
		cam.v_offset = 0.0
	var title_tw := create_tween()
	title_tw.tween_property(_title, "modulate:a", 1.0, 0.5)
	await get_tree().create_timer(2.4).timeout
	# 4) Respawn na cápsula, perde metade dos itens.
	Inventory.lose_half_items()
	_player.respawn_after_death()
	var out := create_tween().set_parallel(true)
	out.tween_property(_title, "modulate:a", 0.0, 0.8)
	out.tween_property(_black, "color:a", 0.0, 1.6)
	await out.finished
	_player.controls_locked = false
	active = false
	queue_free()


func _process(_delta: float) -> void:
	if _shake > 0.0 and _player != null and _player.camera != null:
		_player.camera.h_offset = randf_range(-0.12, 0.12) * _shake
		_player.camera.v_offset = randf_range(-0.12, 0.12) * _shake


func _exit_tree() -> void:
	active = false


## Grito procedural: serras dessintonizadas com vibrato + ruído saturado + estrondo grave.
static func make_scream(dur: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(dur * rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 666
	var ph1 := 0.0
	var ph2 := 0.0
	var ph3 := 0.0
	var lp := 0.0
	for i in count:
		var t := float(i) / rate
		var env := minf(t / 0.015, 1.0) * exp(-maxf(t - 0.5, 0.0) * 1.6)
		var base := 380.0 + 520.0 * minf(t / 0.6, 1.0) + sin(t * 38.0) * 38.0
		ph1 += TAU * base / rate
		ph2 += TAU * base * 1.507 / rate
		ph3 += TAU * base * 0.5 / rate
		var saw := (fmod(ph1, TAU) / PI - 1.0) * 0.5 + (fmod(ph2, TAU) / PI - 1.0) * 0.35 + (fmod(ph3, TAU) / PI - 1.0) * 0.3
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lp + (noise - lp) * 0.25
		var boom := sin(TAU * 46.0 * t) * exp(-t * 4.5) * 1.4
		var s := (saw * 0.8 + lp * 0.9) * env + boom
		s = clampf(s * 1.8, -1.0, 1.0)
		s = s * (1.5 - 0.5 * s * s)
		var pcm := int(clampf(s, -1.0, 1.0) * 30000.0)
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav
