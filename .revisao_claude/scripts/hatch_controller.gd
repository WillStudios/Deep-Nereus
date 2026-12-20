class_name HatchController
extends Node
## Controla a animação procedural (por Tweens) de abrir/fechar a escotilha da cápsula.
##
## Ao apertar E perto da porta:
## 1) Alinha suavemente o jogador de frente para a porta.
## 2) Braço com luva do traje EDEN aparece em 1ª pessoa e alcança o volante.
## 3) Mão gira o volante 2 voltas em 1,2s com som procedural de metal rangendo.
## 4) Porta gira na dobradiça abrindo para fora em 1,0s com luz quente vazando.
## 5) Câmera/jogador avança para dentro da cápsula e o oxigênio enche (90s).
## Apertando E de dentro, executa a sequência reversa para sair e fechar.

signal prompt_changed(text: String)

const INTERACT_DISTANCE := 5.2
const DOOR_OPEN_ANGLE_DEG := -105.0

var busy := false
var inside_capsule := false

var _player: DeepPlayer
var _capsule: Node3D
var _moldura: Node3D
var _porta: Node3D
var _cabine_interior: Node3D
var _cabine_light: OmniLight3D
var _arm_pivot: Node3D
var _arm_hand: Node3D
var _audio: AudioStreamPlayer
var _creak_stream: AudioStreamWAV
var _last_prompt := ""
var _inside_local_offset := Vector3(0.0, 2.62, 1.45)
var _spawn_initialized := false
var _saved_collision_layers: Dictionary = {}
var _previous_capsule_transform := Transform3D.IDENTITY
var _room: Node3D
var _outer_hull: Node3D
var _left_arm: Node3D
var _wheels: Array[Node3D] = []
var _active_wheel: Node3D
var _grip_angle := PI * 0.25
var _grip_offset := 0.0


func _ready() -> void:
	_player = get_parent() as DeepPlayer
	_creak_stream = _synthesize_metal_creak(1.25)
	_audio = AudioStreamPlayer.new()
	_audio.name = "SomEscotilha"
	_audio.stream = _creak_stream
	_audio.volume_db = -5.0
	add_child(_audio)
	call_deferred("_setup_refs")


func _setup_refs() -> void:
	if _player != null:
		_arm_pivot = _player.get_arm_node()
		if _arm_pivot != null:
			_arm_hand = _arm_pivot.get_node_or_null("MalhaBraco") as Node3D
		elif _player.camera != null:
			_build_gloved_arm(_player.camera)
	_find_capsule_nodes()
	_setup_hands_and_wheels()
	_place_player_on_cabin_floor_facing_console()

func _setup_hands_and_wheels() -> void:
	if _player == null or _player.camera == null:
		return
	if _left_arm == null:
		_left_arm = Node3D.new()
		_left_arm.name = "BracoEsquerdo"
		_player.camera.add_child(_left_arm)
		_left_arm.add_child(preload("res://scripts/luva_primeira_pessoa.gd").build())
		_left_arm.scale.x = -1.0
		_left_arm.visible = false
	if _porta == null or not _wheels.is_empty():
		return
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.27, 0.34, 0.36)
	metal.metallic = 0.55
	metal.roughness = 0.45
	var grip := StandardMaterial3D.new()
	grip.albedo_color = Color(0.82, 0.34, 0.10)
	grip.roughness = 0.7
	for side: float in [-1.0, 1.0]:
		var wheel := Node3D.new()
		wheel.name = "VolanteInterno" if side < 0 else "VolanteExterno"
		wheel.position = Vector3(0.91, 0, side * 0.25)
		_porta.add_child(wheel)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.35
		torus.outer_radius = 0.42
		ring.mesh = torus
		ring.rotation.x = PI * 0.5
		ring.material_override = grip
		wheel.add_child(ring)
		for spoke in 4:
			var bar := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.07, 0.37, 0.055)
			bar.mesh = box
			bar.material_override = metal
			var angle := float(spoke) * TAU / 4.0
			bar.position = Vector3(-sin(angle) * 0.18, cos(angle) * 0.18, 0)
			bar.rotation.z = angle
			wheel.add_child(bar)
		_wheels.append(wheel)


func _place_player_on_cabin_floor_facing_console() -> void:
	if _spawn_initialized or _player == null or _capsule == null:
		return
	_spawn_initialized = true
	inside_capsule = true
	_player.inside_capsule = true
	_player.velocity = Vector3.ZERO
	# Nasce de pé no centro do piso seco (floor_top_y = 1.73 -> centro da cápsula do jogador em 2.62), de frente pro console (-X)!
	var stand_center := _capsule.to_global(Vector3(0.0, 2.62, 0.0))
	var console_pos := _capsule.to_global(Vector3(-2.40, 2.50, 0.0))
	_player.global_position = stand_center
	_player.rotation.y = _yaw_towards(stand_center, console_pos)
	if _player.head != null:
		_player.head.rotation.x = 0.0
	_player.refill_oxygen_full()
	_apply_capsule_collision_mode(true)
	_previous_capsule_transform = _capsule.global_transform


func _find_capsule_nodes() -> void:
	var root := get_tree().current_scene
	if root == null:
		root = get_tree().root
	_capsule = root.find_child("Capsula", true, false) as Node3D
	if _capsule == null:
		return
	_moldura = _capsule.get_node_or_null("MolduraEscotilha") as Node3D
	_porta = _moldura.get_node_or_null("PortaEscotilha") as Node3D if _moldura != null else null
	if _porta is MeshInstance3D:
		var door_mesh := _porta as MeshInstance3D
		if door_mesh.mesh != null:
			for surface in door_mesh.mesh.get_surface_count():
				if door_mesh.mesh.surface_get_name(surface).to_lower() == "vidro":
					# Vidro plano sem reflexo especular, para evitar a aparência de esfera.
					var glass := StandardMaterial3D.new()
					glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					glass.albedo_color = Color(0.20, 0.53, 0.59, 0.10)
					glass.cull_mode = BaseMaterial3D.CULL_DISABLED
					door_mesh.set_surface_override_material(surface, glass)
	_cabine_interior = _capsule.get_node_or_null("CabineInterior") as Node3D
	_cabine_light = _capsule.get_node_or_null("LuzCabineQuente") as OmniLight3D
	_outer_hull = _capsule.get_node_or_null("CascoDanificado") as Node3D
	if _room == null:
		_room = preload("res://scripts/interior_eden.gd").new()
		_capsule.add_child(_room)
	if _cabine_interior != null:
		_cabine_interior.visible = false


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	if _capsule == null or not is_instance_valid(_capsule):
		_find_capsule_nodes()
		if _capsule == null:
			return

	# Garante que o interior só seja visível de dentro ou quando a escotilha estiver aberta!
	var door_is_open := _porta != null and absf(_porta.rotation.y) > 0.015
	var show_interior := inside_capsule or busy or door_is_open
	if _outer_hull != null:
		_outer_hull.visible = not inside_capsule
	if _room != null:
		_room.visible = show_interior
	if _cabine_interior != null:
		_cabine_interior.visible = false
	if _cabine_light != null:
		# A cabine modular tem iluminação própria.
		_cabine_light.visible = false

	# Dentro da cápsula: o jogador anda livremente no piso com colisão!
	# Garante que o jogador nunca atravesse o piso caso a cápsula suba numa onda.
	if inside_capsule and not busy:
		# Transporta o jogador junto com a cabine durante a flutuação.
		var local_player := _previous_capsule_transform.affine_inverse() * _player.global_position
		_player.global_position = _capsule.to_global(local_player)
		var min_floor_world_y := _capsule.to_global(Vector3(0.0, 1.73, 0.0)).y + 0.86
		if _player.global_position.y < min_floor_world_y:
			_player.global_position.y = min_floor_world_y
			_player.velocity.y = maxf(_player.velocity.y, 0.0)
	_previous_capsule_transform = _capsule.global_transform

	var prompt := ""
	if not busy and _near_hatch():
		prompt = "E — Sair" if inside_capsule else "E — Entrar"
	if prompt != _last_prompt:
		_last_prompt = prompt
		prompt_changed.emit(prompt)

	if not busy and not _player.controls_locked and not prompt.is_empty() and Input.is_action_just_pressed("interact"):
		if inside_capsule:
			iniciar_saida()
		else:
			iniciar_entrada()


func _near_hatch() -> bool:
	if _moldura == null or _player == null:
		return false
	if inside_capsule:
		return true
	var dist := _player.global_position.distance_to(_moldura.global_position)
	return dist <= INTERACT_DISTANCE


# =========================================================================
# ANIMAÇÃO DE ENTRADA (5 PASSOS COM TWEENS)
# =========================================================================

func iniciar_entrada() -> void:
	if busy or _player == null or _capsule == null or _moldura == null or _porta == null:
		return
	busy = true
	_player.controls_locked = true
	_last_prompt = ""
	prompt_changed.emit("")
	_set_capsule_collision(false)

	var stand_out := _capsule.to_global(Vector3(0.0, 2.64, 6.25))
	var look_target := _moldura.global_position
	var target_yaw := _player.rotation.y + angle_difference(_player.rotation.y, _yaw_towards(stand_out, look_target))

	# Passo 1: Alinha suavemente o jogador de frente para a porta.
	var t1 := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t1.tween_method(_move_capsule_local.bind(_capsule.to_local(_player.global_position), _capsule.to_local(stand_out)), 0.0, 1.0, 0.45)
	t1.tween_property(_player, "rotation:y", target_yaw, 0.45)
	t1.tween_property(_player.head, "rotation:x", 0.04, 0.45)
	t1.tween_property(_player.camera, "rotation:z", 0.0, 0.35)
	t1.tween_property(_player.camera, "position:x", 0.0, 0.35)
	await t1.finished
	if _player.global_position.distance_to(_capsule.to_global(Vector3(0.0, 2.64, 6.25))) > 0.20:
		_apply_capsule_collision_mode(false)
		_player.controls_locked = false
		busy = false
		return

	await _operate_hatch(false)
	var base_light := _cabine_light.light_energy if _cabine_light != null else 1.9

	# Passo 5: Câmera/jogador avança para dentro da cápsula e o oxigênio enche.
	var inside_pos := _capsule.to_global(_inside_local_offset)
	var t5 := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t5.tween_method(_move_capsule_local.bind(_capsule.to_local(_player.global_position), _capsule.to_local(inside_pos)), 0.0, 1.0, 0.80)
	t5.tween_property(_porta, "rotation:y", 0.0, 0.75).set_delay(0.80)
	if _cabine_light != null:
		t5.tween_property(_cabine_light, "light_energy", base_light, 0.75).set_delay(0.35)
		t5.tween_property(_cabine_light, "omni_range", 10.0, 0.75).set_delay(0.35)
	await t5.finished

	inside_capsule = true
	_player.inside_capsule = true
	_previous_capsule_transform = _capsule.global_transform
	_player.refill_oxygen_full()
	_apply_capsule_collision_mode(true)
	_player.controls_locked = false
	busy = false


# =========================================================================
# ANIMAÇÃO REVERSA DE SAÍDA (DE DENTRO PARA FORA)
# =========================================================================

func iniciar_saida() -> void:
	if busy or _player == null or _capsule == null or _moldura == null or _porta == null:
		return
	busy = true
	_player.controls_locked = true
	_last_prompt = ""
	prompt_changed.emit("")
	_set_capsule_collision(false)

	var stand_in := _capsule.to_global(Vector3(0.0, 2.64, 3.10))
	var look_out := _capsule.to_global(Vector3(0.0, 2.65, 6.80))
	var target_yaw := _player.rotation.y + angle_difference(_player.rotation.y, _yaw_towards(stand_in, look_out))

	# 1. Alinha de frente para a escotilha por dentro.
	var t1 := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t1.tween_method(_move_capsule_local.bind(_capsule.to_local(_player.global_position), _capsule.to_local(stand_in)), 0.0, 1.0, 0.40)
	t1.tween_property(_player, "rotation:y", target_yaw, 0.40)
	t1.tween_property(_player.head, "rotation:x", 0.0, 0.40)
	await t1.finished
	if _player.global_position.distance_to(_capsule.to_global(Vector3(0.0, 2.64, 3.10))) > 0.20:
		_apply_capsule_collision_mode(true)
		_player.controls_locked = false
		busy = false
		return

	await _operate_hatch(true)
	var base_light := _cabine_light.light_energy if _cabine_light != null else 1.9

	# 4. Jogador avança para fora na água (fora do casco grande de 11m) e a porta fecha atrás.
	var exit_pos := _capsule.to_global(Vector3(0.0, 2.64, 7.2))
	var t5 := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t5.tween_method(_move_capsule_local.bind(_capsule.to_local(_player.global_position), _capsule.to_local(exit_pos)), 0.0, 1.0, 0.80)
	t5.tween_property(_porta, "rotation:y", 0.0, 0.85).set_delay(0.80)
	if _cabine_light != null:
		t5.tween_property(_cabine_light, "light_energy", base_light, 0.85).set_delay(0.35)
	await t5.finished

	inside_capsule = false
	_player.inside_capsule = false
	_apply_capsule_collision_mode(false)
	_player.controls_locked = false
	busy = false


func _operate_hatch(leaving: bool) -> void:
	if _wheels.size() != 2 or _arm_pivot == null or _left_arm == null:
		_porta.rotation.y = deg_to_rad(DOOR_OPEN_ANGLE_DEG)
		return
	_active_wheel = _wheels[0] if leaving else _wheels[1]
	_grip_offset = 0.0
	var right_up := _player.camera.global_transform.basis * Vector3(1.0, 0.65, 0.0)
	var wheel_dir := _active_wheel.global_transform.basis.inverse() * right_up
	_grip_angle = atan2(wheel_dir.y, wheel_dir.x)
	_arm_pivot.visible = true
	_left_arm.visible = true

	var aim_point := _player.camera.to_local(_active_wheel.global_position)
	var pitch := clampf(_player.head.rotation.x + atan2(aim_point.y, maxf(-aim_point.z, 0.1)), -0.75, 0.75)
	var aim := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	aim.tween_property(_player.head, "rotation:x", pitch, 0.22)
	await aim.finished
	var reach := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	reach.tween_method(_pose_hands.bind(1.0), 0.0, 1.0, 0.32)
	await reach.finished

	# Cada meia volta termina com as mãos mudando de posição no aro.
	var direction := -1.0 if leaving else 1.0
	_audio.pitch_scale = 0.92 if leaving else 1.0
	_audio.play()
	for step in 4:
		var start := direction * PI * float(step)
		var turn := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		turn.tween_method(_turn_wheel, start, start + direction * PI, 0.47)
		await turn.finished
		if step < 3:
			var grip_start := _grip_offset
			var grip := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			grip.tween_method(_regrip_hands.bind(grip_start, grip_start - direction * PI), 0.0, 1.0, 0.12)
			await grip.finished

	# As mãos continuam junto ao aro enquanto a porta se move na dobradiça.
	var swing := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	swing.tween_method(_swing_door, 0.0, 1.0, 0.88)
	await swing.finished
	_arm_pivot.visible = false
	_left_arm.visible = false
	_active_wheel = null


func _turn_wheel(angle: float) -> void:
	for wheel in _wheels:
		wheel.rotation.z = angle
	_pose_hands(1.0, 0.0)


func _regrip_hands(weight: float, start: float, end: float) -> void:
	_grip_offset = lerpf(start, end, weight)
	_pose_hands(1.0, sin(weight * PI) * 0.18)


func _swing_door(weight: float) -> void:
	_porta.rotation.y = deg_to_rad(DOOR_OPEN_ANGLE_DEG) * weight
	_pose_hands(1.0 - smoothstep(0.65, 1.0, weight), 0.0)


func _pose_hands(reach: float, pull: float) -> void:
	if _active_wheel == null or _player.camera == null:
		return
	for side in [-1.0, 1.0]:
		var angle := _grip_angle + _grip_offset + (PI if side < 0 else 0.0)
		var grip_local := Vector3(cos(angle) * 0.38, sin(angle) * 0.38, 0.0)
		var point := _player.camera.to_local(_active_wheel.to_global(grip_local))
		var arm: Node3D = _left_arm if side < 0 else _arm_pivot
		var rest := Vector3(side * 0.46, -0.72, -0.30)
		if point.z >= -0.12:
			arm.position = rest
			continue
		# Projeta o contato no espaço da câmera para manter as luvas visíveis
		# sem atravessar a lente quando o jogador está perto da porta.
		var contact := point * (0.52 / -point.z)
		contact.z += 0.075 + pull * 0.12
		var pos := rest.lerp(contact, reach)
		var shoulder := Vector3(side * 0.45, -0.48, 0.08)
		var back := (shoulder - pos).normalized()
		var basis := Basis(Quaternion(Vector3.BACK, back))
		var hand_scale := Vector3(-0.60 if side < 0 else 0.60, 0.60, 0.60)
		arm.transform = Transform3D(basis * Basis.from_scale(hand_scale), pos)


func _move_capsule_local(weight: float, start: Vector3, end: Vector3) -> void:
	if is_instance_valid(_capsule) and is_instance_valid(_player):
		var target := _capsule.to_global(start.lerp(end, weight))
		var motion := target - _player.global_position
		for i in 3:
			if motion.length_squared() < 0.000001:
				break
			var hit := _player.move_and_collide(motion)
			if hit == null:
				break
			motion = hit.get_remainder().slide(hit.get_normal())

func return_to_cabin() -> bool:
	if busy or _capsule == null or _player == null:
		return false
	inside_capsule = true
	_player.inside_capsule = true
	_player.global_position = _capsule.to_global(Vector3(0.0, 2.62, 0.0))
	_player.velocity = Vector3.ZERO
	_previous_capsule_transform = _capsule.global_transform
	if _porta != null:
		_porta.rotation.y = 0.0
	_apply_capsule_collision_mode(true)
	return true

func _spin_wheel_hand(angle: float) -> void:
	if _arm_hand == null:
		return
	var r := 0.11
	_arm_hand.position = Vector3(cos(angle) * r, sin(angle) * r, 0.0)
	_arm_hand.rotation.z = angle


func _yaw_towards(from_pos: Vector3, to_pos: Vector3) -> float:
	var dir := to_pos - from_pos
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return _player.rotation.y
	return atan2(-dir.x, -dir.z)


func _set_capsule_collision(enabled: bool) -> void:
	if _capsule == null:
		return
	if enabled:
		_restore_collision_layers()
		return
	if not _saved_collision_layers.is_empty():
		return
	for child in _capsule.find_children("*", "StaticBody3D", true, false):
		var body := child as StaticBody3D
		if body.is_in_group("cabine_estrutura"):
			continue
		_saved_collision_layers[body] = body.collision_layer
		body.collision_layer = 0

func _restore_collision_layers() -> void:
	for body in _saved_collision_layers:
		if is_instance_valid(body):
			body.collision_layer = _saved_collision_layers[body]
	_saved_collision_layers.clear()


func _apply_capsule_collision_mode(is_inside: bool) -> void:
	if _capsule == null:
		return
	_restore_collision_layers()
	# A cabine modular fornece piso e paredes internos.
	var ext_col := _capsule.get_node_or_null("ColisaoCascoExterno_col") as StaticBody3D
	var int_col := _capsule.get_node_or_null("ColisaoInterior_col") as StaticBody3D
	var porta_col := _porta.get_node_or_null("PortaEscotilha_col") as StaticBody3D if _porta != null else null
	if ext_col != null:
		ext_col.collision_layer = 0 if is_inside else 1
	if int_col != null:
		int_col.collision_layer = 0
	if porta_col != null:
		porta_col.collision_layer = 1


# =========================================================================
# BRAÇO COM LUVA DO TRAJE EM 1ª PESSOA (GERADO POR CÓDIGO)
# =========================================================================

func _build_gloved_arm(cam: Camera3D) -> void:
	_arm_pivot = Node3D.new()
	_arm_pivot.name = "BracoEscotilha"
	_arm_pivot.visible = false
	cam.add_child(_arm_pivot)

	_arm_hand = Node3D.new()
	_arm_hand.name = "MaoVolante"
	_arm_pivot.add_child(_arm_hand)

	var suit_mat := StandardMaterial3D.new()
	suit_mat.albedo_color = Color(0.11, 0.20, 0.22)
	suit_mat.roughness = 0.52
	suit_mat.metallic = 0.18

	var cuff_mat := StandardMaterial3D.new()
	cuff_mat.albedo_color = Color(0.72, 0.30, 0.14)
	cuff_mat.roughness = 0.38
	cuff_mat.metallic = 0.35

	var glove_mat := StandardMaterial3D.new()
	glove_mat.albedo_color = Color(0.16, 0.19, 0.21)
	glove_mat.roughness = 0.62
	glove_mat.metallic = 0.12

	# Antebraço do traje
	var forearm := MeshInstance3D.new()
	var fc := CylinderMesh.new()
	fc.top_radius = 0.048
	fc.bottom_radius = 0.058
	fc.height = 0.44
	fc.radial_segments = 14
	forearm.mesh = fc
	forearm.material_override = suit_mat
	forearm.position = Vector3(0.06, -0.05, 0.24)
	forearm.rotation = Vector3(PI * 0.48, -0.18, 0.0)
	forearm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arm_hand.add_child(forearm)

	# Punho laranja do traje EDEN
	var cuff := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.052
	cc.bottom_radius = 0.052
	cc.height = 0.055
	cc.radial_segments = 14
	cuff.mesh = cc
	cuff.material_override = cuff_mat
	cuff.position = Vector3(0.015, -0.01, 0.05)
	cuff.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	cuff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arm_hand.add_child(cuff)

	# Luva (palma + dedos curvados segurando o volante)
	var palm := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.095, 0.075, 0.10)
	palm.mesh = pb
	palm.material_override = glove_mat
	palm.position = Vector3(0.0, 0.0, -0.02)
	palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arm_hand.add_child(palm)

	for i in 4:
		var finger := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.018, 0.022, 0.065)
		finger.mesh = fb
		finger.material_override = glove_mat
		finger.position = Vector3(-0.032 + float(i) * 0.021, 0.012, -0.08)
		finger.rotation.x = -0.35
		finger.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arm_hand.add_child(finger)


# =========================================================================
# SOM PROCEDURAL DE METAL RANGENDO (SEM ASSETS EXTERNOS)
# =========================================================================

func _synthesize_metal_creak(duration_s: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(duration_s * float(rate))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)

	var phase1 := 0.0
	var phase2 := 0.0
	var phase3 := 0.0
	for i in count:
		var t := float(i) / float(rate)
		var env := sin(PI * clampf(t / duration_s, 0.0, 1.0))
		# Modulação lenta imitando 2 voltas pesadas de volante metálico enferrujado.
		var turn_mod := 0.55 + 0.45 * sin(t * TAU * 1.65)
		var base_f := 165.0 + 75.0 * sin(t * 9.5) + 32.0 * sin(t * 27.0)
		phase1 += TAU * base_f / float(rate)
		phase2 += TAU * (base_f * 2.73) / float(rate)
		phase3 += TAU * (base_f * 5.12) / float(rate)

		var grit := sin(phase1) * 0.45 + sin(phase2) * 0.35 + sin(phase3) * 0.20
		var sample := clampf(grit * env * turn_mod * 0.42, -0.95, 0.95)
		var pcm := int(sample * 32767.0)
		bytes[i * 2] = pcm & 0xFF
		bytes[i * 2 + 1] = (pcm >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav
