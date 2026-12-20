class_name DeepPlayer
extends CharacterBody3D
## Jogador em primeira pessoa para Deep: Nereus (Etapa 3).
##
## Nasce em (-75, -2, 0), nada na direção da câmera (WASD + Mouse),
## Espaço sobe, Ctrl desce, Shift acelera. Colide com o terreno Trimesh.
## Oxigênio dura 90s submerso, recarrega na superfície e, se zerar, retorna à cápsula.

signal oxygen_changed(current: float, maximum: float)
signal depth_changed(depth_m: float)

const SPAWN_POS := Vector3(-75.0, -0.6, 8.8)
const WATER_LEVEL := 0.0

const WALK_SPEED := 3.6
const SWIM_SPEED := 5.5
const FAST_SWIM_SPEED := 9.2
const SWIM_ACCEL := 4.5
const MOUSE_SENSITIVITY := 0.0022
const PITCH_LIMIT := 1.48

const MAX_OXYGEN := 20.0
const OXYGEN_REFILL_RATE := 24.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D

var oxygen := MAX_OXYGEN
var depth_m := 0.0
var _on_surface := false
var controls_locked := false
var inside_capsule := false
var _legs_pivot: Node3D
var _arm_node: Node3D
var _arm_rest_pos := Vector3(0.28, -0.26, -0.43)
var _arm_hidden_pos := Vector3(0.48, -0.82, -0.10)
var _arm_rest_rot := Vector3(0.08, 0.0, -0.10)
var _arm_action_timer := 0.0
var _swim_anim_t := 0.0
var _bio_lamp: SpotLight3D
var survival: Survival


func _ready() -> void:
	global_position = SPAWN_POS
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_setup_body_models()
	survival = Survival.new()
	survival.player = self
	add_child(survival)
	oxygen = Inventory.oxygen_capacity()
	_bio_lamp = SpotLight3D.new()
	_bio_lamp.name = "FarolBiologico"
	_bio_lamp.light_color = Color(0.42, 0.92, 0.82)
	_bio_lamp.light_energy = 2.8
	_bio_lamp.spot_range = 22.0
	_bio_lamp.spot_angle = 36.0
	_bio_lamp.visible = false
	camera.add_child(_bio_lamp)
	oxygen_changed.emit(oxygen, Inventory.oxygen_capacity())
	depth_changed.emit(_calc_depth())


func _setup_body_models() -> void:
	# Primeira pessoa usa somente o braço de interação.
	if camera != null:
		_arm_node = Node3D.new()
		_arm_node.name = "BracoMergulhador"
		_arm_node.position = _arm_hidden_pos
		_arm_node.rotation = _arm_rest_rot
		_arm_node.visible = false
		camera.add_child(_arm_node)
		_arm_node.add_child(preload("res://scripts/luva_primeira_pessoa.gd").build())

func get_arm_node() -> Node3D:
	return _arm_node


func _hide_head_parts(node: Node, max_z: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null and mi.mesh.get_aabb().get_center().z > max_z:
			mi.visible = false
	for child in node.get_children():
		_hide_head_parts(child, max_z)


func get_arm_rest_pos() -> Vector3:
	return _arm_rest_pos


func get_arm_rest_rot() -> Vector3:
	return _arm_rest_rot


func play_collect_reach() -> void:
	if _arm_node == null or controls_locked:
		return
	_arm_action_timer = 0.52
	_arm_node.visible = true
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_arm_node, "position", _arm_rest_pos + Vector3(-0.10, 0.10, -0.20), 0.16)
	tw.tween_property(_arm_node, "position", _arm_rest_pos, 0.24)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			else:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return

	if controls_locked:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.relative.x * MOUSE_SENSITIVITY)
		head.rotation.x = clampf(
			head.rotation.x - motion.relative.y * MOUSE_SENSITIVITY,
			-PITCH_LIMIT,
			PITCH_LIMIT
		)
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if _bio_lamp != null:
		_bio_lamp.visible = Inventory.upgrades.has(&"farol") and not inside_capsule
	if controls_locked:
		if inside_capsule:
			depth_m = 0.0
			depth_changed.emit(0.0)
		return

	# Zona seca dentro da cápsula: anda em pé no piso com colisão e gravidade, oxigênio enchendo!
	if inside_capsule:
		_process_walk_inside(delta)
		return

	var wave_y := OceanWaves.height_at(global_position.x, global_position.z)
	var up_in := Input.get_action_strength("swim_up") - Input.get_action_strength("swim_down")
	var forward_in := Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	var diving_down := up_in < -0.1 or (forward_in < -0.1 and camera.global_transform.basis.z.y > 0.35)

	# Entra no modo superfície quando o quadril chega perto da onda; solta ao mergulhar para baixo.
	if diving_down:
		_on_surface = false
	elif global_position.y >= wave_y - 0.55:
		_on_surface = true
	elif global_position.y < wave_y - 1.35:
		_on_surface = false

	_process_swim(delta, wave_y, up_in, forward_in)
	move_and_slide()

	# Na superfície: a cabeça (Head = +0.55m) segue a altura real da onda e inclina com a maré.
	if _on_surface:
		var target_hip_y := wave_y - 0.43
		global_position.y = lerpf(global_position.y, target_hip_y, clampf(14.0 * delta, 0.0, 1.0))
		velocity.y = 0.0
		var wave_n := OceanWaves.normal_at(global_position.x, global_position.z, -1.0, 1.0)
		var local_n := global_transform.basis.inverse() * wave_n
		# Inclina e desloca levemente a cabeça para o lado que a onda/maré está levando.
		var target_roll := clampf(-local_n.x * 0.26, -0.16, 0.16)
		var target_sway_x := clampf(local_n.x * 0.18, -0.14, 0.14)
		camera.rotation.z = lerpf(camera.rotation.z, target_roll, clampf(5.5 * delta, 0.0, 1.0))
		camera.position.x = lerpf(camera.position.x, target_sway_x, clampf(5.5 * delta, 0.0, 1.0))
	else:
		if global_position.y > wave_y - 0.35:
			global_position.y = wave_y - 0.35
			if velocity.y > 0.0:
				velocity.y = 0.0
		# Inclinação ao nadar de lado (lean) e leve vai-e-vem da cabeça a cada braçada.
		var lean := -(Input.get_action_strength("move_right") - Input.get_action_strength("move_left")) * 0.05
		camera.rotation.z = lerpf(camera.rotation.z, lean, clampf(5.0 * delta, 0.0, 1.0))
		camera.position.x = lerpf(camera.position.x, 0.0, clampf(5.0 * delta, 0.0, 1.0))
		var mf := clampf(velocity.length() / SWIM_SPEED, 0.0, 1.4)
		camera.position.y = lerpf(camera.position.y, sin(_swim_anim_t) * 0.014 * mf, clampf(6.0 * delta, 0.0, 1.0))
		camera.position.z = lerpf(camera.position.z, -maxf(sin(_swim_anim_t), 0.0) * 0.022 * mf, clampf(6.0 * delta, 0.0, 1.0))

	_process_oxygen(delta, wave_y)


func _process_walk_inside(delta: float) -> void:
	depth_m = 0.0
	depth_changed.emit(0.0)
	oxygen = minf(oxygen + OXYGEN_REFILL_RATE * delta, Inventory.oxygen_capacity())
	oxygen_changed.emit(oxygen, Inventory.oxygen_capacity())

	var forward_in := Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	var side_in := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var basis_x := Vector3(global_transform.basis.x.x, 0.0, global_transform.basis.x.z).normalized()
	var basis_z := Vector3(global_transform.basis.z.x, 0.0, global_transform.basis.z.z).normalized()
	var move_dir := basis_z * forward_in + basis_x * side_in
	if move_dir.length_squared() > 0.01:
		move_dir = move_dir.normalized() * WALK_SPEED
	else:
		move_dir = Vector3.ZERO

	velocity.x = lerpf(velocity.x, move_dir.x, clampf(10.0 * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, move_dir.z, clampf(10.0 * delta, 0.0, 1.0))
	if not is_on_floor():
		velocity.y = maxf(velocity.y - 18.0 * delta, -12.0)
	else:
		velocity.y = -0.2
	move_and_slide()

	camera.rotation.z = lerpf(camera.rotation.z, 0.0, clampf(8.0 * delta, 0.0, 1.0))
	camera.position.x = lerpf(camera.position.x, 0.0, clampf(8.0 * delta, 0.0, 1.0))
	if _legs_pivot != null:
		_legs_pivot.visible = false
	_animate_body(delta, 0.0, false)


func _process_swim(delta: float, wave_y: float, up_in: float, forward_in: float) -> void:
	if _legs_pivot != null:
		# O corpo completo não deve aparecer diante da câmera em primeira pessoa.
		_legs_pivot.visible = false
	var side_in := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var cam_basis := camera.global_transform.basis
	var desired: Vector3
	if _on_surface:
		# Na superfície, WASD move no plano horizontal enquanto a onda controla a altura da cabeça.
		var fwd_flat := Vector3(cam_basis.z.x, 0.0, cam_basis.z.z).normalized()
		var right_flat := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		desired = fwd_flat * forward_in + right_flat * side_in
	else:
		desired = cam_basis.z * forward_in + cam_basis.x * side_in + Vector3.UP * up_in

	var speed := (FAST_SWIM_SPEED if Input.is_action_pressed("swim_fast") else SWIM_SPEED) * Inventory.swim_multiplier()
	if desired.length() > 0.01:
		desired = desired.normalized() * speed
	else:
		desired = Vector3.ZERO

	# Maré/correnteza da onda: leva o jogador suavemente para o lado que a onda está tombando.
	if _on_surface:
		var wave_n := OceanWaves.normal_at(global_position.x, global_position.z, -1.0, 1.0)
		desired.x += wave_n.x * 2.6
		desired.z += wave_n.z * 2.6

	velocity = velocity.lerp(desired, clampf(SWIM_ACCEL * delta, 0.0, 1.0))
	_animate_body(delta, velocity.length(), Input.is_action_pressed("swim_fast"))


func _animate_body(delta: float, speed_now: float, sprinting: bool) -> void:
	var move_factor := clampf(speed_now / SWIM_SPEED, 0.0, 1.4)
	var freq := 5.8 if sprinting else (3.6 if move_factor > 0.15 else 1.4)
	_swim_anim_t += delta * freq

	if _legs_pivot != null:
		var kick_amp := 0.24 * move_factor + 0.04
		_legs_pivot.rotation.x = lerpf(
			_legs_pivot.rotation.x,
			0.18 * move_factor + sin(_swim_anim_t) * kick_amp,
			clampf(8.0 * delta, 0.0, 1.0)
		)
		_legs_pivot.rotation.z = sin(_swim_anim_t * 0.5) * 0.05 * move_factor

	if _arm_node != null:
		if controls_locked:
			_arm_node.visible = true
		else:
			_arm_action_timer = maxf(_arm_action_timer - delta, 0.0)
			var is_swimming := speed_now > 0.75 and not inside_capsule
			var show_arm := is_swimming or _arm_action_timer > 0.0
			if show_arm:
				_arm_node.visible = true
				var sway_amp := 0.026 * move_factor + 0.006
				var target_pos := _arm_rest_pos + Vector3(
					cos(_swim_anim_t * 0.5) * sway_amp * 0.6,
					sin(_swim_anim_t) * sway_amp,
					sin(_swim_anim_t * 0.5) * sway_amp * 0.8
				)
				_arm_node.position = _arm_node.position.lerp(target_pos, clampf(8.0 * delta, 0.0, 1.0))
				_arm_node.rotation = _arm_node.rotation.lerp(
					_arm_rest_rot + Vector3(sin(_swim_anim_t) * 0.09 * move_factor, 0.0, 0.0),
					clampf(8.0 * delta, 0.0, 1.0)
				)
			else:
				_arm_node.position = _arm_node.position.lerp(_arm_hidden_pos, clampf(7.5 * delta, 0.0, 1.0))
				if _arm_node.position.y < _arm_hidden_pos.y + 0.06:
					_arm_node.visible = false


func _process_oxygen(delta: float, wave_y: float = WATER_LEVEL) -> void:
	depth_m = _calc_depth(wave_y)
	depth_changed.emit(depth_m)

	var head_y := camera.global_position.y
	if head_y < wave_y - 0.15:
		# Quanto mais fundo, maior a pressão e mais rápido o ar acaba.
		oxygen = maxf(oxygen - delta * Survival.oxygen_drain(depth_m), 0.0)
		if oxygen <= 0.0:
			oxygen_changed.emit(0.0, Inventory.oxygen_capacity())
			if survival != null:
				survival.faint(&"oxigenio")
			else:
				_respawn_at_capsule()
			return
	else:
		oxygen = minf(oxygen + OXYGEN_REFILL_RATE * delta, Inventory.oxygen_capacity())

	oxygen_changed.emit(oxygen, Inventory.oxygen_capacity())


func _calc_depth(wave_y: float = WATER_LEVEL) -> float:
	if camera == null:
		return maxf(wave_y - global_position.y, 0.0)
	return maxf(wave_y - camera.global_position.y, 0.0)


func refill_oxygen_full() -> void:
	oxygen = Inventory.oxygen_capacity()
	oxygen_changed.emit(oxygen, Inventory.oxygen_capacity())


## Chamado após a morte por monstro: volta à cápsula com oxigênio cheio.
func respawn_after_death() -> void:
	_respawn_at_capsule()
	if survival != null:
		survival.restore_after_respawn()


func _respawn_at_capsule() -> void:
	var hatch := get_node_or_null("EscotilhaController") as HatchController
	if hatch == null or not hatch.return_to_cabin():
		global_position = SPAWN_POS
	velocity = Vector3.ZERO
	rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	oxygen = Inventory.oxygen_capacity()
	depth_m = _calc_depth()
	oxygen_changed.emit(oxygen, Inventory.oxygen_capacity())
	depth_changed.emit(depth_m)
